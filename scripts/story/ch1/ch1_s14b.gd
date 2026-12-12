extends StoryScene
## SCENE 14B: THE SHADY BOSS. The shop after hours. Two big men in suits, one sweating.
## Lines word for word.


func play(d: Director) -> void:
	await d.say("shady_boss", "I need this car to sound like it's never been in an accident. Look like it, too. By morning.")
	await d.say("player", "Was it in an accident?")
	await d.say("shady_boss", "What accident?")
