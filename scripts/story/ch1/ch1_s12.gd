extends StoryScene
## SCENE 12: FIRST CUSTOMER (in-game, the quoting tutorial). A beat-up sedan pulls in.
## Listen to the problem, inspect the car, set a price, do the oil change, get paid.
## Rob shows up to "supervise". Uses the shop's own pieces (ShopBusiness), so this is the
## same loop every later customer goes through. Lines are from the Story Dialogue tab,
## word for word; the price reactions come from the Extra Voicelines (BizLines).

## The player says "twenty minutes", so that's how long the job takes here.
const PROMISED_MINUTES := 20
## A starter kit if the shelves are bare, so the tutorial can't get stuck.
const STARTER_KIT := {"oil": 3, "oil_filter": 3}


func play(d: Director) -> void:
	var biz := Ch1.business(d) as ShopBusiness
	if biz == null:
		push_error("Scene 12 needs the shop business")
		return
	var player := d.actor("player") as Player
	biz.scene_uses_shop = true
	d.interactive()
	d.cam_release(2.0)
	GameState.set_flag("open_for_business")

	# A beat-up sedan pulls into the lot.
	var v := biz.make_visit("oil_change", {"cast": "customer_first", "car": "sedan_beat_up", "scripted": true}, 0)
	v.mood = 0.0
	v.promised = PROMISED_MINUTES
	await biz.arrive(v)
	d.release_input()
	d.show_hint("Your first customer! Tap them to see what they need.")
	await v.person.used
	d.hide_hint()
	d.take_input()
	_face(player, v)

	await d.say("customer_first", "Hey, you open? Sign says open. Never seen this place open.")
	await d.say("player", "We're open. What can I do for you?")
	await d.say("customer_first", "Oil light's been on for... a while. A long while. Is that bad?")
	await d.say("player", "Let me take a look.")
	await MiniGames.play(biz, "inspect", {"difficulty": 0.0, "title": "Inspect the car"})
	await d.say("player", "Oil change and a filter. I can have it done in twenty minutes.")
	await d.say("customer_first", "How much?")
	await biz.talk.quote(v, true)

	# The oil change. Make sure there's oil and a filter on the shelf.
	if GameState.stock_of("oil") < 1 or GameState.stock_of("oil_filter") < 1:
		for k in STARTER_KIT:
			GameState.add_stock(k, STARTER_KIT[k])
		d.toast("Got: a starter kit (3 oil, 3 oil filters)")
	await biz.send_to_bay(v)
	d.release_input()
	d.show_hint("Tap the car in Bay 1 to do the oil change.")
	while true:
		await v.car.used
		d.hide_hint()
		if await biz.work_on(v):
			break
		d.show_hint("Tap the car in Bay 1 to do the oil change.")
	d.take_input()

	# Twenty minutes later. Rob wanders over to "supervise".
	d.spawn("rob", "rob", Vector2(1180, 1000), "up")
	d.walk("rob", [Vector2(1180, 880), Vector2(1010, 760)], 70.0, false)
	await biz.fast_forward(v, PROMISED_MINUTES)
	d.release_input()
	d.show_hint("Done! Tap the customer to get paid.")
	await v.person.used
	d.hide_hint()
	d.take_input()
	_face(player, v)

	await d.say("customer_first", "(paying) Hey, this place used to be Reggie's, right? My dad brought his truck here.")
	biz.settle(v)
	await d.say("player", "Still is.")
	await d.walk("rob", [player.global_position + Vector2(-26, -16)], 90.0)
	d.face("rob", "player")
	await d.say("rob", "(counting the money over [PLAYER]'s shoulder) First customer. I'm framing that dollar. Actually, no, I'm keeping it.")

	biz.drive_off(v)
	await d.walk("rob", [Vector2(1010, 820), Vector2(1180, 1000)], 90.0)
	d.remove("rob")
	biz.scene_uses_shop = false


func _face(player: Player, v: CustomerVisit) -> void:
	player.stop()
	player.rig.face_direction(v.person.global_position - player.global_position)
	v.person.face_point(player.global_position)
