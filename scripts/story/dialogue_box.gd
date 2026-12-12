class_name DialogueBox
extends Control
## The talking box at the bottom of the screen: portrait, name tag, typed-out text.
## Tap anywhere to finish the line, tap again to continue. While it's open it eats taps,
## so nothing in the world gets tapped by accident. Lines in (brackets) are actions and
## show in italics without a name.

signal line_done

const CHARS_PER_SEC := 48.0
const BOX_HEIGHT := 230.0

var _catcher: Control
var _panel: Panel
var _portrait: Portrait
var _name_tag: PanelContainer
var _name_label: Label
var _text: RichTextLabel
var _arrow: Polygon2D
var _typing := false
var _shown_chars := 0.0
var _open := false


var _blips := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UIStyle.theme()

	_catcher = Control.new()
	_catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	_catcher.gui_input.connect(_on_catcher_input)
	add_child(_catcher)

	var safe := UIStyle.safe_margins(self)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_END
	safe.add_child(col)

	_name_tag = PanelContainer.new()
	_name_tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_name_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag_box := UIStyle.box(UIStyle.ORANGE, 14, 4, 0)
	tag_box.content_margin_top = 4
	tag_box.content_margin_bottom = 4
	_name_tag.add_theme_stylebox_override("panel", tag_box)
	_name_label = UIStyle.label("", 30, UIStyle.INK)
	_name_label.add_theme_constant_override("outline_size", 0)
	_name_tag.add_child(_name_label)
	var tag_row := MarginContainer.new()
	tag_row.add_theme_constant_override("margin_left", 210)
	tag_row.add_theme_constant_override("margin_bottom", -8)
	tag_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_row.add_child(_name_tag)
	col.add_child(tag_row)

	_panel = Panel.new()
	_panel.custom_minimum_size = Vector2(0, BOX_HEIGHT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", UIStyle.box(Color(0.08, 0.1, 0.17, 0.94), 22, 4, 0))
	col.add_child(_panel)

	_portrait = Portrait.new()
	_portrait.position = Vector2(18, 18)
	_portrait.size = Vector2(BOX_HEIGHT - 36, BOX_HEIGHT - 36)
	_panel.add_child(_portrait)

	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.scroll_active = false
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.add_theme_font_size_override("normal_font_size", 34)
	_text.add_theme_font_size_override("italics_font_size", 32)
	_text.add_theme_color_override("default_color", UIStyle.CREAM)
	_text.add_theme_constant_override("outline_size", 6)
	_text.add_theme_color_override("font_outline_color", UIStyle.INK)
	var italic := FontVariation.new()
	italic.base_font = ThemeDB.fallback_font
	italic.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.22, 1), Vector2.ZERO)
	_text.add_theme_font_override("italics_font", italic)
	_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_text.offset_left = BOX_HEIGHT + 4
	_text.offset_top = 22
	_text.offset_right = -60
	_text.offset_bottom = -16
	_panel.add_child(_text)

	_arrow = Polygon2D.new()
	_arrow.polygon = PackedVector2Array([Vector2(-14, -8), Vector2(14, -8), Vector2(0, 8)])
	_arrow.color = UIStyle.ORANGE
	_panel.add_child(_arrow)
	_panel.resized.connect(func(): _arrow.position = _panel.size - Vector2(40, 34))

	visible = false


## Show one line. who_name "" = narration (no name tag). look null = no portrait.
func show_line(who_name: String, look: CharacterAppearance, text: String) -> void:
	_open = true
	visible = true
	# "(does something)" alone is an action: no name, italics.
	# "(to himself) Great." is a stage direction followed by the line.
	var is_action := text.begins_with("(") and text.find(")") == text.length() - 1
	_name_tag.visible = who_name != "" and not is_action
	_name_label.text = who_name
	_portrait.show_look(look)
	_portrait.visible = look != null
	_text.offset_left = (BOX_HEIGHT + 4) if look != null else 36.0
	if is_action:
		_text.text = "[i][color=#c9d3e6]%s[/color][/i]" % _escape(text)
	elif text.begins_with("(") and text.find(")") > 0:
		var cut := text.find(")") + 1
		_text.text = "[i][color=#c9d3e6]%s[/color][/i] %s" % [_escape(text.substr(0, cut)), _escape(text.substr(cut).strip_edges())]
	else:
		_text.text = _escape(text)
	_text.visible_characters = 0
	_blips = not is_action and not Audio.can_speak()
	_shown_chars = 0.0
	_typing = true
	_arrow.visible = false


func hide_box() -> void:
	_open = false
	_typing = false
	visible = false


func is_open() -> bool:
	return _open


func _process(delta: float) -> void:
	if not visible:
		return
	if _typing:
		_shown_chars += delta * CHARS_PER_SEC
		var before := _text.visible_characters
		_text.visible_characters = int(_shown_chars)
		# Little typing blips when voices are off.
		if _blips and _text.visible_characters / 3 != before / 3:
			Audio.play("blip", -20.0, 0.12)
		if _text.visible_characters >= _text.get_total_character_count():
			_finish_typing()
	else:
		_arrow.position.y = _panel.size.y - 34 + sin(Time.get_ticks_msec() / 160.0) * 4.0


func _finish_typing() -> void:
	_typing = false
	_text.visible_characters = -1
	_arrow.visible = true


## A tap: finish the typing, or go to the next line.
func advance() -> void:
	if not _open:
		return
	if _typing:
		_finish_typing()
	else:
		line_done.emit()


func _on_catcher_input(event: InputEvent) -> void:
	var tap: bool = event is InputEventMouseButton and event.pressed \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if tap:
		accept_event()
		advance()


func _unhandled_input(event: InputEvent) -> void:
	if _open and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		advance()


func _escape(s: String) -> String:
	return s.replace("[", "[lb]")
