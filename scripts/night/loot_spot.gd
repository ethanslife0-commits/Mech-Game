class_name LootSpot
extends Interactable
## A part you can take on a night mission (an exhaust on a truck, a radiator in a wreck,
## the grille on Vega's show car). Tapping it walks you over; then whoever runs the mission
## (the free junkyard run or a story script) listens to `used` and plays the mini-game.

## A part id from Economy.NIGHT_LOOT.
@export var loot_id: String = ""
## Set once the part is off.
var taken := false
var art: Node2D
var tap_size := Vector2(130, 80)


func _ready() -> void:
	super._ready()
	var shape := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = tap_size
	shape.shape = r
	shape.position = Vector2(0, -tap_size.y * 0.4)
	add_child(shape)


func info() -> Dictionary:
	return Economy.NIGHT_LOOT.get(loot_id, {})


func part_name() -> String:
	return String(info().get("name", loot_id.capitalize()))


## The value of the part for a mini-game score (0..1): cleaner work is worth more.
func value_for(score: float) -> int:
	var i := info()
	return roundi(lerpf(float(i.get("value_min", 0)), float(i.get("value_max", 0)), clampf(score, 0.0, 1.0)))


## The part is off: nothing more to take here.
func mark_taken() -> void:
	taken = true
	enabled = false
	if art:
		var tw := create_tween()
		tw.tween_property(art, "modulate", Color(0.72, 0.72, 0.78), 0.3)
