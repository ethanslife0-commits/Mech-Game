class_name Locations
extends RefCounted
## Places you can be. Each has a level scene that follows the level contract in
## docs/CHAPTER1_PLAN.md. You travel with the truck (location select, no driving).

const PLACES := {
	"reggies_shop": {"name": "The Shop", "scene": "res://scenes/levels/reggies_shop.tscn",
		"unlock": "", "hours": "any", "ambience": "loop_street"},
	"junkyard": {"name": "Carter Falls Junkyard", "scene": "res://scenes/levels/junkyard.tscn",
		"unlock": "junkyard_open", "hours": "night", "ambience": "loop_night"},
	"luckys": {"name": "Lucky's Pit Stop", "scene": "res://scenes/levels/luckys.tscn",
		"unlock": "luckys_open", "hours": "luckys", "ambience": "loop_luckys"},
	"vega_garage": {"name": "Vega's Garage", "scene": "res://scenes/levels/vega_garage.tscn",
		"unlock": "never", "hours": "night", "ambience": "loop_night"},
	"home": {"name": "Home (sleep)", "scene": "", "unlock": "", "hours": "any", "ambience": ""},
}


static func name_of(id: String) -> String:
	return PLACES.get(id, {}).get("name", id)


static func scene_of(id: String) -> String:
	return PLACES.get(id, {}).get("scene", "")


static func is_unlocked(id: String) -> bool:
	var u: String = PLACES.get(id, {}).get("unlock", "never")
	return u == "" or (u != "never" and GameState.has_flag(u))


## Can you go there right now? Returns "" if yes, or the reason you can't.
static func why_closed(id: String) -> String:
	if not is_unlocked(id):
		return "You don't know about this place yet."
	match PLACES[id].hours:
		"night":
			if not Clock.is_night():
				return "Too risky in daylight. Come back after 9 PM."
		"luckys":
			if not (Clock.hour() >= 21 or Clock.hour() < 3):
				return "Lucky's is open 9 PM to 3 AM."
	return ""


## Go somewhere. The game screen reloads with that place's level.
static func travel(id: String) -> void:
	if id == "home":
		Clock.sleep()
		id = "reggies_shop"
	GameState.level_id = id
	GameState.player_position = null
	GameState.save_game(false)
	Screens.go_to(Screens.GAME, {"travel": id})
