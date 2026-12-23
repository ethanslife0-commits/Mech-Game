class_name AdminPanel
extends Control
## Testing tools (the "DEV" button, or F1): add money, change respect and heat, skip time,
## skip or jump the story, unlock everything, stock the shelves. An Output box (the
## "Output" button, or F2) lists what happened, so you can see the effect of each tap.
##
## Nothing here is part of normal play; every action only uses the game's own systems.

## Flags that open up the whole shop (no story scene needed).
const UNLOCK_FLAGS := ["hud_on", "clock_on", "heat_on", "office_open", "open_for_business",
	"odd_jobs", "after_hours", "engine_work", "junkyard_open", "luckys_open", "can_hire", "has_truck"]
const MAX_LOG_LINES := 40

var _panel: PanelContainer
var _log_box: PanelContainer
var _log: Label
var _lines: Array[String] = []
var _step_pick: OptionButton


func _ready() -> void:
	name = "AdminPanel"
	theme = UIStyle.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_log()
	_build_panel()
	EventBus.money_changed.connect(func(total: int, delta: int) -> void:
		say("Money %s%d -> $%d" % ["+" if delta >= 0 else "", delta, total]))
	EventBus.respect_changed.connect(func(t: int) -> void: say("Respect is now %d" % t))
	EventBus.heat_changed.connect(func(t: int) -> void: say("Heat is now %d" % t))
	EventBus.job_finished.connect(func(id: String, paid: int, q: float) -> void:
		say("Job done: %s, paid $%d, quality %.2f" % [id, paid, q]))
	EventBus.upgrade_bought.connect(func(id: String) -> void: say("Bought upgrade: " + id))
	Story.step_changed.connect(func(id: String) -> void: say("Story step: " + id))
	Clock.day_started.connect(func(d: int) -> void: say("Day %d started" % d))
	say("Admin panel ready. Story step: " + Story.current())


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo:
		if k.keycode == KEY_F1:
			toggle()
		elif k.keycode == KEY_F2:
			_log_box.visible = not _log_box.visible


## Add a line to the Output box.
func say(text: String) -> void:
	_lines.append("[%s] %s" % [Clock.time_text(), text])
	while _lines.size() > MAX_LOG_LINES:
		_lines.remove_at(0)
	if _log:
		_log.text = "\n".join(_lines)


func toggle() -> void:
	_panel.visible = not _panel.visible
	if _panel.visible:
		GameState.lock_input("admin")
	else:
		GameState.unlock_input("admin")


func _exit_tree() -> void:
	if _panel and _panel.visible:
		GameState.unlock_input("admin")


