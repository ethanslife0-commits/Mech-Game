extends CanvasLayer
## The admin panel: shortcuts for testing the game. Tap ADMIN (bottom left) or press F1; F2 opens
## the output window. Only there when the game runs from Godot: players who get the finished
## game (itch.io, phone) never see it.

const PANEL_W := 620
const SPEEDS := [1.0, 3.0, 10.0]
const BACKUP := "user://save_before_admin.json"

var log_: AdminLog
var _root: Control
var _open_button: Button
var _panel: PanelContainer
var _status: Label
var _speed_button: Button
var _steps: OptionButton
var _jobs: OptionButton
var _places: OptionButton
var _restore: Button
var _output: PanelContainer
var _output_text: RichTextLabel
var _shown := -1
var _speed := 0
var _backed_up := false


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	log_ = AdminLog.new()
	OS.add_logger(log_)
	_build()


func _exit_tree() -> void:
	if log_:
		OS.remove_logger(log_)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_F1:
		toggle_panel()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_F2:
		toggle_output()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _panel.visible:
		_status.text = "%s\nDay %d, %s     $%d     Respect %d     Heat %d" % [
			StoryJump.name_of(Story.current()), GameState.day, Clock.time_text(), GameState.money,
			GameState.respect, GameState.heat]
	if _shown != log_.count:
		_open_button.text = "ADMIN" if log_.errors == 0 else "ADMIN (%d)" % log_.errors
		if _output.visible:
			_refresh_output()


func toggle_panel() -> void:
	_panel.visible = not _panel.visible
	_open_button.visible = not _panel.visible
	if _panel.visible:
		_steps.select(maxi(StoryJump.steps().find(Story.current()), 0))
		_restore.visible = FileAccess.file_exists(BACKUP)


func toggle_output() -> void:
	_output.visible = not _output.visible
	if _output.visible:
		_refresh_output()


# ================================================================ what the buttons do
## Keep a copy of the real save before the first change, so testing can't cost anyone their game.
func _protect_save() -> void:
	if _backed_up or not GameState.saving_enabled:
		return
	_backed_up = true
	if GameState.has_save():
		DirAccess.copy_absolute(GameState.SAVE_PATH, BACKUP)


func restore_save() -> void:
	if Screens.is_busy() or not FileAccess.file_exists(BACKUP):
		return
	DirAccess.copy_absolute(BACKUP, GameState.SAVE_PATH)
	DirAccess.remove_absolute(BACKUP)
	_backed_up = false
	if GameState.load_game():
		await _open_game()
	_say("Your save is back")


func jump_to(step: String) -> void:
	if Screens.is_busy():
		return
	_protect_save()
	StoryJump.prepare(step)
	_say("Jumped to " + StoryJump.name_of(step))
	await _open_game()


## Skip whatever is happening: a phone call or side scene, or else the whole current step.
func skip_scene() -> void:
	var game := get_tree().current_scene
	var d: Director = game.get("director") if game and game.has_method("play_story_step") else null
	if d and d.is_running() and game.get("_playing_step") == "" and d.skippable:
		d.skip()
		return
	await jump_to(StoryJump.next_step())


func add_money(n: int) -> void:
	_protect_save()
	GameState.add_money(n, "admin")


func add_respect(n: int) -> void:
	_protect_save()
	GameState.add_respect(n)


func add_heat(n: int) -> void:
	_protect_save()
	GameState.add_heat(n)


func set_hour(h: int) -> void:
	_protect_save()
	Clock.set_time(h, 0, true)


func fill_stock() -> void:
	_protect_save()
	for id in Economy.PARTS:
		GameState.add_stock(id, 10)
	_say("+10 of every part")


## Own every upgrade, already placed. The shop reloads to show them.
func all_upgrades() -> void:
	if Screens.is_busy():
		return
	_protect_save()
	for id in Economy.UPGRADES:
		GameState.set_flag("upgrade:" + id)
	StoryJump.place_equipment(Placeables.all().duplicate(true))
	await _open_game()


func send_customer(job: String) -> void:
	var biz := get_tree().current_scene.get_node_or_null("Business") as ShopBusiness
	if biz == null:
		_say("Go to the shop first")
		return
	_protect_save()
	biz.queue_customer(job)
	_say("Customer on the way: " + String(Economy.JOBS[job].get("name", job)))


func go_to(place: String) -> void:
	if Screens.is_busy():
		return
	_protect_save()
	_let_go()
	Locations.travel(place)
	await _after_switch()


func next_speed() -> void:
	_speed = (_speed + 1) % SPEEDS.size()
	Engine.time_scale = SPEEDS[_speed]
	_speed_button.text = "Speed: x%d" % int(SPEEDS[_speed])


## Open the current step fresh, letting go of anything the old screen was holding.
func _open_game() -> void:
	_let_go()
	Story.resume()
	GameState.save_game(false)
	await _after_switch()


func _let_go() -> void:
	get_tree().paused = false
	Audio.stop_speaking()
	Audio.stop_all_loops()
	Engine.time_scale = SPEEDS[_speed]
	if _panel.visible:
		toggle_panel()
	_forget_holds()


## The old scene can still take a lock while the screen fades out; clear once it's gone.
func _after_switch() -> void:
	var old := get_tree().current_scene
	while get_tree().current_scene == old or get_tree().current_scene == null:
		_forget_holds()
		await get_tree().process_frame


func _forget_holds() -> void:
	GameState._input_locks.clear()
	Clock._holds.clear()
	Story._busy = false
	Story._pending_events.clear()


func _say(text: String) -> void:
	print("[admin] ", text)


