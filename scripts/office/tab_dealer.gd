extends OfficeTab
## The parts guy at Lucky's: used parts, cheap, no questions. What he has changes every
## day (saved in flags "luckys:dealer") and runs out. Bought parts go into shop stock.

const FLAG := "luckys:dealer"
## part id -> [price as a share of the supplier's cost, most he might have]
const GOODS := {
	"tire_used": [0.55, 6],
	"battery": [0.55, 2],
	"alternator": [0.55, 1],
	"belt": [0.5, 3],
	"brake_pads": [0.55, 2],
	"exhaust_pipe": [0.5, 1],
	"wiper_blades": [0.5, 4],
}


func _init() -> void:
	title = "Buy Parts"
	subtitle = "Used, cheap, no receipts. Goes straight into your shop stock."


static func price(id: String) -> int:
	return maxi(1, roundi(float(Economy.PARTS[id].cost) * float(GOODS[id][0])))


## Today's goods: part id -> how many he has left.
static func today() -> Dictionary:
	var d: Dictionary = GameState.flags.get(FLAG, {})
	if int(d.get("day", -1)) == GameState.day:
		return d.items
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("dealer:%d" % GameState.day)
	var items := {}
	for id in GOODS:
		var n := rng.randi_range(0, int(GOODS[id][1]))
		if id == "tire_used":
			n = maxi(2, n)   # he always has a few tires
		if n > 0:
			items[id] = n
	GameState.set_flag(FLAG, {"day": GameState.day, "items": items})
	return items


func build() -> void:
	var items := today()
	if items.is_empty():
		note("\"Cleaned out tonight. Come back tomorrow.\"")
		return
	for id in items:
		_goods_card(id, int(items[id]))


func _goods_card(id: String, left: int) -> void:
	var p: Dictionary = Economy.PARTS[id]
	var row := card()
	var part_name := String(p.name)
	text_block(row, part_name if part_name.begins_with("Used") else part_name + " (used)", [
		["%s each. Supplier price %s." % [money(price(id)), money(int(p.cost))], OfficeTab.GOOD],
		"He has %d. You have %d." % [left, GameState.stock_of(id)],
	])
	for n in ([1, left] if left > 1 else [1]):
		var label := ("x1  %s" if n == 1 else "All %d  %s") % ([money(price(id))] if n == 1 else [n, money(price(id) * n)])
		var id_name := "Deal_%s_%s" % [id, "1" if n == 1 else "all"]
		if GameState.money < price(id) * n:
			blocked(row, label, id_name, "Not enough cash.", 190)
		else:
			action(row, label, id_name, UIStyle.ORANGE, 190).pressed.connect(_buy.bind(id, n))


func _buy(id: String, n: int) -> void:
	var items := today()
	n = mini(n, int(items.get(id, 0)))
	if n <= 0 or not GameState.spend(price(id) * n, "dealer " + id):
		return
	items[id] = int(items[id]) - n
	if int(items[id]) <= 0:
		items.erase(id)
	GameState.add_stock(id, n)
	GameState.save_game()
	Audio.play("tire_drop" if id.begins_with("tire") else "got_item", -8.0, 0.05)
	menu.tell("Bought %d x %s." % [n, Economy.PARTS[id].name])
	changed("dealer:" + id)
