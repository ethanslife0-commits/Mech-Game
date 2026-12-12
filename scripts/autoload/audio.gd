extends Node
## Sound: effects, looping background sound (ambience), and character voices.
##
##   Audio.play("trash_drop")              one sound effect from assets/audio/sfx/
##   Audio.ambience("loop_rain")           background loop, crossfades from the last one ("" = off)
##   Audio.loop_start("ring", "phone_ring") / Audio.loop_stop("ring")   a named loop you control
##   Audio.speak("reggie", text)           a voice line (see Voices below)
##
## Buses: Master > SFX, Ambience, Voice. Volumes are saved in user://settings.cfg
## (not in the save game, so they stay the same for every save).
##
## Voices: for each line the game first looks for a recorded file:
##   assets/audio/voice/<who>/<line key>.ogg (or .wav)
## The line key is the line's words in lowercase joined by "_" (see line_key()).
## If there's no file it falls back to the device's text-to-speech, using the
## pitch and speed set for that character in VOICES. So real voice acting can be
## added one character (or one line) at a time and nothing else has to change.

const SFX_DIR := "res://assets/audio/sfx/"
const VOICE_DIR := "res://assets/audio/voice/"
const SETTINGS_PATH := "user://settings.cfg"
const BUSES := ["SFX", "Ambience", "Voice"]

## Text-to-speech settings per character. voice: which installed voice to prefer
## ("male"/"female"); pitch 0..2 (1 = normal); rate 0.1..10 (1 = normal).
const VOICES := {
	"reggie": {"voice": "male", "pitch": 0.72, "rate": 0.86},
	"reggie_young": {"voice": "male", "pitch": 0.88, "rate": 1.0},
	"kid": {"voice": "female", "pitch": 1.45, "rate": 1.08},
	"rob": {"voice": "male2", "pitch": 1.08, "rate": 1.18},
	"boss": {"voice": "male", "pitch": 1.0, "rate": 1.08},
	"customer_flashback": {"voice": "male2", "pitch": 0.95, "rate": 1.0},
	"owner1": {"voice": "male", "pitch": 1.15, "rate": 1.05},
	"owner2": {"voice": "female", "pitch": 0.9, "rate": 1.0},
	"owner3": {"voice": "male2", "pitch": 0.85, "rate": 1.0},
	"dante": {"voice": "male", "pitch": 0.8, "rate": 0.92},
	"guard": {"voice": "male2", "pitch": 0.82, "rate": 0.95},
	"security": {"voice": "male", "pitch": 0.9, "rate": 1.15},
	"customer_first": {"voice": "male2", "pitch": 1.05, "rate": 1.05},
	"customer_lady": {"voice": "female", "pitch": 0.85, "rate": 0.95},
	"shady_boss": {"voice": "male", "pitch": 0.85, "rate": 1.0},
	"shady_goon": {"voice": "male2", "pitch": 0.75, "rate": 1.0},
	"crazy": {"voice": "male2", "pitch": 1.25, "rate": 1.25},
	"after_hours": {"voice": "male", "pitch": 0.9, "rate": 0.9},
	"news": {"voice": "female", "pitch": 1.05, "rate": 1.1},
	"apprentice": {"voice": "male2", "pitch": 1.3, "rate": 1.15},
}
## The player's voice choices (picked in the pause menu).
const PLAYER_VOICES := [
	{"label": "Voice A", "voice": "male", "pitch": 1.0, "rate": 1.05},
	{"label": "Voice B", "voice": "female", "pitch": 1.0, "rate": 1.05},
	{"label": "Voice C", "voice": "male2", "pitch": 1.15, "rate": 1.1},
	{"label": "Voice D", "voice": "female", "pitch": 1.25, "rate": 1.1},
]

var volumes := {"SFX": 0.8, "Ambience": 0.6, "Voice": 0.9}
var voices_on := true
var player_voice := 0

var _cache := {}
var _pool: Array[AudioStreamPlayer] = []
var _amb: AudioStreamPlayer
var _amb_name := ""
var _loops := {}
var _voice_player: AudioStreamPlayer
var _tts_ok := false
var _tts_voices := {}   ## "male"/"male2"/"female" -> voice id


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	_amb = AudioStreamPlayer.new()
	_amb.bus = "Ambience"
	add_child(_amb)
	_voice_player = AudioStreamPlayer.new()
	_voice_player.bus = "Voice"
	add_child(_voice_player)
	_load_settings()
	_setup_tts()
	# Every button in the game clicks when pressed.
	get_tree().node_added.connect(_on_node_added)


