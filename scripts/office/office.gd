class_name Office
extends Node
## The shop's management side, added by the game at Reggie's (node "Office", group "office").
## Owns the office desk (tap it for the office menu), the equipment you've placed in the garage
## (lift, tire machine, shelves: see Placeables and BuildMode), the shop lights, daily wages,
## and Scene 10's inventory tutorial.
##
## For other systems:
##   open_menu(tab)                    open the office menu (tab: "upgrades", "parts", "prices",
##                                     "jobs", "sell", "staff"; "" = first)
##   set_lift_raised(on)               raise/lower the Bay 1 lift (ShopBusiness, when a car is on it)
##   await run_inventory_tutorial(d)   Scene 10: walks the player through ordering parts and prices

signal menu_opened(menu: OfficeMenu)
signal menu_closed

## Where the camera looks when an upgrade is installed.
const REVEAL_AT := {
	"lights": Vector2(480, 420),
	"door": Vector2(347, 600),
}

var game: Node
var desk: OfficeDesk
var lift: Lift
var lights: ShopLights
var tire_machine: TireMachine
var shelves: Array[PartsShelf] = []
## Everything placed in the garage, by its placement id (the lift is "lift").
var items := {}
var _blockers: Array[Polygon2D] = []
var _actors: Node2D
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
	_actors = actors
	lift = Lift.new()
	lift.name = "Lift"
	actors.add_child(lift)
	items["lift"] = lift
	_place_from_older_saves()
	for uid in Placeables.all():
		var p: Dictionary = Placeables.all()[uid]
		if Placeables.is_bay_item(String(p.id)):
			continue
		var node := make_item(String(p.id), uid)
		node.position = Placeables.feet(Vector2i(int(p.x), int(p.y)), Placeables.size_of(String(p.id), int(p.rot)))
		orient(node, String(p.id), int(p.rot))
	refresh_blockers.call_deferred()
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
			await BuildMode.place(self, "lift")
			await _show_new_lift()
		"door":
			await _reveal(id, _show_new_door)
		"tire_machine":
			await BuildMode.place(self, "tire_machine")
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
	for s in shelves:
		s.refresh()
	refresh_desk()


## Tap a shelf: see its parts and stash your own things on it.
func _open_shelf(shelf: PartsShelf) -> void:
	var panel := ShelfPanel.new()
	panel.uid = shelf.uid
	panel.title = shelf.shelf_name
	panel.parts = shelf.parts
	game.ui.add_child(panel)


# ================================================================ placed equipment
## Buy a shelf (Equipment) and place it.
func buy_equipment(id: String) -> void:
	var cost := int(Placeables.ITEMS[id].cost)
	if not GameState.spend(cost, "equipment " + id):
		return
	if is_menu_open():
		menu.close(true)
	await BuildMode.place(self, id)
	_toast("%s placed!" % Placeables.ITEMS[id].name)


## Pick things up in the garage and move them around.
func rearrange() -> void:
	if is_menu_open():
		menu.close(true)
	await BuildMode.rearrange(self)


## Make the node for a placed item (not positioned yet).
func make_item(id: String, uid: String) -> Node2D:
	var node: Node2D
	match id:
		"lift":
			lift.visible = true
			return lift
		"tire_machine":
			tire_machine = TireMachine.new()
			node = tire_machine
		_:
			var it: Dictionary = Placeables.ITEMS[id]
			var shelf := PartsShelf.new("back", String(it.look), it.parts, int(it.full_at))
			shelf.uid = uid
			shelf.shelf_name = String(it.name)
			shelf.opened.connect(_open_shelf)
			shelves.append(shelf)
			node = shelf
	node.name = uid
	_actors.add_child(node)
	items[uid] = node
	return node


## Turn an item to face one of four ways. The stand-in art is drawn from the front, so
## shelves use their side picture when turned sideways and the tire machine mirrors.
func orient(node: Node2D, id: String, rot: int) -> void:
	var sideways := rot % 2 == 1
	var flip := -1.0 if rot == 3 else 1.0
	if node is PartsShelf:
		var shelf := node as PartsShelf
		if shelf.kind != ("side" if sideways else "back"):
			shelf.set_kind("side" if sideways else "back")
		# Shelf art is drawn wall-length; shrink it to the footprint.
		var s := 0.56
		node.scale = Vector2(s * flip, s)
	else:
		node.scale = Vector2(flip, 1.0)


## Placed equipment is solid: cut each footprint out of the walk area.
func refresh_blockers() -> void:
	var area := get_tree().get_first_node_in_group("walk_area") as WalkArea
	if area == null:
		return
	for b in _blockers:
		b.queue_free()
	_blockers.clear()
	for uid in Placeables.all():
		var p: Dictionary = Placeables.all()[uid]
		if Placeables.is_bay_item(String(p.id)):
			continue
		var r := Placeables.cell_rect(Vector2i(int(p.x), int(p.y)), Placeables.size_of(String(p.id), int(p.rot))).grow(-3)
		var poly := Polygon2D.new()
		poly.name = "PlacedBlock_" + uid
		poly.set_meta("blocker", true)
		poly.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		area.add_child(poly)
		_blockers.append(poly)
	area.rebuild.call_deferred()


## Saves from before equipment was placed by hand: put what they owned where it used to be.
func _place_from_older_saves() -> void:
	if Economy.upgrade_owned("lift") and Placeables.lift_bay() < 0:
		Placeables.save("lift", {"id": "lift", "bay": 0})
	var has_machine := false
	for uid in Placeables.all():
		has_machine = has_machine or Placeables.all()[uid].id == "tire_machine"
	if Economy.upgrade_owned("tire_machine") and not has_machine:
		var garage := (game.level.get_node("WalkArea/Garage") as Polygon2D).polygon
		var c := Placeables.nearest_fit("tire_machine", 0, Vector2(720, 290), garage, Placeables.taken_cells())
		if c.x >= 0:
			Placeables.save(Placeables.new_uid("tire_machine"), {"id": "tire_machine", "x": c.x, "y": c.y, "rot": 0})
	lift.refresh()


# ================================================================ wages
func _settle_wages() -> void:
	var notes := Payroll.settle()
	if not notes.is_empty():
		_toast(" ".join(notes), 3.5)


func _toast(text: String, seconds := 2.6) -> void:
	if game and game.director:
		game.director.toast(text, seconds)
