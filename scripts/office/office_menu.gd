class_name OfficeMenu
extends Control
## The full-screen management menu: big tab buttons down the left, the page on the right,
## your money and a close button at the top. The office desk opens it with every tab;
## Lucky's reuses it for the parts guy and for Dante's and Rob's offers with fewer tabs.
##
## While it's open, world taps are locked and the clock stops.
## The tutorial can point at a button with coach(text, button_name).

signal closed
signal tab_shown(id: String)
## The player did something: "parts:oil", "price:tire_new", "upgrade:lift", "sold:starter"...
signal acted(what: String)

const PAGES := {
	"upgrades": ["Upgrades", preload("res://scripts/office/tab_upgrades.gd")],
	"parts": ["Order Parts", preload("res://scripts/office/tab_parts.gd")],
	"prices": ["Prices", preload("res://scripts/office/tab_prices.gd")],
	"jobs": ["Job Board", preload("res://scripts/office/tab_jobs.gd")],
	"sell": ["Sell Parts", preload("res://scripts/office/tab_sell.gd")],
	"staff": ["Staff", preload("res://scripts/office/tab_staff.gd")],
	"dealer": ["Buy Parts", preload("res://scripts/office/tab_dealer.gd")],
	"wait": ["Wait", preload("res://scripts/office/tab_wait.gd")],
}
const OFFICE_TABS := ["upgrades", "parts", "prices", "jobs", "sell", "staff", "wait"]
const SIDEBAR_WIDTH := 270.0

var heading := "Office"
var tab_ids: Array = OFFICE_TABS
## Page settings: "sell_rate" (1.0 = full value), "buyer" (who buys your parts),
## "offers_only" (job board without part requests).
var options: Dictionary = {}
var current_id := ""
var current_tab: OfficeTab
## For toasts that should stay on screen after the menu closes (set by whoever opens it).
var director: Director

var _tab_buttons := {}
var _scroll: ScrollContainer
var _page_holder: MarginContainer
var _page_title: Label
var _page_sub: Label
var _money: Label
var _close: Button
var _loan: PanelContainer
var _status: PanelContainer
var _status_label: Label
var _status_tween: Tween
var _coach_box: PanelContainer
var _coach_label: Label
var _ring: Panel
var _ring_tween: Tween
var _coach_target := ""
var _locked := false
var _hidden: Control


## Put a menu on the game's UI layer, under the story layer so hints and toasts
## still show on top of it.
## covers = something on that layer to hide while the menu is open (the HUD panel and
## pause button: the menu shows your money and has its own close button).
static func attach(ui: CanvasLayer, m: Control, covers: Control = null) -> void:
	ui.add_child(m)
	var story_ui := ui.get_node_or_null("StoryUI")
	if story_ui:
		ui.move_child(m, story_ui.get_index())
	if m is OfficeMenu and covers:
		while covers.get_parent() != ui and covers.get_parent() is Control:
			covers = covers.get_parent() as Control
		(m as OfficeMenu)._hidden = covers
		covers.visible = false


func _init(menu_heading := "Office", tabs: Array = OFFICE_TABS, opts := {}) -> void:
	heading = menu_heading
	tab_ids = tabs
	options = opts


func _ready() -> void:
	name = "OfficeMenu"
	theme = UIStyle.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	GameState.lock_input("menu")
	Clock.hold("menu")
	_locked = true
	Audio.play("ui_open", -4.0, 0.0)
	_build()
	EventBus.money_changed.connect(_on_money)
	show_tab(tab_ids[0])
	# A quick fade in, so it doesn't just pop.
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)


func _exit_tree() -> void:
	_release()


func _release() -> void:
	if is_instance_valid(_hidden):
		_hidden.visible = true
		_hidden = null
	if _locked:
		_locked = false
		GameState.unlock_input("menu")
		Clock.release("menu")


## force = close even while the tutorial has hidden the close button.
func close(force := false) -> void:
	if not is_inside_tree() or not (_close.visible or force):
		return
	Audio.play("ui_back", -4.0, 0.0)
	_release()
	closed.emit()
	queue_free()


## The tutorial hides the close button until it's done.
func set_closable(on: bool) -> void:
	_close.visible = on


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


# ================================================================ pages
func show_tab(id: String) -> void:
	if not PAGES.has(id):
		return
	var keep_scroll := id == current_id
	var scroll := _scroll.scroll_vertical
	current_id = id
	if current_tab:
		_page_holder.remove_child(current_tab)
		current_tab.queue_free()
	current_tab = (PAGES[id][1] as GDScript).new() as OfficeTab
	current_tab.menu = self
	current_tab.name = "Page"
	_page_holder.add_child(current_tab)
	_page_title.text = current_tab.title if current_tab.title != "" else PAGES[id][0]
	_page_sub.text = current_tab.subtitle
	_page_sub.visible = current_tab.subtitle != ""
	for t in _tab_buttons:
		_style_tab(_tab_buttons[t], t == id)
	_scroll.scroll_vertical = scroll if keep_scroll else 0
	_refresh_side()
	tab_shown.emit(id)


