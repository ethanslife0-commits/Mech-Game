extends Node
## Owns all game data that gets saved, and the save file itself.
## Other systems change data through these functions. One save slot, autosaved:
## after the character creator, when something changes in the world, every minute,
## and when the app is sent to the background or closed (phones can kill apps any time).

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1
const AUTOSAVE_SECONDS := 60.0

signal saved

## The player's chosen name and look.
var player_name: String = ""
var player_appearance: CharacterAppearance = CharacterAppearance.new()
## Where the player was when saved ("" = the level's start spot).
var level_id: String = "reggies_shop"
var player_position: Variant = null
## One-off world changes and story progress, e.g. "trash:lot_1" = picked up.
var flags: Dictionary = {}
## Where the story is (see the Story autoload), e.g. "ch1_s7".
var story_step: String = "ch1_s1"
## The shop's name (the player can rename it in Scene 6).
var shop_name: String = "Reggie's Retail and Repair"
## Things the player owns that aren't shop stock: decorations, tool sets. id -> count
var items: Dictionary = {}
var playtime: float = 0.0
## True while a game is being played (not on the title screen).
var in_game: bool = false
## Tests turn this off so they never touch the real save.
var saving_enabled: bool = true

# Input locks, counted by reason so two systems can't unlock each other.
var _input_locks: Dictionary = {}
var _autosave_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().set_auto_accept_quit(false)


func _process(delta: float) -> void:
	if not in_game:
		return
	playtime += delta
	_autosave_timer += delta
	if _autosave_timer >= AUTOSAVE_SECONDS:
		save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if in_game:
			save_game()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		if in_game:
			save_game()
		get_tree().quit()


# ---- new / save / load -------------------------------------------------------

## Fresh data for a new game (the character creator fills in name and look).
func new_game() -> void:
	player_name = ""
	player_appearance = CharacterAppearance.new()
	level_id = "reggies_shop"
	player_position = null
	flags = {}
	story_step = "ch1_s1"
	shop_name = "Reggie's Retail and Repair"
	items = {}
	playtime = 0.0


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> bool:
	_autosave_timer = 0.0
	if not saving_enabled:
		return false
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player:
		player_position = player.global_position
	var data := {
		"version": SAVE_VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"player_name": player_name,
		"appearance": player_appearance.to_dict(),
		"level": level_id,
		"position": [player_position.x, player_position.y] if player_position != null else null,
		"flags": flags,
		"story": story_step,
		"shop_name": shop_name,
		"items": items,
		"playtime": playtime,
	}
	# Write to a temp file first so a crash mid-save can't destroy the old save.
	var tmp := SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Could not save: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	DirAccess.rename_absolute(tmp, SAVE_PATH)
	saved.emit()
	return true


func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text()) if f else null
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Save file is damaged")
		return false
	data = _upgrade(data)
	player_name = data.get("player_name", "")
	player_appearance = CharacterAppearance.from_dict(data.get("appearance", {}))
	level_id = data.get("level", "reggies_shop")
	var pos = data.get("position")
	player_position = Vector2(pos[0], pos[1]) if pos is Array and pos.size() == 2 else null
	flags = data.get("flags", {})
	story_step = data.get("story", "ch1_s2")
	shop_name = data.get("shop_name", "Reggie's Retail and Repair")
	items = data.get("items", {})
	playtime = float(data.get("playtime", 0.0))
	return true


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(SAVE_PATH)


## Old save versions get upgraded here, one step at a time.
func _upgrade(data: Dictionary) -> Dictionary:
	return data


# ---- flags -------------------------------------------------------------------

func set_flag(id: String, value: Variant = true) -> void:
	flags[id] = value


func has_flag(id: String) -> bool:
	return flags.has(id)


# ---- items -------------------------------------------------------------------

func add_item(id: String, count := 1) -> void:
	items[id] = int(items.get(id, 0)) + count


func has_item(id: String) -> bool:
	return int(items.get(id, 0)) > 0


func remove_item(id: String, count := 1) -> void:
	var left := int(items.get(id, 0)) - count
	if left <= 0:
		items.erase(id)
	else:
		items[id] = left


# ---- input locks -------------------------------------------------------------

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
