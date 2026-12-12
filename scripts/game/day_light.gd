class_name DayLight
extends CanvasModulate
## Tints the shop map for the time of day: warm dawn, plain daylight, orange dusk,
## dark blue night. Follows the Clock; scenes can override it for a moment with hold_color().
## (Night-mission levels and Lucky's have their own lighting instead.)

## [minute of the day, color]; colors in between blend smoothly.
const KEYS := [
	[0, Color(0.36, 0.40, 0.62)],
	[5 * 60, Color(0.40, 0.42, 0.62)],
	[6 * 60 + 30, Color(1.0, 0.82, 0.78)],
	[8 * 60, Color(1, 1, 1)],
	[17 * 60, Color(1, 1, 1)],
	[19 * 60, Color(1.0, 0.78, 0.6)],
	[20 * 60 + 30, Color(0.62, 0.52, 0.7)],
	[21 * 60 + 30, Color(0.38, 0.42, 0.64)],
	[24 * 60, Color(0.36, 0.40, 0.62)],
]

var _held := false


func _ready() -> void:
	Clock.minute_changed.connect(_on_minute)
	color = color_at(GameState.minute)


func _on_minute(m: int) -> void:
	if not _held:
		color = color_at(m)


## A scene can set a look (e.g. warm sunlight flooding in) and later let go.
func hold_color(c: Color, seconds := 0.0) -> void:
	_held = true
	if seconds <= 0.0:
		color = c
	else:
		create_tween().tween_property(self, "color", c, seconds)


func release(seconds := 1.0) -> void:
	_held = false
	create_tween().tween_property(self, "color", color_at(GameState.minute), seconds)


static func color_at(m: int) -> Color:
	for i in range(1, KEYS.size()):
		var a: Array = KEYS[i - 1]
		var b: Array = KEYS[i]
		if m <= int(b[0]):
			var t := float(m - int(a[0])) / float(int(b[0]) - int(a[0]))
			return (a[1] as Color).lerp(b[1] as Color, t)
	return KEYS[0][1]
