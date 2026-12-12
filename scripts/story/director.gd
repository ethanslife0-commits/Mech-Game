class_name Director
extends Node
## Runs a story scene: moves actors and the camera, shows dialogue and phone calls, fades.
## Scene scripts (StoryScene) call these one after another with `await`.
## Works on the side-view cutscene stage and in the game world (the shop map).
##
## Skip: the Skip button makes every remaining step finish instantly, so the scene
## still ends in the right state (actors where they belong, flags set).

signal finished

## Set by the host before run().
var camera: Camera2D
var actors_parent: Node2D
var ui_layer: CanvasLayer

## The screen running this scene (the stage or the game), for set-building helpers.
var host: Node
var actors: Dictionary = {}   ## id -> Node2D (StoryActor or the Player)
var skipping := false
## The scene being played right now.
var current_scene: StoryScene
var skippable := true
## Room to leave at the top right for other buttons (the game's pause button).
var skip_inset := 0.0

var _ui: Control
var _dialogue: DialogueBox
var _phone: PhoneUI
var _skip_button: Button
var _skip_armed := false
var _fade: ColorRect
var _caption: Label
var _bark: PanelContainer
var _bark_portrait: Portrait
var _bark_text: Label
var _bark_tween: Tween
var _token := 0
var _tweens: Array[Tween] = []
var _running := false

signal _advance


func setup(cam: Camera2D, parent: Node2D, layer: CanvasLayer) -> void:
	camera = cam
	actors_parent = parent
	ui_layer = layer
	_ui = Control.new()
	_ui.name = "StoryUI"
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.theme = UIStyle.theme()
	layer.add_child(_ui)

	_bark = PanelContainer.new()
	_bark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bark.add_theme_stylebox_override("panel", UIStyle.box(Color(0.08, 0.1, 0.17, 0.92), 20, 4, 0))
	_bark.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_bark.modulate.a = 0.0
	_ui.add_child(_bark)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 14)
	brow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bark.add_child(brow)
	_bark_portrait = Portrait.new()
	_bark_portrait.custom_minimum_size = Vector2(84, 84)
	_bark_portrait.zoom = 2.6
	brow.add_child(_bark_portrait)
	_bark_text = UIStyle.label("", 28)
	_bark_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bark_text.custom_minimum_size = Vector2(560, 0)
	_bark_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	brow.add_child(_bark_text)

	_phone = PhoneUI.new()
	_ui.add_child(_phone)
	_dialogue = DialogueBox.new()
	_ui.add_child(_dialogue)

	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	_ui.add_child(_fade)

	_caption = UIStyle.label("", 64, UIStyle.ORANGE)
	_caption.add_theme_constant_override("outline_size", 14)
	_caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.modulate.a = 0.0
	_ui.add_child(_caption)

	_skip_button = UIStyle.button("Skip", UIStyle.CREAM, 28)
	_skip_button.custom_minimum_size = Vector2(150, 72)
	_skip_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_skip_button.position = Vector2(-174 - skip_inset, 24)
	_skip_button.pressed.connect(_on_skip_pressed)
	_skip_button.visible = false
	_ui.add_child(_skip_button)


## Plays a scene script to the end.
func is_running() -> bool:
	return _running


func run(scene: StoryScene) -> void:
	current_scene = scene
	_running = true
	skipping = false
	GameState.lock_input("cutscene")
	_skip_button.visible = skippable
	_skip_armed = false
	_skip_button.text = "Skip"
	await scene.play(self)
	_end()


func _end() -> void:
	_running = false
	_dialogue.hide_box()
	_phone.end_call()
	_skip_button.visible = false
	for tw in _tweens:
		if tw.is_valid():
			tw.custom_step(1000.0)
	_tweens.clear()
	_fade.modulate.a = 0.0 if not _fade_hold else 1.0
	_caption.modulate.a = 0.0
	GameState.unlock_input("cutscene")
	finished.emit()


## Hide the Skip button for gameplay parts (the cleanup tutorial, etc).
func set_skippable(on: bool) -> void:
	skippable = on
	if _skip_button:
		_skip_button.visible = on and _running


## Gameplay parts give the player control back while the scene keeps running.
func release_input() -> void:
	GameState.unlock_input("cutscene")


func take_input() -> void:
	GameState.lock_input("cutscene")


