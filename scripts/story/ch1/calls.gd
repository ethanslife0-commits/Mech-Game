extends RefCounted
## Chapter 1 phone calls that play between goals (see Story.CALLS for when).
## Lines are from the Story Dialogue tab, word for word.
## "then" = a function below that runs after the call (e.g. adds a part request).

const CALLS := {
	"call_radiator": {"who": "rob", "lines": [
		["rob", "My guy needs a radiator. Junkyard. You know the drill."],
	], "then": "request_radiator"},
	"call_noodles": {"who": "reggie", "lines": [
		["reggie", "You eating? Don't tell me noodles. Noodles ain't food."],
	]},
	"call_starter": {"who": "reggie", "lines": [
		["reggie", "Old friend of mine needs a starter for his Ford. Pays cash. Says he'll throw in a pie."],
	], "then": "request_starter"},
	"call_lift": {"who": "rob", "lines": [
		["rob", "Lift's installed? Look at you. Moving up. Literally."],
	]},
	"call_talk": {"who": "reggie", "lines": [
		["reggie", "People are talking about the shop. Good talk. First time in years."],
	]},
	"call_tire_machine": {"who": "rob", "lines": [
		["rob", "The tire machine is a money printer, I'm telling you. Buy the tire machine."],
	]},
	"call_spotted": {"who": "dante", "lines": [
		["dante", "Heard you got spotted. That's heat. Lay low a few days. Do clean work. Let it cool off."],
	]},
}


## Part requests show on the office job board; bring the part from a night run to get paid.
## Format: flags["request:<loot id>"] = {from, pay_min, pay_max, extra}
static func request_radiator() -> void:
	GameState.set_flag("request:radiator", {"from": "rob", "pay_min": 200, "pay_max": 280, "extra": ""})


static func request_starter() -> void:
	GameState.set_flag("request:starter", {"from": "reggie", "pay_min": 160, "pay_max": 220, "extra": "pie"})
