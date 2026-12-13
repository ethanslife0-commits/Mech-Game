class_name CarArt
extends RefCounted
## Car pictures for customer cars. Art lives in assets/cars/<model>.png (top-down, nose up)
## with an optional <model>_mask.png marking the paint, which gets tinted per car.
## Until a model's art exists, Rob's car (assets/props/car_rob.png) stands in, turned nose-up
## and tinted. That fallback lives only here.

const DIR := "res://assets/cars/"
const STAND_IN := "res://assets/props/car_rob.png"
const PAINT_SHADER := preload("res://scripts/business/car_paint.gdshader")

## Everyday cars customers drive in.
const MODELS := ["sedan", "hatchback", "coupe", "suv", "pickup", "minivan"]
const PAINTS := ["c0392b", "2c3e70", "e8e8e8", "34383f", "27ae60", "f1c40f", "8e44ad", "6aa8e8",
	"a0783c", "e67e22", "7f8c8d", "1abc9c"]
## Special cars have their colors painted in; this is only the stand-in's tint.
const SPECIAL_TINT := {
	"sedan_beat_up": "b08a5a", "hatchback_taped": "6a9e8e", "minivan_antennas": "c8b890",
	"luxury_black": "3a3a44", "no_plates": "2a2a30", "police_cruiser": "e8ecf4",
}


static func random_model() -> String:
	return MODELS.pick_random()


static func random_paint() -> Color:
	return Color(PAINTS.pick_random())


static func has_art(model: String) -> bool:
	return ResourceLoader.exists(DIR + model + ".png")


## The car picture, nose up and centered on (0, 0). Its size is in meta "size" (width, length).
## The stand-in is marked with meta "stand_in" (see turn_stand_in).
static func build(model: String, paint: Color) -> Node2D:
	var root := Node2D.new()
	root.name = "Art"
	var tex: Texture2D
	var sprite := Sprite2D.new()
	var size: Vector2
	if has_art(model):
		tex = load(DIR + model + ".png")
		sprite.texture = tex
		size = tex.get_size()
		var mask_path := DIR + model + "_mask.png"
		if ResourceLoader.exists(mask_path) and not SPECIAL_TINT.has(model):
			var mat := ShaderMaterial.new()
			mat.shader = PAINT_SHADER
			mat.set_shader_parameter("mask", load(mask_path))
			mat.set_shader_parameter("tint", paint)
			sprite.material = mat
	else:
		# Stand-in: the side-view car turned so its length runs nose-up like real top-down art.
		tex = load(STAND_IN)
		sprite.texture = tex
		sprite.rotation = -PI / 2.0
		size = Vector2(tex.get_height(), tex.get_width())
		var tint := Color(SPECIAL_TINT[model]) if SPECIAL_TINT.has(model) else paint
		sprite.modulate = Color.WHITE.lerp(tint, 0.75)
		root.set_meta("stand_in", true)
	root.add_child(_shadow(size))
	root.add_child(sprite)
	root.set_meta("size", size)
	return root


## A soft dark blob under the car so it sits on the ground.
static func _shadow(size: Vector2) -> Polygon2D:
	var p := Polygon2D.new()
	var pts := PackedVector2Array()
	var hw := size.x * 0.46
	var hl := size.y * 0.47
	for i in 32:
		var a := TAU * i / 32.0
		# A rounded rectangle (superellipse) so it hugs the car's corners.
		var c := cos(a)
		var s := sin(a)
		pts.append(Vector2(signf(c) * pow(absf(c), 0.4) * hw, signf(s) * pow(absf(s), 0.4) * hl))
	p.polygon = pts
	p.color = Color(0, 0, 0, 0.22)
	p.position = Vector2(4, 6)
	return p


## The stand-in is a side view, so a car driving along the street shows it level (facing
## its way) instead of turned on its side. heading as in CustomerCar (0 = nose up).
static func turn_stand_in(art: Node2D, heading: float) -> void:
	var sprite := art.get_child(1) as Sprite2D
	if absf(sin(heading)) > 0.7:
		sprite.rotation = -heading
		sprite.flip_h = sin(heading) < 0.0
	else:
		sprite.rotation = -PI / 2.0
		sprite.flip_h = false
