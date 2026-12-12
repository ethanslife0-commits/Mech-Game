extends StoryScene
## SCENE 8: A FAVOR (cutscene). The shop lot at dusk, orange sky. Rob leans on his car.
## Lines are from the Story Dialogue tab, word for word.


func play(d: Director) -> void:
	Ch1.dressing(d)
	Clock.set_time(19, 10)
	var car := Ch1.park_rob_car(d)
	car.rotation = -0.09
	d.spawn("rob", "rob", Vector2(842, 1010), "left")
	d.place("player", Vector2(980, 760), "down")
	d.cam(Vector2(900, 880), 2.2)
	d.ambience("loop_street", -6.0)
	await d.fade_in(1.0)
	await d.wait(0.6)

	# The cleanup's done; Rob waves the player over to the car.
	d.cam(Vector2(860, 960), 2.6, 1.8, false)
	await d.walk("player", [Vector2(960, 900), Vector2(900, 990)], 90.0)
	d.face("player", "rob")
	d.face("rob", "player")

	await d.say("rob", "Alright. Shop's clean. Now we need money. Here's how we get some.")
	await d.say("rob", "Junkyard on the edge of town. There's a truck out there somebody just bought. Paid for it, hasn't picked it up. Nice exhaust on it. I got a guy who wants that exhaust.")
	await d.say("player", "You want me to steal an exhaust.")
	await d.say("rob", "I want you to... relocate an exhaust. To a better home.")
	await d.say("player", "Rob.")
	await d.say("rob", "It's one exhaust! The man's not gonna miss what he hasn't driven yet. You go tonight. Bring your tools. Be quiet.")
	await d.say("player", "And if I get caught?")
	await d.say("rob", "Then I don't know you. Wear dark clothes.")

	# Rob drives off; the night run is next.
	d.sfx("car_door", -3.0)
	d.remove("rob")
	await d.wait(0.3)
	d.sfx("car_start", -2.0, 0.0)
	await d.wait(0.6)
	await d.animate(car, "position", Ch1.ROB_CAR_PARKED + Vector2(-900, 6), 1.6)
	d.remove_prop("rob_car")
	GameState.set_flag("has_truck")
	await d.fade_out(1.0)
	await d.caption("Later that night...", 1.6)
