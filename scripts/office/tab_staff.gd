extends OfficeTab
## Hire help (the apprentice, once the story allows it with flag "can_hire").
## Wages come out every morning (see Payroll). Letting someone go takes two taps.

var _confirm_fire := false


func _init() -> void:
	title = "Staff"
	subtitle = "Wages are paid every morning when the shop opens."


func build() -> void:
	if not GameState.has_flag("can_hire"):
		note("Nobody's asking for work yet. Get the shop busy and word will get around.")
		return
	var hired := Payroll.has_employee("apprentice")
	var row := card()
	var face := Portrait.new()
	face.custom_minimum_size = Vector2(84, 84)
	face.zoom = 2.6
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(face)
	face.show_look(Cast.look("apprentice"))
	var lines: Array = [
		"Eager, a little clumsy. Helps out on jobs in the bay.",
		["Wage: %s a day" % money(Economy.APPRENTICE_WAGE), OfficeTab.WARN],
	]
	if hired:
		lines.append(["On your team.", OfficeTab.GOOD])
	text_block(row, Cast.display_name("apprentice"), lines)
	if not hired:
		action(row, "Hire", "Hire_apprentice", OfficeTab.GREEN, 170).pressed.connect(_hire)
	elif _confirm_fire:
		action(row, "Sure?", "Fire_apprentice", UIStyle.RED, 170).pressed.connect(_fire)
	else:
		action(row, "Let go", "Fire_apprentice", UIStyle.CREAM, 170).pressed.connect(_arm_fire)
	if hired:
		note("Wages tomorrow morning: %s. If you can't pay, they quit." % money(Payroll.daily_total()))


func _hire() -> void:
	Payroll.hire_apprentice()
	Audio.play("success", -4.0, 0.0)
	menu.toast("Hired the %s. First wage is due tomorrow morning." % Cast.display_name("apprentice").to_lower())
	changed("hired:apprentice")


func _arm_fire() -> void:
	_confirm_fire = true
	rebuild()
	await get_tree().create_timer(3.0).timeout
	if is_inside_tree() and _confirm_fire:
		_confirm_fire = false
		rebuild()


func _fire() -> void:
	_confirm_fire = false
	Payroll.let_go("apprentice")
	menu.tell("You let the %s go." % Cast.display_name("apprentice").to_lower())
	changed("fired:apprentice")
