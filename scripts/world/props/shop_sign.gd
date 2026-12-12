class_name ShopSign
extends Label
## The name on the shop's sign out front. Letters are missing until the sign is fixed.

const BROKEN_EVERY := [2, 9, 13, 19, 24]


func _ready() -> void:
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 1.0
	add_theme_font_override("font", font)
	add_theme_font_size_override("font_size", 17)
	add_theme_constant_override("line_spacing", -4)
	add_theme_color_override("font_outline_color", Color("1e161a"))
	add_theme_constant_override("outline_size", 4)
	refresh()
	Story.step_changed.connect(func(_s): refresh())


func refresh() -> void:
	var name_text := GameState.shop_name.to_upper()
	if GameState.has_flag("sign_fixed"):
		text = name_text
		add_theme_color_override("font_color", Color("c0392b"))
		return
	var chars := name_text.split("")
	for i in BROKEN_EVERY:
		if i < chars.size() and chars[i] != " ":
			chars[i] = " "
	text = "".join(chars)
	add_theme_color_override("font_color", Color("9a5a50"))
