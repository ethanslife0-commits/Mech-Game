class_name StoryStage
extends Node2D
## The side-view cutscene screen. Plays one story scene on a painted backdrop with
## big characters, then hands off to the next step of the story.
## Scene scripts build the set through these functions (backdrop, props, text, rain, color).

## Characters on the stage are drawn this much bigger than in the game world.
const ACTOR_SCALE := 6.0
const KID_SCALE := 4.2
## Where characters stand (feet) on every backdrop.
const FLOOR_Y := 960.0

var backdrop: Sprite2D
var actors: Node2D
var camera: Camera2D
var ui: CanvasLayer
var director: Director
var props: Dictionary = {}

var _fx: CanvasLayer
var _rain: CPUParticles2D
var _tint: CanvasModulate
var _drain: ColorRect
var _scene_id := ""


func _ready() -> void:
	_scene_id = Screens.params.get("scene", Story.current())
	backdrop = Sprite2D.new()
	backdrop.centered = false
	backdrop.z_index = -10
	add_child(backdrop)
	actors = Node2D.new()
	actors.name = "Actors"
	actors.y_sort_enabled = true
	add_child(actors)
	camera = Camera2D.new()
	camera.zoom = Vector2(0.6667, 0.6667)
	add_child(camera)
	camera.make_current()
	_tint = CanvasModulate.new()
	_tint.color = Color.WHITE
	add_child(_tint)

	_fx = CanvasLayer.new()
	_fx.layer = 1
	add_child(_fx)
	_drain = ColorRect.new()
	_drain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_drain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/story/drain.gdshader")
	mat.set_shader_parameter("amount", 0.0)
	_drain.material = mat
	_drain.visible = false
	_fx.add_child(_drain)

	ui = CanvasLayer.new()
	ui.layer = 2
	add_child(ui)

	director = Director.new()
	add_child(director)
	director.setup(camera, actors, ui)
	director.host = self

	var scene := Story.scene_script(_scene_id)
	if scene == null:
		push_error("No script for story scene " + _scene_id)
		Story.complete(_scene_id)
		return
	scene.setup_stage(self)
	await get_tree().process_frame
	await director.run(scene)
	Story.complete(_scene_id)


# ================================================================ set building
func set_backdrop(file: String) -> Vector2:
	backdrop.texture = load("res://assets/story/%s.png" % file)
	var s := backdrop.texture.get_size()
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(s.x)
	camera.limit_bottom = int(s.y)
	return s


## A picture standing on the floor (origin at its bottom middle). z: -1 behind the actors,
## 0 sorted with them by height, 1 in front.
func add_prop(id: String, file: String, at: Vector2, size := 1.0, z := -1) -> Sprite2D:
	remove_prop(id)
	var s := Sprite2D.new()
	s.texture = load("res://assets/story/%s.png" % file) if not file.begins_with("res://") else load(file)
	s.offset = Vector2(0, -s.texture.get_size().y / 2.0)
	s.position = at
	s.scale = Vector2(size, size)
	if z == 0:
		actors.add_child(s)
	else:
		s.z_index = z
		add_child(s)
	props[id] = s
	return s


## A full-size picture drawn over the actors (like a wall with a window).
func add_overlay(id: String, file: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load("res://assets/story/%s.png" % file)
	s.centered = false
	s.z_index = 2
	add_child(s)
	props[id] = s
	return s


func remove_prop(id: String) -> void:
	if props.has(id):
		(props[id] as Node).queue_free()
		props.erase(id)


func prop(id: String) -> Node2D:
	return props.get(id)


## Text painted into the scene (signs, shop names). rect is in backdrop pixels.
func add_text(id: String, text: String, rect: Rect2, font_size := 96, color := Color("c0392b"), z := -1) -> Label:
	var l := Label.new()
	l.text = text
	l.position = rect.position
	l.size = rect.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 1.2
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color("1e161a"))
	l.add_theme_constant_override("outline_size", int(font_size / 7.0))
	l.z_index = z
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	props[id] = l
	return l


