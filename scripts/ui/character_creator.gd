extends Control
## Character creator, shown when starting a new game. Phone layout (landscape):
##   left:  name box, big live preview (tap it or Turn to rotate, Walk to animate)
##   right: section tabs, category tabs, a grid of option cards that each show YOUR
##          character wearing that option, then color swatches (+ a custom color picker)
##   bottom: Randomize / Done
## It edits a copy of the look and writes it into GameState when you press Done.

const FLOOR_TEX := "res://assets/maps/reggies_shop_floor.png"
const CARD_SIZE := Vector2(150, 168)

## Where each category's option cards zoom in: [y of the focus point above the feet, zoom]
const FOCUS := {
	"head": [-47.0, 3.4], "eyes": [-46.5, 5.0], "brows": [-48.5, 5.0], "nose": [-45.5, 5.0],
	"mouth": [-44.5, 5.0], "marks": [-46.0, 3.8], "facial_hair": [-43.0, 3.6],
	"glasses": [-47.5, 4.4], "earrings": [-45.0, 3.4], "hair": [-52.0, 2.6], "hat": [-55.0, 2.5],
	"top": [-22.0, 2.4], "gloves": [-22.0, 2.6], "bottom": [-14.0, 2.3], "shoes": [-3.0, 4.2],
}

var look: CharacterAppearance
var _section := 0
var _category := ""
var _color_keys: Array = []
var _color_key := ""                 # which color the swatches are editing right now

var _name: LineEdit
var _stage: Control
var _rig: CharacterRig
var _shadow: Polygon2D
var _walk_button: Button
var _section_bar: HBoxContainer
var _cat_bar: HBoxContainer
var _grid: GridContainer
var _grid_scroll: ScrollContainer
var _colors_box: VBoxContainer
var _cards: Dictionary = {}          # item id -> {button, rig}
var _picker: Control
var _picker_key := ""
var _picker_sliders: Array[HSlider] = []
var _picker_preview: ColorRect
var _toast: Label


func _ready() -> void:
	theme = UIStyle.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	look = GameState.player_appearance.copy()
	_build()
	_name.text = GameState.player_name
	_select_section(0)
	_rig.apply_appearance(look)
	resized.connect(_layout_grid)


