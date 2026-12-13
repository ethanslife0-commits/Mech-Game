class_name ShopRecords
extends RefCounted
## The shop's saved bookkeeping, kept in GameState.flags so it rides along in the one save:
##   biz_schedule  today's walk-in arrival times
##   biz_visits    customers at the shop right now (cars in the bays, people in the lot)
##   biz_regulars  people who liked you enough to come back
##   biz_queue     job-board customers on their way

## Walk-ins arrive between these times (in-game minutes); later than that isn't worth it.
const FIRST_ARRIVAL := 7 * 60 + 35
const LAST_ARRIVAL := 19 * 60
const MAX_REGULARS := 10
## With this much heat people get uneasy: fewer customers.
const UNEASY_HEAT := 60


## Minutes since the start of the game, so time away from the shop can be counted.
static func stamp() -> int:
	return GameState.day * 1440 + GameState.minute


# ================================================================ walk-in schedule
## Today's remaining arrival times, made fresh each day. A day that started without the
## shop (loaded in the afternoon) gets a share that fits the hours left.
static func schedule() -> Array:
	var s: Dictionary = GameState.flags.get("biz_schedule", {})
	if int(s.get("day", -1)) != GameState.day:
		s = {"day": GameState.day, "times": _make_times()}
		GameState.flags["biz_schedule"] = s
	return s["times"]


static func _make_times() -> Array:
	var count := randi_range(Economy.CUSTOMERS_PER_DAY.x, Economy.CUSTOMERS_PER_DAY.y)
	if GameState.heat >= UNEASY_HEAT:
		count = maxi(2, count - 3)
	var start := maxi(FIRST_ARRIVAL, GameState.minute + 5)
	if start >= LAST_ARRIVAL:
		return []
	var share := float(LAST_ARRIVAL - start) / float(LAST_ARRIVAL - FIRST_ARRIVAL)
	count = maxi(1, roundi(count * share))
	var times: Array = []
	# Spread them out: one per slice of the day, at a random point inside the slice.
	var slice := float(LAST_ARRIVAL - start) / count
	for i in count:
		times.append(start + int(slice * i + randf_range(0.1, 0.9) * slice))
	return times


## The next walk-in, if one is due now (and takes it off the list).
static func take_due_arrival() -> bool:
	var times := schedule()
	if times.is_empty() or int(times[0]) > GameState.minute:
		return false
	times.pop_front()
	return true


## A happy customer sends someone: one more arrival later today.
static func add_arrival(minutes_from_now: int) -> void:
	var at := GameState.minute + minutes_from_now
	if at > LAST_ARRIVAL:
		return
	var times := schedule()
	times.append(at)
	times.sort()


# ================================================================ job-board queue
static func queue() -> Array:
	if not GameState.flags.has("biz_queue"):
		GameState.flags["biz_queue"] = []
	return GameState.flags["biz_queue"]


# ================================================================ visits
static func save_visits(visits: Array) -> void:
	var list: Array = []
	for v: CustomerVisit in visits:
		if v.scripted or v.state == CustomerVisit.State.LEAVING:
			continue
		list.append(v.to_dict())
	GameState.flags["biz_visits"] = {"stamp": stamp(), "list": list}


## The saved visits and how many in-game minutes passed since they were saved.
static func load_visits() -> Array:
	var s: Dictionary = GameState.flags.get("biz_visits", {})
	var away := maxi(0, stamp() - int(s.get("stamp", stamp())))
	var out: Array = []
	for d in s.get("list", []):
		out.append(CustomerVisit.from_dict(d))
	return [out, away]


# ================================================================ regulars
static func regulars() -> Array:
	return GameState.flags.get("biz_regulars", [])


## Remember a happy customer so they can come back.
static func add_regular(v: CustomerVisit) -> void:
	var list: Array = regulars().duplicate()
	list.append({"look": v.look.to_dict(), "voice": v.voice, "model": v.model,
		"paint": v.paint.to_html(false), "visits": 1})
	while list.size() > MAX_REGULARS:
		list.pop_front()
	GameState.flags["biz_regulars"] = list


static func count_regular_visit(regular: Dictionary) -> void:
	for r in regulars():
		if r.get("look") == regular.get("look"):
			r["visits"] = int(r.get("visits", 1)) + 1
