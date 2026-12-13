class_name OfficeDesk
extends Interactable
## The tappable office desk (the picture itself belongs to the shop dressing).
## Using it opens the office menu. A bouncing arrow can point at it for the tutorial.

signal opened

const SPOT := Vector2(776, 455)

var _arrow: Node2D
var _bob: Tween


func _ready() -> void:
	super._ready()
	display_name = "Office Desk"
	position = SPOT
	var shape := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(88, 60)
	shape.shape = r
	shape.position = Vector2(0, 2)
	add_child(shape)
	var p := Marker2D.new()
	p.name = "InteractPoint"
	p.position = Vector2(0, 52)
	add_child(p)


func _on_interact(_by: Node) -> void:
	opened.emit()


## A bouncing arrow over the desk, so a new player knows where to tap.
func set_highlight(on: bool) -> void:
	if _bob:
		_bob.kill()
		_bob = null
	if not on:
		if _arrow:
			_arrow.queue_free()
			_arrow = null
		return
	if _arrow == null:
		_arrow = Node2D.new()
		_arrow.z_index = 50
		add_child(_arrow)
		Blockout.poly(_arrow, PackedVector2Array([Vector2(-14, -14), Vector2(14, -14), Vector2(0, 4)]),
			UIStyle.ORANGE)
		Blockout.rect(_arrow, Rect2(-6, -30, 12, 16), UIStyle.ORANGE)
	_arrow.position = Vector2(0, -44)
	_bob = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	_bob.tween_property(_arrow, "position:y", -56.0, 0.45)
	_bob.tween_property(_arrow, "position:y", -44.0, 0.45)
