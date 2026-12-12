extends StoryScene
## SCENE 6: THE CHECK (cutscene into in-game). The tiny office. Rob lends $5,000, the shop
## goes in [PLAYER]'s name, then: Name Your Shop, and hang the Certificate of Ownership.
## Lines are from the Story Dialogue tab, word for word.


func play(d: Director) -> void:
	var dress := Ch1.dressing(d)
	Ch1.park_rob_car(d)
	d.place("player", Vector2(812, 560), "up")
	d.spawn("rob", "rob", Vector2(792, 452), "down")
	d.spawn("reggie", "reggie", Vector2(740, 562), "up")
	d.cam(Vector2(776, 500), 3.2)
	await d.fade_in(0.8)

	if not GameState.has_flag("ch1_named_shop"):
		d.sfx("check_slap", 0.0)
		await d.say("", "(Rob slaps a check for $5,000 on the desk.)")
		d.shake(4.0, 0.2)
		await d.say("rob", "Five thousand dollars. Pays off the bank, and the shop goes in your name.")
		await d.say("player", "You're just giving me five grand?")
		await d.say("rob", "Giving? No, no, no. Lending. I would die about a buck, man. I would cry about a buck. Five grand? I'd haunt you.")
		await d.say("reggie", "He means it. He'll haunt you.")
		await d.say("rob", "You pay me back when the shop's making money. Deal?")
		await d.say("player", "Deal.")
		d.sfx("paper", -4.0)
		await d.say("reggie", "(signing) There. She's yours now. Name her whatever you want. I won't cry. (pause) Much.")

		# Name Your Shop (can't be skipped).
		d.interactive()
		var dialog := NameShopDialog.new()
		d.ui_root().add_child(dialog)
		await dialog.done
		GameState.set_flag("ch1_named_shop")
		GameState.set_flag("loan_rob", 5000)
		GameState.add_item("certificate")
		GameState.save_game()
		if dress:
			dress.sign_label.refresh()
		await d.toast("Got: Certificate of Ownership")
		await d.wait(1.6)

	d.interactive()
	if dress and dress.cert_spot.current_item() == "":
		# Tutorial: hang the certificate on the office wall.
		d.show_hint("Tap the glowing spot on the office wall to hang your Certificate of Ownership.")
		dress.cert_spot.set_waiting(true)
		d.cam_release(2.6)
		d.release_input()
		await dress.cert_spot.hung
		d.take_input()
		d.hide_hint()
		d.face("reggie", "player")
		await d.say("reggie", "Hang it straight. Crooked frames are bad luck. Probably.")
	d.cam_release(2.0)
