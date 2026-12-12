extends Node
## Story progression: which scene comes next, when it's allowed to play, and where.
## The current step is saved (GameState.story_step), so Load Game picks up at the
## start of the scene you were in.
##
## Step kinds:
##   stage   - side-view cutscene on its own screen (scenes/story/stage.tscn)
##   creator - the character creator
##   world   - a cutscene played on a map
##   goal    - gameplay with a scripted goal (the script ends the step)
##   mission - a night mission script (runs on its own map)
##   wait    - free play until a condition is true (gameplay stretches)
##   end     - free play after the chapter
##
## Options: "at" = the place it happens (Story drives you there first),
##          "when" = a condition (see _condition) that must be true before it plays.
## Side scenes (EVENTS) play once, the first time a gameplay system reports an event.
## Phone calls (CALLS) play once when their condition becomes true during free play.

const STAGE := "res://scenes/story/stage.tscn"

const FLOW := [
	["ch1_s1", "stage", {}],            # Back Then (flashback)
	["creator", "creator", {}],
	["ch1_s2", "stage", {}],            # Today (fired, montage)
	["ch1_s3", "stage", {}],            # The Call
	["ch1_s4", "world", {}],            # Home Again
	["ch1_s5", "world", {}],            # The Rundown
	["ch1_s6", "world", {}],            # The Check, name the shop, hang the certificate
	["ch1_s7", "goal", {}],             # Clean-up tutorial
	["ch1_s8", "world", {"at": "reggies_shop"}],                    # A Favor
	["ch1_s9", "mission", {"at": "junkyard"}],                      # The Junkyard
	["ch1_s10", "world", {"at": "reggies_shop"}],                   # Payday + inventory tutorial
	["ch1_g1", "wait", {"when": "shop_ready"}],                     # Goal: lift, lights, door
	["ch1_s11", "world", {"at": "reggies_shop", "when": "morning"}],  # Open for Business
	["ch1_s12", "goal", {"at": "reggies_shop"}],                    # First Customer
	["ch1_g2", "wait", {"when": "tire_machine"}],                   # Goal: the tire machine
	["ch1_s13", "world", {"at": "reggies_shop", "when": "dante_ready"}],  # Meet Dante
	["ch1_s17", "world", {"at": "reggies_shop", "when": "can_pay_rob"}],  # Paying Rob Back
	["ch1_s18", "world", {"at": "reggies_shop", "when": "after_hours_ready"}],  # After Hours
	["ch1_s19", "world", {"at": "luckys", "when": "big_job_ready"}],      # The Big Job
	["ch1_s20", "mission", {"at": "vega_garage"}],                  # The Job Goes South
	["ch1_s21", "world", {"at": "reggies_shop"}],                   # Laying Low
	["ch1_s22", "world", {"at": "reggies_shop"}],                   # A New Lease
	["ch1_end", "end", {}],
]

## Side scenes: event name -> scene id (scripts/story/ch1/<id>.gd), played once.
const EVENTS := {
	"first_odd_job:free_repair": "ch1_s14a",
	"first_odd_job:shady_boss": "ch1_s14b",
	"first_odd_job:crazy": "ch1_s14c",
	"first_visit:luckys": "ch1_s16",
}

## Phone calls between goals: [id, condition]. The lines live in scripts/story/ch1/calls.gd.
const CALLS := [
	["call_radiator", "day_after_payday"],
	["call_noodles", "noodles"],
	["call_starter", "starter"],
	["call_lift", "has_lift"],
	["call_talk", "people_talking"],
	["call_tire_machine", "tire_machine_hint"],
	["call_spotted", "after_spotted"],
]

signal step_changed(step_id: String)

var _pending_events: Array[String] = []
var _busy := false
var _check_timer := 0.0


func _process(delta: float) -> void:
	_check_timer += delta
	if _check_timer < 0.5:
		return
	_check_timer = 0.0
	_try_start()


func current() -> String:
	return GameState.story_step


func kind(step_id: String = "") -> String:
	var s := _step(step_id if step_id != "" else current())
	return s[1] if not s.is_empty() else "end"


func option(key: String, step_id: String = "") -> String:
	var s := _step(step_id if step_id != "" else current())
	return String(s[2].get(key, "")) if not s.is_empty() else ""


## True when the player is free to wander, take jobs and travel.
func free_play() -> bool:
	var k := kind()
	if k == "wait" or k == "end":
		return true
	# A scene that's waiting for its condition is free play until it starts.
	return option("when") != "" and not _condition(option("when"))


func _step(step_id: String) -> Array:
	for s in FLOW:
		if s[0] == step_id:
			return s
	return []


func _index(step_id: String) -> int:
	for i in FLOW.size():
		if FLOW[i][0] == step_id:
			return i
	return FLOW.size() - 1


## New Game: wipe the data and start at the first scene.
func start_new_game() -> void:
	GameState.new_game()
	GameState.story_step = FLOW[0][0]
	resume()


## Open whichever screen the current step needs.
func resume() -> void:
	var id := current()
	match kind(id):
		"stage":
			Screens.go_to(STAGE, {"scene": id})
		"creator":
			Screens.go_to(Screens.CREATOR)
		_:
			Screens.go_to(Screens.GAME, {"loaded": true})


