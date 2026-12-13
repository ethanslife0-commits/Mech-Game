class_name BuildMode
extends Node2D
## Placing equipment in the garage. The item follows your finger on a grid (green where it
## fits, red where it doesn't); Rotate turns it, Place puts it down. The lift doesn't use the
## grid: it snaps into a bay, already facing that bay's garage door.
##   await BuildMode.place(office, "tire_machine")   # just bought: must be placed somewhere
##   await BuildMode.rearrange(office)               # tap things to pick them up and move them

signal finished

## Tests: place at the first good spot right away.
static var auto := false

var office: Office
var id := ""
var uid := ""
var rot := 0
var cell := Vector2i(-1, -1)
var bay := 0
var is_new := true
## Rearranging: waiting for you to tap something to move.
var picking := false

var _node: Node2D
var _floor_poly: PackedVector2Array
var _taken := {}
var _old := {}
var _ui: PanelContainer
var _hint: Label
var _rotate: Button
var _place: Button
var _cancel: Button


static func place(o: Office, item_id: String) -> void:
	var b := BuildMode.new()
	b.office = o
	b.id = item_id
	b.uid = "lift" if Placeables.is_bay_item(item_id) else Placeables.new_uid(item_id)
	b._open()
	b._hold(o.make_item(item_id, b.uid))
	await b.finished


static func rearrange(o: Office) -> void:
	var b := BuildMode.new()
	b.office = o
	b.picking = true
	b._open()
	await b.finished


# ================================================================ setup
func _open() -> void:
	name = "BuildMode"
	var level: Node = office.game.level
	level.add_child(self)
	# Under the people and props, over the floor.
	level.move_child(self, level.get_node("Actors").get_index())
	_floor_poly = (level.get_node("WalkArea/Garage") as Polygon2D).polygon
	GameState.lock_input("build")
	Clock.hold("build")
	office.game.director.cam(Vector2(500, 420), 1.35, 0.5, false)
	_build_ui()
	_refresh_ui()
	if auto and picking:
		_finish.call_deferred()


## Start moving an item (new, or picked up while rearranging).
func _hold(node: Node2D) -> void:
	_node = node
	_taken = Placeables.taken_cells(uid)
	_old = Placeables.all().get(uid, {}).duplicate()
	is_new = _old.is_empty()
	if Placeables.is_bay_item(id):
		bay = int(_old.get("bay", _first_open_bay()))
	else:
		rot = int(_old.get("rot", 0))
		cell = Vector2i(int(_old.x), int(_old.y)) if not is_new else \
			Placeables.nearest_fit(id, rot, Vector2(500, 260), _floor_poly, _taken, _player_cells())
	_node.visible = true
	_update()
	_refresh_ui()
	if auto:
		_on_place.call_deferred()


func _first_open_bay() -> int:
	for i in Placeables.BAY_SLOTS.size():
		if Placeables.bay_open(i):
			return i
	return 0


func _player_cells() -> Dictionary:
	var player := office.game.level_node("Actors/Player") as Node2D
	if player == null:
		return {}
	return {Placeables.cell_at(player.global_position): true}


# ================================================================ input
func _unhandled_input(event: InputEvent) -> void:
	var pos := Vector2.INF
	if event is InputEventScreenTouch and event.pressed:
		pos = event.position
	elif event is InputEventScreenDrag:
		pos = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		pos = event.position
	if pos == Vector2.INF:
		return
	get_viewport().set_input_as_handled()
	point_at(get_viewport().get_canvas_transform().affine_inverse() * pos)


## The finger is at this spot in the world.
func point_at(world: Vector2) -> void:
	if picking:
		if not (_ui.get_global_rect().has_point(get_viewport().get_canvas_transform() * world)):
			_pick_at(world)
		return
	if _node == null:
		return
	if Placeables.is_bay_item(id):
		var best := bay
		for i in Placeables.BAY_SLOTS.size():
			if Placeables.bay_open(i) and world.distance_to(Placeables.BAY_SLOTS[i]) \
					< world.distance_to(Placeables.BAY_SLOTS[best]):
				best = i
		bay = best
	else:
		# Center the footprint under the finger.
		var s := Placeables.size_of(id, rot)
		cell = Placeables.cell_at(world - Vector2(s - Vector2i.ONE) * Placeables.CELL * 0.5)
	_update()


