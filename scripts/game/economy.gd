class_name Economy
extends RefCounted
## Every price, payout and job in Chapter 1, in one place so pacing can be tuned.
## Medium pacing: Chapter 1 takes a few days of normal play (see docs/CHAPTER1_PLAN.md).
## Dollars are whole numbers.

## Shop stock you buy from the inventory shelves. cost = what you pay,
## sell = a fair price to sell it to a customer (the player can change it).
const PARTS := {
	"oil": {"name": "Motor Oil (5 qt)", "cost": 14, "sell": 0},
	"oil_filter": {"name": "Oil Filter", "cost": 6, "sell": 0},
	"tire_new": {"name": "New Tire", "cost": 55, "sell": 95},
	"tire_used": {"name": "Used Tire", "cost": 20, "sell": 45},
	"plug_kit": {"name": "Tire Plug", "cost": 3, "sell": 0},
	"patch_kit": {"name": "Tire Patch", "cost": 5, "sell": 0},
	"wiper_blades": {"name": "Wiper Blades", "cost": 8, "sell": 0},
	"washer_fluid": {"name": "Washer Fluid", "cost": 3, "sell": 0},
	"air_filter": {"name": "Air Filter", "cost": 12, "sell": 0},
	"coolant": {"name": "Coolant", "cost": 15, "sell": 0},
	"battery": {"name": "Battery", "cost": 70, "sell": 0},
	"belt": {"name": "Serpentine Belt", "cost": 22, "sell": 0},
	"brake_pads": {"name": "Brake Pads", "cost": 35, "sell": 0},
	"alternator": {"name": "Alternator", "cost": 110, "sell": 0},
	"windshield_resin": {"name": "Windshield Resin", "cost": 9, "sell": 0},
	"exhaust_pipe": {"name": "Exhaust Pipe", "cost": 60, "sell": 0},
	"neon_kit": {"name": "Neon Kit", "cost": 45, "sell": 0},
	"tint_film": {"name": "Tint Film", "cost": 25, "sell": 0},
	"loud_muffler": {"name": "Loud Muffler", "cost": 55, "sell": 0},
	"blank_plate": {"name": "Blank Plate", "cost": 15, "sell": 0},
}

## What you can sell in a part-runner's world: things from night runs. Rob's buyers
## pay between min and max depending on how clean you took it (mini-game score).
const NIGHT_LOOT := {
	"exhaust": {"name": "Exhaust System", "value_min": 250, "value_max": 330, "minigame": "socket"},
	"radiator": {"name": "Radiator", "value_min": 160, "value_max": 240, "minigame": "drain_fill"},
	"starter": {"name": "Starter", "value_min": 120, "value_max": 190, "minigame": "socket"},
	"alternator_used": {"name": "Used Alternator", "value_min": 70, "value_max": 120, "minigame": "socket"},
	"battery_used": {"name": "Used Battery", "value_min": 25, "value_max": 45, "minigame": "swap"},
	"rims": {"name": "Set of Rims", "value_min": 140, "value_max": 260, "minigame": "socket"},
	"tire_used": {"name": "Used Tire", "value_min": 15, "value_max": 30, "minigame": "socket"},
	"catalytic_converter": {"name": "Catalytic Converter", "value_min": 300, "value_max": 520, "minigame": "socket"},
	"sensors": {"name": "Sensors", "value_min": 150, "value_max": 300, "minigame": "wire"},
	"grille": {"name": "Custom Grille", "value_min": 200, "value_max": 400, "minigame": "pry"},
	"badge": {"name": "Engraved Badge", "value_min": 100, "value_max": 200, "minigame": "pry"},
}