# ================================================================ waiting
## Wait for a signal (or for Skip).
func _block(sig: Signal) -> void:
	if skipping:
		return
	_token += 1
	var mine := _token
	var cb := func() -> void:
		if mine == _token:
			_advance.emit()
	sig.connect(cb, CONNECT_ONE_SHOT)
	await _advance


func wait(seconds: float) -> void:
	if skipping or seconds <= 0.0:
		return
	await _block(get_tree().create_timer(seconds).timeout)


func _on_skip_pressed() -> void:
	if not _skip_armed:
		# Two taps, so a stray thumb doesn't skip a whole scene.
		_skip_armed = true
		_skip_button.text = "Skip?"
		var disarm := func() -> void:
			if not skipping and is_instance_valid(_skip_button):
				_skip_armed = false
				_skip_button.text = "Skip"
		get_tree().create_timer(2.0).timeout.connect(disarm)
		return
	skip()


func skip() -> void:
	if skipping or not skippable:
		return
	skipping = true
	_skip_button.visible = false
	_dialogue.hide_box()
	Audio.stop_speaking()
	Audio.stop_all_loops()
	for tw in _tweens:
		if tw.is_valid():
			tw.custom_step(1000.0)
	_tweens.clear()
	_token += 1
	_advance.emit()


func _tween() -> Tween:
	var tw := create_tween()
	_tweens.append(tw)
	tw.finished.connect(func(): _tweens.erase(tw))
	return tw


## Run a tween to its end, or instantly when skipping.
func _play(tw: Tween, wait_for_it: bool) -> void:
	if skipping:
		tw.custom_step(1000.0)
		return
	if wait_for_it:
		await _block(tw.finished)


# ================================================================ actors
func spawn(id: String, cast_id: String, at: Vector2, facing := "down", size := 1.0) -> StoryActor:
	remove(id)
	var a := StoryActor.new(cast_id)
	a.name = id
	a.position = at
	a.scale = Vector2(size, size)
	actors_parent.add_child(a)
	actors[id] = a
	face(id, facing)
	if a.rig:
		a.rig.step_sound = Cast.step_sound(cast_id)
		a.rig.step_volume_db = -9.0 if cast_id in ["player", "kid"] else -13.0
	return a


## Use a node that already exists (like the Player) as an actor.
func add(id: String, node: Node2D) -> void:
	actors[id] = node


func remove(id: String) -> void:
	if actors.has(id):
		var n: Node2D = actors[id]
		actors.erase(id)
		if n is StoryActor and is_instance_valid(n):
			n.queue_free()


func actor(id: String) -> Node2D:
	return actors.get(id)


func _rig(id: String) -> CharacterRig:
	var n := actor(id)
	if n == null:
		return null
	return n.get("rig") as CharacterRig


func place(id: String, at: Vector2, facing := "") -> void:
	var n := actor(id)
	if n:
		n.global_position = at
	if facing != "":
		face(id, facing)


## facing: "down", "up", "left", "right", or another actor's id to face them.
func face(id: String, facing: String) -> void:
	var r := _rig(id)
	if r == null:
		return
	match facing:
		"down": r.set_facing(CharacterRig.Facing.DOWN)
		"up": r.set_facing(CharacterRig.Facing.UP)
		"left": r.set_facing(CharacterRig.Facing.LEFT)
		"right": r.set_facing(CharacterRig.Facing.RIGHT)
		_:
			var other := actor(facing)
			if other:
				r.face_direction(other.global_position - actor(id).global_position)


## Walk along points at a speed (world units per second).
func walk(id: String, points: Array, speed := 110.0, wait_for_it := true) -> void:
	var n := actor(id)
	var r := _rig(id)
	if n == null or points.is_empty():
		return
	var tw := _tween()
	var from: Vector2 = n.global_position
	for p in points:
		var to: Vector2 = p
		var dur := from.distance_to(to) / maxf(1.0, speed * n.scale.x)
		var dir := to - from
		tw.tween_callback(_walk_step.bind(r, dir, true))
		tw.tween_property(n, "global_position", to, dur)
		from = to
	tw.tween_callback(_walk_step.bind(r, Vector2.ZERO, false))
	await _play(tw, wait_for_it)


func _walk_step(r: CharacterRig, dir: Vector2, on: bool) -> void:
	if r == null or not is_instance_valid(r):
		return
	if on:
		r.face_direction(dir)
	r.set_walking(on)


