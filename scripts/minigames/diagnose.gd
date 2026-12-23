extends RepairGame
## Diagnose: work out what's wrong from clues. You get a few tests (scan, listen, fluids, test
## drive); each one gives a clue that points at some faults and rules out others. Then pick
## the fault. Fewer tests and no wrong guesses means a better score.
##
## params:
##   fault: String   the real fault id (see FAULTS). Default: a random one.

const MAX_TESTS := 3

## Fault id -> its name and the clue each test gives.
const FAULTS := {
	"battery": {"name": "Battery", "scan": "Low voltage code", "listen": "Slow, weak crank",
		"fluids": "Terminals are crusty", "drive": "Won't restart after a stop"},
	"clutch": {"name": "Clutch", "scan": "No codes", "listen": "Grinding when shifting",
		"fluids": "Clutch fluid is dark", "drive": "Slips going uphill"},
	"fuel_pump": {"name": "Fuel pump", "scan": "Low fuel pressure", "listen": "Whine from the tank",
		"fluids": "Fuel looks clean", "drive": "Sputters under load"},
	"fuses_relays": {"name": "Fuses & relays", "scan": "Open circuit code", "listen": "Relay clicks, nothing starts",
		"fluids": "All fluids fine", "drive": "Lights flicker and die"},
	"shocks": {"name": "Shocks", "scan": "No codes", "listen": "Clunk over bumps",
		"fluids": "Oily shock bodies", "drive": "Bounces after a bump"},
	"tie_rods": {"name": "Tie rods", "scan": "No codes", "listen": "Clunk when turning",
		"fluids": "All fluids fine", "drive": "Wanders, steering is loose"},
	"valves": {"name": "Valves", "scan": "Misfire code", "listen": "Ticking from the top",
		"fluids": "Oil is sludgy", "drive": "Rough idle, low power"},
	"water_pump": {"name": "Water pump", "scan": "Overheating code", "listen": "Whine by the belt",
		"fluids": "Coolant is low", "drive": "Temp climbs at a light"},
}
const TESTS := [
	{"id": "scan", "name": "Scan", "icon": "code"},
	{"id": "listen", "name": "Listen", "icon": "ear"},
	{"id": "fluids", "name": "Fluids", "icon": "drop"},
	{"id": "drive", "name": "Test drive", "icon": "road"},
]

var _fault := ""
var _options: Array[String] = []
var _clues: Dictionary = {}
var _wrong: Array[String] = []
var _done_picking := false


func start(params: Dictionary) -> void:
	setup("diagnose", params, "Diagnose it",
		"Run up to %d tests to get clues, then pick what's really wrong." % MAX_TESTS)
	_fault = String(params.get("fault", ""))
	if not FAULTS.has(_fault):
		var ids: Array = FAULTS.keys()
		_fault = String(ids.pick_random())
	var others: Array = FAULTS.keys()
	others.erase(_fault)
	others.shuffle()
	_options = [_fault]
	for i in 3:
		_options.append(String(others[i]))
	_options.shuffle()
	_update_step()


func _update_step() -> void:
	if _clues.is_empty():
		step("Tap a test to get a clue")
	else:
		step("Tests left: %d. Pick the fault when you're ready." % (MAX_TESTS - _clues.size()))


# ================================================================ layout
func _test_rect(i: int) -> Rect2:
	var w := (stage.size.x - 60.0) / 4.0
	return Rect2(20.0 + i * (w + 6.67), 70.0, w, 96.0)


func _notes_rect() -> Rect2:
	return Rect2(20, 184, stage.size.x - 40, maxf(120.0, stage.size.y * 0.3))


func _option_rect(i: int) -> Rect2:
	var top := _notes_rect().end.y + 18.0
	var w := (stage.size.x - 46.0) / 2.0
	var h := minf(84.0, (stage.size.y - top - 20.0) / 2.0 - 8.0)
	return Rect2(20.0 + (i % 2) * (w + 6.0), top + (i / 2) * (h + 8.0), w, h)