# ================================================================ weather and color
func set_rain(on: bool) -> void:
	if on and _rain == null:
		_rain = CPUParticles2D.new()
		var img := Image.create(3, 28, false, Image.FORMAT_RGBA8)
		for y in 28:
			for x in 3:
				img.set_pixel(x, y, Color(0.85, 0.9, 1.0, 0.15 + 0.55 * y / 28.0))
		_rain.texture = ImageTexture.create_from_image(img)
		_rain.amount = 260
		_rain.lifetime = 0.9
		_rain.preprocess = 1.0
		_rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		_rain.emission_rect_extents = Vector2(1100, 10)
		_rain.position = Vector2(700, -40)
		_rain.direction = Vector2(-0.22, 1)
		_rain.spread = 2.0
		_rain.initial_velocity_min = 1100.0
		_rain.initial_velocity_max = 1400.0
		_rain.gravity = Vector2.ZERO
		_rain.rotation = 0.0
		_rain.local_coords = false
		_fx.add_child(_rain)
		_rain.position = Vector2(get_viewport_rect().size.x / 2.0 + 120.0, -40)
		_rain.emission_rect_extents = Vector2(get_viewport_rect().size.x / 2.0 + 200.0, 10)
	if _rain:
		_rain.emitting = on
		_rain.visible = on


## Color the whole scene (warm for memories, blue for night...). Waits if seconds > 0.
func set_tint(color: Color, seconds := 0.0) -> void:
	if seconds <= 0.0 or director.skipping:
		_tint.color = color
		return
	await director.animate(_tint, "color", color, seconds)


## Drains the color out of the picture (0 = full color, 1 = grey).
func set_drain(amount: float, seconds := 0.0) -> void:
	_drain.visible = true
	var mat := _drain.material as ShaderMaterial
	if seconds <= 0.0 or director.skipping:
		mat.set_shader_parameter("amount", amount)
		return
	await director.animate(mat, "shader_parameter/amount", amount, seconds)


## A sign spelled with one label per letter, so single letters can fade or fall off.
func add_sign(id: String, text: String, rect: Rect2, font_size := 110, color := Color("c0392b")) -> Array[Label]:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.position = rect.position
	row.size = rect.size
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.z_index = -1
	add_child(row)
	props[id] = row
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 1.3
	# Shrink the letters until the words fit inside the sign's panel, with a margin each side.
	var room := rect.size.x * 0.92
	while font_size > 20 and _sign_width(text, font, font_size) > room:
		font_size -= 2
	var letters: Array[Label] = []
	for ch in text:
		var l := Label.new()
		l.text = ch
		l.add_theme_font_override("font", font)
		l.add_theme_font_size_override("font_size", font_size)
		l.add_theme_color_override("font_color", color)
		l.add_theme_color_override("font_outline_color", Color("1e161a"))
		l.add_theme_constant_override("outline_size", int(font_size / 6.0))
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
		letters.append(l)
	return letters


## How wide a row of sign letters is, outlines included.
func _sign_width(text: String, font: Font, font_size: int) -> float:
	var w := 0.0
	for ch in text:
		w += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	return w + font_size / 6.0


## Makes one sign letter fall to the ground (Scene 1's ending).
func drop_letter(letter: Label, floor_y := FLOOR_Y) -> void:
	var copy := letter.duplicate() as Label
	copy.z_index = 1
	add_child(copy)
	copy.global_position = letter.global_position
	copy.pivot_offset = letter.size / 2.0
	letter.modulate.a = 0.0
	var tw := director.create_tween().set_parallel(true)
	tw.tween_property(copy, "position:y", floor_y - letter.size.y, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(copy, "rotation", 1.9, 1.1)
	await tw.finished
	director.shake(10.0, 0.25)
