extends Node
## Checks sounds load, voice names, and that text-to-speech talks (needs a window).

func _ready() -> void:
	var bad := 0
	var dir := DirAccess.open("res://assets/audio/sfx")
	for f in dir.get_files():
		if f.ends_with(".wav"):
			var s: AudioStream = load("res://assets/audio/sfx/" + f)
			if s == null:
				bad += 1
				print("  missing ", f)
	print("tts ok: ", Audio._tts_ok, " voices: ", Audio._tts_voices)
	for v in DisplayServer.tts_get_voices():
		print("  voice ", v.name, " ", v.language)
	print("key: ", Audio.line_key("[PLAYER]? It's your grandpa. ...You there?"))
	print("key: ", Audio.line_key("(signing) There. She's yours now."))
	print("spoken: '", Audio.spoken_text("(signing) There. She's yours now. (pause) Much."), "'")
	Audio.play("phone_ring")
	Audio.speak("reggie", "Look at you. You got tall.")
	await get_tree().create_timer(0.6).timeout
	print("speaking: ", Audio.is_speaking())
	await get_tree().create_timer(2.5).timeout
	Audio.speak("rob", "Five thousand dollars. Pays off the bank.")
	await get_tree().create_timer(3.0).timeout
	print("AUDIO: ", "OK" if bad == 0 else "%d bad" % bad)
	get_tree().quit(bad)