# ================================================================ play
func _press(at: Vector2) -> void:
	if _done_picking:
		return
	for i in TESTS.size():
		if _test_rect(i).has_point(at):
			_run_test(String(TESTS[i].id), _test_rect(i).get_center())
			return
	if _clues.is_empty():
		return
	for i in _options.size():
		if _option_rect(i).has_point(at) and _options[i] not in _wrong:
			_pick(_options[i], _option_rect(i).get_center())
			return


func _run_test(id: String, at: Vector2) -> void:
	if _clues.has(id):
		return
	if _clues.size() >= MAX_TESTS:
		mistake(at, "No tests left", 0.0, "ui_back")
		return
	_clues[id] = String(FAULTS[_fault][id])
	progress()
	Audio.play("got_item", -8.0, 0.05)
	burst(at, UIStyle.ORANGE, 8, 240.0)
	_update_step()


func _pick(id: String, at: Vector2) -> void:
	if id == _fault:
		_done_picking = true
		burst(at, GREEN, 16)
		pop(at + Vector2(0, -50), FAULTS[id].name + "!", GREEN, 40)
		await get_tree().create_timer(0.6).timeout
		complete(1.0 - 0.1 * maxi(0, _clues.size() - 1) - 0.25 * _wrong.size())
	else:
		_wrong.append(id)
		mistake(at, "Not that", 0.0, "ui_back")
		if _wrong.size() >= 3:
			# Only the right one is left; give it to them with a poor grade.
			_done_picking = true
			await get_tree().create_timer(0.5).timeout
			complete(0.3)


# ================================================================ draw
func _draw_game() -> void:
	for i in TESTS.size():
		var r := _test_rect(i)
		var id := String(TESTS[i].id)
		var used := _clues.has(id)
		var out_of := _clues.size() >= MAX_TESTS and not used
		var fill := Color("3a4152") if (used or out_of) else UIStyle.NAVY.lightened(0.25)
		MGDraw.box(stage, r, fill, 16.0, 4.0)
		MGDraw.text(stage, r.get_center() + Vector2(0, -14), String(TESTS[i].name), 30,
			UIStyle.CREAM if not out_of else Color("8d96a6"))
		MGDraw.text(stage, r.get_center() + Vector2(0, 26), "done" if used else ("-" if out_of else "tap"), 22,
			GREEN if used else Color("8d96a6"))
	var n := _notes_rect()
	MGDraw.box(stage, n, Color(0, 0, 0, 0.45), 16.0, 3.0)
	if _clues.is_empty():
		MGDraw.text(stage, n.get_center(), "Clues will show up here", 28, Color("8d96a6"))
	else:
		var y := n.position.y + 34.0
		for t in TESTS:
			if _clues.has(t.id):
				MGDraw.text(stage, Vector2(n.get_center().x, y), "%s: %s" % [t.name, _clues[t.id]], 28, UIStyle.CREAM)
				y += 40.0
	if _clues.is_empty():
		return
	for i in _options.size():
		var r := _option_rect(i)
		var gone := _options[i] in _wrong
		MGDraw.box(stage, r, Color("3a4152") if gone else UIStyle.ORANGE, 16.0, 4.0)
		MGDraw.text(stage, r.get_center(), String(FAULTS[_options[i]].name), 32,
			Color("8d96a6") if gone else UIStyle.CREAM)


# ================================================================ auto
func auto_solve(quality: float = 1.0) -> void:
	if not await wait(0.8):
		return
	for i in 2:
		auto_tap(_test_rect(i).get_center())
		if not await wait(0.5):
			return
	if randf() > quality + 0.3:
		for i in _options.size():
			if _options[i] != _fault:
				auto_tap(_option_rect(i).get_center())
				break
		if not await wait(0.6):
			return
	auto_tap(_option_rect(_options.find(_fault)).get_center())
