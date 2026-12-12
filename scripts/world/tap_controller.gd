class_name TapController
extends Node2D
## The ONLY place world taps are read. UI gets taps first; whatever it doesn't use lands here.
## A tap on an Interactable walks the player there and uses it; a tap on the ground walks there.

const INTERACTABLE_MASK := 1 << 4   # layer 5

@export var player_path: NodePath
@export var marker_scene: PackedScene

var player: Player


func _ready() -> void:
	player = get_node_or_null(player_path) as Player


func _unhandled_input(event: InputEvent) -> void:
	var pressed := event is InputEventMouseButton \
		and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT \
		and (event as InputEventMouseButton).pressed
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	handle_tap(get_global_mouse_position())


## Handle a tap at a world position. Tests and cutscene tools can call this directly.
func handle_tap(world_pos: Vector2) -> void:
	if GameState.is_input_locked() or player == null:
		return
	EventBus.world_tapped.emit(world_pos)
	var target := _interactable_at(world_pos)
	if target:
		player.walk_to_interact(target)
		_show_marker(target.get_interact_position())
	else:
		player.walk_to(world_pos)
		_show_marker(world_pos)


func _interactable_at(world_pos: Vector2) -> Interactable:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = world_pos
	query.collide_with_areas = true
	query.collide_with_bodies = false
	query.collision_mask = INTERACTABLE_MASK
	var hits := get_world_2d().direct_space_state.intersect_point(query, 8)
	var best: Interactable = null
	for hit in hits:
		var node := hit["collider"] as Interactable
		if node and node.enabled:
			# If objects overlap, pick the one drawn in front (lowest on screen).
			if best == null or node.global_position.y > best.global_position.y:
				best = node
	return best


func _show_marker(pos: Vector2) -> void:
	if marker_scene == null:
		return
	var m := marker_scene.instantiate() as Node2D
	get_parent().add_child(m)
	m.global_position = pos
