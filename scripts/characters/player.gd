class_name Player
extends CharacterBody2D
## The player character. Walks along navigation paths and uses interactables.
## It doesn't read input itself: TapController tells it where to go.

@export var walk_speed: float = 150.0

## How close the player must get to an object's interact spot to use it.
const INTERACT_REACH := 24.0

@onready var agent: NavigationAgent2D = $NavigationAgent2D
@onready var rig: CharacterRig = $CharacterRig

var _pending_interactable: Interactable = null
var _moving: bool = false
var _waiting_for_nav: bool = false
var _walk_id: int = 0


func _ready() -> void:
	add_to_group("player")
	agent.navigation_finished.connect(_on_navigation_finished)
	rig.apply_appearance(GameState.player_appearance)
	rig.step_volume_db = -9.0
	EventBus.input_lock_changed.connect(_on_input_lock_changed)


## Menus, shelves, talks and mini-games lock input: stand still so footsteps don't cover the voices.
func _on_input_lock_changed(locked: bool) -> void:
	if locked and _moving:
		stop()


## Walk to a point. The point is snapped to the nearest walkable spot.
func walk_to(target: Vector2) -> void:
	_pending_interactable = null
	_start_walk(target)


## Walk to an object's interact spot, then use it.
func walk_to_interact(target: Interactable) -> void:
	_pending_interactable = target
	_start_walk(target.get_interact_position())


## Stop where you are (for cutscenes, dialogue, etc).
func stop() -> void:
	_pending_interactable = null
	_moving = false
	_walk_id += 1
	agent.target_position = global_position
	velocity = Vector2.ZERO
	rig.set_walking(false)


func is_moving() -> bool:
	return _moving


func _start_walk(target: Vector2) -> void:
	# Right after a level loads, navigation isn't ready for a moment: wait for it.
	_walk_id += 1
	var my_id := _walk_id
	_moving = true
	var area := get_tree().get_first_node_in_group("walk_area") as WalkArea
	if area and not area.is_walk_ready:
		_waiting_for_nav = true
		await area.became_ready
		_waiting_for_nav = false
		if my_id != _walk_id or not _moving:
			return   # a newer tap (or stop()) replaced this one while waiting
	var map := agent.get_navigation_map()
	target = NavigationServer2D.map_get_closest_point(map, target)
	agent.target_position = target
	EventBus.player_move_started.emit(target)


func _physics_process(delta: float) -> void:
	if not _moving or _waiting_for_nav:
		return
	if agent.is_navigation_finished():
		_arrive()
		return
	var next := agent.get_next_path_position()
	var dir := global_position.direction_to(next)
	# Never step past the next point (big steps on slow frames would bounce around it).
	var speed := minf(walk_speed, global_position.distance_to(next) / maxf(delta, 0.0001))
	velocity = dir * speed
	rig.face_direction(dir)
	rig.set_walking(true)
	move_and_slide()


func _on_navigation_finished() -> void:
	if _moving and not _waiting_for_nav:
		_arrive()


func _arrive() -> void:
	_moving = false
	velocity = Vector2.ZERO
	rig.set_walking(false)
	EventBus.player_arrived.emit(global_position)
	if _pending_interactable and is_instance_valid(_pending_interactable):
		var target := _pending_interactable
		_pending_interactable = null
		# Only use it if we actually got there (it might be out of reach).
		if global_position.distance_to(target.get_interact_position()) <= INTERACT_REACH:
			rig.face_direction(target.global_position - global_position)
			target.interact(self)
