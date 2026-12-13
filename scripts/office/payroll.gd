class_name Payroll
extends RefCounted
## Hired help and their wages. Wages come out every morning at opening time. If you can't
## pay, they walk. The last day paid is saved so a skipped morning (sleeping at home,
## being at Lucky's) is still paid the next time the office or Lucky's checks.

const LAST_PAID_FLAG := "payroll:last_day"


static func has_employee(id: String) -> bool:
	for e in GameState.employees:
		if e.get("id", "") == id:
			return true
	return false


static func hire_apprentice() -> void:
	if has_employee("apprentice"):
		return
	GameState.employees.append({"id": "apprentice", "role": "apprentice",
		"name": Cast.display_name("apprentice"), "wage": Economy.APPRENTICE_WAGE})
	# The first wage is due tomorrow morning.
	GameState.set_flag(LAST_PAID_FLAG, GameState.day)
	GameState.save_game()


static func let_go(id: String) -> void:
	for i in range(GameState.employees.size() - 1, -1, -1):
		if GameState.employees[i].get("id", "") == id:
			GameState.employees.remove_at(i)
	GameState.save_game()


static func daily_total() -> int:
	var total := 0
	for e in GameState.employees:
		total += int(e.get("wage", 0))
	return total


## Pay every morning that hasn't been paid yet. Returns a note per payment for the player.
static func settle() -> Array[String]:
	var notes: Array[String] = []
	# Today's wage is only due once the shop opens.
	var due_day := GameState.day if Clock.hour() >= Clock.OPEN_HOUR else GameState.day - 1
	var last := int(GameState.flags.get(LAST_PAID_FLAG, due_day))
	if GameState.employees.is_empty():
		GameState.set_flag(LAST_PAID_FLAG, due_day)
		return notes
	for day in range(last + 1, due_day + 1):
		for e in GameState.employees.duplicate():
			var wage := int(e.get("wage", 0))
			if GameState.spend(wage, "wages"):
				notes.append("Paid %s $%d in wages." % [e.get("name", "staff"), wage])
			else:
				let_go(String(e.get("id", "")))
				notes.append("You couldn't make payroll. %s quit." % e.get("name", "Your worker"))
	GameState.set_flag(LAST_PAID_FLAG, due_day)
	return notes
