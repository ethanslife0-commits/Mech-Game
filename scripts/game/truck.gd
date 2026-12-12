class_name Truck
extends Interactable
## The player's truck. Tap it to pick where to go (location select, no driving).
## Shown once the story gives you a reason to go somewhere (flag "has_truck").

const ART := "res://assets/props2/truck.png"
const STAND_IN := "res://assets/props/car_rob.png"

var sprite: Sprite2D


func _ready() -> void:
	super._ready()
	display_name = "Your Truck"
	sprite = Sprite2D.new()
	if ResourceLoader.exists(ART):
		sprite.texture = load(ART)
	else:
		sprite.texture = load(STAND_IN)
		sprite.modulate = Color(0.55, 0.62, 0.72)
	sprite.centered = true
	sprite.offset = Vector2(0, -sprite.texture.get_height() * 0.5 + 10)
	add_child(sprite)
	var shape := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = sprite.texture.get_size() * 0.9
	shape.shape = r
	shape.position = Vector2(0, -sprite.texture.get_height() * 0.45)
	add_child(shape)
	var p := Marker2D.new()
	p.name = "InteractPoint"
	p.position = Vector2(0, 26)
	add_child(p)
	_refresh()


func _refresh() -> void:
	visible = GameState.has_flag("has_truck")
	enabled = visible


func _on_interact(_by: Node) -> void:
	if not Story.free_play():
		Audio.play("ui_back")
		var d: Director = get_tree().current_scene.get("director")
		if d:
			d.toast("Not now. Finish what you're doing first.")
		return
	var menu := TravelMenu.new()
	get_tree().current_scene.get_node("UI").add_child(menu)
