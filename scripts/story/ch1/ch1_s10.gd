extends StoryScene
## SCENE 10: PAYDAY (cutscene into the inventory tutorial). The shop, the next morning.
## Rob counts cash on the hood of his car. Lines are from the Story Dialogue tab, word for word.


func play(d: Director) -> void:
	Ch1.dressing(d)
	Clock.sleep()   # the morning after the junkyard
	Clock.set_time(8, 30)
	var car := Ch1.park_rob_car(d)
	d.spawn("rob", "rob", Vector2(720, 1000), "up")
	d.place("player", Vector2(640, 880), "down")
	d.cam(Vector2(700, 940), 2.6)
	d.ambience("loop_street", -6.0)
	await d.fade_in(0.9)

	# The exhaust is worth $250-330, depending on how clean it came off.
	var cut := GameState.take_loot("exhaust")
	if cut < 0:
		cut = int(Economy.NIGHT_LOOT.exhaust.value_min)
	d.face("player", "rob")
	await d.walk("player", [Vector2(690, 950)], 80.0)
	d.face("player", "rob")
	d.face("rob", "player")
	await d.say("rob", "Not bad for a first-timer. (counts) Here's your cut.")
	d.sfx("paper", -4.0)
	GameState.set_flag("hud_on")
	_refresh_hud(d)
	GameState.add_money(cut, "exhaust")
	await d.toast("Rob paid you $%d" % cut)
	await d.say("player", "That's it?")
	await d.say("rob", "That's it? That's MONEY. You know what this is? This is tires. This is oil. This is a business.")
	await d.say("rob", "Go in the back. Order some inventory. Tires, oil, filters. You set the prices. Too high, nobody buys. Too low, you're running a charity.")

	# Rob heads off; Reggie calls.
	d.sfx("car_door", -3.0)
	d.remove("rob")
	d.sfx("car_start", -3.0, 0.0)
	d.animate(car, "position", Ch1.ROB_CAR_PARKED + Vector2(-900, 6), 1.6, false)
	await d.wait(1.2)
	d.remove_prop("rob_car")
	await d.phone_ring("reggie")
	d.phone_start("reggie")
	await d.say("reggie", "Rob tells me you did your first job. I'm not gonna ask what it was.")
	await d.say("player", "Probably better.")
	await d.say("reggie", "Spend it smart. Tires sell themselves. Everybody's got four.")
	d.sfx("phone_hangup", -4.0, 0.0)
	d.phone_end()

	# From here the day runs: time passes, and the goals start.
	GameState.set_flag("clock_on")
	GameState.set_flag("payday_day", GameState.day)
	var office := Ch1.office(d)
	if office and office.has_method("run_inventory_tutorial"):
		d.interactive()
		d.cam_release(2.0)
		await office.run_inventory_tutorial(d)
	d.interactive()
	d.cam_release(2.0)
	await d.toast("Goal: get the shop ready. Buy the lift, the lights and a new garage door.", 3.4)
	GameState.save_game()


func _refresh_hud(d: Director) -> void:
	var hud: GameHUD = d.host.get("hud")
	if hud:
		hud.refresh()