# ================================================================ effects
## Play a sound effect by name. pitch_jitter varies the pitch a little so repeats don't sound robotic.
func play(name: String, volume_db := 0.0, pitch_jitter := 0.05) -> void:
	var s := _stream(name)
	if s == null:
		return
	var p := _free_player()
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()


## A footstep. kind "cane" = Reggie's cane on every other step.
var _step_n := 0
func footstep(volume_db := -10.0, kind := "") -> void:
	_step_n += 1
	if kind == "cane" and _step_n % 2 == 0:
		play("cane_tap", volume_db + 2.0, 0.04)
	else:
		play("step_%d" % (1 + _step_n % 3), volume_db, 0.08)


func _free_player() -> AudioStreamPlayer:
	for p in _pool:
		if not p.playing:
			return p
	# All busy: reuse the one that's been playing longest.
	var oldest := _pool[0]
	for p in _pool:
		if p.get_playback_position() > oldest.get_playback_position():
			oldest = p
	return oldest


func _stream(name: String, loop := false) -> AudioStream:
	var key := name + ("#loop" if loop else "")
	if _cache.has(key):
		return _cache[key]
	var path := SFX_DIR + name + ".wav"
	for ext in [".ogg", ".wav"]:
		if ResourceLoader.exists(SFX_DIR + name + ext):
			path = SFX_DIR + name + ext
			break
	if not ResourceLoader.exists(path):
		push_warning("Audio: no sound called '%s'" % name)
		_cache[key] = null
		return null
	var s: AudioStream = load(path)
	if loop:
		s = s.duplicate()
		if s is AudioStreamWAV:
			var w := s as AudioStreamWAV
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)
		elif s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
	_cache[key] = s
	return s


# ================================================================ loops
## Background sound for the place you're in. Crossfades. "" fades it out.
func ambience(name: String, volume_db := 0.0, fade := 1.0) -> void:
	if name == _amb_name:
		return
	_amb_name = name
	var tw := create_tween()
	if _amb.playing:
		tw.tween_property(_amb, "volume_db", -60.0, fade * 0.5)
	tw.tween_callback(_swap_ambience.bind(name))
	if name != "":
		tw.tween_property(_amb, "volume_db", volume_db, fade)


func _swap_ambience(name: String) -> void:
	_amb.stop()
	if name == "":
		return
	_amb.stream = _stream(name, true)
	_amb.volume_db = -60.0
	_amb.play()


## A loop you start and stop yourself, like a ringing phone.
func loop_start(id: String, name: String, volume_db := 0.0) -> void:
	loop_stop(id)
	var p := AudioStreamPlayer.new()
	p.bus = "SFX"
	p.stream = _stream(name, true)
	p.volume_db = volume_db
	add_child(p)
	p.play()
	_loops[id] = p


func loop_stop(id: String) -> void:
	if _loops.has(id):
		var p: AudioStreamPlayer = _loops[id]
		_loops.erase(id)
		if is_instance_valid(p):
			p.queue_free()


func stop_all_loops() -> void:
	for id in _loops.keys():
		loop_stop(id)


# ================================================================ voices
## Speak a line. who = cast id. text_key is the line as written in the script
## (before [PLAYER] is filled in), used to find a recorded file.
func speak(who: String, text: String, text_key := "") -> void:
	stop_speaking()
	if not voices_on or who == "":
		return
	var file := _voice_file(who, text_key if text_key != "" else text)
	if file != "":
		_voice_player.stream = load(file)
		_voice_player.play()
		return
	var words := spoken_text(text)
	if words == "" or not _tts_ok:
		return
	var v: Dictionary = PLAYER_VOICES[player_voice] if who == "player" else VOICES.get(who, {"voice": "male", "pitch": 1.0, "rate": 1.0})
	var id: String = _tts_voices.get(v.voice, _tts_voices.get("male", ""))
	if id == "":
		return
	var vol := int(clampf(volumes["Voice"] * db_to_linear(AudioServer.get_bus_volume_db(0)), 0.0, 1.0) * 100.0)
	DisplayServer.tts_speak(words, id, vol, v.pitch, v.rate, 0, true)


