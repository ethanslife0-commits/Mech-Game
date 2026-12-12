extends StoryScene
## SCENE 2: TODAY (cutscene). Ridgeline Auto Care on a rainy morning, then the job hunt.
## Lines are from the Story Dialogue tab, word for word.

const S := StoryStage.ACTOR_SCALE
const F := StoryStage.FLOOR_Y

var st: StoryStage


func setup_stage(stage: Node) -> void:
	st = stage
	st.set_backdrop("ridgeline")
	st.set_tint(Color(0.9, 0.95, 1.0))
	st.add_text("logo", "RIDGELINE AUTO CARE", Rect2(316, 196, 628, 88), 54, Color("2864b4"))
	st.add_prop("car", "car_side_silver", Vector2(1000, 650), 0.72)
	st.add_overlay("office_front", "ridgeline_front")


func play(d: Director) -> void:
	await d.fade_out(0.0)
	d.ambience("")
	d.sfx("chapter_sting", -3.0, 0.0)
	await d.caption("Chapter 1: Okahara", 2.4, "Reggie's Retail and Repair")
	var me := d.spawn("player", "player", Vector2(1040, F), "up", S)
	me.hold(load("res://assets/story/tool_916.png"), Vector2(8, -34), 1.0 / S)
	d.spawn("boss", "boss", Vector2(2250, F - 30), "left", S * 0.95)
	d.cam(Vector2(1100, 560), 0.6667)
	d.ambience("loop_shop", -4.0)
	await d.fade_in(0.8)
	await d.caption("Today", 1.4)
	d.sfx("ratchet", -4.0)
	for i in 2:
		await d.animate(me, "position:x", 1050.0, 0.15)
		await d.animate(me, "position:x", 1040.0, 0.15)

	# The boss calls him in.
	await d.walk("boss", [Vector2(1890, F - 10), Vector2(1600, F)], 220.0)
	d.face("boss", "left")
	await d.say("boss", "[PLAYER]. Office. Now.")
	me.hold(null)
	d.face("player", "right")
	await d.wait(0.4)
	d.walk("boss", [Vector2(1890, F - 10), Vector2(2380, F - 30)], 220.0, false)
	await d.walk("player", [Vector2(1890, F - 10), Vector2(2150, F - 30)], 200.0)
	d.face("boss", "left")
	d.face("player", "right")

	# Through the office window: silence for a beat, then the sound comes back.
	await d.cam(Vector2(2270, 600), 1.0, 1.4)
	await d.wait(1.8)
	await d.say("boss", "Look, I'm not gonna dance around it. We're cutting back. You're done.")
	await d.say("player", "I've been here six years.")
	await d.say("boss", "I know. And I'm sorry. Clean out your box.")

	# He walks out with his things.
	me.hold(load("res://assets/story/box_things.png"), Vector2(0, -22), 0.7 / S)
	d.face("player", "left")
	d.cam(Vector2(1300, 560), 0.6667, 2.0, false)
	await d.walk("player", [Vector2(1890, F - 10), Vector2(900, F)], 190.0)
	await d.fade_out(0.7)

	# Montage: three more shops in the rain.
	d.remove("boss")
	st.remove_prop("car")
	st.remove_prop("office_front")
	st.remove_prop("logo")
	st.set_backdrop("street")
	st.set_rain(true)
	d.ambience("loop_rain", -2.0)
	st.set_tint(Color(0.8, 0.84, 0.94))
	st.add_text("shop1", "CARTER FALLS TIRE & LUBE", Rect2(300, 160, 700, 110), 50, Color("2c3e70"))
	st.add_text("shop2", "QUICKFIX AUTO", Rect2(1450, 160, 700, 110), 60, Color("7a1f1f"))
	st.add_text("shop3", "MAIN STREET MOTORS", Rect2(2600, 160, 700, 110), 54, Color("3d5a2a"))
	st.add_text("not_hiring", "NOT HIRING", Rect2(2700, 420, 300, 120), 46, Color("c0392b"))
	d.place("player", Vector2(-60, F), "right")
	d.cam(Vector2(700, 560), 0.6667)
	await d.fade_in(0.6)

	d.spawn("owner1", "owner1", Vector2(1000, F - 10), "left", S)
	d.cam(Vector2(900, 560), 0.6667, 1.6, false)
	await d.walk("player", [Vector2(830, F)], 200.0)
	d.face("player", "right")
	await d.say("owner1", "We're good on mechanics, buddy.")
	d.walk("owner1", [Vector2(1000, F - 60)], 120.0, false)

	d.spawn("owner2", "owner2", Vector2(2120, F - 10), "left", S)
	d.cam(Vector2(2000, 560), 0.6667, 2.4, false)
	await d.walk("player", [Vector2(1950, F)], 200.0)
	d.face("player", "right")
	await d.say("owner2", "Leave a number. We'll call you.")
	d.remove("owner1")

	d.spawn("owner3", "owner3", Vector2(3260, F - 10), "left", S)
	d.cam(Vector2(3100, 560), 0.6667, 2.4, false)
	await d.walk("player", [Vector2(3080, F)], 200.0)
	d.face("player", "right")
	await d.say("owner3", "(just points at the \"NOT HIRING\" sign)")
	d.remove("owner2")

	# On the curb, rain dripping off the box.
	me.hold(null)
	st.add_prop("box", "box_things", Vector2(3620, 1014), 0.7, 0)
	await d.walk("player", [Vector2(3520, 1006)], 160.0)
	d.face("player", "down")
	await d.cam(Vector2(3420, 700), 1.0, 1.4)
	await d.say("player", "(on the curb, to himself) Great. Real great.")
	await d.wait(0.8)
	await d.fade_out(1.0)
