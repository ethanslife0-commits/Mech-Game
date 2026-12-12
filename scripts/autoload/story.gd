extends Node
## Story progression: which scene comes next and which screen plays it.
## The current step is saved (GameState.story_step), so Load Game picks up at the
## start of the scene you were in.
##
## Step kinds:
##   stage   - side-view cutscene on its own screen (scenes/story/stage.tscn)
##   creator - the character creator
##   world   - a cutscene played on the shop map
##   goal    - gameplay with a goal (it ends the step when the goal is done)
##   end     - the end of what's built so far; free play

const STAGE := "res://scenes/story/stage.tscn"

const FLOW := [
	["ch1_s1", "stage"],     # Back Then (flashback)
	["creator", "creator"],
	["ch1_s2", "stage"],     # Today (fired, montage)
	["ch1_s3", "stage"],     # The Call
	["ch1_s4", "world"],     # Home Again
	["ch1_s5", "world"],     # The Rundown
	["ch1_s6", "world"],     # The Check, name the shop, hang the certificate
	["ch1_s7", "goal"],      # Clean-up tutorial
	["ch1_s8", "end"],       # A Favor (next update)
]

signal step_changed(step_id: String)


func current() -> String:
	return GameState.story_step


func kind(step_id: String = "") -> String:
	if step_id == "":
		step_id = current()
	for s in FLOW:
		if s[0] == step_id:
			return s[1]
	return "end"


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


## A scene calls this when it's done. Moves to the next step, saves, and opens the next
## screen if the next step needs a different one.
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
	var in_game := get_tree().current_scene != null and get_tree().current_scene.has_method("play_story_step")
	if (k == "world" or k == "goal" or k == "end") and in_game:
		get_tree().current_scene.play_story_step()
	else:
		resume()


## The script for a scene id, e.g. "ch1_s4" -> scripts/story/ch1/ch1_s4.gd
func scene_script(step_id: String) -> StoryScene:
	var chapter := step_id.get_slice("_", 0)
	var path := "res://scripts/story/%s/%s.gd" % [chapter, step_id]
	if not ResourceLoader.exists(path):
		return null
	return (load(path) as GDScript).new() as StoryScene
