class_name MiniGames
extends RefCounted
## Runs a mini-game and waits for its result:
##   var r: Dictionary = await MiniGames.play(self, "socket", {"bolts": 4, "right": "9/16"})
## r = {"ok": bool, "score": 0..1, "noise": 0..1}. See MiniGame for what they mean.
##
## Each id maps to a script in scripts/minigames/<id>.gd that extends MiniGame.
## If that script doesn't exist yet, a stand-in waits a moment and succeeds, so the
## rest of the game can be played and tested.

const IDS := ["socket", "drain_fill", "swap", "tire_patch", "pry", "wire", "inspect", "diagnose"]

## Tests set this: every mini-game plays itself (auto_solve) at auto_quality.
static var auto := false
static var auto_quality := 0.9

## Common params every mini-game understands:
##   title: String      heading, e.g. "Unbolt the exhaust"
##   difficulty: 0..1   0 = first-time easy, 1 = hard (night finale)
##   quiet: bool        true on night missions: mistakes make noise


static func play(from: Node, id: String, params: Dictionary = {}) -> Dictionary:
	var tree := from.get_tree()
	var layer := _ui_layer(from)
	var own_layer: bool = layer is CanvasLayer and layer.get_meta("minigame_layer", false)
	var path := "res://scripts/minigames/%s.gd" % id
	GameState.lock_input("minigame")
	Clock.hold("minigame")
	var result: Dictionary
	if ResourceLoader.exists(path):
		var game: MiniGame = (load(path) as GDScript).new()
		game.name = "MiniGame_" + id
		game.title = String(params.get("title", ""))
		game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		game.theme = UIStyle.theme()
		layer.add_child(game)
		await tree.process_frame
		game.start(params)
		if auto:
			game.auto_solve.call_deferred(auto_quality)
		result = await game.finished
		if is_instance_valid(game):
			game.queue_free()
	else:
		push_warning("MiniGames: '%s' isn't built yet, using a stand-in" % id)
		await tree.create_timer(0.4).timeout
		result = {"ok": true, "score": auto_quality if auto else 0.8, "noise": 0.0}
	if own_layer:
		layer.queue_free()
	Clock.release("minigame")
	GameState.unlock_input("minigame")
	return result


## Plays several in a row (a job). Stops early if one is given up.
## Params are shared, and a key named after a mini-game holds settings just for it:
##   {"difficulty": 0.4, "swap": {"part": "Oil Filter"}, "drain_fill": {"fluid": "oil"}}
## Returns {"ok", "score" (average), "noise" (loudest)}.
static func play_all(from: Node, ids: Array, params: Dictionary = {}) -> Dictionary:
	var total := 0.0
	var loudest := 0.0
	for id in ids:
		var own: Dictionary = params.duplicate()
		var extra: Variant = params.get(id)
		if extra is Dictionary:
			own.merge(extra, true)
		var r: Dictionary = await play(from, String(id), own)
		if not r.ok:
			return {"ok": false, "score": 0.0, "noise": maxf(loudest, float(r.noise))}
		total += float(r.score)
		loudest = maxf(loudest, float(r.noise))
	return {"ok": true, "score": total / maxf(1.0, ids.size()), "noise": loudest}


## The UI layer to draw on: the game's UI CanvasLayer if there is one, else a new layer.
static func _ui_layer(from: Node) -> Node:
	var scene := from.get_tree().current_scene
	if scene and scene.has_node("UI"):
		return scene.get_node("UI")
	var layer := CanvasLayer.new()
	layer.layer = 50
	layer.set_meta("minigame_layer", true)
	from.get_tree().root.add_child(layer)
	return layer
