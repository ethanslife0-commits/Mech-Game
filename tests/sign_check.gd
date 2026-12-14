extends Node
## Checks Scene 1's shop sign: the words sit inside the sign's cream panel.
## Run: godot --path . --resolution 1280x720 res://tests/sign_check.tscn

const PANEL := Rect2(364, 182, 1472, 186)


func _ready() -> void:
	var st: StoryStage = load("res://scenes/story/stage.tscn").instantiate()
	add_child(st)
	await get_tree().process_frame
	st.set_backdrop("shop_front")
	var letters: Array[Label] = st.add_sign("sign", "REGGIE'S RETAIL AND REPAIR", PANEL, 104)
	await get_tree().process_frame
	await get_tree().process_frame
	var left := INF
	var right := -INF
	for l in letters:
		left = minf(left, l.global_position.x)
		right = maxf(right, l.global_position.x + l.size.x)
	var ok := left >= PANEL.position.x and right <= PANEL.end.x
	print("letters span %.0f-%.0f, panel %.0f-%.0f, centered off by %.0f" % [left, right,
		PANEL.position.x, PANEL.end.x, (left + right) / 2.0 - PANEL.get_center().x])
	if DisplayServer.get_name() != "headless":
		st.director.cam(Vector2(1100, 330), 0.56)
		await get_tree().create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://tests/output/sign_check.png")
	print("RESULT: ", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)
