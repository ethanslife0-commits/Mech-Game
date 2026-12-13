class_name JobRunner
extends RefCounted
## Doing the work on a car: checking and taking parts off the shelf, and playing the job's
## mini-games. Shared by the player (ShopBusiness) and the apprentice.


## How hard the mini-games are: easy for the first jobs, harder for engine and night work.
static func difficulty(v: CustomerVisit) -> float:
	var base := 0.15
	match v.kind():
		"engine":
			base = 0.45
		"odd", "after_hours":
			base = 0.6
	return clampf(base + GameState.stat("jobs_done") * 0.01, 0.0, 0.85)


## Takes every part the job needs off the shelf. False (and takes nothing) if anything's short.
static func take_parts(v: CustomerVisit) -> bool:
	if v.parts_taken:
		return true
	if not v.missing_parts().is_empty():
		return false
	var p := v.parts()
	for k in p:
		GameState.take_stock(k, int(p[k]))
	v.parts_taken = true
	return true


## Puts the parts back (the player gave up halfway, or the customer took the car away).
static func return_parts(v: CustomerVisit) -> void:
	if not v.parts_taken:
		return
	var p := v.parts()
	for k in p:
		GameState.add_stock(k, int(p[k]))
	v.parts_taken = false


## "Out of Oil Filter (need 1). Order more at the office desk."
static func missing_text(v: CustomerVisit) -> String:
	var names: Array[String] = []
	var m := v.missing_parts()
	for k in m:
		names.append("%s (need %d)" % [Economy.PARTS[k].name, m[k]])
	return "Out of %s. Order more at the office desk." % ", ".join(names)


## The player's turn: the job's mini-games, one after another.
## Returns {ok, score, noise} like MiniGames.play_all.
static func play(from: Node, v: CustomerVisit) -> Dictionary:
	var games: Array = v.job().get("minigames", ["swap"])
	return await MiniGames.play_all(from, games, {"difficulty": difficulty(v), "title": v.job_name()})
