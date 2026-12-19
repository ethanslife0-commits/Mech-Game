class_name StoryJump
extends RefCounted
## Jump to any story step for testing. Builds the save as if you had really played up to there:
## flags, upgrades (already placed), money, respect and the time of day that step waits for.
## When a scene starts giving the player something new, add it to AFTER.

const NAMES := {
	"ch1_s1": "1. Back Then", "creator": "Make your character", "ch1_s2": "2. Today",
	"ch1_s3": "3. The Call", "ch1_s4": "4. Home Again", "ch1_s5": "5. The Rundown",
	"ch1_s6": "6. The Check", "ch1_s7": "7. Clean-up", "ch1_s8": "8. A Favor",
	"ch1_s9": "9. The Junkyard", "ch1_s10": "10. Payday", "ch1_g1": "Goal: fix up the shop",
	"ch1_s11": "11. Open for Business", "ch1_s12": "12. First Customer",
	"ch1_g2": "Goal: tire machine", "ch1_s13": "13. Meet Dante", "ch1_s17": "17. Paying Rob Back",
	"ch1_s18": "18. After Hours", "ch1_s19": "19. The Big Job", "ch1_s20": "20. The Job Goes South",
	"ch1_s21": "21. Laying Low", "ch1_s22": "22. A New Lease", "ch1_end": "Chapter done, free play",
}

## What finishing a step leaves behind.
const AFTER := {
	"ch1_s6": {"flags": {"ch1_named_shop": true, "loan_rob": 5000,
		"decor:office_wall_1": "certificate"}},
	"ch1_s7": {"flags": {"ch1_cleanup_started": true, "ch1_shop_clean": true}, "items": {"tool_set_basic": 1}},
	"ch1_s8": {"flags": {"has_truck": true}},
	"ch1_s9": {"flags": {"junkyard_open": true}},
	"ch1_s10": {"flags": {"hud_on": true, "clock_on": true, "office_open": true, "payday_day": 1}, "money": 300},
	"ch1_g1": {"flags": {"upgrade:lift": true, "upgrade:lights": true, "upgrade:door": true}, "day": 4},
	"ch1_s11": {"flags": {"open_for_business": true}},
	"ch1_s12": {"stock": {"oil": 3, "oil_filter": 3}, "money": 400},
	"ch1_g2": {"flags": {"upgrade:tire_machine": true}, "day": 6},
	"ch1_s13": {"flags": {"heat_on": true, "odd_jobs": true, "luckys_open": true}, "respect": 25},
	"ch1_s17": {"flags": {"paid_rob": true, "bay2_open": true, "upgrade:bay2": true, "engine_work": true,
		"can_hire": true}, "day": 10},
	"ch1_s18": {"flags": {"after_hours": true}, "stats": {"engine_jobs": 3}},
	"ch1_s19": {"flags": {"big_job": true}, "stats": {"after_hours_jobs": 2}},
	"ch1_s20": {"money": 3000},
	"ch1_s22": {"flags": {"ch1_second_shop": true, "sign_fixed": true, "ch1_complete": true,
		"decor:office_wall_2": "certificate2"}},
}

## What a step waits for before it plays (Story._condition), so it plays right away.
const READY := {
	"morning": {"hour": 8},
	"dante_ready": {"hour": 21, "respect": 25},
	"can_pay_rob": {"hour": 18, "money": 5200},
	"after_hours_ready": {"hour": 21, "stats": {"engine_jobs": 3}},
	"big_job_ready": {"hour": 21, "stats": {"after_hours_jobs": 2}},
}


static func steps() -> Array[String]:
	var out: Array[String] = []
	for s in Story.FLOW:
		out.append(s[0])
	return out


static func name_of(id: String) -> String:
	return NAMES.get(id, id)


static func next_step() -> String:
	var all := steps()
	return all[mini(all.find(Story.current()) + 1, all.size() - 1)]


## Build the save for a step. Keeps your character, shop name and money.
static func prepare(id: String) -> void:
	var keep := {"name": GameState.player_name, "look": GameState.player_appearance,
		"shop": GameState.shop_name, "money": GameState.money, "placed": Placeables.all().duplicate(true)}
	GameState.new_game()
	GameState.player_name = keep.name if keep.name != "" else "Tester"
	GameState.player_appearance = keep.look
	GameState.shop_name = keep.shop
	GameState.money = keep.money
	for step in steps():
		if step == id:
			break
		_apply(AFTER.get(step, {}))
	GameState.story_step = id
	GameState.level_id = Story.option("at", id) if Story.option("at", id) != "" else "reggies_shop"
	place_equipment(keep.placed)
	_apply(READY.get(Story.option("when", id), {}))
	if Story.kind(id) == "mission":
		GameState.minute = 22 * 60
	# Phone calls that would have come already don't all ring at once.
	var late := steps().find(id) >= steps().find("ch1_s13")
	for c in Story.CALLS:
		if late or Story._condition(c[1]):
			GameState.set_flag("called:" + c[0])


static func _apply(what: Dictionary) -> void:
	for f in what.get("flags", {}):
		GameState.set_flag(f, what.flags[f])
	for i in what.get("items", {}):
		GameState.items[i] = what.items[i]
	for k in what.get("stock", {}):
		GameState.stock[k] = maxi(GameState.stock_of(k), what.stock[k])
	for k in what.get("stats", {}):
		GameState.stats[k] = maxi(GameState.stat(k), what.stats[k])
	GameState.money = maxi(GameState.money, what.get("money", 0))
	GameState.respect = maxi(GameState.respect, what.get("respect", 0))
	GameState.day = maxi(GameState.day, what.get("day", 1))
	if what.has("hour"):
		GameState.minute = int(what.hour) * 60 + 30


## The upgrades you'd own by now, standing where you last had them (or a spot that fits).
static func place_equipment(before: Dictionary) -> void:
	for id in ["lift", "tire_machine"]:
		if not GameState.has_flag("upgrade:" + id):
			continue
		var spot: Dictionary = {}
		for uid in before:
			if before[uid].id == id:
				spot = before[uid]
		if spot.is_empty() or (id == "lift" and not Placeables.bay_open(int(spot.get("bay", 0)))):
			spot = {"id": "lift", "bay": 0} if id == "lift" else {"id": id, "x": 15, "y": 1, "rot": 0}
		Placeables.save(Placeables.new_uid(id), spot)
