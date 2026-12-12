extends Node
## Checks that every tappable prop's interact spot can be reached (on the walkable area).

func _ready() -> void:
	GameState.saving_enabled = false
	GameState.story_step = "ch1_end"
	var level: Node = load("res://scenes/main.tscn").instantiate()
	add_child(level)
	var area := level.get_node("Level/WalkArea") as WalkArea
	await area.became_ready
	await get_tree().physics_frame
	var map := area.get_navigation_map()
	var bad := 0
	var dress := level.get_node("Level/Dressing") as ShopDressing
	var list: Array = []
	list.append_array(dress.junk)
	list.append_array([dress.workbench, dress.dumpster, dress.tire_stack, dress.cert_spot])
	for n in list:
		var it := n as Interactable
		var p := it.get_interact_position()
		var c := NavigationServer2D.map_get_closest_point(map, p)
		var ok := c.distance_to(p) <= 20.0
		if not ok:
			bad += 1
		print("  ", "ok  " if ok else "FAR ", it.name, " spot ", p, " walkable ", c.round(), " off ", snappedf(c.distance_to(p), 0.1))
	print("REACH: ", "OK" if bad == 0 else "%d unreachable" % bad)
	get_tree().quit(bad)
