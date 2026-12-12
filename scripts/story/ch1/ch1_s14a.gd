extends StoryScene
## SCENE 14A: THE FREE REPAIR. The first time Dante's free-repair odd job comes up.
## An older woman in a car held together with tape. Lines word for word.


func play(d: Director) -> void:
	await d.phone_ring("dante")
	d.phone_start("dante")
	await d.say("dante", "Lady's coming by in a blue hatchback. Fix whatever's wrong. She don't pay. I pay.")
	d.sfx("phone_hangup", -4.0, 0.0)
	d.phone_end()
	await d.wait(0.6)
	await d.say("customer_lady", "Dante sent me? I don't know who Dante is. A nice young man left a note on my windshield.")
	await d.say("player", "...Sure. Let's take a look.")
