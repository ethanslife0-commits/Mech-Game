class_name Rumors
extends RefCounted
## Things people say at Lucky's. Rumors are what you hear when you tap someone: who's hot,
## what's for sale, what to stay away from. Chatter is the short stuff floating over the
## crowd. Rumors come from a shuffled deck so you don't hear the same one twice in a row.

const RUMORS := [
	"Cops have been parked on Route 9 all week. Somebody's been pulling cats off minivans and now everybody's hot.",
	"Junkyard put a new guy on nights. Big radio, always on. You'll hear him before he sees you.",
	"Catalytic converters are going crazy right now. Everybody wants one. Nobody wants to ask where it came from.",
	"Want rims? Wait for Friday. Somebody always rolls in with a trunk full of them.",
	"Guy two tables down swears he pulled a whole exhaust in ten minutes. He says a lot of things.",
	"Tow companies are fighting over the north side again. Don't leave anything nice parked up there.",
	"Heard a shop on Fifth got raided. Too many cars coming in at night, not enough going out.",
	"Old starters, old alternators, they sell. Nobody makes parts for those cars anymore.",
	"Racers meet out past the old mill on weekends. Loud exhaust is half the point.",
	"Somebody's buying fancy grilles and engraved badges. Paying more than they're worth, too.",
	"If a cop rolls through, keep your hood down and your hands busy. Look boring.",
	"They say the junkyard dog is all bark. I'm not the one testing it.",
	"New shops don't last long around here. The good ones, people find out about real fast.",
	"Dark tint is a ticket waiting to happen. Doesn't stop anybody.",
	"Batteries keep walking off the lot behind the bus depot. Same guy sells them back to the depot.",
	"The parts guy by the wall? Cheap. Don't ask him where anything came from. He'll tell you, and then you'll know.",
]

const CHATTER := [
	"No way.", "Ha!", "Ten minutes, tops.", "Who's buying?", "Nice rims.", "Run it again.",
	"Not a chance.", "Hear that idle?", "That's a lifter.", "It's the alternator. Always.",
	"Pass the hot sauce.", "My tow's on call.", "Cops rolled by twice.", "She's fast. Trust me.",
	"Prove it.", "Last call's at three.", "Rebuilt it myself.", "Ugh, brake dust.",
]

## When you tap the parts guy, or Rob and Dante (their own words, not the story's).
const DEALER := [
	"Used, cheap, no paperwork. You want something or you just looking?",
	"Everything here runs. Mostly. Take a look.",
	"Prices go up when the cops come around. Tonight's a good night.",
]
const ROB := [
	"Look who's out past bedtime. Grab a plate, the brisket's actually good.",
	"Every racer in town comes through here. Every racer in town needs a mechanic. Think about it.",
	"I know a guy who knows a guy. Usually it's me.",
]
const DANTE := [
	"Keep your voice down and your eyes open. Nobody here is your friend.",
	"Quiet night. Quiet's good.",
	"I've got people who need things fixed without questions. Interested?",
]

static var _deck: Array = []


static func next_rumor() -> String:
	if _deck.is_empty():
		_deck = RUMORS.duplicate()
		_deck.shuffle()
	return _deck.pop_back()


static func chatter() -> String:
	return CHATTER.pick_random()
