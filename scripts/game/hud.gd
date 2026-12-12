class_name GameHUD
extends PanelContainer
## The top-left status panel: money, day and time, respect, and heat (heat shows
## once Dante has explained it). Updates from EventBus and Clock signals.

var _money: Label
var _time: Label
var _respect: Label
var _heat_row: HBoxContainer
var _heat_bar: ProgressBar
var _money_tween: Tween
var _shown_money := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UIStyle.box(UIStyle.PANEL, 16, 3, 0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	v.add_child(top)
	_money = UIStyle.label("$0", 32, Color("7ee081"))
	top.add_child(_money)
	_time = UIStyle.label("", 26)
	top.add_child(_time)
	_respect = UIStyle.label("", 24, Color("f1c40f"))
	v.add_child(_respect)
	_heat_row = HBoxContainer.new()
	_heat_row.add_theme_constant_override("separation", 10)
	var hl := UIStyle.label("Heat", 24, Color("ff7a59"))
	_heat_row.add_child(hl)
	_heat_bar = ProgressBar.new()
	_heat_bar.max_value = 100
	_heat_bar.show_percentage = false
	_heat_bar.custom_minimum_size = Vector2(170, 20)
	_heat_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := UIStyle.box(Color("e74c3c"), 8, 2, 0)
	var bg := UIStyle.box(Color(0, 0, 0, 0.4), 8, 2, 0)
	_heat_bar.add_theme_stylebox_override("fill", fill)
	_heat_bar.add_theme_stylebox_override("background", bg)
	_heat_row.add_child(_heat_bar)
	v.add_child(_heat_row)
	EventBus.money_changed.connect(_on_money)
	EventBus.respect_changed.connect(func(_t): _refresh())
	EventBus.heat_changed.connect(func(_t): _refresh())
	Clock.minute_changed.connect(func(_m): _refresh_time())
	_shown_money = GameState.money
	_refresh()


func _refresh() -> void:
	_money.text = "$%s" % _commas(_shown_money)
	_refresh_time()
	_respect.text = "Respect %d" % GameState.respect
	_respect.visible = GameState.has_flag("open_for_business")
	_heat_row.visible = GameState.has_flag("heat_on")
	_heat_bar.value = GameState.heat
	visible = GameState.has_flag("hud_on")


func _refresh_time() -> void:
	_time.text = "Day %d  %s" % [GameState.day, Clock.time_text()]
	_time.add_theme_color_override("font_color", Color("9fb8ff") if Clock.is_night() else UIStyle.CREAM)


## The money counts up or down so you notice it change.
func _on_money(total: int, delta: int) -> void:
	if _money_tween:
		_money_tween.kill()
	_money_tween = create_tween()
	_money_tween.tween_method(_set_shown, _shown_money, total, 0.6)
	if delta > 0:
		Audio.play("cash", -4.0, 0.03)
	_money.add_theme_color_override("font_color", Color("7ee081") if delta >= 0 else Color("ff8a7a"))


func _set_shown(v: int) -> void:
	_shown_money = v
	_money.text = "$%s" % _commas(v)


static func _commas(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out