func _pick_at(world: Vector2) -> void:
	for u in Placeables.all():
		var p: Dictionary = Placeables.all()[u]
		var r: Rect2
		if Placeables.is_bay_item(String(p.id)):
			r = Rect2(Placeables.BAY_SLOTS[int(p.bay)] - Vector2(90, 140), Vector2(180, 280))
		else:
			r = Placeables.cell_rect(Vector2i(int(p.x), int(p.y)), Placeables.size_of(String(p.id), int(p.rot)))
		if r.grow(6).has_point(world) and office.items.has(u):
			picking = false
			id = String(p.id)
			uid = u
			Audio.play("tire_pickup", -6.0)
			_hold(office.items[u])
			return


# ================================================================ showing it
func _fits() -> bool:
	if Placeables.is_bay_item(id):
		return Placeables.bay_open(bay)
	return Placeables.fits(id, cell, rot, _floor_poly, _taken, _player_cells())


func _update() -> void:
	if Placeables.is_bay_item(id):
		_node.position = Placeables.BAY_SLOTS[bay]
	elif cell.x >= 0:
		_node.position = Placeables.feet(cell, Placeables.size_of(id, rot))
		office.orient(_node, id, rot)
	_node.modulate = Color(0.75, 1.0, 0.75, 0.85) if _fits() else Color(1.0, 0.55, 0.55, 0.75)
	if _place:
		_place.disabled = not _fits()
	queue_redraw()


func _draw() -> void:
	var line := Color(1, 1, 1, 0.16)
	for x in Placeables.COLS:
		for y in Placeables.ROWS:
			var c := Vector2i(x, y)
			if Placeables.cell_free(c, _floor_poly) and not _taken.has(c):
				draw_rect(Placeables.cell_rect(c, Vector2i.ONE).grow(-1), line, false, 1.0)
	if picking or _node == null:
		return
	var ok := _fits()
	var fill := Color(0.3, 0.9, 0.4, 0.3) if ok else Color(0.95, 0.25, 0.2, 0.3)
	if Placeables.is_bay_item(id):
		for i in Placeables.BAY_SLOTS.size():
			if Placeables.bay_open(i):
				var r := Rect2(Placeables.BAY_SLOTS[i] as Vector2 - Vector2(100, 150), Vector2(200, 300))
				draw_rect(r, fill if i == bay else Color(1, 1, 1, 0.08))
				draw_rect(r, Color(1, 1, 1, 0.5), false, 2.0)
				# An arrow toward the garage door: the side cars drive on from.
				var tip: Vector2 = Placeables.BAY_SLOTS[i] + Vector2(0, 168)
				draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-16, -20), tip + Vector2(16, -20)]),
					Color(1, 0.85, 0.3, 0.9))
		return
	var s := Placeables.size_of(id, rot)
	draw_rect(Placeables.cell_rect(cell, s), fill)
	draw_rect(Placeables.cell_rect(cell, s), Color(1, 1, 1, 0.6), false, 2.0)
	# Which way it faces: a little arrow on the front edge.
	var r := Placeables.cell_rect(cell, s)
	var dir: Vector2 = [Vector2.DOWN, Vector2.LEFT, Vector2.UP, Vector2.RIGHT][rot]
	var mid := r.get_center() + dir * (r.size * 0.5) * Vector2(absf(dir.x), absf(dir.y))
	var side := Vector2(-dir.y, dir.x) * 10.0
	draw_colored_polygon(PackedVector2Array([mid + dir * 10.0, mid + side, mid - side]), Color(1, 0.85, 0.3, 0.95))


