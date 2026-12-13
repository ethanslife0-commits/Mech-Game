class_name TireMachine
extends Node2D
## The tire changer by the garage's back corner (upgrade "tire_machine"), at (720, 300).
## Only there once bought. It's solid: it cuts its footprint out of the walk area.

const SPOT := Vector2(720, 300)
const FOOT := Rect2(-28, -22, 56, 26)

var _blocker: Polygon2D


func _ready() -> void:
	position = SPOT
	var tex := Blockout.art("tire_machine")
	if tex:
		Blockout.standing_sprite(self, tex)
	var block := Blockout.holder(self)
	block.visible = tex == null
	# Cabinet, the column at the back with its mounting arm, and a tire on the turntable.
	Blockout.box(block, Rect2(-24, -20, 48, 22), 40, Color("2f6fb0"), Color("24548a"))
	Blockout.box(block, Rect2(10, -22, 10, 8), 78, Color("8a8f99"))
	Blockout.rect(block, Rect2(-14, -96, 34, 7), Color("8a8f99"))
	Blockout.circle(block, Vector2(0, -50), 21, Color("2b2b30"), 0.45)
	Blockout.circle(block, Vector2(0, -50), 11, Color("b8bcc4"), 0.45)
	refresh()


func refresh() -> void:
	visible = Economy.upgrade_owned("tire_machine")
	_set_blocking(visible)


## Drops into place with a thud (just bought).
func install() -> void:
	refresh()
	Audio.play("tire_drop", -2.0, 0.0)
	scale = Vector2(1.0, 0.0)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2.ONE, 0.45)
	await tw.finished


func _set_blocking(on: bool) -> void:
	var area := get_tree().get_first_node_in_group("walk_area") as WalkArea
	if area == null or on == (_blocker != null):
		return
	if on:
		_blocker = Polygon2D.new()
		_blocker.name = "TireMachineBlock"
		_blocker.set_meta("blocker", true)
		var r := Rect2(SPOT + FOOT.position, FOOT.size)
		_blocker.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end,
			Vector2(r.position.x, r.end.y)])
		area.add_child(_blocker)
	else:
		area.remove_child(_blocker)
		_blocker.free()
		_blocker = null
	area.rebuild()
