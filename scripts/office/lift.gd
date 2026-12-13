class_name Lift
extends Node2D
## The car lift (upgrade "lift"). You place it in a bay (BuildMode); it sits under that bay's
## car spot, its drive-on end facing the garage door. Shows only once bought and placed. ShopBusiness raises it while a car is being worked on:
##   get_tree().get_first_node_in_group("lift").set_lift_raised(true)
## (or Office.set_lift_raised). The lift itself doesn't move the car.

## How far the arms rise when raised (world pixels, straight up on screen).
const RISE := 34.0

var raised := false

var _art: Sprite2D
var _arms: Node2D
var _tween: Tween


func _ready() -> void:
	add_to_group("lift")
	# Children sort with the characters by their own feet, so a person in the bay
	# can stand in front of the back of the lift and behind its front posts.
	y_sort_enabled = true
	_build()
	refresh()


func refresh() -> void:
	var bay := Placeables.lift_bay()
	visible = Economy.upgrade_owned("lift") and bay >= 0
	if bay >= 0:
		position = Placeables.BAY_SLOTS[bay]


func is_raised() -> bool:
	return raised


## Raise or lower the lift (the arms rise; the art swaps to lift_up). Plays the motor sound.
func set_lift_raised(on: bool) -> void:
	if on == raised:
		return
	raised = on
	if visible:
		Audio.play("lift_up" if on else "air_hiss", -4.0, 0.02)
	_show_state(true)


func _show_state(animate: bool) -> void:
	if _art:
		var tex := Blockout.art("lift_up" if raised else "lift_down")
		if tex:
			_art.texture = tex
	if _tween:
		_tween.kill()
	var y := -RISE if raised else 0.0
	if animate:
		_tween = create_tween().set_trans(Tween.TRANS_SINE)
		_tween.tween_property(_arms, "position:y", y, 1.6)
	else:
		_arms.position.y = y


func _build() -> void:
	# Floor parts sort behind the car (their origin is above the car spot).
	var floor_part := Node2D.new()
	floor_part.name = "Floor"
	floor_part.position = Vector2(0, -80)
	add_child(floor_part)
	var tex := Blockout.art("lift_up" if raised else "lift_down")
	if tex:
		_art = Sprite2D.new()
		_art.name = "Art"
		_art.texture = tex
		_art.position = Vector2(0, 80)
		floor_part.add_child(_art)

	var block := Blockout.holder(self)
	block.y_sort_enabled = true
	block.visible = tex == null
	var plate := Node2D.new()
	plate.position = Vector2(0, -80)
	block.add_child(plate)
	# Floor plate and the hazard stripes around the bay.
	Blockout.rect(plate, Rect2(-78, 80 - 70, 156, 140), Color(0.42, 0.43, 0.47, 0.55))
	for i in 6:
		Blockout.rect(plate, Rect2(-74 + i * 26, 80 + 62, 12, 6), Color("f1c40f"), false)
	_arms = Node2D.new()
	_arms.name = "Arms"
	plate.add_child(_arms)
	for side in [-1.0, 1.0]:
		# Two swing arms from each post, reaching in under where the car's frame sits.
		Blockout.poly(_arms, PackedVector2Array([Vector2(side * 66, 80 - 40), Vector2(side * 20, 80 - 52),
			Vector2(side * 20, 80 - 44), Vector2(side * 66, 80 - 32)]), Color("e0a000"))
		Blockout.poly(_arms, PackedVector2Array([Vector2(side * 66, 80 + 36), Vector2(side * 20, 80 + 48),
			Vector2(side * 20, 80 + 56), Vector2(side * 66, 80 + 44)]), Color("e0a000"))
	for side in [-1.0, 1.0]:
		var post := Node2D.new()
		post.position = Vector2(side * 70, 8)
		block.add_child(post)
		Blockout.box(post, Rect2(-9, -12, 18, 12), 108, Color("c0392b"), Color("8e2a20"))
		Blockout.rect(post, Rect2(-5, -112, 10, 6), Color("f1c40f"), false)