# ================================================================ camera
## Move the camera to a spot and zoom. The game camera stops following while a scene runs.
func cam(at: Vector2, zoom := -1.0, seconds := 0.0, wait_for_it := true) -> void:
	if camera is GameCamera:
		(camera as GameCamera).cinematic = true
	if seconds <= 0.0 or skipping:
		camera.global_position = at
		if zoom > 0.0:
			camera.zoom = Vector2(zoom, zoom)
		camera.reset_smoothing()
		return
	var tw := _tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(camera, "global_position", at, seconds)
	if zoom > 0.0:
		tw.tween_property(camera, "zoom", Vector2(zoom, zoom), seconds)
	await _play(tw, wait_for_it)


## Give the game camera back to normal follow mode.
func cam_release(zoom := 2.0) -> void:
	if camera is GameCamera:
		(camera as GameCamera).cinematic = false
		camera.zoom = Vector2(zoom, zoom)


func shake(strength := 8.0, seconds := 0.3) -> void:
	if skipping:
		return
	var tw := _tween()
	var steps := int(seconds / 0.04)
	for i in steps:
		var off := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * (1.0 - float(i) / steps)
		tw.tween_property(camera, "offset", off, 0.04)
	tw.tween_property(camera, "offset", Vector2.ZERO, 0.04)
	await _play(tw, false)


# ================================================================ talking
## A line of dialogue. who = cast id ("player", "reggie", "rob"...) or "" for narration.
## Waits for the player to tap.
func say(who: String, text: String, speaker_label := "") -> void:
	if skipping:
		return
	var name := speaker_label if speaker_label != "" else (Cast.display_name(who) if who != "" else "")
	var look: CharacterAppearance = _look_of(who) if who != "" else null
	_dialogue.show_line(name, look, Cast.fill(text))
	Audio.speak(_voice_of(who), Cast.fill(text), text)
	await _block(_dialogue.line_done)
	Audio.stop_speaking()
	if not skipping:
		_dialogue.hide_box()


## Which voice a line uses: the cast id behind an actor ("me" -> "player").
func _voice_of(who: String) -> String:
	var n := actor(who)
	if n is StoryActor:
		return (n as StoryActor).cast_id
	return who


func _look_of(id: String) -> CharacterAppearance:
	var n := actor(id)
	if n is StoryActor:
		return Cast.look((n as StoryActor).cast_id)
	return Cast.look(id)


## Keep the box hidden between lines when the next thing is action, not talking.
func hide_dialogue() -> void:
	_dialogue.hide_box()


## A line that doesn't stop the game: a small box at the bottom that fades on its own.
func bark(who: String, text: String, seconds := -1.0) -> void:
	_bark_portrait.show_look(Cast.look(who))
	_bark_text.text = "%s: %s" % [Cast.display_name(who), Cast.fill(text)]
	Audio.speak(who, Cast.fill(text), text)
	if seconds < 0.0:
		seconds = clampf(text.length() / 16.0, 2.5, 6.0)
	await get_tree().process_frame
	_bark.position = Vector2((_ui.size.x - _bark.size.x) / 2.0, _ui.size.y - _bark.size.y - 30.0)
	if _bark_tween:
		_bark_tween.kill()
	_bark_tween = create_tween()
	_bark_tween.tween_property(_bark, "modulate:a", 1.0, 0.2)
	_bark_tween.tween_interval(seconds)
	_bark_tween.tween_property(_bark, "modulate:a", 0.0, 0.4)


# ================================================================ phone
## The phone rings; waits until the player taps Answer.
func phone_ring(who: String, caller_label := "") -> void:
	if skipping:
		return
	_phone.ring(caller_label if caller_label != "" else Cast.display_name(who), Cast.look(who))
	await _block(_phone.answered)


func phone_start(who: String, caller_label := "") -> void:
	_phone.start_call(caller_label if caller_label != "" else Cast.display_name(who), Cast.look(who))


func phone_end() -> void:
	_phone.end_call()


# ================================================================ screen
var _fade_hold := false


func fade_out(seconds := 0.6) -> void:
	_fade_hold = true
	var tw := _tween()
	tw.tween_property(_fade, "modulate:a", 1.0, seconds)
	await _play(tw, true)


