extends CanvasLayer
## Moves between whole screens (title, character creator, game) with a fade.
## Screens.go_to(Screens.GAME, {"new_game": true}) - the next screen reads Screens.params.

const TITLE := "res://scenes/ui/title_screen.tscn"
const CREATOR := "res://scenes/ui/character_creator.tscn"
const GAME := "res://scenes/main.tscn"

## Options passed to the screen being opened.
var params: Dictionary = {}

var _fade: ColorRect
var _busy := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	add_child(_fade)


func go_to(path: String, new_params: Dictionary = {}, fade_time := 0.45) -> void:
	if _busy:
		return
	_busy = true
	params = new_params
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP   # no taps while switching
	var t := create_tween()
	t.tween_property(_fade, "modulate:a", 1.0, fade_time)
	await t.finished
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	var t2 := create_tween()
	t2.tween_property(_fade, "modulate:a", 0.0, fade_time)
	await t2.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false


## True while switching screens (nothing should start mid-fade).
func is_busy() -> bool:
	return _busy
