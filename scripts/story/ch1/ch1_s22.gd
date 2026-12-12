extends StoryScene
## SCENE 22: A NEW LEASE (cutscene, the end of Chapter 1). The morning after the heat cools down;
## sunlight comes back through the blinds. Rob brings a flyer for a garage across town, the player
## signs, hangs the second certificate next to the first, and the sign out front shines again.
## Lines are from the Story Dialogue tab, word for word.

const FLYER := "res://assets/props2/flyer.png"


func play(d: Director) -> void:
	var dress := Ch1.dressing(d)
	var light := Ch1.day_light(d)
	Clock.sleep()
	Clock.set_time(8, 10)
	if light:
		light.hold_color(Color(0.6, 0.6, 0.7))
	d.place("player", Vector2(780, 560), "up")
	d.spawn("rob", "rob", Ch1.OFFICE_LOT_DOOR + Vector2(60, 10), "left")
	d.cam(Vector2(800, 520), 3.2)
	await d.fade_in(1.0)
	# Sunlight comes back through the blinds.
	if light:
		light.hold_color(Color(1.0, 0.94, 0.84), 2.0)
	await d.walk("rob", [Vector2(830, 520)], 80.0)
	d.face("rob", "player")
	d.face("player", "rob")
	if ResourceLoader.exists(FLYER):
		d.add_prop("flyer", FLYER, Ch1.DESK + Vector2(-6, 2))
	d.sfx("paper", -4.0)
	await d.say("rob", "Got something for you. Garage for lease, across town. Good spot, good price. New place, new start, while things cool down here.")
	await d.say("player", "Two shops?")
	await d.say("rob", "Two shops. I'll keep this one running. That's what managers do.")

	# He signs.
	d.face("player", "up")
	d.sfx("paper", -2.0)
	await d.wait(0.5)
	d.sfx("check_slap", -6.0)
	await d.say("", "(He signs.)")
	d.remove_prop("flyer")
	GameState.set_flag("ch1_second_shop")
	GameState.add_item("certificate2")
	await d.toast("Got: Certificate of Ownership (Shop 2)")

	# Hang it next to the first one, then step back and look at both.
	if dress and dress.cert_spot2:
		d.interactive()
		d.release_input()
		d.show_hint("Hang the new certificate next to the first one.")
		dress.cert_spot2.set_waiting(true)
		await dress.cert_spot2.hung
		d.hide_hint()
		d.take_input()
		d.set_skippable(true)
	await d.walk("player", [Vector2(822, 500)], 50.0)
	d.face("player", "up")
	await d.cam(Vector2(822, 400), 4.2, 1.6)
	await d.wait(1.4)

	await d.phone_ring("reggie")
	d.phone_start("reggie")
	await d.say("reggie", "Rob says you signed something.")
	await d.say("player", "A second shop.")
	await d.wait(0.6)
	await d.say("reggie", "(long pause) Two shops. Your grandpa never had two shops.")
	await d.say("player", "Guess I'm better looking.")
	await d.say("reggie", "(laughs) Don't push it.")
	d.sfx("phone_hangup", -4.0, 0.0)
	d.phone_end()
	d.remove("rob")

	# Final shot: the sign out front, repainted, shining like it did in Scene 1.
	await d.fade_out(0.8)
	GameState.set_flag("sign_fixed")
	if dress:
		dress.sign_label.refresh()
	d.cam(Vector2(1238, 820), 3.0)
	if light:
		light.hold_color(Color(1.0, 0.9, 0.74))
	await d.fade_in(1.0)
	d.sfx("chapter_sting", -3.0, 0.0)
	await d.cam(Vector2(900, 700), 1.0, 3.0)
	await d.wait(0.8)
	await d.fade_out(1.2)
	GameState.set_flag("ch1_complete")
	await d.caption("CHAPTER 1 COMPLETE", 3.0, "Reggie's Retail and Repair")
	if light:
		light.release(0.1)
	await d.fade_in(0.8)
	d.cam_release(2.0)
