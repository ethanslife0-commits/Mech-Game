extends StoryScene
## SCENE 16: THE HANGOUT SPOT. Rob brings the player to Lucky's Pit Stop for the first time:
## string lights, a food truck, the jukebox, street cars with their hoods up. The first time
## Rob, Dante and the player are in one place off the clock. Lines word for word.


func play(d: Director) -> void:
	var me := d.actor("player")
	var at := me.global_position if me else Vector2(700, 860)
	d.spawn("rob", "rob", at + Vector2(-60, 10), "up")
	d.spawn("dante", "dante", at + Vector2(110, -150), "down")
	d.face("player", "up")
	d.cam(at + Vector2(0, -120), 1.4)
	await d.cam(at + Vector2(0, -260), 1.1, 2.2)
	await d.cam(at + Vector2(0, -60), 2.4, 1.2)
	d.face("rob", "player")
	await d.say("rob", "This is where the real business happens. Not the shop. Here.")
	await d.walk("dante", [at + Vector2(80, -40)], 60.0)
	d.face("dante", "player")
	d.face("player", "dante")
	await d.say("dante", "Here's where you hear things. What's for sale, who's hot, who's looking.")
	d.face("player", "rob")
	await d.say("rob", "And the food's terrible.")
	await d.say("dante", "The food's terrible.")
	await d.wait(0.4)
	# They drift off into the crowd.
	d.walk("rob", [at + Vector2(-260, -240)], 80.0, false)
	await d.walk("dante", [at + Vector2(320, -260)], 70.0)
	d.remove("rob")
	d.remove("dante")
	d.cam_release(2.0)
