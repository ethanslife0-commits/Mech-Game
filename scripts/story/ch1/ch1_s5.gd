extends StoryScene
## SCENE 5: THE RUNDOWN (cutscene on the shop map). Inside the dim, dusty shop.
## Reggie walks [PLAYER] through it, tapping things with his cane; Rob prices every problem.
## Lines are from the Story Dialogue tab, word for word.


func play(d: Director) -> void:
	Ch1.park_rob_car(d)
	d.place("player", Vector2(338, 600), "up")
	d.spawn("reggie", "reggie", Vector2(380, 560), "up")
	d.spawn("rob", "rob", Vector2(300, 630), "up")
	d.cam(Vector2(360, 520), 2.6)
	d.ambience("loop_shop", -6.0)
	await d.fade_in(0.8)

	await d.walk("reggie", [Vector2(420, 460)], 45.0)
	await _tap_cane(d)
	d.walk("player", [Vector2(380, 500)], 70.0, false)
	await d.walk("rob", [Vector2(320, 520)], 70.0)
	d.face("reggie", "player")
	await d.say("reggie", "This is it. She ain't pretty. Neither am I. We both still run.")
	d.face("rob", "reggie")
	await d.say("rob", "Barely.")

	d.cam(Vector2(560, 420), 2.6, 1.6, false)
	await d.walk("reggie", [Vector2(600, 410)], 45.0)
	await _tap_cane(d)
	d.walk("player", [Vector2(560, 450)], 70.0, false)
	await d.walk("rob", [Vector2(500, 470)], 70.0)
	d.face("reggie", "player")
	d.face("player", "reggie")
	await d.say("reggie", "Here's the deal, [PLAYER]. You clean her up, you fix her up, you get customers back through that door. Start small: oil changes, tires. You build from there.")
	d.face("rob", "down")
	await d.say("rob", "No lift, no lights, and the door's busted. Can't take customers like this.")
	d.face("rob", "reggie")
	await d.say("reggie", "So he fixes it.")
	await d.say("rob", "With what money, Reggie?")
	await d.say("reggie", "That's what you're for.")

	d.cam(Vector2(380, 320), 2.6, 1.8, false)
	await d.walk("reggie", [Vector2(360, 290)], 45.0)
	d.face("reggie", "up")
	await _tap_cane(d)
	d.walk("player", [Vector2(400, 330)], 70.0, false)
	await d.walk("rob", [Vector2(470, 340)], 70.0)
	d.face("reggie", "player")
	d.face("player", "reggie")
	await d.say("reggie", "(to [PLAYER]) And don't expect to see me around much. My knees don't do stairs, ladders or early mornings. I'll be on the phone. You need me, you call. I need you, I call.")
	await d.say("player", "That's it? That's the whole plan?")
	await d.say("reggie", "That's how I did it. Except I was better looking.")
	await d.wait(0.5)
	await d.fade_out(0.8)


## Reggie taps something with his cane.
func _tap_cane(d: Director) -> void:
	var r := d.actor("reggie")
	d.sfx("cane_tap", -2.0)
	await d.animate(r, "rotation", 0.08, 0.15)
	await d.animate(r, "rotation", 0.0, 0.12)
	d.sfx("cane_tap", -2.0)
	await d.animate(r, "rotation", 0.08, 0.12)
	await d.animate(r, "rotation", 0.0, 0.12)