## Pages call this (through OfficeTab.changed) after the player does something.
func on_tab_changed_data(what: String) -> void:
	_refresh_side()
	if what != "":
		acted.emit(what)


## A short line at the bottom of the menu ("Bought 5 Motor Oil"). bad = red, with a buzz.
func tell(text: String, bad := false) -> void:
	# While the tutorial coaches, its own line says what to do next; a status pill would
	# only cover the button it's pointing at.
	if _coach_box.visible and not bad:
		return
	_status_label.text = text
	_status_label.add_theme_color_override("font_color", OfficeTab.BAD if bad else UIStyle.CREAM)
	if bad:
		Audio.play("fail", -10.0, 0.0)
	_status.visible = true
	await get_tree().process_frame
	_status.size = _status.get_combined_minimum_size()
	var area := _scroll.get_global_rect()
	_status.global_position = Vector2(area.get_center().x - _status.size.x / 2.0, area.end.y - _status.size.y - 8)
	if _status_tween:
		_status_tween.kill()
	_status.modulate.a = 1.0
	_status_tween = create_tween()
	_status_tween.tween_interval(2.2)
	_status_tween.tween_property(_status, "modulate:a", 0.0, 0.4)


## A message for something that matters (money from a delivery, a deal made): the game's
## toast, which shows over the menu and stays after it closes.
func toast(text: String, seconds := 2.4) -> void:
	if director:
		director.toast(text, seconds)
	else:
		tell(text)


## Find a button or row by its node name anywhere in the menu.
func find(id: String) -> Control:
	return find_child(id, true, false) as Control


func tab_button(id: String) -> Button:
	return _tab_buttons.get(id)


# ================================================================ coaching (tutorial)
## Show a tip at the bottom of the menu and a pulsing ring around a button (by node name).
func coach(text: String, target := "") -> void:
	_coach_label.text = text
	_coach_box.visible = text != ""
	_coach_target = target
	_ring.visible = false
	if _ring_tween:
		_ring_tween.kill()
	if target != "":
		_ring_tween = create_tween().set_loops()
		_ring_tween.tween_property(_ring, "modulate:a", 0.55, 0.5)
		_ring_tween.tween_property(_ring, "modulate:a", 1.0, 0.5)


func _process(_delta: float) -> void:
	if _coach_target == "":
		return
	var t := find(_coach_target)
	if t == null or not t.is_visible_in_tree():
		_ring.visible = false
		return
	if _scroll.is_ancestor_of(t):
		_scroll.ensure_control_visible(t)
	var r := t.get_global_rect().grow(8)
	_ring.visible = true
	_ring.global_position = r.position
	_ring.size = r.size


# ================================================================ building
func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.08, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var safe := UIStyle.safe_margins(self)
	add_child(safe)
	var panel := PanelContainer.new()
	var pbox := UIStyle.box(Color("15213b"), 26, 4, 0)
	for side in ["left", "right", "top", "bottom"]:
		pbox.set("content_margin_" + side, 18)
	panel.add_theme_stylebox_override("panel", pbox)
	safe.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)
	row.add_child(_build_sidebar())
	row.add_child(_build_page_area())

	_status = PanelContainer.new()
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.add_theme_stylebox_override("panel", UIStyle.box(Color(0.06, 0.08, 0.14, 0.95), 16, 3, 0))
	_status.visible = false
	add_child(_status)
	_status_label = UIStyle.label("", 26)
	_status.add_child(_status_label)

	_ring = Panel.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color(1, 0.8, 0.2, 0.18)
	rs.set_border_width_all(8)
	rs.border_color = Color("ffd23f")
	rs.set_corner_radius_all(22)
	_ring.add_theme_stylebox_override("panel", rs)
	_ring.visible = false
	add_child(_ring)


func _build_sidebar() -> Control:
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(SIDEBAR_WIDTH, 0)
	side.add_theme_constant_override("separation", 8)
	var t := UIStyle.label(heading, 40, UIStyle.ORANGE)
	t.add_theme_constant_override("outline_size", 10)
	t.custom_minimum_size = Vector2(0, 56)
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(t)
	# Tab buttons scroll if a short screen can't fit them all.
	var tabs_scroll := ScrollContainer.new()
	tabs_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(tabs_scroll)
	var tabs := VBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs_scroll.add_child(tabs)
	for id in tab_ids:
		var b := UIStyle.button(PAGES[id][0], UIStyle.ORANGE, 30)
		b.name = "Tab_" + id
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(show_tab.bind(id))
		# A red count on the right of the tab: things waiting for you there.
		var badge := UIStyle.label("", 22, Color.WHITE)
		badge.name = "Badge"
		var bb := UIStyle.box(UIStyle.RED, 14, 3, 0)
		bb.content_margin_left = 4
		bb.content_margin_right = 4
		bb.content_margin_top = 0
		bb.content_margin_bottom = 0
		badge.add_theme_stylebox_override("normal", bb)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.anchor_left = 1.0
		badge.anchor_right = 1.0
		badge.anchor_top = 0.5
		badge.anchor_bottom = 0.5
		badge.offset_left = -58
		badge.offset_right = -16
		badge.offset_top = -24
		badge.offset_bottom = 14
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(badge)
		tabs.add_child(b)
		_tab_buttons[id] = b
	# Sit in the desk chair and let an hour go by (not at Lucky's, not during the tutorial).
	if heading == "Office" and GameState.has_flag("clock_on"):
		var w := UIStyle.button("Wait 1 Hour", UIStyle.CREAM, 28)
		w.name = "WaitHour"
		w.focus_mode = Control.FOCUS_NONE
		w.pressed.connect(_wait_hour)
		side.add_child(w)
	return side


