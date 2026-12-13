extends OfficeTab
## Order shop stock (Economy.PARTS). Only parts for jobs you can do (or are about to,
## when the shop opens), plus tires, so the list stays short and useful.

const AMOUNTS := [1, 5]
## Always worth having: tires sell on their own.
const ALWAYS := ["tire_new", "tire_used"]


func _init() -> void:
	title = "Order Parts"
	subtitle = "Stock up before customers come in. Parts go on your shelves."


func build() -> void:
	for id in parts_to_show():
		_part_card(id)


## Tires first, then parts in the order jobs are listed.
static func parts_to_show() -> Array[String]:
	var out: Array[String] = []
	for id in ALWAYS:
		out.append(id)
	for j in Economy.JOBS:
		if not _relevant(j):
			continue
		for p in Economy.JOBS[j].get("parts", {}):
			if not out.has(p):
				out.append(p)
	return out


## A job counts once it's unlocked, or if it opens with the shop (so you can stock up first).
static func _relevant(job_id: String) -> bool:
	var u: String = Economy.JOBS[job_id].get("unlock", "")
	return Economy.job_unlocked(job_id) or u == "open_for_business"


func _part_card(id: String) -> void:
	var p: Dictionary = Economy.PARTS[id]
	var cost := int(p.cost)
	var have := GameState.stock_of(id)
	var row := card()
	var used := _used_for(id)
	text_block(row, String(p.name), [
		["%s each   In stock: %d" % [money(cost), have], OfficeTab.GOOD if have > 0 else OfficeTab.MUTED],
		used,
	])
	for n in AMOUNTS:
		var label := "x%d  %s" % [n, money(cost * n)]
		var id_name := "Buy_%s_%d" % [id, n]
		if GameState.money < cost * n:
			blocked(row, label, id_name, "Not enough cash for %d." % n, 180)
		else:
			action(row, label, id_name, UIStyle.ORANGE, 180).pressed.connect(_buy.bind(id, n))


func _buy(id: String, n: int) -> void:
	var cost := int(Economy.PARTS[id].cost) * n
	if not GameState.spend(cost, "stock " + id):
		return
	GameState.add_stock(id, n)
	GameState.save_game()
	Audio.play("tire_drop" if id.begins_with("tire") else "got_item", -8.0, 0.05)
	menu.tell("Bought %d x %s. You have %d." % [n, Economy.PARTS[id].name, GameState.stock_of(id)])
	changed("parts:" + id)


func _used_for(id: String) -> String:
	if id.begins_with("tire"):
		return "Sold to customers, and for tire jobs."
	var names: Array[String] = []
	for j in Economy.JOBS:
		if _relevant(j) and Economy.JOBS[j].get("parts", {}).has(id):
			names.append(String(Economy.JOBS[j].name))
	return "For: " + ", ".join(names) if not names.is_empty() else ""
