class_name QuoteUI
extends Control
## The quote screen: what the job is, what the parts cost you, and the price you'll ask,
## set with big - / + buttons (hold to repeat) or quick "labor" presets. "Offer" sends it.
## After a few quotes (or in the tutorial) it also shows what's fair, as a hint.
##   var ui := QuoteUI.new(visit, {"show_fair": true, "can_decline": false})
##   parent.add_child(ui); var price: int = await ui.done   # -1 = turned the job down

signal done(price: int)

const PANEL_WIDTH := 800.0
const MAX_PRICE := 9999
## Quotes it takes before the "Fair: about $X" hint shows up.
const QUOTES_BEFORE_HINT := 3

var visit: CustomerVisit
var price := 0
var show_fair := false
var can_decline := true
## Warn about parts that aren't on the shelf (the tutorial hands you a kit, so it doesn't).
var stock_warning := true
var hint_text := ""

var _small := 5
var _big := 20
var _panel: PanelContainer
var _price_label: Label
var _profit_label: Label
var _offer: Button
var _hint: Label
var _repeat: Timer
var _repeat_step := 0
var _closed := false


func _init(v: CustomerVisit = null, opts := {}) -> void:
	visit = v
	show_fair = bool(opts.get("show_fair", GameState.stat("quotes_given") >= QUOTES_BEFORE_HINT))
	can_decline = bool(opts.get("can_decline", true))
	stock_warning = bool(opts.get("stock_warning", true))
	hint_text = String(opts.get("hint", ""))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIStyle.theme()
	var fair := visit.fair_price()
	if fair < 100:
		_small = 5
		_big = 20
	elif fair < 300:
		_small = 10
		_big = 50
	else:
		_small = 25
		_big = 100
	price = _starting_price()

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	# Leave the top band free so the money panel and the pause button still show.
	var area := MarginContainer.new()
	area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	area.add_theme_constant_override("margin_top", 126)
	area.add_theme_constant_override("margin_bottom", 6)
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(area)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	area.add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	var pbox := UIStyle.box(Color(0.08, 0.1, 0.17, 0.97), 24, 4, 0)
	pbox.content_margin_left = 28
	pbox.content_margin_right = 28
	pbox.content_margin_top = 12
	pbox.content_margin_bottom = 14
	_panel.add_theme_stylebox_override("panel", pbox)
	center.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_panel.add_child(col)

	_build_header(col)
	_build_price_row(col)
	_build_info_row(col)
	_build_presets(col)
	_build_buttons(col)

	_repeat = Timer.new()
	_repeat.wait_time = 0.12
	_repeat.timeout.connect(func(): _change(_repeat_step))
	add_child(_repeat)
	_refresh()
	Audio.play("ui_open", -6.0, 0.0)
	_panel.pivot_offset = Vector2(PANEL_WIDTH / 2.0, 260)
	_panel.scale = Vector2(0.92, 0.92)
	_panel.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.12)


## Where the price starts: what you charged last time, or the parts plus a middle labor preset.
func _starting_price() -> int:
	if GameState.prices.has(_price_key()):
		return int(GameState.prices[_price_key()])
	return _base() + _labor_presets()[1]


## The job's price is remembered under its id (the tire sale under its own key).
func _price_key() -> String:
	return "tire_sale" if visit.tire_sale else visit.job_id


## Price before labor: your shelf price for tires being sold, or what the parts cost you.
func _base() -> int:
	return visit.shelf_total() if visit.tire_sale else visit.parts_cost()


func _labor_presets() -> Array:
	if visit.tire_sale:
		return [40, 80, 120]
	match visit.kind():
		"engine":
			return [40, 90, 150]
		"odd", "after_hours":
			return [100, 250, 450]
	return [10, 25, 40]


