class_name ShopTalk
extends RefCounted
## The conversations at the counter: hearing the problem, inspecting, quoting and haggling,
## and getting paid. Lines come from BizLines (word for word from the design doc).
## Every function here is awaited while the shop holds the "business" input lock.

## Chance the player wonders out loud who did this to the car, after inspecting it.
const WHO_DID_THIS_CHANCE := 0.12
const TIP_CHANCE := 0.3
const REFERRAL_CHANCE := 0.5
const BECOME_REGULAR_CHANCE := 0.4

var biz: ShopBusiness
var d: Director


func _init(business: ShopBusiness) -> void:
	biz = business
	d = business.director


# ================================================================ saying things
## A customer's line in the dialogue box, with their face and voice.
func customer_says(v: CustomerVisit, text: String) -> void:
	show_customer_line(v, text)
	await d.dialogue_box().line_done
	Audio.stop_speaking()
	d.dialogue_box().hide_box()


## Shows the line without waiting (so choices can be picked while it's on screen).
func show_customer_line(v: CustomerVisit, text: String) -> void:
	var line := Cast.fill(BizLines.fill(text, values(v)))
	d.dialogue_box().show_line(v.display_name(), v.look, line)
	Audio.speak(v.voice, line, text)
	if v.person:
		v.person.face_point(biz.player.global_position)


func player_says(v: CustomerVisit, text: String) -> void:
	await d.say("player", BizLines.fill(text, values(v)))


func values(v: CustomerVisit) -> Dictionary:
	var part := v.headline_part()
	return {
		"PRICE": BizLines.money(v.price),
		"PART": part if part != "" else "part",
		"TIME": BizLines.duration(v.promised if v.promised > 0 else v.minutes()),
		"CAR": v.model,
	}


# ================================================================ drop-off
## A walk-in: their problem, a look at the car, the quote. True = they left the car.
func walk_in(v: CustomerVisit) -> bool:
	if not v.regular.is_empty():
		await customer_says(v, BizLines.REGULAR_HELLO.pick_random())
	await customer_says(v, v.drop_line)
	if v.named_id != "":
		var lines: Array = v.named().get("call_lines", [])
		for i in range(1, lines.size()):
			await customer_says(v, String(lines[i]))
	await inspect(v)
	if v.named_id != "":
		await player_says(v, "Alright. It's the %s." % v.job_name().to_lower())
	return await quote(v)


## "Alright, let's see what's wrong with you." and the quick inspect mini-game.
func inspect(v: CustomerVisit) -> void:
	await player_says(v, BizLines.PLAYER_TO_CAR)
	if v.tire_sale:
		return
	if v.named_id != "":
		# Named customers have one real fault: work it out from clues.
		var fault: String = String(v.named().get("true_fault", ""))
		await MiniGames.play(biz, "diagnose", {"difficulty": 0.1, "title": "Diagnose the car", "fault": fault})
	else:
		await MiniGames.play(biz, "inspect", {"difficulty": 0.1, "title": "Inspect the car"})
	if randf() < WHO_DID_THIS_CHANCE:
		await player_says(v, BizLines.PLAYER_WHO_DID_THIS)
	if v.headline_part() != "":
		await player_says(v, BizLines.PLAYER_NEED_PART)


## A job-board customer: the deal was made over the phone, so no haggling.
## introduced = the story's intro scene just had them explain the job.
func arranged(v: CustomerVisit, introduced := false) -> bool:
	if not introduced:
		await customer_says(v, BizLines.GUY_TO_SEE)
		await player_says(v, BizLines.PLAYER_TO_CAR)
	v.price = v.fixed_pay
	return true


