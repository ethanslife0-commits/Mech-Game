extends StoryScene
## SCENE 19: THE BIG JOB (cutscene, the start of the Chapter 1 finale). Lucky's, late at night.
## Dante is calm, but serious for the first time. Lines word for word.

const TABLE := Vector2(900, 600)


func play(d: Director) -> void:
	if not (Clock.hour() >= 23 or Clock.hour() < 3):
		Clock.set_time(23, 40)
	d.place("player", TABLE + Vector2(-20, 70), "up")
	d.spawn("dante", "dante", TABLE + Vector2(0, -40), "down")
	d.spawn("rob", "rob", TABLE + Vector2(90, 30), "left")
	d.cam(TABLE, 1.6)
	await d.fade_in(0.8)
	await d.cam(TABLE + Vector2(0, 10), 3.0, 2.0)

	await d.say("dante", "Marco Vega. \"Low Life,\" they call him. Thinks he's the king of the lowriders. Trophies, magazine covers, the whole thing.")
	await d.say("dante", "I want three things off his car. His sensors. His custom grille. And his engraved badge.")
	await d.say("player", "Why the badge?")
	await d.say("dante", "Because it's got his name on it.")
	d.face("rob", "dante")
	await d.say("rob", "Dante, this guy's got security. Real security. Not junkyard security.")
	await d.say("dante", "That's why I'm paying real money.")
	d.face("dante", "player")
	await d.cam(TABLE + Vector2(-10, 30), 3.6, 0.8)
	await d.say("dante", "(to [PLAYER]) Your call. You can say no. I'd respect it. I wouldn't like it, but I'd respect it.")
	await d.wait(1.0)
	await d.say("player", "...When?")
	await d.say("dante", "Saturday. Night of his car show.")

	GameState.set_flag("big_job")
	await d.fade_out(1.0)
	d.remove("dante")
	d.remove("rob")
	await d.caption("Saturday night.", 1.8, "Marco Vega's car show")
