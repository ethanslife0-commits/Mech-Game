class_name StoryActor
extends Node2D
## A story character placed by a cutscene (Reggie, Rob, customers...). Uses the same
## CharacterRig as the player. The Director moves it; it never reads input.

var cast_id: String = ""
var rig: CharacterRig
var _held: Sprite2D
var _shadow: Polygon2D


func _init(id: String = "") -> void:
	cast_id = id


func _ready() -> void:
	_shadow = Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		pts.append(Vector2(cos(a) * 13.0, sin(a) * 4.0))
	_shadow.polygon = pts
	_shadow.color = Color(0, 0, 0, 0.22)
	add_child(_shadow)
	rig = CharacterRig.new()
	add_child(rig)
	if cast_id != "":
		rig.apply_appearance(Cast.look(cast_id))


## Show something in the character's hands (a box, a check...). null clears it.
func hold(texture: Texture2D, offset := Vector2(0, -22), tex_scale := 1.0) -> void:
	if _held:
		_held.queue_free()
		_held = null
	if texture == null:
		return
	_held = Sprite2D.new()
	_held.texture = texture
	_held.position = offset
	_held.scale = Vector2(tex_scale, tex_scale)
	add_child(_held)


func set_shadow_visible(on: bool) -> void:
	if _shadow:
		_shadow.visible = on