# ================================================================== layout
func _build() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/title_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.32, 0.34, 0.42)
	add_child(bg)

	var safe := UIStyle.safe_margins(self)
	add_child(safe)
	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 20)
	safe.add_child(root)

	# ---- left: name + preview
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.72
	left.add_theme_constant_override("separation", 14)
	root.add_child(left)

	_name = LineEdit.new()
	_name.placeholder_text = "Your name"
	_name.max_length = 16
	_name.custom_minimum_size = Vector2(0, UIStyle.TAP)
	_name.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.text_changed.connect(func(_t): _name.remove_theme_stylebox_override("normal"))
	left.add_child(_name)

	var stage_panel := PanelContainer.new()
	stage_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(stage_panel)
	_stage = Control.new()
	_stage.clip_contents = true
	_stage.mouse_filter = Control.MOUSE_FILTER_STOP
	_stage.gui_input.connect(_on_stage_input)
	stage_panel.add_child(_stage)
	var floor_tex := AtlasTexture.new()
	floor_tex.atlas = load(FLOOR_TEX)
	floor_tex.region = Rect2(330, 250, 280, 230)
	var floor := TextureRect.new()
	floor.texture = floor_tex
	floor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	floor.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	floor.set_anchors_preset(Control.PRESET_FULL_RECT)
	floor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(floor)
	_shadow = Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(Vector2(cos(a) * 20, sin(a) * 6))
	_shadow.polygon = pts
	_shadow.color = Color(0, 0, 0, 0.28)
	_stage.add_child(_shadow)
	_rig = CharacterRig.new()
	_stage.add_child(_rig)
	_stage.resized.connect(_layout_stage)

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 14)
	left.add_child(controls)
	var turn := UIStyle.button("Turn", UIStyle.CREAM, 30)
	turn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	turn.pressed.connect(_turn)
	controls.add_child(turn)
	_walk_button = UIStyle.button("Walk", UIStyle.CREAM, 30)
	_walk_button.toggle_mode = true
	_walk_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_walk_button.toggled.connect(func(on): _rig.set_walking(on))
	controls.add_child(_walk_button)

	# ---- right: tabs, options, colors, done
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 12)
	root.add_child(right)

	_section_bar = HBoxContainer.new()
	_section_bar.add_theme_constant_override("separation", 10)
	right.add_child(_section_bar)
	for i in CharacterCatalog.CREATOR_TABS.size():
		var b := _tab_button(CharacterCatalog.CREATOR_TABS[i][0], 30, UIStyle.TAP)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_select_section.bind(i))
		_section_bar.add_child(b)

	var cat_scroll := ScrollContainer.new()
	cat_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cat_scroll.custom_minimum_size = Vector2(0, 74)
	right.add_child(cat_scroll)
	_cat_bar = HBoxContainer.new()
	_cat_bar.add_theme_constant_override("separation", 10)
	cat_scroll.add_child(_cat_bar)

	var options := PanelContainer.new()
	options.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(options)
	_grid_scroll = ScrollContainer.new()
	_grid_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	options.add_child(_grid_scroll)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_grid_scroll.add_child(_grid)
	_grid_scroll.resized.connect(_layout_grid)

	_colors_box = VBoxContainer.new()
	_colors_box.add_theme_constant_override("separation", 8)
	right.add_child(_colors_box)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 14)
	right.add_child(bottom)
	var rnd := UIStyle.button("Randomize", UIStyle.CREAM, 30)
	rnd.custom_minimum_size = Vector2(230, UIStyle.TAP)
	rnd.pressed.connect(_randomize)
	bottom.add_child(rnd)
	var done := UIStyle.button("Done", UIStyle.ORANGE, 36)
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done.pressed.connect(_done)
	bottom.add_child(done)

	_build_picker()
	_toast = UIStyle.label("", 32)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.anchor_left = 0
	_toast.anchor_right = 1
	_toast.offset_top = 300
	_toast.modulate.a = 0
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast)


func _layout_stage() -> void:
	var s := _stage.size
	var zoom := clampf(s.y * 0.72 / 64.0, 2.0, 7.0)
	_rig.scale = Vector2(zoom, zoom)
	_rig.position = Vector2(s.x / 2.0, s.y * 0.88)
	_shadow.scale = Vector2(zoom, zoom)
	_shadow.position = _rig.position


func _layout_grid() -> void:
	var w := _grid_scroll.size.x - 16
	_grid.columns = maxi(1, int((w + 12) / (CARD_SIZE.x + 12)))


func _tab_button(text: String, font := 26, height := 70) -> Button:
	var b := UIStyle.button(text, UIStyle.CREAM, font)
	b.custom_minimum_size = Vector2(0, height)
	b.toggle_mode = true
	return b


func _set_tab_on(b: Button, on: bool) -> void:
	b.set_pressed_no_signal(on)
	var col := UIStyle.ORANGE if on else Color("cfd3da")
	b.add_theme_stylebox_override("normal", UIStyle.box(col, 18, 4, 6))
	b.add_theme_stylebox_override("hover", UIStyle.box(col.lightened(0.1), 18, 4, 6))
	b.add_theme_stylebox_override("pressed", UIStyle.box(col, 18, 4, 6))
	b.add_theme_stylebox_override("hover_pressed", UIStyle.box(col, 18, 4, 6))


# ================================================================== tabs
func _select_section(i: int) -> void:
	_section = i
	for k in _section_bar.get_child_count():
		_set_tab_on(_section_bar.get_child(k), k == i)
	for c in _cat_bar.get_children():
		c.queue_free()
	var cats: Array = CharacterCatalog.CREATOR_TABS[i][1]
	for entry in cats:
		var b := _tab_button(entry[1])
		b.custom_minimum_size.x = 170
		b.pressed.connect(_select_category.bind(entry[0]))
		b.set_meta("category", entry[0])
		_cat_bar.add_child(b)
	_select_category(cats[0][0])


