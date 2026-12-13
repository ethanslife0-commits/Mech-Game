extends Sprite2D
## Lucky's map picture. Uses assets/maps/luckys_base.png once it's drawn; until then it
## paints a stand-in from the layout in docs/CHAPTER1_PLAN.md (old gas station, pump island,
## cracked lot, sidewalk and street). Set before the camera reads the map's size.

const ART := "res://assets/maps/luckys_base.png"
const SIZE := Vector2i(1400, 1000)

const INK := Color("1e161a")
const ASPHALT := Color("5c5e68")
const CRACK := Color("44464f")
const GRASS := Color("4f8a3c")
const FENCE := Color("7a5a3a")
const CONCRETE := Color("b5ada3")
const SIDEWALK := Color("cdbfae")
const STREET := Color("44464e")
const WALL := Color("efe1c8")
const ROOF := Color("6d6a72")
const STRIPE := Color("c0392b")
const GLASS := Color("2a3550")
const LINE := Color("c9c4b6")

var _img: Image
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	centered = false
	if ResourceLoader.exists(ART):
		texture = load(ART)
	else:
		texture = ImageTexture.create_from_image(_paint())


func _paint() -> Image:
	_rng.seed = 7
	_img = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)
	_img.fill(ASPHALT)
	_patches()
	_cracks()
	# Grass and a wooden fence around the back and sides.
	_box(Rect2i(0, 0, SIZE.x, 110), GRASS)
	_box(Rect2i(0, 0, 44, 940), GRASS)
	_box(Rect2i(1356, 0, 44, 940), GRASS)
	_outlined(Rect2i(30, 98, 1340, 14), FENCE)
	_outlined(Rect2i(36, 98, 12, 842), FENCE)
	_outlined(Rect2i(1352, 98, 12, 842), FENCE)
	for x in range(30, 1370, 80):
		_outlined(Rect2i(x, 90, 10, 24), FENCE.darkened(0.15))
	# Parking lines by the street cars.
	for x in [245, 355, 465, 575, 1095, 1205]:
		var top := 560 if x < 400 else (630 if x < 1000 else 670)
		_box(Rect2i(x - 2, top, 5, 180), LINE.darkened(0.1))
	_store()
	_pump_island()
	_street()
	return _img


## Lighter and darker patches so the lot doesn't look like one flat color.
func _patches() -> void:
	for i in 70:
		var w := _rng.randi_range(40, 160)
		var h := _rng.randi_range(30, 110)
		var c := ASPHALT.lightened(0.05) if _rng.randf() < 0.5 else ASPHALT.darkened(0.06)
		_box(Rect2i(_rng.randi_range(40, 1300), _rng.randi_range(110, 900), w, h), c)
	# Oil stains where cars sat.
	for p in [Vector2i(300, 700), Vector2i(520, 770), Vector2i(1150, 810), Vector2i(700, 880), Vector2i(880, 460)]:
		for k in 5:
			var r := _rng.randi_range(10, 26)
			var o := Vector2i(_rng.randi_range(-24, 24), _rng.randi_range(-12, 12))
			_box(Rect2i(p + o - Vector2i(r, r / 2), Vector2i(r * 2, r)), ASPHALT.darkened(0.2))


func _cracks() -> void:
	for i in 34:
		var p := Vector2(_rng.randi_range(60, 1340), _rng.randi_range(130, 900))
		var dir := Vector2.RIGHT.rotated(_rng.randf() * TAU)
		for s in _rng.randi_range(14, 40):
			_box(Rect2i(Vector2i(p), Vector2i(3, 3)), CRACK)
			dir = dir.rotated(_rng.randf_range(-0.5, 0.5))
			p += dir * 3.0


## The old gas station store (now the jukebox room): roof, then its south wall with
## windows, a red stripe like the shop's, and the door at (320, 380).
func _store() -> void:
	_outlined(Rect2i(120, 120, 400, 182), ROOF)
	_box(Rect2i(128, 128, 384, 10), ROOF.lightened(0.15))
	for x in [190, 300, 420]:
		_outlined(Rect2i(x, 170, 50, 36), Color("5a5860"))   # roof vents
	_outlined(Rect2i(120, 300, 400, 82), WALL)
	_box(Rect2i(124, 352, 392, 14), STRIPE)
	_outlined(Rect2i(140, 314, 136, 34), GLASS)
	_outlined(Rect2i(366, 314, 136, 34), GLASS)
	_outlined(Rect2i(294, 316, 52, 66), Color("2c4a52"))
	_box(Rect2i(300, 322, 40, 26), GLASS)
	_box(Rect2i(120, 380, 400, 6), INK)


## The pump island: an empty concrete slab with two bolted-down pump bases.
func _pump_island() -> void:
	_outlined(Rect2i(620, 220, 360, 110), CONCRETE)
	_outlined(Rect2i(620, 326, 360, 14), CONCRETE.darkened(0.25))
	for x in [720, 880]:
		_outlined(Rect2i(x - 22, 262, 44, 26), CONCRETE.darkened(0.15))
		for b in [Vector2i(x - 16, 268), Vector2i(x + 12, 268), Vector2i(x - 16, 280), Vector2i(x + 12, 280)]:
			_box(Rect2i(b, Vector2i(4, 4)), INK)


## Curb, sidewalk and the street along the bottom, with the driveway in at x 520-880.
func _street() -> void:
	_box(Rect2i(0, 922, SIZE.x, 40), SIDEWALK)
	for x in range(0, SIZE.x, 64):
		_box(Rect2i(x, 922, 3, 40), SIDEWALK.darkened(0.15))
	_box(Rect2i(0, 918, 520, 6), CONCRETE.darkened(0.3))
	_box(Rect2i(880, 918, 520, 6), CONCRETE.darkened(0.3))
	_box(Rect2i(520, 922, 360, 40), ASPHALT.darkened(0.04))
	_box(Rect2i(0, 962, SIZE.x, 38), STREET)
	_box(Rect2i(0, 960, SIZE.x, 4), CONCRETE.darkened(0.35))
	for x in range(20, SIZE.x, 140):
		_box(Rect2i(x, 984, 70, 5), Color("d8d0b8"))


func _box(r: Rect2i, c: Color) -> void:
	_img.fill_rect(r.intersection(Rect2i(Vector2i.ZERO, SIZE)), c)


## A filled box with the map's thick dark outline.
func _outlined(r: Rect2i, c: Color) -> void:
	_box(r, INK)
	_box(r.grow(-3), c)
