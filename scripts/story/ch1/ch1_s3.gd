extends StoryScene
## SCENE 3: THE CALL (cutscene into phone call). The player's apartment at night.
## Lines are from the Story Dialogue tab, word for word.

const S := StoryStage.ACTOR_SCALE
const F := StoryStage.FLOOR_Y

var st: StoryStage


func setup_stage(stage: Node) -> void:
	st = stage
	st.set_backdrop("apartment")
	st.set_tint(Color(0.82, 0.84, 0.98))
	st.add_prop("phone", "phone_table", Vector2(1010, 646), 0.9)


func play(d: Director) -> void:
	d.spawn("player", "player", Vector2(1080, F), "down", S)
	d.ambience("loop_apartment", -2.0)
	d.cam(Vector2(960, 540), 0.6667)
	await d.fade_in(0.8)
	await d.wait(1.0)

	# The phone buzzes on the table.
	var phone := st.prop("phone")
	await d.cam(Vector2(1020, 640), 1.2, 1.0)
	for i in 3:
		d.sfx("phone_buzz", -2.0, 0.0)
		for k in 3:
			await d.animate(phone, "position:x", 1016.0, 0.04)
			await d.animate(phone, "position:x", 1004.0, 0.04)
		phone.position.x = 1010
		await d.wait(0.35)
	d.face("player", "left")
	await d.wait(0.6)

	# GRANDPA REGGIE. They haven't talked in years. He almost lets it ring out.
	await d.phone_ring("reggie", "Grandpa Reggie")
	d.phone_start("reggie", "Grandpa Reggie")
	await d.say("reggie", "[PLAYER]? It's your grandpa. ...You there?")
	await d.say("player", "Yeah. I'm here. It's been a while.")
	await d.say("reggie", "It has. That's on me. I'll keep it short, I know you're busy.")
	await d.say("player", "I'm really not.")
	await d.say("reggie", "Heard about the job. Carter Falls is a small town, kid. Word travels faster than my old Buick.")
	await d.say("reggie", "Here's the thing. The bank's breathing down my neck. I owe 'em about five grand on the shop. If I don't get Reggie's Retail and Repair running again, they take it.")
	await d.say("player", "Grandpa, I don't have five grand.")
	await d.say("reggie", "I didn't ask you for money. I'm asking for your hands. I can't pay you hourly. I can't pay nobody hourly. But if you get her running, she's yours.")
	await d.say("player", "...The shop?")
	await d.say("reggie", "The shop. Come by tomorrow morning. I want you to meet my manager, Rob. He'll get you squared away.")
	await d.say("player", "You have a manager?")
	await d.say("reggie", "Had to. Somebody's gotta count the money. Back when there was money.")
	await d.say("reggie", "Tomorrow, kid. Don't be late. I'm old. I could go any minute.")
	await d.say("player", "That's not funny.")
	await d.say("reggie", "It's a little funny.")
	d.sfx("phone_hangup", -2.0, 0.0)
	await d.say("", "(Click.)")
	d.phone_end()
	await d.wait(0.8)
	await d.fade_out(1.0)