# ================================================================ screen
func _build() -> void:
	_root = Control.new()
	_root.theme = UIStyle.theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_open_button = _button("ADMIN", toggle_panel, UIStyle.CREAM, 20)
	_open_button.name = "AdminButton"
	_open_button.modulate.a = 0.75
	_root.add_child(_open_button)
	_open_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_open_button.position += Vector2(10, -8)
	_open_button.grow_vertical = Control.GROW_DIRECTION_BEGIN

	_build_panel()
	_build_output()


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.name = "AdminPanel"
	_panel.visible = false
	_root.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_panel.custom_minimum_size = Vector2(PANEL_W, 0)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	scroll.add_child(col)

	var top := _row(col)
	var title := UIStyle.label("Admin", 32, UIStyle.ORANGE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(_button("Output (F2)", toggle_output, UIStyle.CREAM))
	top.add_child(_button("Close (F1)", toggle_panel, UIStyle.CREAM))
	_status = UIStyle.label("", 20)
	col.add_child(_status)

	_heading(col, "Story")
	_steps = _picker(StoryJump.steps(), StoryJump.name_of)
	var story := _row(col)
	story.add_child(_steps)
	story.add_child(_button("Jump", func() -> void: jump_to(StoryJump.steps()[_steps.selected])))
	_fill(_row(col), [["Skip this scene", skip_scene],
		["Restart this scene", func() -> void: jump_to(Story.current())]])

	_heading(col, "Money, respect, heat")
	_fill(_row(col), [["+$100", add_money.bind(100)], ["+$1,000", add_money.bind(1000)],
		["+$10,000", add_money.bind(10000)], ["Broke", func() -> void: add_money(-GameState.money)]])
	_fill(_row(col), [["Respect +10", add_respect.bind(10)], ["Respect -10", add_respect.bind(-10)],
		["Heat +10", add_heat.bind(10)], ["Heat 0", func() -> void: add_heat(-GameState.heat)]])

	_heading(col, "Time")
	var time := _row(col)
	_fill(time, [["8 AM", set_hour.bind(8)], ["Noon", set_hour.bind(12)], ["6 PM", set_hour.bind(18)],
		["9 PM", set_hour.bind(21)]])
	_speed_button = _button("Speed: x1", next_speed)
	time.add_child(_speed_button)

	_heading(col, "Shop")
	_fill(_row(col), [["Fill the shelves", fill_stock], ["All upgrades", all_upgrades]])
	var jobs: Array[String] = []
	jobs.assign(Economy.JOBS.keys())
	_jobs = _picker(jobs, func(id: String) -> String: return String(Economy.JOBS[id].get("name", id)))
	var customer := _row(col)
	customer.add_child(_jobs)
	customer.add_child(_button("Send customer", func() -> void: send_customer(jobs[_jobs.selected])))

	_heading(col, "Go to")
	var places: Array[String] = []
	places.assign(Locations.PLACES.keys())
	_places = _picker(places, Locations.name_of)
	var travel := _row(col)
	travel.add_child(_places)
	travel.add_child(_button("Go", func() -> void: go_to(places[_places.selected])))

	_restore = _button("Bring back my save from before testing", restore_save, UIStyle.CREAM)
	col.add_child(_restore)


func _build_output() -> void:
	_output = PanelContainer.new()
	_output.name = "AdminOutput"
	_output.visible = false
	_root.add_child(_output)
	_output.anchor_left = 0.5
	_output.anchor_right = 1.0
	_output.anchor_top = 0.45
	_output.anchor_bottom = 1.0
	var col := VBoxContainer.new()
	_output.add_child(col)
	var top := _row(col)
	var title := UIStyle.label("Output", 26, UIStyle.ORANGE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(_button("Copy", func() -> void: DisplayServer.clipboard_set(_output_text.get_parsed_text()), UIStyle.CREAM))
	top.add_child(_button("Clear", log_.clear, UIStyle.CREAM))
	top.add_child(_button("Close", toggle_output, UIStyle.CREAM))
	_output_text = RichTextLabel.new()
	_output_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_output_text.scroll_following = true
	_output_text.selection_enabled = true
	_output_text.add_theme_font_size_override("normal_font_size", 17)
	_output_text.add_theme_color_override("default_color", UIStyle.CREAM)
	col.add_child(_output_text)


func _refresh_output() -> void:
	_shown = log_.count
	_output_text.clear()
	for l in log_.lines():
		var color := UIStyle.CREAM
		if l.kind == "error":
			color = Color("ff7a6b")
		elif l.kind == "warning":
			color = UIStyle.ORANGE
		_output_text.push_color(color)
		_output_text.add_text(String(l.text) + "\n")
		_output_text.pop()


func _heading(col: VBoxContainer, text: String) -> void:
	col.add_child(UIStyle.label(text, 22, UIStyle.ORANGE))


func _row(col: VBoxContainer) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	col.add_child(h)
	return h


func _fill(row: HBoxContainer, buttons: Array) -> void:
	for b in buttons:
		var made := _button(b[0], b[1])
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(made)


func _button(text: String, cb: Callable, color := UIStyle.ORANGE, size := 20) -> Button:
	var b := UIStyle.button(text, color, size)
	b.custom_minimum_size = Vector2(0, 48)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


func _picker(ids: Array[String], name_for: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	o.custom_minimum_size = Vector2(0, 48)
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.clip_text = true
	o.add_theme_font_size_override("font_size", 20)
	for id in ids:
		o.add_item(name_for.call(id))
	o.get_popup().add_theme_font_size_override("font_size", 20)
	o.get_popup().max_size = Vector2i(700, 480)
	return o