func _wait_hour() -> void:
	if not _close.visible:
		return
	var n := Clock.wait(60)
	if n <= 0:
		tell("The shop's closed. Go home and sleep.", true)
		return
	Audio.play("ui_open", -8.0, 0.0)
	tell("You kick back for a while. It's %s." % Clock.time_text())
	_refresh_side()


func _build_page_area() -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 12)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	col.add_child(top)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	titles.add_theme_constant_override("separation", 0)
	top.add_child(titles)
	_page_title = UIStyle.label("", 38)
	titles.add_child(_page_title)
	_page_sub = UIStyle.label("", 24, OfficeTab.MUTED)
	_page_sub.add_theme_constant_override("outline_size", 6)
	_page_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titles.add_child(_page_sub)
	# A reminder of the loan while it's not paid back.
	_loan = PanelContainer.new()
	var lb := UIStyle.box(Color(0.35, 0.08, 0.08, 0.9), 16, 3, 0, Color("ff8a7a"))
	lb.content_margin_left = 14
	lb.content_margin_right = 14
	_loan.add_theme_stylebox_override("panel", lb)
	_loan.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ll := UIStyle.label("You owe Rob %s" % OfficeTab.money(Economy.ROB_LOAN), 24)
	ll.add_theme_constant_override("outline_size", 6)
	_loan.add_child(ll)
	top.add_child(_loan)
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", UIStyle.box(Color(0, 0, 0, 0.35), 16, 3, 0))
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(pill)
	_money = UIStyle.label(OfficeTab.money(GameState.money), 34, OfficeTab.GOOD)
	pill.add_child(_money)
	_close = UIStyle.button("X", UIStyle.CREAM, 38)
	_close.name = "Close"
	_close.focus_mode = Control.FOCUS_NONE
	_close.custom_minimum_size = Vector2(UIStyle.TAP, UIStyle.TAP)
	_close.pressed.connect(close.bind(false))
	top.add_child(_close)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	_page_holder = MarginContainer.new()
	_page_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page_holder.add_theme_constant_override("margin_right", 16)
	_page_holder.add_theme_constant_override("margin_bottom", 70)
	_scroll.add_child(_page_holder)

	_coach_box = PanelContainer.new()
	_coach_box.add_theme_stylebox_override("panel", UIStyle.box(Color(0.08, 0.1, 0.17, 0.96), 18, 4, 0, UIStyle.ORANGE))
	_coach_box.visible = false
	col.add_child(_coach_box)
	_coach_label = UIStyle.label("", 28)
	_coach_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_coach_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coach_box.add_child(_coach_label)
	return col


func _style_tab(b: Button, selected: bool) -> void:
	var c := UIStyle.ORANGE if selected else Color("2b3d63")
	b.add_theme_stylebox_override("normal", UIStyle.box(c, 18, 4, 6))
	b.add_theme_stylebox_override("hover", UIStyle.box(c.lightened(0.1), 18, 4, 6))
	b.add_theme_stylebox_override("pressed", UIStyle.box(c.darkened(0.15), 18, 4, 2))
	b.add_theme_stylebox_override("hover_pressed", UIStyle.box(c.darkened(0.15), 18, 4, 2))
	var fc := UIStyle.INK if selected else UIStyle.CREAM
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, fc)


## Badges (things waiting for you) and the loan reminder.
func _refresh_side() -> void:
	for id in _tab_buttons:
		var badge := (_tab_buttons[id] as Button).get_node("Badge") as Label
		var n := _waiting(id)
		badge.text = str(n)
		badge.visible = n > 0
	_loan.visible = GameState.has_flag("loan_rob") and not GameState.has_flag("paid_rob") \
		and heading == "Office"


func _waiting(id: String) -> int:
	match id:
		"jobs":
			var n := 0
			if not options.get("offers_only", false):
				for r in PartRequests.ids():
					if PartRequests.pay_for(r) > 0:
						n += 1
			for kind in JobOffers.KIND_FLAGS:
				if JobOffers.is_open(kind):
					for o in JobOffers.offers(kind):
						if not o.get("taken", false):
							n += 1
			return n
		"sell":
			return GameState.loot.size()
	return 0


func _on_money(total: int, _delta: int) -> void:
	_money.text = OfficeTab.money(total)
	var tw := create_tween()
	_money.pivot_offset = _money.size / 2.0
	tw.tween_property(_money, "scale", Vector2(1.15, 1.15), 0.08)
	tw.tween_property(_money, "scale", Vector2.ONE, 0.12)
