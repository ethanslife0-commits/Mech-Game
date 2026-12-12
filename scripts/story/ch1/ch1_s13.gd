extends StoryScene
## SCENE 13: MEET DANTE (phone call into cutscene). Night, then the shop lot after closing.
## A black luxury car idles under the one working streetlight. Dante steps out and circles
## the shop, judging it. This turns on heat, odd jobs and the night spots.
## Lines are from the Story Dialogue tab, word for word.

const CAR_ART := "res://assets/cars/luxury_black.png"


func play(d: Director) -> void:
	Ch1.dressing(d)
	if Clock.hour() < 21 and Clock.hour() >= 4:
		Clock.set_time(21, 40)
	d.place("player", Vector2(900, 640), "down")
	d.cam(Vector2(900, 640), 2.4)
	await d.fade_in(0.6)

	await d.phone_ring("reggie")
	d.phone_start("reggie")
	await d.say("reggie", "Shop's doing good. Real good. So it's time you met somebody. He's gonna stop by tonight. Be polite. Don't ask him where he's from.")
	await d.say("player", "Who is he?")
	await d.say("reggie", "A friend. Sort of. Just be polite.")
	d.sfx("phone_hangup", -4.0, 0.0)
	d.phone_end()
	await d.fade_out(0.6)

	# Later. The car rolls in under the streetlight and idles.
	Clock.set_time(23, 10)
	d.place("player", Vector2(980, 820), "down")
	var car := d.add_prop("dante_car", CAR_ART if ResourceLoader.exists(CAR_ART) else "res://assets/props/car_rob.png",
		Vector2(1700, 1052))
	if not ResourceLoader.exists(CAR_ART):
		car.modulate = Color(0.22, 0.22, 0.26)
	# Art cars face up; on the street they drive left. (The stand-in already faces left.)
	car.rotation = -PI / 2.0 if ResourceLoader.exists(CAR_ART) else 0.0
	d.cam(Vector2(1180, 960), 2.0)
	await d.fade_in(0.8)
	d.sfx("car_arrive", -8.0, 0.0)
	await d.animate(car, "position", Vector2(1240, 1052), 2.6)
	await d.wait(1.2)
	d.sfx("car_door", -3.0)
	d.spawn("dante", "dante", Vector2(1200, 1000), "up")
	await d.wait(0.6)

	# He circles the shop slowly, judging it.
	d.cam(Vector2(900, 800), 1.6, 3.0, false)
	await d.walk("dante", [Vector2(1100, 900), Vector2(900, 880), Vector2(700, 860), Vector2(560, 820)], 55.0)
	d.face("dante", "up")
	await d.wait(1.0)
	await d.walk("dante", [Vector2(700, 860), Vector2(900, 860)], 55.0)
	d.face("dante", "player")
	d.face("player", "dante")
	await d.cam(Vector2(940, 840), 2.8, 1.0)

	await d.say("dante", "So you're Reggie's grandson. Shop looks better than I heard. Heard it was a dump.")
	await d.say("player", "It was.")
	await d.say("dante", "Dante. People call me Rhythms. Don't ask why.")
	await d.say("player", "Why?")
	await d.wait(0.8)
	await d.say("dante", "(stares) What'd I just say?")
	await d.say("dante", "I'm new in Carter Falls. Got money, got customers, got needs. Things people can't find at a store. Parts, favors, problems. You fix cars. I need cars fixed. And sometimes un-fixed.")
	await d.say("player", "What's that mean?")
	await d.say("dante", "Means I pay good. Better than oil changes.")
	await d.say("dante", "But I'm gonna tell you like I'd tell my own: the more you work for me, the hotter you get. Cops notice. People notice. Heat's real. You get too hot, you burn.")
	GameState.set_flag("heat_on")
	var hud: GameHUD = d.host.get("hud")
	if hud:
		hud.refresh()
	await d.say("dante", "Rule one: I don't know you. Rule two: you don't know me. Rule three: if you get caught, see rule one.")

	# He leaves the way he came.
	await d.walk("dante", [Vector2(1200, 1000)], 70.0)
	d.remove("dante")
	d.sfx("car_door", -3.0)
	d.sfx("car_start", -6.0, 0.0)
	await d.animate(car, "position", Vector2(-300, 1052), 2.4)
	d.remove_prop("dante_car")
	await d.wait(0.8)

	await d.phone_ring("rob")
	d.phone_start("rob")
	await d.say("rob", "You met Dante? Okay. Okay. Listen. Me and Reggie got you started. From here, you're running this. I'll still answer the phone. Mostly.")
	d.sfx("phone_hangup", -4.0, 0.0)
	d.phone_end()

	# What opens up now.
	GameState.set_flag("odd_jobs")
	GameState.set_flag("luckys_open")
	await d.toast("Heat is on: shady work and getting spotted raise it.", 3.0)
	await d.toast("New: odd jobs on the office job board, and Lucky's Pit Stop at night.", 3.2)
	d.cam_release(2.0)
