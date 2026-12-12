extends StoryScene
## SCENE 4: HOME AGAIN (cutscene on the shop map). The next morning: everything is faded
## and broken. Reggie waits in his lawn chair; Rob shows up loud.
## Lines are from the Story Dialogue tab, word for word.


func play(d: Director) -> void:
	d.place("player", Vector2(24, 955), "right")
	var reggie := Ch1.reggie_in_chair(d)
	d.ambience("loop_street", -4.0)
	d.cam(Vector2(760, 640), 1.25)
	await d.fade_in(0.9)
	await d.wait(1.0)

	# The sign is missing letters; the door is stuck halfway.
	await d.cam(Vector2(1180, 800), 2.2, 2.2)
	await d.wait(0.7)
	await d.cam(Vector2(340, 640), 2.0, 2.0)
	await d.wait(0.5)

	# [PLAYER] walks up the cracked driveway and stops where he stood as a kid.
	d.cam(Vector2(330, 860), 2.2, 2.4, false)
	await d.walk("player", [Vector2(330, 955), Vector2(338, 900), Vector2(340, 792)], 70.0)
	d.face("player", "up")
	await d.wait(1.4)

	# Reggie gets up slowly.
	d.cam(Vector2(620, 860), 2.0, 2.0, false)
	await d.walk("reggie", [Vector2(1040, 966), Vector2(560, 966), Vector2(430, 880), Vector2(392, 798)], 48.0)
	d.face("reggie", "player")
	d.face("player", "reggie")
	await d.cam(Vector2(366, 770), 3.0, 1.0)
	await d.wait(1.3)

	# Awkward. Then Reggie pulls him into a hug.
	await d.walk("reggie", [Vector2(366, 797)], 30.0)
	d.face("reggie", "left")
	d.sfx("hug", -4.0)
	for n in [reggie, d.actor("player")]:
		d.animate(n, "scale", Vector2(1.06, 0.95), 0.25, false)
	await d.wait(1.2)
	for n in [reggie, d.actor("player")]:
		d.animate(n, "scale", Vector2.ONE, 0.25, false)
	await d.walk("reggie", [Vector2(392, 798)], 30.0)
	d.face("reggie", "player")

	await d.say("reggie", "Look at you. You got tall.")
	await d.say("player", "You got old.")
	await d.say("reggie", "I got distinguished. There's a difference.")

	# A flashy car pulls in, bass thumping, and parks crooked across two spaces.
	var car := d.add_prop("rob_car", "res://assets/props/car_rob.png", Vector2(1560, 1060))
	await d.cam(Vector2(640, 900), 1.8, 0.8)
	var thump := d.create_tween().set_loops()
	thump.tween_property(car, "scale", Vector2(1.02, 0.97), 0.12)
	thump.tween_property(car, "scale", Vector2.ONE, 0.18)
	d.face("reggie", "down")
	d.face("player", "down")
	d.sfx("car_arrive", 0.0, 0.0)
	await d.animate(car, "position", Ch1.ROB_CAR_PARKED + Vector2(0, 4), 2.0)
	if not d.skipping:
		Audio.loop_start("car_music", "loop_car_music", -6.0)
	d.sfx("car_bump", -2.0)
	await d.animate(car, "rotation", -0.09, 0.35)
	d.shake(3.0, 0.4)
	await d.say("", "(Rob's car pulls in, music blasting.)")
	await d.say("reggie", "And here comes trouble.")
	thump.kill()
	Audio.loop_stop("car_music")
	car.scale = Vector2.ONE
	d.sfx("car_door", -2.0)

	# Rob steps out in sunglasses and a loud shirt.
	d.spawn("rob", "rob", Vector2(760, 1000), "up")
	d.cam(Vector2(470, 860), 2.4, 1.6, false)
	await d.walk("rob", [Vector2(760, 960), Vector2(540, 920), Vector2(452, 838)], 120.0)
	d.face("rob", "reggie")
	d.face("reggie", "rob")
	await d.say("rob", "Reggie! My man! Still alive, I see.")
	await d.say("reggie", "Disappointed?")
	await d.say("rob", "Never. You still owe me money. (turns to [PLAYER]) So this is the grandson.")
	d.face("rob", "player")
	d.face("player", "rob")
	await d.say("rob", "Roberto Livingston. Big Rob. Rob on the Cob, if you nasty.")
	await d.say("player", "...Rob on the Cob?")
	await d.say("rob", "Smooth on the outside, golden on the inside. Don't worry about it.")
	d.face("player", "reggie")
	await d.say("reggie", "Rob's been keeping the books. What's left of 'em.")
	await d.say("rob", "And there's not much left, I'm not gonna lie to you.")
	await d.fade_out(0.8)
