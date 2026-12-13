extends Node
## Plays every mini-game by itself (MiniGames.auto) at a few qualities and difficulties
## and checks the results.
##   godot --headless --path . res://tests/minigame_test.tscn
## With a window it also saves a mid-play screenshot of each one to tests/output/mg_<id>.png
## (mg_<id>_wide.png on a phone-shaped window wider than 2:1):
##   godot --path . --resolution 1280x720 res://tests/minigame_test.tscn
##   godot --path . --resolution 1600x720 res://tests/minigame_test.tscn
## User args (after --): only=<id> runs one game; shots saves extra frames every second.

## How far into each game the screenshot is taken (seconds at normal speed).
const SHOT_AT := {
	"socket": 5.2, "drain_fill": 6.0, "swap": 5.0, "tire_patch": 3.2,
	"pry": 5.0, "wire": 4.0, "inspect": 3.0,
}
## Params that show each game off best in the screenshot.
const SHOT_PARAMS := {
	"socket": {"right": "9/16", "bolts": 4, "difficulty": 0.3},
	"drain_fill": {"fluid": "oil", "difficulty": 0.3},
	"swap": {"part": "Oil Filter", "difficulty": 0.3},
	"tire_patch": {"difficulty": 0.3},
	"pry": {"difficulty": 0.5, "title": "Pop the grille"},
	"wire": {"difficulty": 0.7},
	"inspect": {"problems": ["leak", "belt", "tire"], "difficulty": 0.3},
}

var failures := 0
var _speed := 2.5
var _shot_running := false


func _ready() -> void:
	GameState.saving_enabled = false
	GameState.new_game()
	MiniGames.auto = true
	var args := OS.get_cmdline_user_args()
	var only := ""
	for a in args:
		if a.begins_with("only="):
			only = a.substr(5)
	var windowed := DisplayServer.get_name() != "headless"
	await get_tree().process_frame
	for id in MiniGames.IDS:
		if only != "" and id != only:
			continue
		print("== ", id)
		if windowed:
			await _shoot(id, "shots" in args)
		for run in _runs(id):
			await _run(id, run)
	await _give_up_test()
	print("RESULT: ", "PASS" if failures == 0 else "FAIL (%d)" % failures)
	get_tree().quit(failures)


## Each game: a clean easy run, a sloppy hard night run, plus its own special cases.
func _runs(id: String) -> Array:
	var runs: Array = [
		{"q": 1.0, "p": {"difficulty": 0.2}, "check": "clean"},
		{"q": 0.35, "p": {"difficulty": 0.9, "quiet": true}, "check": "sloppy"},
		{"q": 1.0, "p": {"difficulty": 0.6, "quiet": true}, "check": "quiet_clean"},
	]
	match id:
		"socket":
			runs.append({"q": 0.9, "p": {"right": "9/16", "bolts": 3, "quiet": true, "force_drop": true}, "check": "drop"})
		"drain_fill":
			for f in ["coolant", "washer", "resin"]:
				runs.append({"q": 0.9, "p": {"fluid": f, "difficulty": 0.5}, "check": "clean"})
		"swap":
			for part in ["Battery", "Wiper Blades", "Belt", "Air Filter", "Brake Pads"]:
				runs.append({"q": 0.9, "p": {"part": part, "difficulty": 0.5}, "check": "clean"})
		"inspect":
			runs.append({"q": 0.9, "p": {"problems": ["leak", "warning_light"], "difficulty": 0.5}, "check": "clean"})
		"pry":
			runs.append({"q": 0.95, "p": {"difficulty": 0.85, "quiet": true}, "check": "quiet_clean"})
	return runs


func _run(id: String, run: Dictionary) -> void:
	Engine.time_scale = _speed
	MiniGames.auto_quality = float(run.q)
	var t0 := Time.get_ticks_msec()
	var r: Dictionary = {"ok": false, "score": 0.0, "noise": 0.0}
	_watchdog(id)
	r.merge(await MiniGames.play(self, id, run.p), true)
	var secs := (Time.get_ticks_msec() - t0) / 1000.0 * _speed
	Engine.time_scale = 1.0
	print("  q=%.2f %-62s ok=%s score=%.2f noise=%.2f  %.1fs" % [run.q, str(run.p), r.ok, r.score, r.noise, secs])
	_check(r.ok, "%s finished ok" % id)
	_check(secs < 75.0, "%s took a sane time (%.0fs)" % [id, secs])
	match String(run.check):
		"clean":
			_check(float(r.score) >= 0.7, "%s clean run scores well (%.2f)" % [id, r.score])
			_check(float(r.noise) == 0.0, "%s makes no noise in the day" % id)
		"quiet_clean":
			_check(float(r.score) >= 0.6, "%s careful night run scores well (%.2f)" % [id, r.score])
			_check(float(r.noise) < 0.5, "%s careful night run stays quiet (%.2f)" % [id, r.noise])
		"sloppy":
			_check(float(r.score) < 0.9, "%s sloppy run scores lower (%.2f)" % [id, r.score])
		"drop":
			_check(is_equal_approx(float(r.noise), 1.0), "%s force_drop drops the bolt (noise %.2f)" % [id, r.noise])


## A game whose autopilot gets stuck is given up after 90 seconds, so the test fails
## instead of hanging.
func _watchdog(id: String) -> void:
	var g: Node = null
	while g == null:
		await get_tree().process_frame
		g = get_tree().root.find_child("MiniGame_" + id, true, false)
	await get_tree().create_timer(90.0).timeout
	if is_instance_valid(g) and g is RepairGame and not (g as RepairGame).finishing:
		print("   stuck: gave up")
		(g as RepairGame)._give_up()


## Plays one game at normal speed and saves screenshots while it runs.
func _shoot(id: String, extra: bool) -> void:
	GameState.flags.erase("mg_seen:" + id)
	MiniGames.auto_quality = 0.75
	_shot_running = true
	_play_for_shot(id)
	var wide := get_viewport().get_visible_rect().size.aspect() > 2.0
	var base := "res://tests/output/mg_%s%s" % [id, "_wide" if wide else ""]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/output"))
	var t := 0.0
	var shot_at: float = SHOT_AT.get(id, 3.0)
	var n := 0
	while _shot_running:
		await get_tree().process_frame
		var before := t
		t += get_process_delta_time()
		if before < shot_at and t >= shot_at:
			_save(base + ".png")
		if extra and floori(t) != floori(before):
			n += 1
			_save(base + "_%02d.png" % n)


func _play_for_shot(id: String) -> void:
	await MiniGames.play(self, id, SHOT_PARAMS.get(id, {}))
	_shot_running = false


func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("  saved ", path)


## Give up ends the game with ok = false.
func _give_up_test() -> void:
	MiniGames.auto = false
	for id in MiniGames.IDS:
		if not ResourceLoader.exists("res://scripts/minigames/%s.gd" % id):
			continue
		var watcher := func():
			await get_tree().create_timer(0.6).timeout
			var g := get_tree().root.find_child("MiniGame_" + id, true, false) as RepairGame
			if g:
				g._give_up()
		watcher.call()
		var r: Dictionary = await MiniGames.play(self, id, {})
		_check(not r.get("ok", true), "%s Give up returns ok=false" % id)
	MiniGames.auto = true


func _check(ok: bool, what: String) -> void:
	if not ok:
		print("   FAIL ", what)
		failures += 1
