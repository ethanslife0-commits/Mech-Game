extends Node
## Plays every Chapter 1 story scene from 8 on through the real Director at the shop, tapping
## through lines, answering the phone and doing the small interactive parts, and checks each one
## finishes and sets what it should. Run:
##   godot --headless --path . res://tests/story_scenes_test.tscn
## (Scenes 9 and 20 are night missions with their own test: tests/night_test.tscn.
## 16 and 19 normally play at Lucky's; here they run on the shop map just to check they finish.)

## [scene id, flags set before, flags it must set]
const SCENES := [
	["ch1_s8", [], ["has_truck"]],
	["ch1_s10", ["has_truck", "junkyard_open"], ["hud_on", "clock_on"]],
	["ch1_s11", ["hud_on", "upgrade:lift", "upgrade:lights", "upgrade:door"], ["open_for_business"]],
	["ch1_s13", ["hud_on", "open_for_business"], ["heat_on", "odd_jobs", "luckys_open"]],
	["ch1_s14a", [], []],
	["ch1_s14b", [], []],
	["ch1_s14c", [], []],
	["ch1_call_spotted", ["heat_on"], []],
	["ch1_s16", ["luckys_open"], []],
	["ch1_s17", ["open_for_business"], ["paid_rob", "bay2_open", "engine_work", "can_hire"]],
	["ch1_s18", ["engine_work"], ["after_hours"]],
	["ch1_s19", ["after_hours"], ["big_job"]],
	["ch1_s21", ["big_job"], []],
	["ch1_s22", [], ["sign_fixed", "ch1_complete"]],
]

var failures := 0
var game: Node


func _ready() -> void:
	GameState.saving_enabled = false
	GameState.story_step = "ch1_end"   # nothing starts on its own; the test plays each scene
	Engine.time_scale = 4.0
	game = load("res://scenes/main.tscn").instantiate()
	add_child(game)
	_run.call_deferred()


func _run() -> void:
	await _wait(1.0)
	for entry in SCENES:
		await _play(entry[0], entry[1], entry[2])
	print("RESULT: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	get_tree().quit(1 if failures else 0)


func _play(id: String, before: Array, after: Array) -> void:
	print("SCENE ", id)
	for f in before:
		GameState.set_flag(f)
	if id == "ch1_s17":
		GameState.add_money(Economy.ROB_LOAN + 200)
	var money_before := GameState.money
	var scene := Story.scene_script(id)
	_check(scene != null, "script loads")
	if scene == null:
		return
	var d: Director = game.director
	d.skippable = true
	var done := [false]
	var runner := func() -> void:
		await d.run(scene)
		done[0] = true
	runner.call()
	var t := 0.0
	while not done[0] and t < 120.0:
		_drive(d)
		await get_tree().process_frame
		t += get_process_delta_time() / Engine.time_scale
	_check(done[0], "finished (%.0fs)" % t)
	for f in after:
		_check(GameState.has_flag(f), "set flag " + f)
	_check(not GameState.is_input_locked(), "player has control after")
	if id == "ch1_s10":
		_check(GameState.money > money_before, "Rob's cut was paid ($%d)" % (GameState.money - money_before))
	if id == "ch1_s17":
		_check(GameState.money == money_before - Economy.ROB_LOAN, "the $5,000 was paid")
	await _wait(0.3)


## Act like a player: tap through lines, answer calls, do what the hint asks.
func _drive(d: Director) -> void:
	if d.dialogue_box().is_open():
		d.dialogue_box().advance()
	var phone: Node = d.get("_phone")
	if phone and phone.get("_ring_layer") and (phone.get("_ring_layer") as CanvasItem).visible:
		phone.call("_on_answer")
	var button := game.find_child("DoorButton", true, false) as Interactable
	if button and not button.is_queued_for_deletion():
		button.used.emit(null)
	_follow_tutorial()
	var dress := game.call("level_node", "Dressing") as ShopDressing
	if dress and dress.cert_spot2 and dress.cert_spot2.enabled and GameState.has_item("certificate2"):
		dress.cert_spot2.hang("certificate2")


## Scene 10's inventory tutorial: tap the desk, then whatever button the coach points at.
var _next_tap := 0.0

func _follow_tutorial() -> void:
	var office := game.get_node_or_null("Office") as Office
	if office == null or Time.get_ticks_msec() < _next_tap:
		return
	_next_tap = Time.get_ticks_msec() + 300
	if not office.is_menu_open():
		if office.desk and office.desk.enabled and GameState.has_flag("clock_on") and not GameState.has_flag("office_open"):
			(game.call("level_node", "TapController") as TapController).handle_tap(OfficeDesk.SPOT)
		return
	var target: String = office.menu._coach_target
	var b := office.menu.find_child(target, true, false) as BaseButton if target != "" else null
	if b and not b.disabled:
		b.pressed.emit()


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("   ", "ok  " if ok else "FAIL", " ", what)
