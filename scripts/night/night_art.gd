class_name NightArt
extends RefCounted
## Pictures the night missions need: light textures (made in code when the art isn't there)
## and the blockout shapes used until the real map art lands. Blockout pieces are plain
## Polygon2D shapes with the maps' thick dark outline, so the levels are playable and
## readable before the art exists.

const INK := Color("1e161a")
const OUTLINE := 3.0

const CONE_ART := "res://assets/props2/flashlight_cone.png"
const POOL_ART := "res://assets/props2/light_pool.png"
## The cone picture: 512 x 256, pointing right, light source at the left middle.
const CONE_SIZE := Vector2(512, 256)
## How wide the drawn cone is (half angle, radians). Guards see a little less than this,
## so "in the light" and "seen" match.
const CONE_HALF_ANGLE := 0.5

static var _cone: Texture2D
static var _pool: Texture2D


## The flashlight cone (white, points right, source at the left middle).
static func cone_texture() -> Texture2D:
	if _cone:
		return _cone
	if ResourceLoader.exists(CONE_ART):
		_cone = load(CONE_ART)
		return _cone
	var w := int(CONE_SIZE.x)
	var h := int(CONE_SIZE.y)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var d := Vector2(x, y - h / 2.0)
			var ang := absf(d.angle())
			var edge := 1.0 - smoothstep(CONE_HALF_ANGLE * 0.7, CONE_HALF_ANGLE, ang)
			var t := d.length() / float(w)
			var fall := (1.0 - smoothstep(0.6, 1.0, t)) * lerpf(1.0, 0.55, t)
			# A soft start so the beam doesn't begin as a hard point at the hand.
			var start := smoothstep(0.0, 0.06, t)
			var v := clampf(edge * fall * start, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, v))
	_cone = ImageTexture.create_from_image(img)
	return _cone


## Size a cone light so its beam reaches `reach` world px. The light's offset is in world
## pixels (not scaled with the texture), and it shifts the texture so the source sits on
## the light's position, which is also where its shadows are cast from.
static func fit_cone(light: PointLight2D, reach: float) -> void:
	var tex_w := float(light.texture.get_width())
	light.texture_scale = reach / (tex_w * 0.92)
	light.offset = Vector2(tex_w * light.texture_scale / 2.0, 0)


## A round pool of light (white in the middle, fading to nothing at the edge).
static func pool_texture() -> Texture2D:
	if _pool:
		return _pool
	if ResourceLoader.exists(POOL_ART):
		_pool = load(POOL_ART)
		return _pool
	var s := 256
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var t := Vector2(x - s / 2.0, y - s / 2.0).length() / (s / 2.0)
			var v := clampf(1.0 - smoothstep(0.35, 1.0, t), 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, v))
	_pool = ImageTexture.create_from_image(img)
	return _pool


## A prop picture from assets/props2 if it has been drawn, else null.
static func prop(name: String) -> Texture2D:
	var path := "res://assets/props2/%s.png" % name
	return load(path) if ResourceLoader.exists(path) else null


# ================================================================ blockout shapes
## A filled shape with the dark outline. Points are local to parent.
static func shape(parent: Node, points: PackedVector2Array, color: Color, outline := true) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = points
	p.color = color
	parent.add_child(p)
	if outline:
		var l := Line2D.new()
		var pts := points.duplicate()
		pts.append(points[0])
		l.points = pts
		l.width = OUTLINE
		l.default_color = INK
		l.joint_mode = Line2D.LINE_JOINT_ROUND
		p.add_child(l)
	return p


