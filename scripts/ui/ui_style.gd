class_name UIStyle
extends RefCounted
## The game's one UI theme (chunky cartoon buttons with dark outlines, like the map art),
## sized for phones: big text and big tap targets. Every screen uses UIStyle.theme().

const INK := Color("1e161a")
const CREAM := Color("f4f1ea")
const ORANGE := Color("f39c12")
const ORANGE_DARK := Color("c47a08")
const RED := Color("c0392b")
const NAVY := Color("1b2a4a")
const PANEL := Color(0.106, 0.165, 0.29, 0.92)
const GREY := Color("6c7380")

## Smallest comfortable tap size (about 9 mm on most phones at this resolution).
const TAP := 84

static var _theme: Theme


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 0.9
	t.default_font = font
	t.default_font_size = 30

	t.set_stylebox("normal", "Button", box(ORANGE, 18, 4, 6))
	t.set_stylebox("hover", "Button", box(ORANGE.lightened(0.12), 18, 4, 6))
	t.set_stylebox("pressed", "Button", box(ORANGE_DARK, 18, 4, 2))
	t.set_stylebox("hover_pressed", "Button", box(ORANGE_DARK, 18, 4, 2))
	t.set_stylebox("disabled", "Button", box(GREY, 18, 4, 6))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", INK)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(0.15, 0.15, 0.18, 0.7))
	t.set_font_size("font_size", "Button", 34)

	t.set_stylebox("panel", "PanelContainer", box(PANEL, 22, 4, 0))
	t.set_stylebox("panel", "Panel", box(PANEL, 22, 4, 0))

	t.set_color("font_color", "Label", CREAM)
	t.set_color("font_outline_color", "Label", INK)
	t.set_constant("outline_size", "Label", 8)

	var le := box(CREAM, 14, 4, 0)
	le.content_margin_left = 18
	le.content_margin_right = 18
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", box(Color.WHITE, 14, 4, 0, ORANGE))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.3, 0.3, 0.35, 0.6))
	t.set_color("caret_color", "LineEdit", INK)
	t.set_font_size("font_size", "LineEdit", 32)

	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Color(1, 1, 1, 0.35)
	grabber.set_corner_radius_all(6)
	t.set_stylebox("grabber", "HScrollBar", grabber)
	t.set_stylebox("grabber", "VScrollBar", grabber)
	t.set_stylebox("scroll", "HScrollBar", StyleBoxEmpty.new())
	t.set_stylebox("scroll", "VScrollBar", StyleBoxEmpty.new())

	var slider := box(Color(1, 1, 1, 0.25), 10, 0, 0)
	slider.content_margin_top = 10
	slider.content_margin_bottom = 10
	t.set_stylebox("slider", "HSlider", slider)
	t.set_icon("grabber", "HSlider", _dot(44, CREAM))
	t.set_icon("grabber_highlight", "HSlider", _dot(44, Color.WHITE))
	_theme = t
	return t


## A rounded box with a dark cartoon outline and an optional drop "lip" at the bottom.
static func box(color: Color, radius := 18, border := 4, lip := 0, border_color := INK) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.border_color = border_color
	if lip > 0:
		s.border_width_bottom = border + lip
	s.content_margin_left = 22
	s.content_margin_right = 22
	s.content_margin_top = 10
	s.content_margin_bottom = 10 + lip
	return s


static func _dot(size: int, color: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var r := size / 2.0
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			if d <= r - 0.5:
				img.set_pixel(x, y, INK if d > r - 4.5 else color)
	return ImageTexture.create_from_image(img)


## A label with the standard outlined look.
static func label(text: String, size := 30, color := CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## A big orange (or other color) button.
static func button(text: String, color := ORANGE, size := 34) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, TAP)
	b.add_theme_font_size_override("font_size", size)
	if color != ORANGE:
		b.add_theme_stylebox_override("normal", box(color, 18, 4, 6))
		b.add_theme_stylebox_override("hover", box(color.lightened(0.12), 18, 4, 6))
		b.add_theme_stylebox_override("pressed", box(color.darkened(0.2), 18, 4, 2))
		b.add_theme_stylebox_override("hover_pressed", box(color.darkened(0.2), 18, 4, 2))
	return b


## Margins that keep UI out of phone notches and rounded corners.
static func safe_margins(node: Control) -> MarginContainer:
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	var safe := DisplayServer.get_display_safe_area()
	var screen := DisplayServer.screen_get_size()
	var vp := node.get_viewport_rect().size
	var sx := vp.x / maxf(1.0, float(screen.x))
	var sy := vp.y / maxf(1.0, float(screen.y))
	var base := 24
	var left := base
	var right := base
	var top := base
	var bottom := base
	if OS.has_feature("mobile") and safe.size.x > 0:
		left = maxi(base, int(safe.position.x * sx))
		top = maxi(base, int(safe.position.y * sy))
		right = maxi(base, int((screen.x - safe.end.x) * sx))
		bottom = maxi(base, int((screen.y - safe.end.y) * sy))
	m.add_theme_constant_override("margin_left", left)
	m.add_theme_constant_override("margin_right", right)
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_bottom", bottom)
	return m
