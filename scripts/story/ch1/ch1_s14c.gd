extends StoryScene
## SCENE 14C: THE CRAZY PERSON. A man with a tinfoil-lined hat and a minivan covered in antennas.
## Lines word for word.


func play(d: Director) -> void:
	await d.say("crazy", "I need you to take the GPS out. All of it. They're listening.")
	await d.say("player", "Who's listening?")
	await d.wait(0.5)
	await d.say("crazy", "(whispers) Everyone.")
