extends OfficeTab
## Sell parts from night runs (GameState.loot). At the office Rob's buyers take them for
## 85% of what they're worth; the parts guy at Lucky's pays full price (option "sell_rate").

var rate := PartRequests.OFFICE_RATE
var buyer := "Rob's buyers"


func _init() -> void:
	title = "Sell Parts"


func _ready() -> void:
	rate = float(menu.options.get("sell_rate", PartRequests.OFFICE_RATE))
	buyer = String(menu.options.get("buyer", "Rob's buyers"))
	subtitle = "%s pay %d%% of what a part is worth." % [buyer, roundi(rate * 100)]
	if rate < 1.0:
		subtitle += " Lucky's pays full price."
	super._ready()


func build() -> void:
	var groups := PartRequests.loot_groups()
	if groups.is_empty():
		note("Nothing to sell. Parts you pull on night runs show up here.")
		return
	for g in groups:
		_loot_card(g)


func _loot_card(g: Dictionary) -> void:
	var id := String(g.id)
	var best := int(g.best)
	var offer := roundi(best * rate)
	var lines: Array = ["Your best one is worth %s." % money(best)]
	if int(g.count) > 1:
		lines[0] = "You have %d. The best one is worth %s." % [int(g.count), money(best)]
	if GameState.has_flag("request:" + id):
		lines.append(["Someone asked for this. See the Job Board.", OfficeTab.WARN])
	var row := card()
	text_block(row, String(g.name), lines)
	action(row, "Sell\n" + money(offer), "Sell_" + id, OfficeTab.GREEN, 170).pressed.connect(_sell.bind(id))


func _sell(id: String) -> void:
	var got := PartRequests.sell(id, rate)
	if got <= 0:
		return
	menu.tell("Sold the %s for %s." % [PartRequests.part_name(id), money(got)])
	changed("sold:" + id)
