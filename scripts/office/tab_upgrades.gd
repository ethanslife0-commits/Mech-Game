extends OfficeTab
## Shop upgrades (Economy.UPGRADES): what each does, what it costs, and Buy.
## Big purchases take two taps (Buy, then Confirm) so a stray thumb can't spend $1,800.

## What each upgrade does for you, in plain words.
const WHAT_IT_DOES := {
	"lift": "Raises cars so you can get underneath. You pick the bay; it faces the garage door.",
	"lights": "Lights up the garage. Nobody trusts a mechanic who works in the dark.",
	"door": "Fixes Bay 1's roll-up door so you can open the shop for business.",
	"tire_machine": "Mounts and balances tires in minutes instead of an hour. Place it anywhere in the garage.",
	"floor_paint": "A fresh coat on the garage floor. Pick any color once it's done.",
	"lot_lines": "Painted parking spaces out front, a stop bar at each bay and stalls at the back.",
}

var _armed := ""
var _arm_token := 0


func _init() -> void:
	title = "Upgrades"
	subtitle = "Fix the place up. Lift, lights and door get you open."


func build() -> void:
	for id in Economy.UPGRADES:
		_upgrade_card(id)
	if Economy.upgrade_owned("floor_paint"):
		_floor_color_card()
	section("Equipment", "Buy it, then place it in the garage. Shelves show off your stock.")
	for id in Placeables.EQUIPMENT:
		_equipment_card(id)
	if not Placeables.all().is_empty():
		var row := card()
		text_block(row, "Rearrange", ["Pick things up in the garage and move or turn them."])
		action(row, "Move things", "Move_things", UIStyle.NAVY.lightened(0.25), 190).pressed.connect(
			func() -> void: _office().rearrange())


func _equipment_card(id: String) -> void:
	var it: Dictionary = Placeables.ITEMS[id]
	var have := 0
	for uid in Placeables.all():
		if Placeables.all()[uid].id == id:
			have += 1
	var lines: Array = [String(it.about)]
	if have > 0:
		lines.append(["You have %d." % have, OfficeTab.MUTED])
	var row := card()
	text_block(row, String(it.name), lines)
	var cost := int(it.cost)
	if GameState.money < cost:
		blocked(row, money(cost), "Buy_" + id, "You need %s more." % money(cost - GameState.money), 190)
	else:
		action(row, money(cost), "Buy_" + id, UIStyle.ORANGE, 190).pressed.connect(
			func() -> void: _office().buy_equipment(id))


func _office() -> Office:
	return get_tree().get_first_node_in_group("office") as Office


func _upgrade_card(id: String) -> void:
	var u: Dictionary = Economy.UPGRADES[id]
	var owned := Economy.upgrade_owned(id)
	var missing := _missing_needs(u)
	var lines: Array = [String(WHAT_IT_DOES.get(id, ""))]
	var unlocks := _unlocked_jobs(id)
	if unlocks != "":
		lines.append(["Unlocks: " + unlocks, OfficeTab.GOOD if not owned else OfficeTab.MUTED])
	if not missing.is_empty() and not owned:
		lines.append(["Needs: " + ", ".join(missing), OfficeTab.WARN])
	var row := card(owned)
	text_block(row, String(u.name), lines)
	var cost := int(u.cost)
	var id_name := "Buy_" + id
	if owned:
		var done := UIStyle.label("Owned", 30, OfficeTab.GOOD)
		done.name = id_name
		done.custom_minimum_size = Vector2(190, 0)
		done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(done)
	elif not missing.is_empty():
		blocked(row, "Locked", id_name, "Get the %s first." % missing[0], 190)
	elif GameState.money < cost:
		blocked(row, money(cost), id_name,
			"You need %s more for the %s." % [money(cost - GameState.money), u.name], 190)
	elif _armed == id:
		var b := action(row, "Confirm\n" + money(cost), id_name, OfficeTab.GREEN, 190)
		b.add_theme_font_size_override("font_size", 26)
		b.pressed.connect(_buy.bind(id))
	else:
		var b := action(row, money(cost), id_name, UIStyle.ORANGE, 190)
		b.pressed.connect(_arm.bind(id))


func _arm(id: String) -> void:
	_armed = id
	_arm_token += 1
	var mine := _arm_token
	rebuild()
	menu.tell("Tap again to buy the %s." % Economy.UPGRADES[id].name)
	await get_tree().create_timer(3.0).timeout
	if mine == _arm_token and _armed == id and is_inside_tree():
		_armed = ""
		rebuild()


func _buy(id: String) -> void:
	_armed = ""
	var u: Dictionary = Economy.UPGRADES[id]
	if Economy.upgrade_owned(id) or not GameState.spend(int(u.cost), "upgrade " + id):
		rebuild()
		return
	GameState.set_flag("upgrade:" + id)
	GameState.save_game()
	Audio.play("success", -4.0, 0.0)
	changed("upgrade:" + id)
	EventBus.upgrade_bought.emit(id)


func _missing_needs(u: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for f in u.get("needs", []):
		if not GameState.has_flag(String(f)):
			var up := String(f).trim_prefix("upgrade:")
			out.append(String(Economy.UPGRADES.get(up, {}).get("name", up.capitalize())))
	return out


## Job names that this upgrade opens up (from Economy.JOBS).
func _unlocked_jobs(id: String) -> String:
	var names: Array[String] = []
	for j in Economy.JOBS:
		if Economy.JOBS[j].get("unlock", "") == "upgrade:" + id:
			names.append(String(Economy.JOBS[j].name))
	return ", ".join(names)


## Pick the garage floor color (free once the paint is bought).
func _floor_color_card() -> void:
	var row := card()
	text_block(row, "Floor color", ["Now: " + String(ShopPaint.COLORS[ShopPaint.floor_color_id()][0])])
	for id in ShopPaint.COLORS:
		action(row, String(ShopPaint.COLORS[id][0]), "Floor_" + String(id), UIStyle.NAVY.lightened(0.25), 120).pressed.connect(
			_set_floor.bind(String(id)))


func _set_floor(id: String) -> void:
	GameState.flags["floor_color"] = id
	GameState.save_game()
	var paint := get_tree().get_first_node_in_group("shop_paint") as ShopPaint
	if paint:
		paint.refresh()
	rebuild()
