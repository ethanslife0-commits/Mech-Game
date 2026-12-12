extends Node
## Owns all game data that gets saved. Other systems change it through these functions.
## Saving/loading comes next; for now this holds the player's look and input locks.

## The player's chosen look. The character creator will edit this.
var player_appearance: CharacterAppearance = CharacterAppearance.new()

# Input locks, counted by reason so two systems can't unlock each other.
var _input_locks: Dictionary = {}


## Block world taps for a reason, e.g. "dialogue", "cutscene", "menu".
func lock_input(reason: String) -> void:
	var was_locked := is_input_locked()
	_input_locks[reason] = int(_input_locks.get(reason, 0)) + 1
	if not was_locked:
		EventBus.input_lock_changed.emit(true)


## Release one lock for a reason. World taps come back when no reasons are left.
func unlock_input(reason: String) -> void:
	if not _input_locks.has(reason):
		return
	_input_locks[reason] = int(_input_locks[reason]) - 1
	if int(_input_locks[reason]) <= 0:
		_input_locks.erase(reason)
	if not is_input_locked():
		EventBus.input_lock_changed.emit(false)


func is_input_locked() -> bool:
	return not _input_locks.is_empty()
