class_name BizLines
extends RefCounted
## Everything customers, the player and employees say during the shop loop, copied
## word for word from the design doc's Extra Voicelines tab. [PRICE], [CAR], [PART] and
## [TIME] are filled in by fill().

## Drop-off lines, each with the jobs it can lead to (one of the unlocked ones is picked,
## so early in the game "Something smells like burning" is an oil change, later it can
## be a belt too). "tire_sale" is the four-new-tires sale.
const DROP_OFF := [
	["I need an oil change. Like, yesterday.", ["oil_change"]],
	["Can you rotate my tires? I don't know what that means, but my dad says I need it.", ["tire_rotation"]],
	["I got a nail in my tire. Can you plug it, or do I need a new one?", ["tire_patch", "tire_plug"]],
	["My brakes are squealing. Like, really squealing. People turn around.", ["brake_replace"]],
	["It's making a noise. Like... a vroom, but sad.", ["exhaust_replace", "belt_replace", "tire_balance"]],
	["Check engine light's on. It's been on since March. I just got used to it.", ["air_filter", "oil_change"]],
	["Can you swap my wipers? I can't see anything when it rains.", ["wiper_replace"]],
	["My car won't start in the morning. It starts at lunch. It's a lunch car.", ["battery_recharge", "alternator_repair"]],
	["I need four new tires, the cheapest ones you got.", ["tire_sale"]],
	["Something smells like burning. Is that normal? Tell me that's normal.", ["belt_replace", "coolant_replace", "oil_change"]],
	["My AC blows hot air. In July. I'm dying.", ["coolant_replace"]],
	["Can you just look at it? I don't know what's wrong. It just feels wrong.", ["tire_balance", "windshield_repair", "fluid_refill"]],
	["My battery died again. Third time this month.", ["battery_replace", "battery_recharge"]],
	["Somebody told me you're the guy to see. Are you the guy?", ["fluid_refill", "oil_change"]],
]
## Odd-job and after-hours customers open with this one.
const GUY_TO_SEE := "Somebody told me you're the guy to see. Are you the guy?"

const ACCEPT_CHEAP := [
	"That's way better than the last place. You got a deal.",
	"Honestly? I thought it was gonna be worse. Go for it.",
]
const ACCEPT_FAIR := [
	"[PRICE]? Yeah, that's fair. Do it.",
	"Alright, go ahead. Just make it quick.",
]
const ACCEPT_GRUDGING := [
	"Fine. I need my car. Do whatever you gotta do.",
]
const HAGGLE := [
	"[PRICE]? Can you do it for less if I pay cash?",
	"Come on, man, knock a little off. I'm a regular. Well, I'm gonna be a regular.",
	"What if I bring my own [PART]?",
	"Can you do half now and half on Friday?",
	"My cousin said he could do it for half that.",
]
const TURN_DOWN := [
	"[PRICE]?! For that? No way.",
	"I'm gonna get a second opinion.",
	"Forget it. I'll just turn the radio up.",
	"That's more than the car's worth!",
	"I'll be back. (They won't be back.)",
]
const WAITING := [
	"Is there a bathroom? ...Is it clean?",
	"You got coffee? Wi-Fi? Anything?",
	"No rush. Okay, a little rush.",
]
const WAITING_LATE := "How much longer? You said [TIME]."
const WAITING_GIVE_UP := "I been waiting two hours! I'm leaving a review!"
const PICKUP_HAPPY := [
	"It runs like new! What did you do?",
	"You're a lifesaver. Seriously.",
	"I'm telling everybody about this place.",
]
## Said only when the customer actually leaves a tip.
const PICKUP_TIP := "Keep the change."
## Said only for the check-engine customer.
const PICKUP_LIGHT_OFF := "First time in a year that light's been off. I almost miss it."
const PICKUP_SLOPPY := [
	"It's still making the noise.",
	"Why is my seat all the way back?",
	"There's grease on my steering wheel. Grease!",
]
const PICKUP_PRICEY := "That cost more than you said."
const PICKUP_FURIOUS := "I'm calling the Better Business Bureau. Is that still a thing?"
const REGULAR_HELLO := [
	"Hey, it's me again! Same car, new problem.",
	"You took care of me last time. I wouldn't go anywhere else.",
]
## A happy regular sends someone else in later that day.
const REGULAR_REFERRAL := "My sister's car is making a noise too. I'm sending her your way."

const PLAYER_TO_CAR := "Alright, let's see what's wrong with you."
const PLAYER_QUOTE := "That's gonna run you about [PRICE]."
const PLAYER_TIME := "Give me [TIME] and she'll be good as new."
const PLAYER_DONE := "You're all set. Drive safe."
const PLAYER_NEED_PART := "Yeah... you're gonna need a new [PART]."
const PLAYER_WHO_DID_THIS := "Who did this to your car?"

const EMPLOYEE_DONE := "Job's done, boss."
const EMPLOYEE_LEFTY := "Uh, boss? Is it lefty loosey or lefty tighty?"
const EMPLOYEE_SLOPPY := "I didn't break it. It was already broke. I just... finished it."
const EMPLOYEE_NO_FILTERS := "We're out of oil filters."
const EMPLOYEE_CUSTOMER := "Customer in bay one is asking for you."
const EMPLOYEE_LUNCH := "Can I take my lunch? I'm taking my lunch."


## Fills in the [BRACKETS]. Missing values are left alone.
static func fill(text: String, values: Dictionary) -> String:
	var out := text
	for k in values:
		out = out.replace("[%s]" % k, str(values[k]))
	return out


static func money(n: int) -> String:
	return "$%d" % n


## In-game minutes as words, the way you'd say it to a customer: "20 minutes", "an hour".
static func duration(minutes: int) -> String:
	if minutes < 60:
		return "%d minutes" % minutes
	if minutes < 90:
		return "an hour"
	if minutes < 150:
		return "a couple hours"
	return "%d hours" % roundi(minutes / 60.0)


## The drop-off line and job for a new walk-in, picked from jobs the player can do.
## Returns [line, job_id] or [] if nothing is unlocked.
static func pick_drop_off() -> Array:
	var options: Array = []
	for entry in DROP_OFF:
		var jobs: Array = []
		for job in entry[1]:
			if _offerable(String(job)):
				jobs.append(job)
		if not jobs.is_empty():
			options.append([entry[0], jobs.pick_random()])
	if options.is_empty():
		return []
	return options.pick_random()


static func _offerable(job: String) -> bool:
	if job == "tire_sale":
		return Economy.job_unlocked("tire_install")
	return Economy.JOBS.has(job) and Economy.job_unlocked(job) and not Economy.JOBS[job].get("named", false) \
		and Economy.JOBS[job].kind in ["basic", "tires", "engine"]
