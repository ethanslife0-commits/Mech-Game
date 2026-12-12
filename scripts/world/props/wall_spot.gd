class_name WallSpot
extends Interactable
## A spot on a wall where a decoration can hang (the Certificate of Ownership, posters...).
## Glows while you have something to hang. Tap it to hang the item there.

signal hung(item_id: String)

@export var spot_id: String = "office_wall_1"
## Items that can hang here, in the order they're offered.
@export var accepts_items: Array[String] = ["certificate"]

var picture: Sprite2D
var _glow: Polygon2D
var _t := 0.0


func _ready() -> void:
	super._ready()
	picture = Sprite2D.new()
	picture.offset = Vector2(0, -13)
	add_child(picture)
	_glow = Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(Vector2(cos(a) * 20.0, sin(a) * 17.0 - 13.0))
	_glow.polygon = pts
	_glow.color = Color(1.0, 0.85, 0.3, 0.0)
	add_child(_glow)
	move_child(_glow, 0)
	_refresh()


func current_item() -> String:
	return str(GameState.flags.get("decor:" + spot_id, ""))


## Show that this spot can take an item (true while the player carries one to hang).
func set_waiting(on: bool) -> void:
	enabled = on
	_glow.visible = on


func _on_interact(_by: Node) -> void:
	for item in accepts_items:
		if GameState.has_item(item):
			hang(item)
			return


func hang(item_id: String) -> void:
	GameState.set_flag("decor:" + spot_id, item_id)
	GameState.remove_item(item_id)
	Audio.play("hang_frame", -2.0)
	set_waiting(false)
	_refresh()
	picture.scale = Vector2(1.4, 1.4)
	create_tween().tween_property(picture, "scale", Vector2.ONE, 0.2)
	hung.emit(item_id)


func _refresh() -> void:
	var item := current_item()
	picture.texture = null
	# Decorations live with the first props or the later ones.
	for folder in ["props", "props2"]:
		var path := "res://assets/%s/%s.png" % [folder, item]
		if item != "" and ResourceLoader.exists(path):
			picture.texture = load(path)
			break


func _process(delta: float) -> void:
	if _glow.visible:
		_t += delta
		_glow.color.a = 0.25 + 0.25 * sin(_t * 5.0)
