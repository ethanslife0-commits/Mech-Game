extends StoryScene
## SCENE 11: OPEN FOR BUSINESS (cutscene). Early morning; the new garage door is in but closed.
## The player hits the button, the door rolls up, sunlight floods the clean floor (like Scene 1),
## Reggie raises his coffee from the porch, and the sign flips to OPEN.
## Lines are from the Story Dialogue tab, word for word.

var _pressed := false


func play(d: Director) -> void:
	var dress := Ch1.dressing(d)
	if GameState.minute < 7 * 60 + 20:   # never turn the clock back
		Clock.set_time(7, 20)
	var light := Ch1.day_light(d)
	if light:
		light.hold_color(Color(0.86, 0.8, 0.86))
	var reggie := Ch1.reggie_in_chair(d)
	if ResourceLoader.exists("res://assets/props2/coffee_mug.png"):
		reggie.hold(load("res://assets/props2/coffee_mug.png"), Vector2(10, -24), 1.0)
	d.place("player", Vector2(400, 560), "down")
	d.cam(Vector2(400, 560), 2.4)
	await d.fade_in(0.9)

	# The player hits the button (their tap).
	var button := _door_button(d)
	d.interactive()
	d.release_input()
	d.show_hint("Tap the door button to open the shop.")
	await button.used
	d.hide_hint()
	button.queue_free()
	d.take_input()
	d.set_skippable(true)

	# The door rolls up; morning sun pours across the floor.
	d.cam(Vector2(360, 640), 2.0, 1.2, false)
	d.sfx("garage_door", 0.0, 0.0)
	if dress and dress.bay1_door:
		await _roll_up(d, dress.bay1_door)
	if light:
		light.hold_color(Color(1.0, 0.9, 0.74), 1.6)
	await d.wait(0.8)
	await d.cam(Vector2(700, 820), 1.1, 2.4)
	await d.wait(0.5)

	# Across the lot, Reggie raises his mug.
	await d.cam(Vector2(1040, 900), 2.6, 1.4)
	await d.animate(reggie, "position:y", Ch1.REGGIE_CHAIR.y - 4, 0.3)
	await d.say("reggie", "(from the porch, to himself) There she is.")
	await d.animate(reggie, "position:y", Ch1.REGGIE_CHAIR.y, 0.3)

	# Flip the sign to OPEN.
	GameState.set_flag("open_for_business")
	if dress:
		dress.refresh_bay1()
		dress.open_sign.refresh()
		dress.open_sign.show_open(false)
	d.cam(Vector2(742, 640), 2.8, 1.2, false)
	await d.walk("player", [Vector2(560, 700), Vector2(742, 676)], 110.0)
	d.face("player", "up")
	if dress:
		d.sfx("ui_tap", -2.0)
		await dress.open_sign.flip_to(true)
	await d.wait(0.6)

	await d.phone_ring("reggie")
	d.phone_start("reggie")
	await d.say("reggie", "I heard that door from my porch. Sounded like music.")
	await d.say("player", "It's just a door, Grandpa.")
	await d.say("reggie", "Nothing's just a door, kid. That door fed this family for thirty years.")
	d.sfx("phone_hangup", -4.0, 0.0)
	d.phone_end()
	if light:
		light.release(2.0)
	d.remove("reggie")
	d.cam_release(2.0)


## A one-off tappable button on the wall by Bay 1.
func _door_button(d: Director) -> Interactable:
	var b := Interactable.new()
	b.name = "DoorButton"
	b.display_name = "Door Button"
	b.position = Ch1.BAY1_BUTTON
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 30.0
	shape.shape = circle
	b.add_child(shape)
	var dot := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 16:
		pts.append(Vector2(cos(i * TAU / 16), sin(i * TAU / 16)) * 8.0 + Vector2(0, -26))
	dot.polygon = pts
	dot.color = Color("2ecc71")
	b.add_child(dot)
	var glow := create_pulse(dot)
	b.tree_exiting.connect(glow.kill)
	d.actors_parent.add_child(b)
	return b


func create_pulse(n: Node2D) -> Tween:
	var tw := n.create_tween().set_loops()
	tw.tween_property(n, "scale", Vector2(1.5, 1.5), 0.45)
	tw.tween_property(n, "scale", Vector2.ONE, 0.45)
	return tw


## Roll the door up: its picture shrinks toward the top, then it's gone.
func _roll_up(d: Director, door: Sprite2D) -> void:
	var h := float(door.texture.get_height())
	door.region_enabled = true
	door.region_rect = Rect2(0, 0, door.texture.get_width(), h)
	await d.animate(door, "region_rect", Rect2(0, 0, door.texture.get_width(), 2), 2.2)
	door.visible = false
