class_name Office
extends Node
## The shop's management side, added by the game at Reggie's (node "Office", group "office").
## Owns the office desk (tap it for the office menu), the upgrade props on the map (lift,
## lights, tire machine, parts shelves), daily wages, and Scene 10's inventory tutorial.
##
## For other systems:
##   open_menu(tab)                    open the office menu (tab: "upgrades", "parts", "prices",
##                                     "jobs", "sell", "staff"; "" = first)
##   set_lift_raised(on)               raise/lower the Bay 1 lift (ShopBusiness, when a car is on it)
##   await run_inventory_tutorial(d)   Scene 10: walks the player through ordering parts and prices

signal menu_opened(menu: OfficeMenu)
signal menu_closed

## Where the parts shelves stand: name, kind, look, parts, how many fill it, feet position.
const SHELVES := [
	["ShelfTiresNew", "side", "tires", ["tire_new"], 8, Vector2(226, 440)],
	["ShelfTiresUsed", "side", "tires", ["tire_used"], 8, Vector2(226, 600)],
	["ShelfBoxes", "back", "boxes", ["plug_kit", "patch_kit", "wiper_blades", "belt", "brake_pads", "battery",
		"alternator", "windshield_resin", "exhaust_pipe", "neon_kit", "tint_film", "loud_muffler", "blank_plate"],
		20, Vector2(490, 228)],
	["ShelfOil", "back", "oil", ["oil", "oil_filter", "washer_fluid", "coolant", "air_filter"], 20, Vector2(630, 228)],
]
## Where the camera looks when an upgrade is installed.
const REVEAL_AT := {
	"lift": Vector2(345, 470),
	"lights": Vector2(480, 420),
	"door": Vector2(347, 600),
	"tire_machine": Vector2(700, 300),
}

var game: Node
var desk: OfficeDesk
var lift: Lift
var lights: ShopLights
var tire_machine: TireMachine
var shelves: Array[PartsShelf] = []
var menu: OfficeMenu
## True while Scene 10's tutorial runs (the desk works before the office is "open").
var tutorial_running := false


func _ready() -> void:
	add_to_group("office")


func setup(g: Node) -> void:
	game = g
	var level: Node = g.level
	var actors := level.get_node("Actors") as Node2D
	# The dark garage floor sits just under the characters.
	lights = ShopLights.new()
	level.add_child(lights)
	level.move_child(lights, actors.get_index())

	desk = OfficeDesk.new()
	desk.name = "OfficeDesk"
	desk.opened.connect(func() -> void: open_menu())
	actors.add_child(desk)
	lift = Lift.new()
	lift.name = "Lift"
	actors.add_child(lift)
	tire_machine = TireMachine.new()
	tire_machine.name = "TireMachine"
	actors.add_child(tire_machine)
	for s in SHELVES:
		var shelf := PartsShelf.new(s[1], s[2], s[3], s[4])
		shelf.name = s[0]
		shelf.position = s[5]
		actors.add_child(shelf)
		shelves.append(shelf)
	refresh_desk()

	EventBus.upgrade_bought.connect(_on_upgrade_bought)
	Clock.day_started.connect(func(_day: int) -> void: _settle_wages())
	Story.step_changed.connect(func(_step: String) -> void: _refresh_props())
	# After the game finishes starting up: wages owed while you were away, and cars for
	# jobs you took somewhere else.
	_after_start.call_deferred()


func _after_start() -> void:
	JobOffers.dispatch_pending()
	_settle_wages()


# ================================================================ menu
func open_menu(tab := "") -> OfficeMenu:
	if is_instance_valid(menu):
		if tab != "":
			menu.show_tab(tab)
		return menu
	menu = OfficeMenu.new("Office", OfficeMenu.OFFICE_TABS)
	menu.director = game.director
	OfficeMenu.attach(game.ui, menu, game.hud)
	if tab != "":
		menu.show_tab(tab)
	menu.closed.connect(func() -> void: menu_closed.emit())
	menu_opened.emit(menu)
	return menu


func is_menu_open() -> bool:
	return is_instance_valid(menu) and menu.is_inside_tree()


## The desk works once the office has been introduced (Scene 10) or the shop is open.
func refresh_desk() -> void:
	desk.enabled = tutorial_running or GameState.has_flag("office_open") \
		or GameState.has_flag("open_for_business")


# ================================================================ lift (for ShopBusiness)
func set_lift_raised(on: bool) -> void:
	lift.set_lift_raised(on)


func is_lift_raised() -> bool:
	return lift.is_raised()


# ================================================================ tutorial
func run_inventory_tutorial(d: Director) -> void:
	await InventoryTutorial.new(self).run(d)


# ================================================================ upgrades
func _on_upgrade_bought(id: String) -> void:
	if is_menu_open():
		menu.close(true)
	match id:
		"lights":
			await _reveal(id, lights.switch_on)
		"lift":
			await _reveal(id, _show_new_lift)
		"door":
			await _reveal(id, _show_new_door)
		"tire_machine":
			await _reveal(id, tire_machine.install)
		_:
			_refresh_props()
	_toast("%s installed!" % Economy.UPGRADES.get(id, {}).get("name", id.capitalize()))


## Pan the camera over to the new thing, play its moment, and come back.
func _reveal(id: String, moment: Callable) -> void:
	var d: Director = game.director
	var can_pan := d != null and not d.is_running()
	GameState.lock_input("office_reveal")
	var player := game.level_node("Actors/Player") as Node2D
	if can_pan:
		await d.cam(REVEAL_AT.get(id, Vector2(500, 420)), 2.0, 0.7)
	await moment.call()
	if can_pan:
		await get_tree().create_timer(0.9).timeout
		if player:
			await d.cam(player.global_position + Vector2(0, -30), 2.0, 0.6)
		d.cam_release(2.0)
	GameState.unlock_input("office_reveal")


func _show_new_lift() -> void:
	lift.refresh()
	lift.scale = Vector2(1, 0)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lift, "scale", Vector2.ONE, 0.4)
	await tw.finished
	# Show it working: up, then back down.
	lift.set_lift_raised(true)
	await get_tree().create_timer(1.8).timeout
	lift.set_lift_raised(false)


func _show_new_door() -> void:
	var dressing: Node = game.level_node("Dressing")
	if dressing and dressing.has_method("refresh_bay1"):
		dressing.refresh_bay1()
	Audio.play("garage_door", -2.0, 0.0)
	await get_tree().create_timer(1.2).timeout


func _refresh_props() -> void:
	lights.refresh()
	lift.refresh()
	tire_machine.refresh()
	for s in shelves:
		s.refresh()
	refresh_desk()


# ================================================================ wages
func _settle_wages() -> void:
	var notes := Payroll.settle()
	if not notes.is_empty():
		_toast(" ".join(notes), 3.5)


func _toast(text: String, seconds := 2.6) -> void:
	if game and game.director:
		game.director.toast(text, seconds)