## True when lines will be heard (voices on and this device can talk).
func can_speak() -> bool:
	return voices_on and _tts_ok


func stop_speaking() -> void:
	_voice_player.stop()
	if _tts_ok and DisplayServer.tts_is_speaking():
		DisplayServer.tts_stop()


func is_speaking() -> bool:
	return _voice_player.playing or (_tts_ok and DisplayServer.tts_is_speaking())


## What actually gets said: stage directions in (brackets) are dropped.
static func spoken_text(text: String) -> String:
	var re := RegEx.create_from_string("\\([^)]*\\)")
	var s := re.sub(text, "", true)
	s = s.replace("[i]", "").replace("[/i]", "")
	s = RegEx.create_from_string("\\s+").sub(s, " ", true)
	return s.strip_edges()


## The file name for a recorded line: "Hand me the 9/16th." -> "hand_me_the_9_16th"
static func line_key(text: String) -> String:
	var re := RegEx.create_from_string("[^a-z0-9]+")
	var s := re.sub(spoken_text(text).to_lower(), "_", true).strip_edges()
	s = s.trim_prefix("_").trim_suffix("_")
	return s.substr(0, 60).trim_suffix("_")


func _voice_file(who: String, text: String) -> String:
	var key := line_key(text)
	if key == "":
		return ""
	for ext in [".ogg", ".wav", ".mp3"]:
		var p: String = VOICE_DIR + who + "/" + key + ext
		if ResourceLoader.exists(p):
			return p
	return ""


func _setup_tts() -> void:
	_tts_ok = DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH) \
		and ProjectSettings.get_setting("audio/general/text_to_speech", false)
	if not _tts_ok:
		return
	var list := DisplayServer.tts_get_voices()
	var males: Array = []
	var females: Array = []
	for v in list:
		if not String(v.get("language", "")).begins_with("en"):
			continue
		var nm := String(v.get("name", "")).to_lower()
		if nm.contains("zira") or nm.contains("female") or nm.contains("susan") or nm.contains("hazel") \
				or nm.contains("samantha") or nm.contains("karen"):
			females.append(v.id)
		else:
			males.append(v.id)
	if list.size() > 0 and males.is_empty() and females.is_empty():
		males.append(list[0].id)
	if not males.is_empty():
		_tts_voices["male"] = males[0]
		_tts_voices["male2"] = males[1] if males.size() > 1 else males[0]
	if not females.is_empty():
		_tts_voices["female"] = females[0]
	elif not males.is_empty():
		_tts_voices["female"] = males[0]
	if not _tts_voices.has("male"):
		_tts_voices["male"] = _tts_voices.get("female", "")
		_tts_voices["male2"] = _tts_voices["male"]
	_tts_ok = _tts_voices.get("male", "") != ""


# ================================================================ settings
func set_volume(bus: String, value: float) -> void:
	volumes[bus] = clampf(value, 0.0, 1.0)
	_apply_volume(bus)
	save_settings()


func _apply_volume(bus: String) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i >= 0:
		var v: float = volumes[bus]
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(i, v <= 0.001)


func set_voices_on(on: bool) -> void:
	voices_on = on
	if not on:
		stop_speaking()
	save_settings()


func set_player_voice(i: int) -> void:
	player_voice = posmod(i, PLAYER_VOICES.size())
	save_settings()


func save_settings() -> void:
	var c := ConfigFile.new()
	c.load(SETTINGS_PATH)
	for b in BUSES:
		c.set_value("audio", b, volumes[b])
	c.set_value("audio", "voices_on", voices_on)
	c.set_value("audio", "player_voice", player_voice)
	c.save(SETTINGS_PATH)


func _load_settings() -> void:
	var c := ConfigFile.new()
	if c.load(SETTINGS_PATH) == OK:
		for b in BUSES:
			volumes[b] = float(c.get_value("audio", b, volumes[b]))
		voices_on = bool(c.get_value("audio", "voices_on", true))
		player_voice = int(c.get_value("audio", "player_voice", 0))
	for b in BUSES:
		_apply_volume(b)


# ================================================================ buttons
func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.has_meta("silent"):
		(node as BaseButton).pressed.connect(_on_button.bind(node))


func _on_button(b: BaseButton) -> void:
	if b.has_meta("click_sound"):
		play(String(b.get_meta("click_sound")), -4.0, 0.03)
	else:
		play("ui_tap", -6.0, 0.03)
