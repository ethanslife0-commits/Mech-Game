class_name Blockout
extends RefCounted
## Simple stand-in shapes for props whose art isn't drawn yet: flat colors with the map's
## thick dark outline, in the same top-down 3/4 view (you see the top and the south face).
## Each prop puts these under a child named "Blockout" and hides it once its real art exists.

const INK := Color("1e161a")
const OUTLINE := 3.0


## A solid box standing on the floor. foot = its footprint on the ground (x, y, width, depth),
## height = how tall it is. Draws the south face and the top, both outlined.
static func box(parent: Node2D, foot: Rect2, height: float, top: Color, side := Color.TRANSPARENT) -> void:
	if side == Color.TRANSPARENT:
		side = top.darkened(0.28)
	var face := Rect2(foot.position.x, foot.end.y - height, foot.size.x, height)
	var lid := Rect2(foot.position.x, foot.position.y - height, foot.size.x, foot.size.y)
	rect(parent, face, side)
	rect(parent, lid, top)


static func rect(parent: Node2D, r: Rect2, color: Color, outline := true) -> Polygon2D:
	return poly(parent, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end,
		Vector2(r.position.x, r.end.y)]), color, outline)


static func poly(parent: Node2D, points: PackedVector2Array, color: Color, outline := true) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = points
	p.color = color
	parent.add_child(p)
	if outline:
		var l := Line2D.new()
		l.points = points
		l.closed = true
		l.width = OUTLINE
		l.default_color = INK
		l.joint_mode = Line2D.LINE_JOINT_ROUND
		p.add_child(l)
	return p


## An ellipse (squash < 1 flattens it, for things lying on the floor seen at an angle).
static func circle(parent: Node2D, center: Vector2, radius: float, color: Color, squash := 1.0,
		outline := true) -> Polygon2D:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(center + Vector2(cos(a) * radius, sin(a) * radius * squash))
	return poly(parent, pts, color, outline)


static func line(parent: Node2D, points: PackedVector2Array, color: Color, width := 4.0) -> Line2D:
	var l := Line2D.new()
	l.points = points
	l.width = width
	l.default_color = color
	l.begin_cap_mode = Line2D.LINE_CAP_ROUND
	l.end_cap_mode = Line2D.LINE_CAP_ROUND
	parent.add_child(l)
	return l


## A soft round glow texture (white in the middle, clear at the edge) for lights and light pools.
static func glow_texture(size := 256) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.3, Color(1, 1, 1, 0.4))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = size
	t.height = size
	return t


## A picture from assets/props2 if it has been drawn, or null.
static func art(name: String) -> Texture2D:
	var path := "res://assets/props2/%s.png" % name
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


## A sprite standing on the floor: its bottom middle sits on the node's origin.
static func standing_sprite(parent: Node2D, tex: Texture2D, nudge := Vector2.ZERO) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = "Art"
	s.texture = tex
	s.offset = Vector2(0, -tex.get_height() / 2.0) + nudge
	parent.add_child(s)
	return s


## The "Blockout" child for a prop: shapes go in here.
static func holder(parent: Node2D) -> Node2D:
	var n := Node2D.new()
	n.name = "Blockout"
	parent.add_child(n)
	return n
