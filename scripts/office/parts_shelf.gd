class_name PartsShelf
extends Node2D
## A parts shelf in the garage that fills up as you stock parts (see Office for where
## they stand). "back" shelves stand against the back wall, facing you; "side" shelves
## run along the left wall. Each one shows a group of parts (oil, tires or boxes).
## Only there once you buy and place it (Placeables / BuildMode). The item art (shelf_items_<look>.png) is cropped
## to show how full the shelf is; without art, little stand-in items are drawn.

## kind: "back" or "side". look: "oil", "tires" or "boxes". parts: the part ids it holds.
var kind := "back"
var look := "boxes"
var parts: Array = []
## How many parts make the shelf look full.
var capacity := 20

var _items_art: Sprite2D
var _items_block: Node2D


func _init(shelf_kind := "back", shelf_look := "boxes", shelf_parts: Array = [], full_at := 20) -> void:
	kind = shelf_kind
	look = shelf_look
	parts = shelf_parts
	capacity = full_at


## Emitted when the player taps the shelf (Office opens the stash panel).
signal opened(shelf: PartsShelf)

var uid := ""
var shelf_name := "Shelf"
var _tap: Interactable


func _ready() -> void:
	EventBus.stock_changed.connect(func(_id: String, _n: int) -> void: refresh())
	_build()


## The tappable area, sized to the shelf's footprint (the node is drawn at ~0.56 scale).
func _make_tap() -> void:
	if is_instance_valid(_tap):
		_tap.free()
	_tap = Interactable.new()
	_tap.name = "Tap"
	_tap.display_name = shelf_name
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	var point := Marker2D.new()
	point.name = "InteractPoint"
	if kind == "side":
		rect.size = Vector2(57, 286)
		shape.position = Vector2(0, -143)
		point.position = Vector2(80, -70)
	else:
		rect.size = Vector2(286, 110)
		shape.position = Vector2(0, -55)
		point.position = Vector2(0, 80)
	shape.shape = rect
	_tap.add_child(shape)
	_tap.add_child(point)
	_tap.used.connect(func(_by: Node) -> void: opened.emit(self))
	add_child(_tap)


## Turn it front-on ("back", against a back wall) or sideways ("side").
func set_kind(new_kind: String) -> void:
	kind = new_kind
	if is_inside_tree():
		for c in get_children():
			c.free()
		_items_art = null
		_items_block = null
		_build()


func _build() -> void:
	var tex := Blockout.art("parts_shelf_side" if kind == "side" else "parts_shelf_back")
	if tex:
		Blockout.standing_sprite(self, tex)
	var block := Blockout.holder(self)
	block.visible = tex == null
	if kind == "side":
		# A long rack against the left wall: 28 wide, 120 deep, 60 tall.
		Blockout.box(block, Rect2(-14, -120, 28, 120), 60, Color("8a6440"), Color("6b4a2e"))
	else:
		# An open wall unit facing the room: dark back, two posts, and boards the parts sit on.
		Blockout.rect(block, Rect2(-70, -106, 140, 106), Color("3e2c20"))
		for x in [-70, 62]:
			Blockout.rect(block, Rect2(x, -106, 8, 106), Color("8a6440"))
		for y in [-84, -56, -28, -4]:
			Blockout.rect(block, Rect2(-70, y, 140, 6), Color("a57a4c"))

	_make_tap()
	var items_tex := Blockout.art("shelf_items_" + look)
	if items_tex:
		_items_art = Blockout.standing_sprite(self, items_tex)
		_items_art.region_enabled = true
	else:
		_items_block = Node2D.new()
		_items_block.name = "Items"
		add_child(_items_block)
	refresh()


func count() -> int:
	var n := 0
	for p in parts:
		n += GameState.stock_of(p)
	return n


func fill() -> float:
	return clampf(float(count()) / capacity, 0.0, 1.0)


func refresh() -> void:
	if _items_art:
		# Crop the items picture along its long side: an empty shelf shows nothing.
		var size := _items_art.texture.get_size()
		var r := Rect2(Vector2.ZERO, size)
		if size.x >= size.y:
			r.size.x = size.x * fill()
		else:
			r.position.y = size.y * (1.0 - fill())
			r.size.y = size.y * fill()
		_items_art.region_rect = r
		_items_art.visible = fill() > 0.0
		_items_art.offset = Vector2(-(size.x - r.size.x) / 2.0, -r.size.y / 2.0)
		return
	for c in _items_block.get_children():
		c.free()
	_draw_items()


## Stand-in parts: one little shape per part in stock, up to the shelf's slots.
func _draw_items() -> void:
	var slots: Array[Vector2] = []
	if kind == "side":
		for i in 8:
			slots.append(Vector2(0, -170 + i * 14))
	else:
		for board in [-28, -56, -84]:
			for i in 7:
				slots.append(Vector2(-52 + i * 17, board))
	var units: Array[String] = []
	for p in parts:
		for i in GameState.stock_of(p):
			units.append(p)
	var shown := mini(slots.size(), ceili(fill() * slots.size()))
	for i in shown:
		_item_shape(units[int(float(i) / shown * units.size())] if not units.is_empty() else "", slots[i])


func _item_shape(part: String, at: Vector2) -> void:
	match part:
		"tire_new", "tire_used":
			var c := Color("2b2b30") if part == "tire_new" else Color("4a4440")
			Blockout.circle(_items_block, at + Vector2(0, -2), 9, c, 0.7)
			Blockout.circle(_items_block, at + Vector2(0, -2), 3, Color("8a8f99"), 0.7, false)
		"oil", "coolant", "washer_fluid":
			var c := {"oil": Color("f1c40f"), "coolant": Color("27ae60"), "washer_fluid": Color("3d8fe0")}[part] as Color
			Blockout.rect(_items_block, Rect2(at.x - 5, at.y - 16, 10, 16), c)
			Blockout.rect(_items_block, Rect2(at.x - 2, at.y - 20, 4, 4), Color("1e161a"), false)
		"oil_filter", "air_filter":
			Blockout.rect(_items_block, Rect2(at.x - 5, at.y - 11, 10, 11), Color("2f6fb0"))
		_:
			Blockout.rect(_items_block, Rect2(at.x - 7, at.y - 14, 14, 14), Color("e0a96d"))
			Blockout.rect(_items_block, Rect2(at.x - 7, at.y - 9, 14, 3), Color("c0392b"), false)
