extends Node
func _ready() -> void:
	GameState.saving_enabled = false
	GameState.new_game()
	GameState.player_name = "Tester"
	GameState.story_step = "ch1_s7"
	GameState.set_flag("ch1_named_shop")
	var game: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(game)
	await get_tree().create_timer(2.5).timeout
	var dress := game.level_node("Dressing") as ShopDressing
	var tap := game.level_node("TapController") as TapController
	var scene: Object = game.director.current_scene
	var player := get_tree().get_first_node_in_group("player") as Player
	for shot in ["last_far", "last_near"]:
		if shot == "last_far":
			for j in dress.junk_left():
				j.take()
			player.global_position = Vector2(1100, 600)
		else:
			player.global_position = Vector2(330, 300)
		scene._refresh()
		await get_tree().create_timer(3.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT") + shot + ".png")
	get_tree().quit()
