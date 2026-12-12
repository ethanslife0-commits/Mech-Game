extends StoryScene
## SCENE 17: PAYING ROB BACK (cutscene). The shop office, evening. The player sets a thick
## envelope on the desk; Rob counts it, rips up the loan paper, and opens the second bay.
## Lines are from the Story Dialogue tab, word for word.

const ENVELOPE := "res://assets/props2/envelope.png"


func play(d: Director) -> void:
	var dress := Ch1.dressing(d)
	if Clock.hour() < 17:
		Clock.set_time(18, 30)
	d.place("player", Vector2(812, 520), "up")
	d.spawn("rob", "rob", Vector2(776, 430), "down")
	d.cam(Vector2(790, 470), 3.2)
	await d.fade_in(0.8)

	# The envelope lands on the desk.
	if ResourceLoader.exists(ENVELOPE):
		d.add_prop("envelope", ENVELOPE, Ch1.DESK + Vector2(10, 4))
	d.sfx("check_slap", -2.0)
	GameState.spend(Economy.ROB_LOAN, "paid_rob")
	await d.say("player", "Five thousand. Every dollar.")
	for i in 3:
		d.sfx("paper", -8.0, 0.2)
		await d.wait(0.35)
	await d.say("rob", "(counting) ...four thousand nine-ninety-eight, four thousand nine-ninety-nine... five thousand.")
	d.sfx("paper_rip", -2.0, 0.0)
	d.shake(2.0, 0.2)
	await d.say("rob", "(rips the paper) You know how many people paid me back in my life? (holds up fingers) That many. And you're one of 'em.")
	GameState.set_flag("paid_rob")
	d.remove_prop("envelope")
	await d.say("rob", "So here's what we're gonna do. We open up the second bay. I know a kid who needs work. He does oil and tires. You do the real work.")
	await d.say("player", "The real work?")
	await d.say("rob", "Engines, brakes, belts. The stuff that pays.")

	# The boards come off Bay 2.
	await d.fade_out(0.6)
	d.place("player", Vector2(590, 560), "down")
	d.place("rob", Vector2(520, 600), "right")
	d.cam(Vector2(590, 620), 2.6)
	await d.fade_in(0.6)
	var boards: Sprite2D = dress.bay2_boards if dress else null
	if boards:
		d.sfx("paper_rip", -6.0)
		for i in 3:
			d.sfx("wrench_clink", -4.0, 0.2)
			d.shake(2.0, 0.15)
			await d.animate(boards, "rotation", 0.03 * (1 - 2 * (i % 2)), 0.15)
		d.sfx("tire_drop", -2.0)
		await d.animate(boards, "modulate:a", 0.0, 0.5)
		boards.queue_free()
		dress.bay2_boards = null
	GameState.set_flag("bay2_open")
	GameState.set_flag("upgrade:bay2")
	GameState.set_flag("engine_work")
	GameState.set_flag("can_hire")
	var area := d.host.call("level_node", "WalkArea") as WalkArea
	if area:
		area.rebuild()
	await d.wait(0.4)
	d.remove("rob")
	await d.toast("Bay 2 is open. Hire the apprentice at the office desk.", 3.0)
	await d.toast("Engine work unlocked: belts, brakes, batteries, alternators and more.", 3.0)
	d.cam_release(2.0)
