class_name NamedCustomers
extends RefCounted
## The named walk-in customers from data/customers.json: what they say on arrival, the
## real fault (which is the job), how stingy they are and how they answer a price.
## Each one maps to a job "named_<true_fault>" in Economy.JOBS.

const PATH := "res://data/customers.json"
## How often a walk-in is one of these people (when any can come).
const CHANCE := 0.35
## Their wallet: limit = tolerance * (LIMIT_LOW + LIMIT_SPAN * respect/100).
## Nobody trusts a no-name shop, and a well-known one gets paid well.
const LIMIT_LOW := 0.8
const LIMIT_SPAN := 0.7

static var _cache: Array = []


static func all() -> Array:
	if _cache.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			var data: Variant = JSON.parse_string(f.get_as_text())
			if data is Dictionary and (data as Dictionary).get("customers") is Array:
				_cache = (data as Dictionary).customers
	return _cache


static func find(id: String) -> Dictionary:
	for c in all():
		if String(c.id) == id:
			return c
	return {}


static func job_of(c: Dictionary) -> String:
	return "named_" + String(c.get("true_fault", ""))


## Customers that can walk in now (their job is unlocked, so lift jobs wait for the lift).
static func available() -> Array:
	var out: Array = []
	for c in all():
		var job := job_of(c)
		if Economy.JOBS.has(job) and Economy.job_unlocked(job):
			out.append(c)
	return out


static func pick() -> Dictionary:
	var list := available()
	return {} if list.is_empty() else list.pick_random()


## How patient they are while waiting in the lot, in in-game minutes.
static func patience_minutes(c: Dictionary) -> int:
	return 40 + 40 * clampi(int(c.get("patience", 2)), 1, 3)


## The most (as a share of the fair price) they'll agree to. Counts for named customers only.
static func accept_limit(c: Dictionary, respect: int, mood: float, regular: bool, heat: int) -> float:
	var limit := float(c.get("price_tolerance", 1.0)) \
		* (LIMIT_LOW + LIMIT_SPAN * clampf(respect / 100.0, 0.0, 1.0)) + mood
	if heat >= QuoteJudge.HEAT_UNEASY:
		limit -= QuoteJudge.HEAT_PENALTY
	return limit


static func reply(c: Dictionary, key: String, fallback := "") -> String:
	var r: Variant = c.get("replies", {})
	if r is Dictionary:
		return String((r as Dictionary).get(key, fallback))
	return fallback