func _select_category(category: String) -> void:
	_category = category
	for b in _cat_bar.get_children():
		if not b.is_queued_for_deletion():
			_set_tab_on(b, b.get_meta("category") == category)
	for entry in CharacterCatalog.CREATOR_TABS[_section][1]:
		if entry[0] == category:
			_color_keys = entry[2]
	_build_cards()
	_build_colors()
	_grid_scroll.scroll_vertical = 0
	# Show the face from the front when editing it, the back when editing a ponytail etc.
	if category in ["eyes", "brows", "nose", "mouth", "marks", "facial_hair", "glasses"]:
		_rig.set_facing(CharacterRig.Facing.DOWN)


# ================================================================== option cards
func _build_cards() -> void:
	for c in _grid.get_children():
		c.queue_free()
	_cards.clear()
	for it in CharacterCatalog.items(_category):
		var id: String = it["id"]
		var card := Button.new()
		card.toggle_mode = true
		card.custom_minimum_size = CARD_SIZE
		card.clip_contents = true
		card.pressed.connect(_pick.bind(id))
		_grid.add_child(card)
		var holder := Control.new()
		holder.clip_contents = true
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.position = Vector2(6, 6)
		holder.size = CARD_SIZE - Vector2(12, 48)
		card.add_child(holder)
		var rig := CharacterRig.new()
		var f: Array = FOCUS.get(_category, [-30.0, 1.6])
		rig.scale = Vector2(f[1], f[1])
		rig.position = holder.size / 2.0 - Vector2(0, f[0] * f[1])
		holder.add_child(rig)
		var name := UIStyle.label(it["name"], 20, UIStyle.INK)
		name.add_theme_constant_override("outline_size", 0)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.clip_text = true
		name.position = Vector2(4, CARD_SIZE.y - 44)
		name.size = Vector2(CARD_SIZE.x - 8, 30)
		card.add_child(name)
		_cards[id] = {"button": card, "rig": rig}
	_refresh_cards()
	_layout_grid()


func _refresh_cards() -> void:
	var current := look.get_part(_category)
	for id in _cards:
		var preview := look.copy()
		preview.parts[_category] = id
		(_cards[id]["rig"] as CharacterRig).apply_appearance(preview)
		var b: Button = _cards[id]["button"]
		var on: bool = id == current
		b.set_pressed_no_signal(on)
		var col := Color("fff4d6") if on else Color("dfe3ea")
		var edge := UIStyle.ORANGE if on else UIStyle.INK
		var bw := 6 if on else 4
		for st in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, UIStyle.box(col, 16, bw, 0, edge))


func _pick(id: String) -> void:
	look.set_part(_category, id)
	_apply()


func _apply() -> void:
	_rig.apply_appearance(look)
	_refresh_cards()
	_build_colors()


# ================================================================== colors
func _build_colors() -> void:
	for c in _colors_box.get_children():
		c.queue_free()
	if look.get_part(_category) == "none" or _color_keys.is_empty():
		return
	if not (_color_key in _color_keys):
		_color_key = _color_keys[0]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_colors_box.add_child(row)
	# One row of swatches. Parts with two colors get small Main/Second buttons to switch.
	if _color_keys.size() > 1:
		for key in _color_keys:
			var b := _tab_button(CharacterCatalog.COLORS[key][0], 22, 66)
			b.custom_minimum_size.x = 104
			_set_tab_on(b, key == _color_key)
			b.pressed.connect(func():
				_color_key = key
				_build_colors())
			row.add_child(b)
	else:
		var lab := UIStyle.label(CharacterCatalog.COLORS[_color_key][0], 24)
		lab.custom_minimum_size = Vector2(104, 0)
		lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(lab)
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 72)
	row.add_child(scroll)
	var swatches := HBoxContainer.new()
	swatches.add_theme_constant_override("separation", 8)
	scroll.add_child(swatches)
	var key: String = _color_key
	var current := look.get_color(key)
	var custom := _swatch(current, true, true)
	custom.pressed.connect(_open_picker.bind(key))
	swatches.add_child(custom)
	for hex in CharacterCatalog.palette(key):
		var col := Color(hex)
		var s := _swatch(col, col.is_equal_approx(current))
		s.pressed.connect(_set_color.bind(key, col))
		swatches.add_child(s)


