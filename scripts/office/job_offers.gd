class_name JobOffers
extends RefCounted
## Odd jobs and after-hours jobs people offer you. A new set each in-game day, saved in
## GameState.flags so they don't change when you reopen the menu. Shown on the office job
## board and by Dante and Rob at Lucky's (the same offers in both places).
##
## Taking one sends the customer's car to the shop (ShopBusiness.queue_customer). If you
## take it away from the shop, the car is queued the next time you're there.

const FLAG := "office:offers"
const PENDING_FLAG := "office:pending_jobs"
const PER_DAY := 2
## Which story flag opens each kind of offer.
const KIND_FLAGS := {"odd": "odd_jobs", "after_hours": "after_hours"}
## Who might bring you each odd job (Dante's people pay him, he pays you).
const GIVERS := {
	"odd_free_repair": ["dante", "reggie"],
	"odd_shady_boss": ["dante", "rob"],
	"odd_crazy": ["rob", "reggie", "dante"],
}
const AFTER_HOURS_GIVERS := ["rob", "dante"]


## Today's offers: {"day", "odd": [{job, from, taken}], "after_hours": [...]}.
static func today() -> Dictionary:
	var o: Dictionary = GameState.flags.get(FLAG, {})
	if int(o.get("day", -1)) != GameState.day:
		o = {"day": GameState.day}
	for kind in KIND_FLAGS:
		if not o.has(kind) and GameState.has_flag(KIND_FLAGS[kind]):
			o[kind] = _roll(kind)
	GameState.set_flag(FLAG, o)
	return o


static func offers(kind: String) -> Array:
	return today().get(kind, [])


static func is_open(kind: String) -> bool:
	return GameState.has_flag(KIND_FLAGS.get(kind, "never"))


## Take offer number i. Returns a short message for the player.
static func accept(kind: String, i: int) -> String:
	var list := offers(kind)
	if i < 0 or i >= list.size() or list[i].get("taken", false):
		return ""
	var offer: Dictionary = list[i]
	offer["taken"] = true
	var job: String = offer.job
	var from: String = offer.from
	GameState.save_game()
	if _send(job, from):
		return "%s's customer is on the way." % Cast.display_name(from)
	var pending: Array = GameState.flags.get(PENDING_FLAG, [])
	pending.append({"job": job, "from": from})
	GameState.set_flag(PENDING_FLAG, pending)
	GameState.save_game()
	return "Deal. The car comes to your shop next time you're there."


## Jobs taken away from the shop: send them in now (the office calls this at the shop).
static func dispatch_pending() -> void:
	var pending: Array = GameState.flags.get(PENDING_FLAG, [])
	if pending.is_empty() or _business() == null:
		return
	GameState.flags.erase(PENDING_FLAG)
	for p in pending:
		_send(String(p.job), String(p.from))


static func _send(job: String, from: String) -> bool:
	var business := _business()
	if business == null or not business.has_method("queue_customer"):
		return false
	business.queue_customer(job, {"from": from, "offer": true})
	return true


static func _business() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("shop_business") if tree else null


static func _roll(kind: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%d" % [kind, GameState.day])
	var pool: Array = []
	for id in Economy.JOBS:
		if Economy.JOBS[id].get("kind", "") == kind and Economy.job_unlocked(id):
			pool.append(id)
	# Shuffle with the day's own dice so the board is the same all day.
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = pool[i]
		pool[i] = pool[j]
		pool[j] = t
	var out: Array = []
	for id in pool.slice(0, PER_DAY):
		var givers: Array = GIVERS.get(id, AFTER_HOURS_GIVERS)
		out.append({"job": id, "from": givers[rng.randi_range(0, givers.size() - 1)], "taken": false})
	return out