## Shop upgrades bought at the office desk. needs = flags that must be set first.
const UPGRADES := {
	"lift": {"name": "Car Lift", "cost": 1200, "needs": []},
	"lights": {"name": "Shop Lights", "cost": 350, "needs": []},
	"door": {"name": "Garage Door Repair", "cost": 800, "needs": []},
	"tire_machine": {"name": "Tire Machine", "cost": 1800, "needs": ["upgrade:door"]},
	"floor_paint": {"name": "Floor Paint", "cost": 400, "needs": []},
	"lot_lines": {"name": "Parking Lot Lines", "cost": 250, "needs": []},
}

## Repair jobs. parts = stock used. minigames = played in order (see MiniGames).
## fair = the price a customer thinks is right (quotes are judged against it).
## minutes = in-game time the car spends in the bay. unlock = flag needed to offer it.
## lift = true: only offered once the Car Lift is bought (work under the car).
## heat = added when done (after-hours and odd jobs).
## needs_lift = deeper work: not offered until the Car Lift is bought.
const JOBS := {
	# Small jobs (after Scene 12)
	"oil_change": {"name": "Oil Change", "parts": {"oil": 1, "oil_filter": 1},
		"minigames": ["socket", "drain_fill", "swap"], "fair": 45, "minutes": 30, "respect": 2,
		"unlock": "open_for_business", "kind": "basic"},
	"tire_plug": {"name": "Tire Plug", "parts": {"plug_kit": 1}, "minigames": ["tire_patch"],
		"fair": 25, "minutes": 20, "respect": 1, "unlock": "open_for_business", "kind": "tires"},
	"tire_rotation": {"name": "Tire Rotation", "parts": {}, "minigames": ["socket"],
		"fair": 35, "minutes": 30, "respect": 1, "unlock": "open_for_business", "kind": "tires"},
	"tire_install": {"name": "New Tires (each)", "parts": {"tire_new": 1}, "minigames": ["socket"],
		"fair": 20, "minutes": 15, "respect": 1, "unlock": "open_for_business", "kind": "tires"},
	"wiper_replace": {"name": "Wiper Blades", "parts": {"wiper_blades": 1}, "minigames": ["swap"],
		"fair": 25, "minutes": 10, "respect": 1, "unlock": "open_for_business", "kind": "basic"},
	"fluid_refill": {"name": "Fluid Top-Off", "parts": {"washer_fluid": 1}, "minigames": ["drain_fill"],
		"fair": 20, "minutes": 10, "respect": 1, "unlock": "open_for_business", "kind": "basic"},
	# Tire machine
	"tire_balance": {"name": "Tire Balance", "parts": {}, "minigames": ["inspect"],
		"fair": 40, "minutes": 25, "respect": 2, "unlock": "upgrade:tire_machine", "kind": "tires"},
	"tire_patch": {"name": "Tire Patch", "parts": {"patch_kit": 1}, "minigames": ["tire_patch"],
		"fair": 35, "minutes": 25, "respect": 2, "unlock": "upgrade:tire_machine", "kind": "tires"},
	# Engine work (after paying Rob back)
	"belt_replace": {"name": "Belt Replacement", "parts": {"belt": 1}, "minigames": ["socket", "swap"],
		"fair": 120, "minutes": 60, "respect": 3, "unlock": "engine_work", "kind": "engine"},
	"brake_replace": {"name": "Brake Pads", "parts": {"brake_pads": 1}, "minigames": ["socket", "swap"],
		"fair": 150, "minutes": 60, "respect": 3, "unlock": "engine_work", "needs_lift": true,
		"kind": "engine"},
	"windshield_repair": {"name": "Windshield Chip Repair", "parts": {"windshield_resin": 1},
		"minigames": ["inspect", "drain_fill"], "fair": 70, "minutes": 30, "respect": 2,
		"unlock": "engine_work", "kind": "engine"},
	"battery_recharge": {"name": "Battery Recharge", "parts": {}, "minigames": ["wire"],
		"fair": 40, "minutes": 40, "respect": 2, "unlock": "engine_work", "kind": "engine"},
	"battery_replace": {"name": "New Battery", "parts": {"battery": 1}, "minigames": ["socket", "swap"],
		"fair": 140, "minutes": 20, "respect": 2, "unlock": "engine_work", "kind": "engine"},
	"alternator_repair": {"name": "Alternator Repair", "parts": {"alternator": 1},
		"minigames": ["socket", "swap", "wire"], "fair": 260, "minutes": 90, "respect": 4,
		"unlock": "engine_work", "needs_lift": true, "kind": "engine"},
	"coolant_replace": {"name": "Coolant Flush", "parts": {"coolant": 1}, "minigames": ["drain_fill"],
		"fair": 90, "minutes": 40, "respect": 2, "unlock": "engine_work", "kind": "engine"},
	"air_filter": {"name": "Air Filter", "parts": {"air_filter": 1}, "minigames": ["swap"],
		"fair": 35, "minutes": 10, "respect": 1, "unlock": "engine_work", "kind": "engine"},
	"exhaust_replace": {"name": "Exhaust Replacement", "parts": {"exhaust_pipe": 1},
		"minigames": ["socket", "swap"], "fair": 180, "minutes": 60, "respect": 3,
		"unlock": "engine_work", "needs_lift": true, "kind": "engine"},
	# Dante's odd jobs (after Scene 13). Dante pays, the customer doesn't.
	"odd_free_repair": {"name": "Free Repair (Dante)", "parts": {"oil": 1, "oil_filter": 1},
		"minigames": ["inspect", "socket", "swap"], "fair": 150, "minutes": 45, "respect": 4, "heat": 0,
		"unlock": "odd_jobs", "kind": "odd", "event": "first_odd_job:free_repair"},
	"odd_shady_boss": {"name": "No-Accident Bodywork", "parts": {}, "minigames": ["pry", "swap", "inspect"],
		"fair": 450, "minutes": 120, "respect": 0, "heat": 8,
		"unlock": "odd_jobs", "kind": "odd", "event": "first_odd_job:shady_boss"},
	"odd_crazy": {"name": "GPS Removal", "parts": {}, "minigames": ["wire", "pry"],
		"fair": 120, "minutes": 40, "respect": 1, "heat": 1,
		"unlock": "odd_jobs", "kind": "odd", "event": "first_odd_job:crazy"},
	# Named customers (data/customers.json). Only they bring these in: "named" keeps them out of
	# the random walk-ins. fair = the real parts + labor cost from the customer file.
	"named_water_pump": {"name": "Water Pump", "parts": {}, "minigames": ["inspect", "socket", "swap"],
		"fair": 230, "minutes": 90, "respect": 3, "unlock": "open_for_business", "kind": "engine", "named": true},
	"named_fuel_pump": {"name": "Fuel Pump", "parts": {}, "minigames": ["inspect", "socket", "swap"],
		"fair": 300, "minutes": 100, "respect": 3, "unlock": "open_for_business", "kind": "engine", "named": true},
	"named_valves": {"name": "Valve Job", "parts": {}, "minigames": ["inspect", "socket", "swap", "socket"],
		"fair": 1050, "minutes": 180, "respect": 4, "unlock": "open_for_business", "needs_lift": true,
		"kind": "engine", "named": true},
	"named_shocks": {"name": "Shocks", "parts": {}, "minigames": ["socket", "swap"],
		"fair": 360, "minutes": 90, "respect": 3, "unlock": "open_for_business", "needs_lift": true,
		"kind": "engine", "named": true},
	"named_battery": {"name": "Battery", "parts": {}, "minigames": ["socket", "swap"],
		"fair": 150, "minutes": 30, "respect": 2, "unlock": "open_for_business", "kind": "engine", "named": true},
	"named_clutch": {"name": "Clutch", "parts": {}, "minigames": ["inspect", "socket", "swap", "socket"],
		"fair": 800, "minutes": 180, "respect": 4, "unlock": "open_for_business", "needs_lift": true,
		"kind": "engine", "named": true},
	"named_tie_rods": {"name": "Tie Rods", "parts": {}, "minigames": ["socket", "swap"],
		"fair": 200, "minutes": 60, "respect": 3, "unlock": "open_for_business", "kind": "engine", "named": true},
	"named_fuses_relays": {"name": "Fuses & Relays", "parts": {}, "minigames": ["wire"],
		"fair": 80, "minutes": 30, "respect": 2, "unlock": "open_for_business", "kind": "engine", "named": true},
	# After hours (after Scene 18). Pays well, adds heat.
	"vin_change": {"name": "VIN Change", "parts": {"blank_plate": 1}, "minigames": ["pry", "wire"],
		"fair": 600, "minutes": 60, "respect": 0, "heat": 12, "unlock": "after_hours", "kind": "after_hours"},
	"plate_swap": {"name": "Plate Swap", "parts": {"blank_plate": 1}, "minigames": ["socket"],
		"fair": 200, "minutes": 15, "respect": 0, "heat": 6, "unlock": "after_hours", "kind": "after_hours"},
	"neon_install": {"name": "Neon Install", "parts": {"neon_kit": 1}, "minigames": ["wire", "swap"],
		"fair": 220, "minutes": 45, "respect": 1, "heat": 3, "unlock": "after_hours", "kind": "after_hours"},
	"dark_tint": {"name": "Dark Tint", "parts": {"tint_film": 1}, "minigames": ["swap", "inspect"],
		"fair": 180, "minutes": 40, "respect": 0, "heat": 4, "unlock": "after_hours", "kind": "after_hours"},
	"loud_exhaust": {"name": "Loud Exhaust", "parts": {"loud_muffler": 1}, "minigames": ["socket", "swap"],
		"fair": 240, "minutes": 50, "respect": 0, "heat": 4, "unlock": "after_hours",
		"needs_lift": true, "kind": "after_hours"},
}