# ================================================================ building
func _build_header(col: VBoxContainer) -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	col.add_child(top)
	var title := UIStyle.label(visit.job_name(), 36, UIStyle.ORANGE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var time := UIStyle.label("Takes " + BizLines.duration(visit.minutes()), 26, Color("c9d3e6"))
	time.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(time)

	var parts := UIStyle.label(_parts_text(), 26)
	parts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(parts)
	var missing := visit.missing_parts()
	if stock_warning and not missing.is_empty():
		var names: Array[String] = []
		for k in missing:
			names.append("%s x%d" % [Economy.PARTS[k].name, missing[k]])
		var warn := UIStyle.label("Out of stock: %s (order at the office desk)" % ", ".join(names), 24, Color("ff8a7a"))
		warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(warn)


func _parts_text() -> String:
	if visit.tire_sale:
		return "%d x New Tire at your shelf price (%s each) = %s, plus putting them on." % [
			visit.count, BizLines.money(GameState.price_of("tire_new")), BizLines.money(visit.shelf_total())]
	var p := visit.parts()
	if p.is_empty():
		return "No parts needed. It's all labor."
	var names: Array[String] = []
	for k in p:
		names.append(String(Economy.PARTS[k].name) + ("" if int(p[k]) == 1 else " x%d" % p[k]))
	return "Parts: %s (they cost you %s)" % [", ".join(names), BizLines.money(visit.parts_cost())]


func _build_price_row(col: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	row.add_child(_step_button(-_big))
	row.add_child(_step_button(-_small))
	_price_label = UIStyle.label("", 66, Color.WHITE)
	_price_label.custom_minimum_size = Vector2(230, 0)
	_price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_price_label.add_theme_constant_override("outline_size", 12)
	row.add_child(_price_label)
	row.add_child(_step_button(_small))
	row.add_child(_step_button(_big))


func _step_button(step: int) -> Button:
	var b := UIStyle.button(("+$%d" if step > 0 else "-$%d") % absi(step), UIStyle.CREAM if absi(step) == _big else UIStyle.ORANGE, 28)
	b.custom_minimum_size = Vector2(104, UIStyle.TAP)
	b.name = "Step%+d" % step
	# Tap = one step. Hold = keeps going, a bit faster, like a real number dial.
	b.button_down.connect(func():
		_change(step)
		_repeat_step = step
		_repeat.start(0.4))
	b.button_up.connect(func(): _repeat.stop())
	return b


func _build_info_row(col: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 40)
	col.add_child(row)
	_profit_label = UIStyle.label("", 28)
	row.add_child(_profit_label)
	if show_fair:
		var fair := UIStyle.label("Fair: about %s" % BizLines.money(visit.fair_price()), 28, Color("f1c40f"))
		fair.name = "FairHint"
		row.add_child(fair)
	_hint = UIStyle.label(hint_text, 24, Color("ffb36b"))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.visible = hint_text != ""
	col.add_child(_hint)


func _build_presets(col: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	var lab := UIStyle.label("Labor:", 26, Color("c9d3e6"))
	row.add_child(lab)
	for labor in _labor_presets():
		var b := UIStyle.button("+" + BizLines.money(labor), Color("6aa8e8"), 28)
		b.custom_minimum_size = Vector2(118, UIStyle.TAP)
		b.name = "Labor%d" % labor
		b.pressed.connect(_set_price.bind(_base() + int(labor)))
		row.add_child(b)
	if GameState.prices.has(_price_key()):
		var last := int(GameState.prices[_price_key()])
		var lb := UIStyle.button("Last time " + BizLines.money(last), UIStyle.CREAM, 26)
		lb.custom_minimum_size = Vector2(0, UIStyle.TAP)
		lb.pressed.connect(_set_price.bind(last))
		row.add_child(lb)


func _build_buttons(col: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	col.add_child(row)
	if can_decline:
		var no := UIStyle.button("Turn it down", UIStyle.CREAM, 30)
		no.name = "Decline"
		no.custom_minimum_size = Vector2(240, UIStyle.TAP)
		no.set_meta("click_sound", "ui_back")
		no.pressed.connect(_finish.bind(-1))
		row.add_child(no)
	_offer = UIStyle.button("", Color("2ecc71"), 38)
	_offer.name = "Offer"
	_offer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_offer.pressed.connect(func(): _finish(price))
	row.add_child(_offer)


# ================================================================ price
func _change(step: int) -> void:
	_set_price(price + step)
	if not _repeat.is_stopped():
		_repeat.wait_time = maxf(0.06, _repeat.wait_time * 0.9)


func _set_price(p: int) -> void:
	var before := price
	price = clampi(p, 0, MAX_PRICE)
	if price != before:
		Audio.play("blip", -12.0, 0.1)
		_price_label.pivot_offset = _price_label.size / 2.0
		_price_label.scale = Vector2(1.12, 1.12)
		create_tween().tween_property(_price_label, "scale", Vector2.ONE, 0.12)
	_refresh()


func _refresh() -> void:
	_price_label.text = BizLines.money(price)
	var profit := price - visit.parts_cost()
	if profit >= 0:
		_profit_label.text = "You make %s" % BizLines.money(profit)
		_profit_label.add_theme_color_override("font_color", Color("7ee081"))
	else:
		_profit_label.text = "You lose %s" % BizLines.money(-profit)
		_profit_label.add_theme_color_override("font_color", Color("ff8a7a"))
	_offer.text = "Offer %s" % BizLines.money(price)


## Show a tip under the price (the tutorial's "too high, try lower").
func set_hint(text: String) -> void:
	_hint.text = text
	_hint.visible = text != ""


func _finish(p: int) -> void:
	if _closed:
		return
	_closed = true
	_repeat.stop()
	done.emit(p)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.12)
	tw.tween_callback(queue_free)


## Tests: press the button you'd press.
func press(button_name: String) -> void:
	var b := find_child(button_name, true, false) as Button
	if b:
		b.button_down.emit()
		b.button_up.emit()
		b.pressed.emit()
