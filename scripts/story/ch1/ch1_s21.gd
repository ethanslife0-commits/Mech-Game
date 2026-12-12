extends StoryScene
## SCENE 21: LAYING LOW (a "few days later" montage). The shop with the door shut and the
## blinds closed, over several days and nights. The player sleeps on a cot in the office, a small
## TV plays the news, cruisers pass with their lights through the blinds, Rob drops off food,
## Reggie calls. Lines are from the Story Dialogue tab, word for word.

const COT := "res://assets/props2/cot.png"
const TV := "res://assets/props2/small_tv.png"
const POLICE := "res://assets/cars/police_cruiser.png"


func play(d: Director) -> void:
	var dress := Ch1.dressing(d)
	var light := Ch1.day_light(d)
	Clock.sleep()
	Clock.set_time(23, 30)
	if dress and dress.bay1_door:
		dress.bay1_door.region_enabled = false
		dress.bay1_door.visible = true
		dress.bay1_door.modulate = Color(1.15, 1.15, 1.2)
	if ResourceLoader.exists(COT):
		d.add_prop("cot", COT, Vector2(740, 600))
	if ResourceLoader.exists(TV):
		d.add_prop("tv", TV, Vector2(840, 470))
	d.place("player", Vector2(760, 590), "down")
	d.cam(Vector2(790, 520), 3.4)
	d.ambience("loop_night", -8.0)
	Audio.loop_start("tv", "loop_tv", -10.0)
	if light:
		light.hold_color(Color(0.3, 0.33, 0.52))
	await d.fade_in(1.0)
	await d.caption("A few days later.", 1.6)

	await d.say("news", "...police are still searching for a suspect in Saturday night's break-in at the Carter Falls car show...")
	await d.wait(0.6)

	# A cruiser rolls past; red and blue slide through the blinds.
	d.sfx("police_pass", -2.0, 0.0)
	var cruiser := Ch1.street_car(d, "cruiser", POLICE, Color(0.9, 0.92, 1.0), Vector2(1700, 1052))
	d.animate(cruiser, "position", Vector2(-300, 1052), 6.0, false)
	if light:
		for i in 4:
			light.hold_color(Color(0.55, 0.3, 0.42), 0.25)
			await d.wait(0.3)
			light.hold_color(Color(0.3, 0.36, 0.62), 0.25)
			await d.wait(0.3)
		light.hold_color(Color(0.3, 0.33, 0.52), 0.6)
	await d.wait(1.0)
	d.remove_prop("cruiser")
	Audio.loop_stop("tv")

	# The next day: Rob at the side door with food.
	await d.fade_out(0.8)
	Clock.sleep()
	Clock.set_time(13, 0)
	if light:
		light.hold_color(Color(0.62, 0.62, 0.72))
	d.place("player", Vector2(780, 560), "right")
	d.spawn("rob", "rob", Ch1.OFFICE_LOT_DOOR + Vector2(40, 0), "left")
	d.cam(Vector2(820, 570), 3.2)
	await d.fade_in(0.8)
	d.sfx("paper", -4.0)
	await d.say("rob", "(sliding in a takeout bag) Brought you food. Don't open the door for anybody. Including me. Wait, open it for me.")
	await d.walk("rob", [Ch1.OFFICE_LOT_DOOR + Vector2(140, 20)], 90.0)
	d.remove("rob")

	# That night, Reggie calls.
	await d.fade_out(0.8)
	Clock.set_time(22, 15)
	if light:
		light.hold_color(Color(0.3, 0.33, 0.52))
	d.place("player", Vector2(760, 590), "down")
	d.cam(Vector2(770, 570), 3.4)
	await d.fade_in(0.8)
	await d.phone_ring("reggie")
	d.phone_start("reggie")
	await d.say("reggie", "Rob told me. I'm not gonna yell. I'm too old to yell.")
	await d.say("player", "I messed up, Grandpa.")
	await d.say("reggie", "You got out. That's what matters tonight. Tomorrow you think about what you did. Tonight you sleep.")
	await d.say("reggie", "I been where you are, kid. It's a cold place. Don't move in.")
	d.sfx("phone_hangup", -4.0, 0.0)
	d.phone_end()
	await d.wait(1.0)
	await d.fade_out(1.4)
	d.remove_prop("tv")
	d.remove_prop("cot")
	# Laying low works: the heat drains away over these days.
	GameState.add_heat(-GameState.heat + 15)
	if light:
		light.release(0.1)
