class_name HidingSpot
extends Interactable
## A place to hide on a night mission: a tire pile, a dumpster, a car shell, crates.
## Tap it to climb in; tap it again (or tap the ground) to come out. While you're in,
## guards can't see you, unless one watched you climb in (then he pulls you out).
## The night mission (NightMission) does the hiding; this is the object and its picture.

## Where the picture is: a Node2D drawn in the world (blockout or art sprite).
var art: Node2D
## Size of the tappable area (a bit bigger than the picture, for thumbs).
var tap_size := Vector2(90, 70)
var mission: NightMission


func _ready() -> void:
	super._ready()
	var shape := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = tap_size
	shape.shape = r
	shape.position = Vector2(0, -tap_size.y * 0.4)
	add_child(shape)


func _on_interact(_by: Node) -> void:
	if mission:
		mission.toggle_hide(self)


## A little shake when someone climbs in or out.
func wobble() -> void:
	if art == null:
		return
	var tw := create_tween()
	tw.tween_property(art, "scale", Vector2(1.08, 0.92), 0.08)
	tw.tween_property(art, "scale", Vector2(0.96, 1.04), 0.08)
	tw.tween_property(art, "scale", Vector2.ONE, 0.1)