func fade_in(seconds := 0.6) -> void:
	_fade_hold = false
	var tw := _tween()
	tw.tween_property(_fade, "modulate:a", 0.0, seconds)
	await _play(tw, true)


## Big text in the middle of the screen for a moment ("Chapter 1", a place name...).
## A sound effect that's part of the scene (not played while skipping).
func sfx(name: String, volume_db := 0.0, pitch_jitter := 0.04) -> void:
	if not skipping:
		Audio.play(name, volume_db, pitch_jitter)


## The background loop for this place (always set, even when skipping, so it's right afterwards).
func ambience(name: String, volume_db := 0.0) -> void:
	Audio.ambience(name, volume_db)


func caption(text: String, seconds := 2.0, small := "") -> void:
	_caption.text = text
	if small != "":
		_caption.text = "%s\n%s" % [text, small]
	var tw := _tween()
	tw.tween_property(_caption, "modulate:a", 1.0, 0.5)
	tw.tween_interval(seconds)
	tw.tween_property(_caption, "modulate:a", 0.0, 0.6)
	await _play(tw, true)


## Animate any property (props sliding, doors, lights). Waits unless told not to.
func animate(obj: Object, property: String, value: Variant, seconds: float, wait_for_it := true) -> void:
	var tw := _tween()
	tw.tween_property(obj, property, value, seconds)
	await _play(tw, wait_for_it)


func ui_root() -> Control:
	return _ui


func dialogue_box() -> DialogueBox:
	return _dialogue


# ================================================================ world props and hints
var props: Dictionary = {}
var _hint: PanelContainer
var _hint_label: Label
var _toast: PanelContainer
var _toast_label: Label
var _toast_tween: Tween


## A picture standing in the world (sorted with the characters). Origin at its bottom middle.
func add_prop(id: String, path: String, at: Vector2, size := 1.0) -> Sprite2D:
	remove_prop(id)
	var s := Sprite2D.new()
	s.texture = load(path)
	s.offset = Vector2(0, -s.texture.get_height() / 2.0)
	s.position = at
	s.scale = Vector2(size, size)
	actors_parent.add_child(s)
	props[id] = s
	return s


func remove_prop(id: String) -> void:
	if props.has(id):
		var n: Node = props[id]
		props.erase(id)
		if is_instance_valid(n):
			n.queue_free()


func get_prop(id: String) -> Sprite2D:
	return props.get(id)


## The rest of the scene needs the player (naming the shop, a tutorial): stop skipping.
func interactive() -> void:
	skipping = false
	set_skippable(false)


## A goal line that stays at the top of the screen until hidden.
func show_hint(text: String) -> void:
	if _hint == null:
		_hint = PanelContainer.new()
		_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hint.add_theme_stylebox_override("panel", UIStyle.box(Color(0.08, 0.1, 0.17, 0.9), 18, 4, 0, UIStyle.ORANGE))
		_hint.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_ui.add_child(_hint)
		_ui.move_child(_hint, 0)
		_hint_label = UIStyle.label("", 26)
		_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_hint_label.custom_minimum_size = Vector2(520, 0)
		_hint.add_child(_hint_label)
	_hint_label.text = Cast.fill(text)
	_hint.visible = true
	await get_tree().process_frame
	_hint.size = _hint.get_combined_minimum_size()
	_hint.position = Vector2((_ui.size.x - _hint.size.x) / 2.0, 24.0)


func hide_hint() -> void:
	if _hint:
		_hint.visible = false


## A short message that fades by itself ("Got: Certificate of Ownership").
func toast(text: String, seconds := 2.4) -> void:
	if _toast == null:
		_toast = PanelContainer.new()
		_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_toast.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.CREAM, 18, 4, 0))
		_ui.add_child(_toast)
		_toast_label = UIStyle.label("", 30, UIStyle.INK)
		_toast_label.add_theme_constant_override("outline_size", 0)
		_toast.add_child(_toast_label)
	_toast_label.text = Cast.fill(text)
	if not skipping:
		Audio.play("got_item" if text.begins_with("Got") else "toast", -4.0, 0.0)
	_toast.modulate.a = 0.0
	await get_tree().process_frame
	_toast.size = _toast.get_combined_minimum_size()
	_toast.position = Vector2((_ui.size.x - _toast.size.x) / 2.0, _ui.size.y * 0.3)
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.15)
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.4)
