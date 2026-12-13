extends OfficeTab
## Set what you charge for tires. Shows what you pay, what customers think is fair,
## your profit per tire, and how customers will take your price.

const ITEMS := ["tire_new", "tire_used"]
const STEP := 5


func _init() -> void:
	title = "Prices"
	subtitle = "What you charge for a tire. Customers compare it to a fair price."


func build() -> void:
	for id in ITEMS:
		_price_card(id)
	note("Labor for repairs is quoted car by car when a customer comes in.")


func _price_card(id: String) -> void:
	var p: Dictionary = Economy.PARTS[id]
	var price := GameState.price_of(id)
	var fair := Economy.fair_price(id)
	var profit := price - int(p.cost)
	var verdict := _verdict(price, fair)
	var row := card()
	text_block(row, String(p.name), [
		"You pay %s   Fair price %s" % [money(int(p.cost)), money(fair)],
		["Profit per tire: %s" % money(profit), OfficeTab.GOOD if profit > 0 else OfficeTab.BAD],
		[verdict[0], verdict[1]],
	])
	action(row, "-", "Price_%s_down" % id, UIStyle.CREAM, UIStyle.TAP).pressed.connect(_nudge.bind(id, -STEP))
	var shown := UIStyle.label(money(price), 38, verdict[1])
	shown.name = "Price_%s" % id
	shown.custom_minimum_size = Vector2(120, 0)
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(shown)
	action(row, "+", "Price_%s_up" % id, UIStyle.CREAM, UIStyle.TAP).pressed.connect(_nudge.bind(id, STEP))
	var reset := action(row, "Fair", "Price_%s_fair" % id, Color("2b3d63"), 110)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		reset.add_theme_color_override(k, UIStyle.CREAM)
	reset.pressed.connect(_set_price.bind(id, fair))


## How customers will feel about a price, and its color.
static func _verdict(price: int, fair: int) -> Array:
	var r := float(price) / maxf(1.0, fair)
	if r < 0.85:
		return ["Cheap. Customers love it.", OfficeTab.GOOD]
	if r <= 1.1:
		return ["Fair. Most customers say yes.", UIStyle.CREAM]
	if r <= 1.3:
		return ["Pricey. Some customers will walk.", OfficeTab.WARN]
	return ["Too high. Most customers will walk.", OfficeTab.BAD]


func _nudge(id: String, by: int) -> void:
	_set_price(id, GameState.price_of(id) + by)


func _set_price(id: String, dollars: int) -> void:
	GameState.set_price(id, maxi(STEP, dollars))
	GameState.save_game()
	changed("price:" + id)
