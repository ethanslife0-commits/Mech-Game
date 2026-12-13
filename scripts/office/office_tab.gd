class_name OfficeTab
extends VBoxContainer
## One page of the office menu (Upgrades, Order Parts...). Pages build their rows in
## build() and call changed() after the player does something, so the whole page is
## rebuilt from GameState. That keeps every number on screen true without bookkeeping.
## The helpers here keep every page looking the same: cards, sections, notes, buttons.

const CARD := Color("24365e")
const CARD_DIM := Color("1d2a47")
const MUTED := Color("b7c4de")
const GOOD := Color("7ee081")
const WARN := Color("ffb347")
const BAD := Color("ff8a7a")
const GREEN := Color("4cc068")

var menu: OfficeMenu
## Shown as the page heading.
var title := ""
var subtitle := ""


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rebuild()


## Fill the page. Pages override this.
func build() -> void:
	pass


func rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	build()


## Something changed (money, stock...): redraw this page and the menu's header.
func changed(what := "") -> void:
	rebuild()
	if menu:
		menu.on_tab_changed_data(what)


# ---------------------------------------------------------------- building blocks
## A rounded row. Returns the row's HBox to put things in.
func card(dim := false) -> HBoxContainer:
	var p := PanelContainer.new()
	var box := UIStyle.box(CARD_DIM if dim else CARD, 18, 3, 0)
	box.content_margin_left = 20
	box.content_margin_right = 14
	box.content_margin_top = 10
	box.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", box)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.custom_minimum_size = Vector2(0, 84)
	p.add_child(h)
	return h


## The left part of a card: a name and lines under it. Returns the VBox.
func text_block(row: HBoxContainer, heading: String, lines: Array = [], heading_color := UIStyle.CREAM) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(v)
	var h := UIStyle.label(heading, 30, heading_color)
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(h)
	for l in lines:
		if l is Array:
			v.add_child(small(String(l[0]), l[1]))
		elif String(l) != "":
			v.add_child(small(String(l)))
	return v


func small(text: String, color := MUTED) -> Label:
	var l := UIStyle.label(text, 24, color)
	l.add_theme_constant_override("outline_size", 6)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## A heading between groups of cards.
func section(text: String, note := "") -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	add_child(h)
	h.add_child(UIStyle.label(text, 32, UIStyle.ORANGE))
	if note != "":
		var n := small(note)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(n)


## A friendly message for an empty page or a locked feature.
func note(text: String, color := MUTED) -> void:
	var p := PanelContainer.new()
	var box := UIStyle.box(Color(0, 0, 0, 0.18), 18, 0, 0)
	box.content_margin_left = 24
	box.content_margin_right = 24
	box.content_margin_top = 18
	box.content_margin_bottom = 18
	p.add_theme_stylebox_override("panel", box)
	add_child(p)
	var l := UIStyle.label(text, 26, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(l)


## A button for a card. id names the node so the tutorial and tests can find it.
func action(row: HBoxContainer, text: String, id: String, color := UIStyle.ORANGE, width := 170) -> Button:
	var b := UIStyle.button(text, color, 28)
	b.name = id
	b.custom_minimum_size = Vector2(width, UIStyle.TAP)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	# PASS lets a drag that starts on a button still scroll the page (phones).
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(b)
	return b


## A grey button that can't be used; tapping it explains why.
func blocked(row: HBoxContainer, text: String, id: String, why: String, width := 170) -> Button:
	var b := action(row, text, id, UIStyle.GREY, width)
	b.pressed.connect(func() -> void: menu.tell(why, true))
	return b


static func money(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-$" if n < 0 else "$") + s + out
