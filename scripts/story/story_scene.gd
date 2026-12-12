class_name StoryScene
extends RefCounted
## One scene of the story. Chapter scripts extend this and fill in play().
## Stage scenes (side-view cutscenes) also say which backdrop they use in setup_stage().


## Runs the scene. Use the Director's functions with await, one step after another.
func play(_d: Director) -> void:
	pass


## Stage scenes only: build the set (backdrop, props, weather) before play() starts.
func setup_stage(_stage: Node) -> void:
	pass