## Night runs (junkyard). Heat when a guard spots you, and how many cars have loot.
const SPOTTED_HEAT := 10
const CAUGHT_HEAT := 20
const JUNKYARD_LOOT_CARS := 3
## Heat goes down a little every morning, more if you did only clean work yesterday.
const HEAT_COOLDOWN_DAY := 3
const HEAT_COOLDOWN_CLEAN_DAY := 6

## Story gates.
const RESPECT_FOR_DANTE := 25
const ROB_LOAN := 5000
const ENGINE_JOBS_FOR_AFTER_HOURS := 3
const AFTER_HOURS_JOBS_FOR_BIG_JOB := 2

## Customers per shop day (randomized in this range), and the apprentice's daily wage.
const CUSTOMERS_PER_DAY := Vector2i(5, 8)
const APPRENTICE_WAGE := 60


## A fair price for a job, a part, or a tire sale.
static func fair_price(id: String) -> int:
	if JOBS.has(id):
		return int(JOBS[id].fair)
	if PARTS.has(id):
		var p: Dictionary = PARTS[id]
		return int(p.sell) if int(p.sell) > 0 else int(p.cost)
	if UPGRADES.has(id):
		return int(UPGRADES[id].cost)
	return 0


## Total cost of the parts a job uses (what you lose if you charge nothing).
static func parts_cost(job_id: String) -> int:
	var total := 0
	for p in JOBS.get(job_id, {}).get("parts", {}):
		total += int(PARTS[p].cost) * int(JOBS[job_id].parts[p])
	return total


static func job_unlocked(job_id: String) -> bool:
	if JOBS.get(job_id, {}).get("needs_lift", false) and not upgrade_owned("lift"):
		return false
	var u: String = JOBS.get(job_id, {}).get("unlock", "")
	return u == "" or GameState.has_flag(u)


static func upgrade_owned(id: String) -> bool:
	return GameState.has_flag("upgrade:" + id)