func _swatch(col: Color, selected: bool, custom := false) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(64, 64)
	var edge := UIStyle.CREAM if selected and not custom else UIStyle.INK
	var st := UIStyle.box(col, 32, 6 if selected and not custom else 4, 0, edge)
	st.content_margin_left = 0
	st.content_margin_right = 0
	for s in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(s, st)
	if custom:
		b.text = "+"
		b.add_theme_font_size_override("font_size", 36)
		var light := col.get_luminance() > 0.5
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(c, UIStyle.INK if light else UIStyle.CREAM)
	return b


func _set_color(key: String, col: Color) -> void:
	look.set_color(key, col)
	_apply()


# ---- custom color picker (hue / saturation / brightness sliders)
func _build_picker() -> void:
	_picker = ColorRect.new()
	(_picker as ColorRect).color = Color(0, 0, 0, 0.55)
	_picker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picker.visible = false
	add_child(_picker)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picker.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	_picker_preview = ColorRect.new()
	_picker_preview.custom_minimum_size = Vector2(0, 80)
	box.add_child(_picker_preview)
	for label in ["Color", "Strength", "Brightness"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var l := UIStyle.label(label, 26)
		l.custom_minimum_size = Vector2(170, 0)
		row.add_child(l)
		var s := HSlider.new()
		s.min_value = 0.0
		s.max_value = 1.0
		s.step = 0.001
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.custom_minimum_size = Vector2(0, 64)
		s.value_changed.connect(func(_v): _picker_changed())
		row.add_child(s)
		box.add_child(row)
		_picker_sliders.append(s)
	var ok := UIStyle.button("OK")
	ok.pressed.connect(_close_picker)
	box.add_child(ok)


func _close_picker() -> void:
	_picker.visible = false
	_apply()


func _open_picker(key: String) -> void:
	_picker_key = key
	var c := look.get_color(key)
	_picker_sliders[0].set_value_no_signal(c.h)
	_picker_sliders[1].set_value_no_signal(c.s)
	_picker_sliders[2].set_value_no_signal(c.v)
	_picker_preview.color = c
	_picker.visible = true


func _picker_changed() -> void:
	var c := Color.from_hsv(_picker_sliders[0].value, _picker_sliders[1].value, _picker_sliders[2].value)
	_picker_preview.color = c
	look.set_color(_picker_key, c)
	_rig.apply_appearance(look)


# ================================================================== preview + finish
func _on_stage_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_turn()


func _turn() -> void:
	var order := [CharacterRig.Facing.DOWN, CharacterRig.Facing.RIGHT, CharacterRig.Facing.UP, CharacterRig.Facing.LEFT]
	var i := order.find(_rig.facing)
	_rig.set_facing(order[(i + 1) % order.size()])


func _randomize() -> void:
	look = CharacterAppearance.random()
	_apply()


func _done() -> void:
	var player_name := _name.text.strip_edges()
	if player_name == "":
		_name.add_theme_stylebox_override("normal", UIStyle.box(Color("ffd6d0"), 14, 4, 0, UIStyle.RED))
		_show_toast("Pick a name first")
		return
	GameState.player_name = player_name
	GameState.player_appearance = look
	GameState.save_game()
	Screens.go_to(Screens.GAME, {"new_game": true})


func _show_toast(text: String) -> void:
	_toast.text = text
	var t := create_tween()
	t.tween_property(_toast, "modulate:a", 1.0, 0.15)
	t.tween_interval(1.4)
	t.tween_property(_toast, "modulate:a", 0.0, 0.4)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _picker.visible:
			_picker.visible = false
			_apply()
		else:
			Screens.go_to(Screens.TITLE)