## The quote screen, then the customer's answer (accept, haggle or walk).
## tutorial: they can't walk away; too high gets a haggle line and a tip to go lower.
## Returns true when there's a deal (v.price is set).
func quote(v: CustomerVisit, tutorial := false) -> bool:
	var tip := "Set your price with - and +, then Offer. Close to fair keeps customers coming back." if tutorial else ""
	while true:
		var ui := QuoteUI.new(v, {"show_fair": true, "can_decline": false, "stock_warning": false, "hint": tip} if tutorial else {})
		biz.ui_root().add_child(ui)
		var offered: int = await ui.done
		GameState.add_stat("quotes_given")
		if offered < 0:
			return false
		v.price = offered
		await player_says(v, BizLines.PLAYER_QUOTE)
		var j := QuoteJudge.judge(offered, v.fair_price(), GameState.respect, v.mood,
			not v.regular.is_empty(), GameState.heat, v.named())
		var ratio: float = j.ratio
		var named := v.named()
		match String(j.verdict):
			"accept":
				await customer_says(v, NamedCustomers.reply(named, "accepted", _accept_line(ratio)))
				_remember_price(v)
				return true
			_ when tutorial:
				await customer_says(v, _haggle_line(v))
				tip = "Too high for this customer. Lower your price and offer again."
			"haggle":
				if await _haggle(v, int(j.counter)):
					_remember_price(v)
					return true
				return false
			_:
				await customer_says(v, NamedCustomers.reply(named, "too_high", BizLines.TURN_DOWN.pick_random()))
				GameState.add_respect(QuoteJudge.respect_for_refusal(ratio))
				return false
	return false


## They counter. You take it, or stick to your price and see if they fold.
func _haggle(v: CustomerVisit, counter: int) -> bool:
	show_customer_line(v, _haggle_line(v))
	var pick := await ChoicePopup.ask(biz.ui_root(), "They'd pay %s" % BizLines.money(counter),
		["Deal at %s" % BizLines.money(counter), "No, %s" % BizLines.money(v.price)])
	Audio.stop_speaking()
	d.dialogue_box().hide_box()
	if pick == 0:
		v.price = counter
		await customer_says(v, BizLines.ACCEPT_FAIR[1])
		return true
	if QuoteJudge.folds_after_haggle(GameState.respect, v.mood):
		await customer_says(v, BizLines.ACCEPT_GRUDGING[0])
		return true
	await customer_says(v, NamedCustomers.reply(v.named(), "too_high", BizLines.TURN_DOWN.pick_random()))
	return false


func _accept_line(ratio: float) -> String:
	if ratio <= QuoteJudge.BARGAIN:
		return BizLines.ACCEPT_CHEAP.pick_random()
	if ratio <= QuoteJudge.HONEST:
		return BizLines.ACCEPT_FAIR.pick_random()
	return BizLines.ACCEPT_GRUDGING[0]


## A haggle line that makes sense for this job ("bring my own [PART]" needs a part).
func _haggle_line(v: CustomerVisit) -> String:
	var lines: Array = []
	for l in BizLines.HAGGLE:
		if l.contains("[PART]") and v.headline_part() == "":
			continue
		lines.append(l)
	return lines.pick_random()


func _remember_price(v: CustomerVisit) -> void:
	GameState.set_price("tire_sale" if v.tire_sale else v.job_id, v.price)


## "Give me [TIME] and she'll be good as new."
func promise(v: CustomerVisit) -> void:
	v.promised = v.minutes()
	await player_says(v, BizLines.PLAYER_TIME)


# ================================================================ pickup
## "You're all set. Drive safe." Their reaction, then the money. Returns what they paid.
func pickup(v: CustomerVisit) -> int:
	await player_says(v, BizLines.PLAYER_DONE)
	var ratio := 1.0 if v.is_arranged() else v.ratio()
	var happy := QuoteJudge.happy(ratio, v.quality)
	var tip := 0
	if happy and v.payer == "customer" and randf() < TIP_CHANCE:
		tip = maxi(5, QuoteJudge.round_to_5(v.price * 0.1))
	await customer_says(v, _pickup_line(v, happy, ratio, tip))
	if happy and not v.regular.is_empty() and randf() < REFERRAL_CHANCE:
		await customer_says(v, BizLines.REGULAR_REFERRAL)
		ShopRecords.add_arrival(randi_range(60, 150))
	if happy and v.regular.is_empty() and v.cast_id == "" and randf() < BECOME_REGULAR_CHANCE:
		ShopRecords.add_regular(v)
	return biz.settle(v, tip)


func _pickup_line(v: CustomerVisit, happy: bool, ratio: float, tip: int) -> String:
	if happy:
		if tip > 0:
			return BizLines.PICKUP_TIP
		if v.drop_line.begins_with("Check engine"):
			return BizLines.PICKUP_LIGHT_OFF
		return BizLines.PICKUP_HAPPY.pick_random()
	var sloppy := v.quality < 0.55
	if sloppy and ratio > QuoteJudge.GOUGE:
		return BizLines.PICKUP_FURIOUS
	if sloppy:
		return BizLines.PICKUP_SLOPPY.pick_random()
	return BizLines.PICKUP_PRICEY