## A scene calls this when it's done. Moves to the next step, saves, and starts the
## next one if it can play right away.
func complete(step_id: String) -> void:
	if step_id != current():
		return
	var i := _index(step_id) + 1
	if i >= FLOW.size():
		return
	var next: String = FLOW[i][0]
	GameState.story_step = next
	GameState.save_game()
	step_changed.emit(next)
	var k := kind(next)
	if k == "stage" or k == "creator":
		resume()
		return
	var game := _game()
	if game == null:
		resume()
		return
	if k == "wait":
		_try_start()
	elif option("when", next) == "" or _condition(option("when", next)):
		_start_step()


## The script for a scene id, e.g. "ch1_s4" -> scripts/story/ch1/ch1_s4.gd
func scene_script(step_id: String) -> StoryScene:
	var chapter := step_id.get_slice("_", 0)
	var path := "res://scripts/story/%s/%s.gd" % [chapter, step_id]
	if not ResourceLoader.exists(path):
		return null
	return (load(path) as GDScript).new() as StoryScene


## A gameplay system reports something that might start a side scene.
func event(name: String) -> void:
	if not EVENTS.has(name) or GameState.has_flag("seen:" + name) or _pending_events.has(name):
		return
	_pending_events.append(name)
	_try_start()


# ================================================================ starting things
func _game() -> Node:
	var s := get_tree().current_scene
	return s if s != null and s.has_method("play_story_step") else null


## Is the game in a state where a scene can start (nothing else on screen)?
func _idle() -> bool:
	var game := _game()
	if game == null or _busy or Screens.is_busy():
		return false
	if GameState.is_input_locked():
		return false
	var d: Director = game.director
	return d != null and not d.is_running()


func _try_start() -> void:
	if not _idle():
		return
	var k := kind()
	# The main line first.
	if k == "wait":
		if _condition(option("when")):
			complete(current())
			return
	elif k == "world" or k == "goal" or k == "mission":
		var w := option("when")
		if w == "" or _condition(w):
			_start_step()
			return
	# Then side scenes and phone calls, only during free play.
	if not free_play():
		return
	if not _pending_events.is_empty():
		var e: String = _pending_events.pop_front()
		GameState.set_flag("seen:" + e)
		_play_side(EVENTS[e])
		return
	for c in CALLS:
		if not GameState.has_flag("called:" + c[0]) and _condition(c[1]):
			GameState.set_flag("called:" + c[0])
			_play_side(c[0])
			return


## Start the current main step: go to its place first if we're somewhere else.
func _start_step() -> void:
	var at := option("at")
	if at != "" and at != GameState.level_id:
		Locations.travel(at)   # the game screen reloads and calls play_story_step
		return
	var game := _game()
	if game:
		game.play_story_step()


func _play_side(id: String) -> void:
	var game := _game()
	if game == null:
		return
	var scene: StoryScene
	if id.begins_with("call_"):
		scene = PhoneCallScene.new(id)
	else:
		scene = scene_script(id)
	if scene == null:
		push_warning("No side scene " + id)
		return
	_busy = true
	var d: Director = game.director
	d.skippable = true
	await d.run(scene)
	_busy = false


# ================================================================ conditions
func _condition(c: String) -> bool:
	match c:
		"":
			return true
		"morning":
			return Clock.hour() >= Clock.OPEN_HOUR and Clock.hour() < 11
		"shop_ready":
			return Economy.upgrade_owned("lift") and Economy.upgrade_owned("lights") \
				and Economy.upgrade_owned("door")
		"tire_machine":
			return Economy.upgrade_owned("tire_machine")
		"dante_ready":
			return GameState.respect >= Economy.RESPECT_FOR_DANTE and Clock.is_night()
		"can_pay_rob":
			return GameState.money >= Economy.ROB_LOAN and Clock.hour() >= 17
		"after_hours_ready":
			return GameState.stat("engine_jobs") >= Economy.ENGINE_JOBS_FOR_AFTER_HOURS and Clock.is_night()
		"big_job_ready":
			return GameState.stat("after_hours_jobs") >= Economy.AFTER_HOURS_JOBS_FOR_BIG_JOB \
				and (Clock.hour() >= 21 or Clock.hour() < 3)
		# Phone calls
		"day_after_payday":
			return GameState.has_flag("payday_day") and GameState.day > int(GameState.flags["payday_day"]) \
				and Clock.hour() >= 12
		"noodles":
			return GameState.has_flag("called:call_radiator") and Clock.hour() >= 18 \
				and GameState.day > int(GameState.flags.get("payday_day", 99)) + 1
		"starter":
			return GameState.has_flag("called:call_noodles") \
				and GameState.day > int(GameState.flags.get("payday_day", 99)) + 2
		"has_lift":
			return Economy.upgrade_owned("lift")
		"people_talking":
			return GameState.has_flag("open_for_business") and GameState.respect >= 10
		"tire_machine_hint":
			return GameState.has_flag("open_for_business") and GameState.money >= 900 \
				and not Economy.upgrade_owned("tire_machine")
		"after_spotted":
			return GameState.has_flag("spotted_once") and GameState.level_id == "reggies_shop" \
				and Clock.is_shop_hours()
	push_warning("Unknown story condition " + c)
	return false