# ================================================================ buttons
func _build_ui() -> void:
	_ui = PanelContainer.new()
	_ui.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.PANEL, 22, 4, 0))
	_ui.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_ui.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_ui.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_ui.offset_bottom = -18
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_ui.add_child(row)
	_hint = UIStyle.label("", 26)
	_hint.custom_minimum_size = Vector2(360, 0)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_hint)
	_rotate = _button(row, "Rotate", UIStyle.NAVY.lightened(0.2), "Build_Rotate", _on_rotate)
	_cancel = _button(row, "Cancel", UIStyle.GREY, "Build_Cancel", _on_cancel)
	_place = _button(row, "Place", Color("27ae60"), "Build_Place", _on_place)
	office.game.ui.add_child(_ui)


func _button(row: HBoxContainer, text: String, color: Color, node_name: String, cb: Callable) -> Button:
	var b := UIStyle.button(text, color, 30)
	b.name = node_name
	b.custom_minimum_size = Vector2(150, 84)
	b.pressed.connect(cb)
	row.add_child(b)
	return b


func _refresh_ui() -> void:
	if _ui == null:
		return
	var holding := not picking and _node != null
	var item_name := String(Placeables.ITEMS.get(id, {}).get("name", ""))
	if picking:
		_hint.text = "Tap something in the garage to move it."
	elif Placeables.is_bay_item(id):
		_hint.text = "%s: tap a bay. It faces the garage door." % item_name
	else:
		_hint.text = "%s: drag it where you want it." % item_name
	_rotate.visible = holding and not Placeables.is_bay_item(id)
	_place.visible = holding
	# A new purchase has to go somewhere; moving can be called off.
	_cancel.visible = picking or not is_new
	_cancel.text = "Done" if picking else "Cancel"
	_ui.reset_size()


func _on_rotate() -> void:
	# Skip directions it can't stand anywhere in the garage (a long shelf turned sideways).
	for i in 4:
		rot = (rot + 1) % 4
		if Placeables.nearest_fit(id, rot, _node.position, _floor_poly, _taken, _player_cells()).x >= 0:
			break
	# Keep it under the finger as it turns (the footprint changes shape).
	var keep := _node.position + Vector2(0, -Placeables.CELL * 0.5)
	point_at(keep)
	# Turned this way it may not fit right here: slide to the closest spot where it does.
	if not _fits():
		var c := Placeables.nearest_fit(id, rot, keep, _floor_poly, _taken, _player_cells())
		if c.x >= 0:
			cell = c
			_update()
	Audio.play("ratchet", -10.0)


func _on_place() -> void:
	if not _fits():
		return
	if Placeables.is_bay_item(id):
		Placeables.save(uid, {"id": id, "bay": bay})
	else:
		Placeables.save(uid, {"id": id, "x": cell.x, "y": cell.y, "rot": rot})
	GameState.save_game()
	_node.modulate = Color.WHITE
	office.refresh_blockers()
	Audio.play("tire_drop", -3.0, 0.0)
	# A little drop onto the floor.
	var ground := _node.position.y
	_node.position.y -= 10.0
	_node.create_tween().set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT) \
		.tween_property(_node, "position:y", ground, 0.3)
	_after_put_down()


func _on_cancel() -> void:
	if picking:
		_finish()
		return
	if is_new:
		return
	# Put it back where it was.
	if Placeables.is_bay_item(id):
		bay = int(_old.get("bay", 0))
	else:
		cell = Vector2i(int(_old.x), int(_old.y))
		rot = int(_old.rot)
	_update()
	_node.modulate = Color.WHITE
	_after_put_down()


func _after_put_down() -> void:
	_node = null
	if is_new:
		_finish()
		return
	# Rearranging: back to picking the next thing.
	picking = true
	_taken = Placeables.taken_cells()
	_refresh_ui()
	queue_redraw()


func _finish() -> void:
	_ui.queue_free()
	GameState.unlock_input("build")
	Clock.release("build")
	office.game.director.cam_release(2.0)
	finished.emit()
	queue_free()