static func rect_points(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


static func line(parent: Node, points: PackedVector2Array, color: Color, width := 3.0) -> Line2D:
	var l := Line2D.new()
	l.points = points
	l.width = width
	l.default_color = color
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	parent.add_child(l)
	return l


static func ellipse_points(center: Vector2, radius: Vector2, steps := 24) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in steps:
		var a := TAU * i / steps
		pts.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	return pts


## A solid block seen from the top-left 3/4 view: the top face and, at the bottom of the
## footprint, the south face (face_height tall). Returns a node whose origin is the
## footprint's bottom-left corner, so it can be Y-sorted with the characters.
static func block(footprint: Rect2, face_height: float, top: Color, face: Color) -> Node2D:
	var n := Node2D.new()
	n.position = Vector2(footprint.position.x, footprint.end.y)
	var w := footprint.size.x
	var h := footprint.size.y
	shape(n, rect_points(Rect2(0, -h, w, h - face_height)), top)
	shape(n, rect_points(Rect2(0, -face_height, w, face_height)), face)
	return n


## A stack of crushed cars: a block whose south face is striped like flattened car bodies.
static func car_stack(footprint: Rect2, seed_value: int) -> Node2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var face_h := 46.0
	var n := block(footprint, face_h, Color("7d7470"), Color("5d5350"))
	var colors := [Color("9b4a3c"), Color("3f6688"), Color("6f8a4a"), Color("b0a36e"), Color("7a5a8c"),
		Color("8a8f96"), Color("a8643a")]
	var w := footprint.size.x
	# Each crushed car is one flat band across the face, a little crooked.
	var y := -face_h + 2.0
	while y < -4.0:
		var band := rng.randf_range(8.0, 13.0)
		var x := 3.0
		while x < w - 6.0:
			var cw := minf(rng.randf_range(46.0, 90.0), w - 3.0 - x)
			var tilt := rng.randf_range(-2.0, 2.0)
			var c: Color = colors[rng.randi() % colors.size()]
			shape(n, PackedVector2Array([Vector2(x, y + tilt), Vector2(x + cw, y - tilt),
				Vector2(x + cw, y + band - tilt), Vector2(x, y + band + tilt)]), c.darkened(0.15), false)
			line(n, PackedVector2Array([Vector2(x, y + band + tilt), Vector2(x + cw, y + band - tilt)]), INK, 2.0)
			x += cw + rng.randf_range(2.0, 5.0)
		y += band + 1.0
	# Car roofs poking up on the top face.
	var top_h := footprint.size.y - face_h
	var x2 := 8.0
	while x2 < w - 50.0:
		var cw2 := rng.randf_range(40.0, 70.0)
		var c2: Color = colors[rng.randi() % colors.size()]
		var ty := -face_h - top_h + rng.randf_range(6.0, 12.0)
		shape(n, rect_points(Rect2(x2, ty, cw2, top_h - 16.0)), c2.darkened(0.05))
		x2 += cw2 + rng.randf_range(6.0, 14.0)
	return n


## A plain car seen from the side-top (a wreck, a shell, the show car). Origin at the bottom middle.
static func car(body: Color, size := Vector2(124, 52), wrecked := true) -> Node2D:
	var n := Node2D.new()
	var w := size.x
	var h := size.y
	# Wheels
	for wx in [-w * 0.32, w * 0.32]:
		shape(n, ellipse_points(Vector2(wx, -9), Vector2(12, 9), 16), Color("26221f"))
	# Body
	shape(n, PackedVector2Array([Vector2(-w / 2, -10), Vector2(-w / 2, -h * 0.55), Vector2(-w * 0.32, -h * 0.62),
		Vector2(-w * 0.2, -h), Vector2(w * 0.22, -h), Vector2(w * 0.34, -h * 0.62), Vector2(w / 2, -h * 0.55),
		Vector2(w / 2, -10)]), body)
	# Windows
	var glass := Color("2c3a4a") if wrecked else Color("8fb8d8")
	shape(n, PackedVector2Array([Vector2(-w * 0.27, -h * 0.6), Vector2(-w * 0.17, -h * 0.92),
		Vector2(-w * 0.01, -h * 0.92), Vector2(-w * 0.01, -h * 0.6)]), glass)
	shape(n, PackedVector2Array([Vector2(w * 0.03, -h * 0.6), Vector2(w * 0.03, -h * 0.92),
		Vector2(w * 0.19, -h * 0.92), Vector2(w * 0.29, -h * 0.6)]), glass)
	if wrecked:
		# Rust patches and a dented door line.
		shape(n, ellipse_points(Vector2(-w * 0.36, -h * 0.35), Vector2(9, 6), 10), Color("8a4a2a"), false)
		shape(n, ellipse_points(Vector2(w * 0.2, -h * 0.3), Vector2(12, 5), 10), Color("8a4a2a"), false)
		line(n, PackedVector2Array([Vector2(-w * 0.02, -h * 0.58), Vector2(0, -14)]), INK, 2.0)
	else:
		line(n, PackedVector2Array([Vector2(-w * 0.45, -h * 0.42), Vector2(w * 0.45, -h * 0.42)]),
			body.lightened(0.45), 2.0)
	return n


## A pile of old tires (a hiding spot). Origin at the bottom middle.
static func tire_pile() -> Node2D:
	var n := Node2D.new()
	var spots := [Vector2(-18, -10), Vector2(16, -10), Vector2(-1, -22), Vector2(-14, -34), Vector2(12, -34),
		Vector2(0, -46)]
	for s in spots:
		shape(n, ellipse_points(s, Vector2(17, 10), 18), Color("2b2725"))
		shape(n, ellipse_points(s + Vector2(0, -1), Vector2(7, 4), 12), Color("15110f"), false)
	return n


## A dumpster (a hiding spot). Origin at the bottom middle.
static func dumpster() -> Node2D:
	var n := Node2D.new()
	shape(n, rect_points(Rect2(-36, -44, 72, 40)), Color("3f6a4a"))
	shape(n, rect_points(Rect2(-38, -52, 76, 10)), Color("2f5038"))
	line(n, PackedVector2Array([Vector2(-26, -36), Vector2(-26, -10)]), INK, 2.0)
	line(n, PackedVector2Array([Vector2(26, -36), Vector2(26, -10)]), INK, 2.0)
	return n


## A stack of wooden crates (hiding spot / cover). Origin at the bottom middle.
static func crates(width := 70.0) -> Node2D:
	var n := Node2D.new()
	var wood := Color("9c7444")
	shape(n, rect_points(Rect2(-width / 2, -38, width / 2, 36)), wood)
	shape(n, rect_points(Rect2(0, -38, width / 2, 36)), wood.darkened(0.1))
	shape(n, rect_points(Rect2(-width / 4, -70, width / 2, 32)), wood.lightened(0.05))
	for r in [Rect2(-width / 2, -38, width / 2, 36), Rect2(0, -38, width / 2, 36), Rect2(-width / 4, -70, width / 2, 32)]:
		line(n, PackedVector2Array([r.position, r.end]), INK.lightened(0.15), 2.0)
	return n
