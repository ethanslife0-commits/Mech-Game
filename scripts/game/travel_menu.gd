class_name TravelMenu
extends ColorRect
## Pick where to drive. Places you can't go right now are greyed out with the reason.

func _ready() -> void:
	color = Color(0, 0, 0, 0.55)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIStyle.theme()
	GameState.lock_input("menu")
	Audio.play("ui_open", -4.0, 0.0)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.NAVY, 22, 4, 0))
	center.add_child(panel)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 26)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.custom_minimum_size = Vector2(560, 0)
	m.add_child(v)
	var t := UIStyle.label("Where to?", 42, UIStyle.ORANGE)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var here := GameState.level_id
	for id in Locations.PLACES:
		if id == here or not Locations.is_unlocked(id):
			continue
		var why := Locations.why_closed(id)
		var b := UIStyle.button(Locations.name_of(id), UIStyle.ORANGE if why == "" else UIStyle.GREY, 32)
		b.custom_minimum_size = Vector2(0, UIStyle.TAP)
		b.pressed.connect(_go.bind(id, why))
		v.add_child(b)
		if why != "":
			var l := UIStyle.label(why, 22, Color("c9d3e6"))
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
	var c := UIStyle.button("Stay here", UIStyle.CREAM, 30)
	c.pressed.connect(_close)
	v.add_child(c)


func _go(id: String, why: String) -> void:
	if why != "":
		Audio.play("ui_back")
		return
	_close()
	Locations.travel(id)


func _close() -> void:
	GameState.unlock_input("menu")
	queue_free()