# ================================================================ building
func _build_log() -> void:
	_log_box = PanelContainer.new()
	_log_box.visible = false
	_log_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log_box.add_theme_stylebox_override("panel", UIStyle.box(Color(0, 0, 0, 0.78), 10, 2, 0))
	_log_box.anchor_top = 1.0
	_log_box.anchor_bottom = 1.0
	_log_box.offset_left = 8
	_log_box.offset_top = -250
	_log_box.offset_bottom = -8
	_log_box.offset_right = 620
	add_child(_log_box)
	_log = UIStyle.label("", 18, Color("b8ffb8"))
	_log.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_log.clip_text = true
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log_box.add_child(_log)


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.add_theme_stylebox_override("panel", UIStyle.box(Color("15213b"), 20, 4, 0))
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.offset_left = 60
	_panel.offset_right = -60
	_panel.offset_top = 40
	_panel.offset_bottom = -40
	add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	_panel.add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	var title := UIStyle.label("Admin panel (testing)", 34, UIStyle.ORANGE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(_btn("Output", func() -> void: _log_box.visible = not _log_box.visible, UIStyle.CREAM))
	top.add_child(_btn("X", toggle, UIStyle.CREAM))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	scroll.add_child(body)

	_row(body, "Money", [["+$100", _money.bind(100)], ["+$1,000", _money.bind(1000)],
		["+$10,000", _money.bind(10000)], ["-$1,000", _money.bind(-1000)], ["Set $0", _money_zero]])
	_row(body, "Respect", [["+10", _respect.bind(10)], ["+25", _respect.bind(25)],
		["-10", _respect.bind(-10)], ["Max", _respect.bind(100)]])
	_row(body, "Heat", [["+20", _heat.bind(20)], ["-20", _heat.bind(-20)], ["Clear", _heat.bind(-100)]])
	_row(body, "Time", [["+1 hour", _time.bind(60)], ["+3 hours", _time.bind(180)],
		["To 9 PM", _to_hour.bind(21)], ["To 7 AM", _to_hour.bind(7)], ["Next day", _time.bind(24 * 60)]])
	_row(body, "Shop", [["Unlock all", _unlock_all], ["Buy all upgrades", _buy_upgrades],
		["Stock parts x10", _stock_parts], ["Clear loot", _clear_loot]])
	_row(body, "Story", [["Skip this step", _skip_step], ["Save now", _save]])

	var jump := HBoxContainer.new()
	jump.add_theme_constant_override("separation", 10)
	jump.add_child(UIStyle.label("Jump to", 26, UIStyle.CREAM))
	_step_pick = OptionButton.new()
	_step_pick.custom_minimum_size = Vector2(300, UIStyle.TAP)
	for s in Story.FLOW:
		_step_pick.add_item("%s (%s)" % [s[0], s[1]])
	jump.add_child(_step_pick)
	jump.add_child(_btn("Go (unlocks all)", _jump_to_step, UIStyle.ORANGE))
	body.add_child(jump)
	var info := UIStyle.label("Keys: F1 panel, F2 output. A story jump reloads the game screen.", 20, Color("b7c4de"))
	body.add_child(info)


func _row(parent: Control, heading: String, buttons: Array) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var l := UIStyle.label(heading, 26, UIStyle.CREAM)
	l.custom_minimum_size = Vector2(110, 0)
	h.add_child(l)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	h.add_child(flow)
	for b in buttons:
		flow.add_child(_btn(String(b[0]), b[1] as Callable, UIStyle.ORANGE))
	parent.add_child(h)


func _btn(text: String, cb: Callable, color: Color) -> Button:
	var b := UIStyle.button(text, color, 24)
	b.custom_minimum_size = Vector2(0, UIStyle.TAP)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


# ================================================================ actions
func _money(n: int) -> void:
	GameState.add_money(n, "admin")


func _money_zero() -> void:
	GameState.add_money(-GameState.money, "admin")


func _respect(n: int) -> void:
	GameState.add_respect(n)


func _heat(n: int) -> void:
	GameState.add_heat(n)


func _time(minutes: int) -> void:
	Clock.skip_minutes(minutes)
	say("Skipped to day %d, %s" % [GameState.day, Clock.time_text()])


func _to_hour(h: int) -> void:
	var now := GameState.minute
	var target := h * 60
	var diff := target - now
	if diff <= 0:
		diff += 24 * 60
	_time(diff)


func _unlock_all() -> void:
	for f in UNLOCK_FLAGS:
		GameState.set_flag(f)
	say("Unlocked: " + ", ".join(UNLOCK_FLAGS))


func _buy_upgrades() -> void:
	for id in Economy.UPGRADES:
		GameState.set_flag("upgrade:" + id)
	say("All upgrades owned (reload the shop to see equipment).")


func _stock_parts() -> void:
	for id in Economy.PARTS:
		GameState.add_stock(id, 10)
	say("Added 10 of every part.")


func _clear_loot() -> void:
	GameState.loot.clear()
	say("Loot cleared.")


func _skip_step() -> void:
	var id := Story.current()
	say("Skipping story step " + id)
	Story.complete(id)


func _save() -> void:
	GameState.save_game()
	say("Saved.")


func _jump_to_step() -> void:
	var id: String = Story.FLOW[_step_pick.selected][0]
	for f in UNLOCK_FLAGS:
		GameState.set_flag(f)
	GameState.story_step = id
	GameState.save_game()
	say("Jumping to " + id)
	toggle()
	Story.resume()
