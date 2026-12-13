class_name InventoryTutorial
extends RefCounted
## Scene 10's inventory tutorial (UI hints only, no story lines): tap the desk, open
## Order Parts, buy oil, oil filters and a few tires, set a tire price, close the office.
## Each step points at the exact button. A step you can't afford is skipped, so nobody gets
## stuck. Sets flag "office_open" at the end (the desk works from then on).

var office: Office
var _priced := false


func _init(o: Office) -> void:
	office = o


func run(d: Director) -> void:
	# Scene 10 hands the player control (release_input) before calling this and takes it back after.
	d.interactive()
	office.tutorial_running = true
	office.refresh_desk()
	var m := office.menu if office.is_menu_open() else null
	if m == null:
		office.desk.set_highlight(true)
		d.show_hint("Tap your desk in the office. That's where you run the shop.")
		m = await office.menu_opened
		office.desk.set_highlight(false)
		d.hide_hint()
	m.set_closable(false)
	m.acted.connect(_on_acted)

	await _step(m, "", "Tap Order Parts. That's where you buy stock.", "Tab_parts",
		func() -> bool: return m.current_id == "parts")
	await _step(m, "parts", "Every oil change uses a bottle of oil. Buy some Motor Oil.", "Buy_oil_5",
		_has_or_broke.bind(["oil"], 1, "oil"))
	await _step(m, "parts", "And an oil filter for each oil change.", "Buy_oil_filter_5",
		_has_or_broke.bind(["oil_filter"], 1, "oil_filter"))
	await _step(m, "parts", "Grab a few tires too. Used ones are cheaper.", "Buy_tire_used_5",
		_has_or_broke.bind(["tire_new", "tire_used"], 2, "tire_used"))
	await _step(m, "", "Now tap Prices.", "Tab_prices",
		func() -> bool: return m.current_id == "prices")
	await _step(m, "prices", "Tap + or - to set what you charge for a used tire.", "Price_tire_used_up",
		func() -> bool: return _priced)
	m.set_closable(true)
	m.coach("All set. Tap X to close the office.", "Close")
	await m.closed

	GameState.set_flag("office_open")
	GameState.save_game()
	office.tutorial_running = false
	office.refresh_desk()
	d.toast("Order parts and change prices at the desk any time.", 3.0)


## Coach one step until done() is true. If the step's page isn't showing, point at its tab first.
func _step(m: OfficeMenu, page: String, text: String, target: String, done: Callable) -> void:
	var shown := ""
	while not done.call():
		var want := text
		var at := target
		if page != "" and m.current_id != page:
			want = "Tap %s." % OfficeMenu.PAGES[page][0]
			at = "Tab_" + page
		if want + at != shown:
			m.coach(want, at)
			shown = want + at
		await m.get_tree().process_frame
	m.coach("")


## Done once you have enough of these parts, or can't afford even one more.
func _has_or_broke(ids: Array, need: int, cheapest: String) -> bool:
	var have := 0
	for id in ids:
		have += GameState.stock_of(id)
	return have >= need or GameState.money < int(Economy.PARTS[cheapest].cost)


func _on_acted(what: String) -> void:
	if what.begins_with("price:"):
		_priced = true
