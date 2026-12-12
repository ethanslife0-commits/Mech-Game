extends StoryScene
## SCENE 1: BACK THEN (cutscene). Reggie's shop years ago, a summer afternoon.
## Lines are from the Story Dialogue tab, word for word.

const S := StoryStage.ACTOR_SCALE
const K := StoryStage.KID_SCALE
const F := StoryStage.FLOOR_Y

var st: StoryStage
var letters: Array[Label] = []


func setup_stage(stage: Node) -> void:
	st = stage
	st.set_backdrop("flashback_garage")
	st.set_tint(Color(1.0, 0.9, 0.74))
	st.add_prop("car", "car_side_red", Vector2(1060, 992), 0.72)
	st.add_prop("legs", "creeper_legs", Vector2(1560, 994), 1.2)
	var arm := st.add_prop("arm", "reggie_arm", Vector2(1450, 972), 1.25)
	arm.scale.y = 0.0
	st.add_prop("dollar", "dollar", Vector2(2420, 604), 1.0)


func play(d: Director) -> void:
	var kid := d.spawn("kid", "kid", Vector2(1790, F), "left", K)
	d.cam(Vector2(1300, 560), 0.6667)
	d.ambience("loop_shop", -4.0)
	d.sfx("whoosh", -6.0)
	await d.caption("Back Then", 1.6)
	await d.cam(Vector2(1520, 690), 0.95, 2.2)

	# Reggie's hand comes out from under the car.
	await d.animate(st.prop("arm"), "scale:y", 1.25, 0.4)
	await d.say("reggie_young", "Hand me the 9/16th.")
	await d.walk("kid", [Vector2(1580, F)], 90.0)
	d.face("kid", "left")
	kid.hold(load("res://assets/story/tool_10mm.png"), Vector2(-10, -26), 1.0 / K)
	d.sfx("wrench_clink", -3.0)
	await d.say("kid", "(hands one over)")
	await d.say("reggie_young", "That's a 10mm. The other one.")
	kid.hold(load("res://assets/story/screwdriver.png"), Vector2(-10, -26), 1.0 / K)
	d.sfx("wrench_clink", -5.0, 0.15)
	await d.say("kid", "(hands over another)")
	await d.say("reggie_young", "...That's a screwdriver, kid.")
	kid.hold(null)

	# Reggie rolls out, grinning.
	await d.say("", "(Reggie rolls out from under the car, grinning.)")
	d.animate(st.prop("arm"), "scale:y", 0.0, 0.2, false)
	d.sfx("creeper_roll", -2.0)
	await d.animate(st.prop("legs"), "position:x", 1760.0, 0.5)
	st.remove_prop("legs")
	d.spawn("reggie", "reggie_young", Vector2(1720, F), "left", S)
	d.face("kid", "right")
	await d.wait(0.3)
	await d.say("reggie_young", "Look here. Everything looks the same till you learn it. That's the whole trick to life.")
	await d.say("kid", "Can I do one?")
	await d.say("reggie_young", "You can do one. Lefty loosey, righty tighty. Put your back in it.")

	# The kid tightens a lug nut with Reggie's hands over his.
	d.walk("kid", [Vector2(1350, F)], 90.0, false)
	await d.walk("reggie", [Vector2(1440, F)], 80.0)
	d.face("kid", "left")
	d.face("reggie", "left")
	kid.hold(load("res://assets/story/tool_916.png"), Vector2(-12, -24), 1.0 / K)
	await d.cam(Vector2(1360, 720), 1.15, 0.8)
	await d.say("", "(The kid tightens the lug nut with Reggie's hands over his.)")
	d.sfx("ratchet", -2.0)
	for i in 3:
		await d.animate(kid, "rotation", -0.05, 0.12)
		await d.animate(kid, "rotation", 0.0, 0.12)
	kid.hold(null)
	await d.say("reggie_young", "Now that's a mechanic.")

	# The customer pays at the counter.
	d.spawn("customer", "customer_flashback", Vector2(-120, F), "right", S)
	d.cam(Vector2(2060, 640), 0.8, 1.6, false)
	d.walk("reggie", [Vector2(2440, F)], 150.0, false)
	d.walk("kid", [Vector2(2310, F)], 140.0, false)
	await d.walk("customer", [Vector2(2080, F)], 520.0)
	d.face("customer", "right")
	d.face("reggie", "left")
	d.face("kid", "left")
	await d.say("customer_flashback", "Thanks, Reggie. Always good work.")
	await d.say("reggie_young", "Always will be.")
	d.walk("customer", [Vector2(-200, F)], 300.0, false)

	# His first paycheck.
	d.face("kid", "right")
	await d.say("", "(Reggie slides a dollar across the counter.)")
	d.sfx("paper", -6.0)
	await d.animate(st.prop("dollar"), "position:x", 2320.0, 0.6)
	await d.say("reggie_young", "Your first paycheck. Don't spend it all in one place.")
	st.remove_prop("dollar")
	d.face("kid", "down")
	kid.hold(load("res://assets/story/dollar.png"), Vector2(0, -74), 0.9 / K)
	await d.cam(Vector2(2340, 560), 1.2, 0.8)
	await d.wait(0.6)
	await d.say("kid", "I'm gonna work here forever.")
	await d.say("reggie_young", "(laughs) Forever's a long time. Let's start with Tuesday.")

	# Pull back to the sign. The colors drain, the paint peels, a letter falls.
	d.ambience("")
	await d.fade_out(0.6)
	d.remove("kid")
	d.remove("reggie")
	d.remove("customer")
	st.remove_prop("car")
	st.remove_prop("arm")
	st.set_backdrop("shop_front")
	var faded := st.add_prop("faded", "shop_front_faded", Vector2(1100, 1080), 1.0, -5)
	faded.modulate.a = 0.0
	letters = st.add_sign("sign", "REGGIE'S RETAIL AND REPAIR", Rect2(364, 182, 1472, 186), 104)
	await d.cam(Vector2(1100, 330), 1.1)
	await d.fade_in(0.8)
	await d.wait(1.0)
	await d.cam(Vector2(1100, 540), 0.6667, 2.6)
	d.animate(faded, "modulate:a", 1.0, 3.0, false)
	for l in letters:
		d.animate(l, "modulate", Color(0.75, 0.7, 0.68), 3.0, false)
	d.sfx("flashback_drain", -3.0, 0.0)
	await st.set_drain(0.85, 3.0)
	if not d.skipping:
		d.sfx("sign_letter", -1.0, 0.0)
		await st.drop_letter(letters[11])
	await d.wait(1.0)
	await d.fade_out(1.2)
