class_name PartRequests
extends RefCounted
## Part requests from phone calls (flags "request:<loot id>" = {from, pay_min, pay_max, extra})
## and selling night-run loot. Requests are delivered at the office desk; a cleaner part
## (higher value within its range) earns more of the offered pay.

## What Rob's buyers pay at the office, compared with the part's value. Lucky's pays full.
const OFFICE_RATE := 0.85


static func ids() -> Array[String]:
	var out: Array[String] = []
	for k in GameState.flags:
		if String(k).begins_with("request:"):
			out.append(String(k).trim_prefix("request:"))
	return out


static func info(id: String) -> Dictionary:
	return GameState.flags.get("request:" + id, {})


static func part_name(id: String) -> String:
	return String(Economy.NIGHT_LOOT.get(id, {}).get("name", id.capitalize()))


## "Rob's guy" / "Reggie's friend": who the part is really for.
static func for_whom(from: String) -> String:
	match from:
		"rob":
			return "Rob's guy"
		"reggie":
			return "Reggie's friend"
	return Cast.display_name(from)


## The most valuable piece of this part you have, or -1.
static func best_value(id: String) -> int:
	var best := -1
	for l in GameState.loot:
		if l.id == id:
			best = maxi(best, int(l.value))
	return best


## What delivering your best piece would pay right now (0 if you don't have one).
static func pay_for(id: String) -> int:
	var v := best_value(id)
	var r := info(id)
	if v < 0 or r.is_empty():
		return 0
	var range_info: Dictionary = Economy.NIGHT_LOOT.get(id, {"value_min": v, "value_max": v})
	var lo := float(range_info.value_min)
	var hi := float(range_info.value_max)
	var score := clampf((v - lo) / maxf(1.0, hi - lo), 0.0, 1.0)
	return roundi(lerpf(float(r.pay_min), float(r.pay_max), score))


## Hand the part over. Returns {paid, from, extra} or {} if you can't.
static func deliver(id: String) -> Dictionary:
	var r := info(id)
	var paid := pay_for(id)
	if r.is_empty() or paid <= 0:
		return {}
	GameState.take_loot(id)
	GameState.add_money(paid, "request " + id)
	GameState.flags.erase("request:" + id)
	GameState.set_flag("delivered:" + id)
	var extra := String(r.get("extra", ""))
	if extra != "":
		GameState.add_item(extra)
	GameState.save_game()
	return {"paid": paid, "from": String(r.get("from", "")), "extra": extra}


## Loot grouped by part: [{id, name, count, best}], most valuable first.
static func loot_groups() -> Array[Dictionary]:
	var by_id := {}
	for l in GameState.loot:
		var g: Dictionary = by_id.get(l.id, {"id": l.id, "name": part_name(l.id), "count": 0, "best": 0})
		g.count += 1
		g.best = maxi(int(g.best), int(l.value))
		by_id[l.id] = g
	var out: Array[Dictionary] = []
	for g in by_id.values():
		out.append(g)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.best) > int(b.best))
	return out


## Sell your best piece of a part at rate (1.0 = full value). Returns what you got.
static func sell(id: String, rate: float) -> int:
	var v := GameState.take_loot(id)
	if v < 0:
		return 0
	var paid := roundi(v * rate)
	GameState.add_money(paid, "sold " + id)
	GameState.save_game()
	return paid
