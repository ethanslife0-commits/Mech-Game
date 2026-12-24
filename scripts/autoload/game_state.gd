extends Node
## Owns all game data that gets saved, and the save file itself.
## Other systems change data through these functions. One save slot, autosaved:
## after the character creator, when something changes in the world, every minute,
## and when the app is sent to the background or closed (phones can kill apps any time).

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 2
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

## Money, reputation and heat (0-100 each for respect and heat).
var money: int = 0
var respect: int = 0
var heat: int = 0
## How clean the shop is, 0-100. Drops as customers come and go; sweeping brings it back up.
var cleanliness: int = 80
## Shop stock: part id -> count (see Economy.PARTS).
var stock: Dictionary = {}
## Prices the player set: service or part id -> dollars. Missing = Economy's fair price.
var prices: Dictionary = {}
## Counters for story triggers and stats: jobs_done, engine_jobs, after_hours_jobs, night_runs...
var stats: Dictionary = {}
## Parts from night runs, waiting to be sold or handed over: [{id, value}]
## value = what it's worth, set when you took it (cleaner work = more).
var loot: Array = []
## Hired people: [{id, role, name, wage}]
var employees: Array = []
## The clock, saved here so the Clock autoload can be reset with the save.
var day: int = 1
var minute: int = 7 * 60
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
	money = 0
	respect = 0
	heat = 0
	cleanliness = 80
	stock = {}
	prices = {}
	stats = {}
	employees = []
	loot = []
	day = 1
	minute = 7 * 60


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


## record_position = false when leaving a place (travel): the next level uses its start spot.
func save_game(record_position := true) -> bool:
	_autosave_timer = 0.0
	if not saving_enabled:
		return false
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player and record_position:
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
		"money": money,
		"respect": respect,
		"heat": heat,
		"cleanliness": cleanliness,
		"stock": stock,
		"prices": prices,
		"stats": stats,
		"employees": employees,
		"loot": loot,
		"day": day,
		"minute": minute,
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
	money = int(data.get("money", 0))
	respect = int(data.get("respect", 0))
	heat = int(data.get("heat", 0))
	cleanliness = clampi(int(data.get("cleanliness", 80)), 0, 100)
	stock = _int_values(data.get("stock", {}))
	prices = _int_values(data.get("prices", {}))
	stats = _int_values(data.get("stats", {}))
	employees = data.get("employees", [])
	loot = data.get("loot", [])
	day = int(data.get("day", 1))
	minute = int(data.get("minute", 7 * 60))
	return true


## JSON turns every number into a float; counts and prices are whole numbers.
func _int_values(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[k] = int(d[k])
	return out


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(SAVE_PATH)


## Old save versions get upgraded here, one step at a time.
func _upgrade(data: Dictionary) -> Dictionary:
	# Version 1 had no money, clock or stock: the defaults in load_game() cover it.
	data["version"] = SAVE_VERSION
	return data


# ---- flags -------------------------------------------------------------------

func set_flag(id: String, value: Variant = true) -> void:
	flags[id] = value


func has_flag(id: String) -> bool:
	return flags.has(id)


# ---- money, respect, heat ----------------------------------------------------

func add_money(amount: int, _reason := "") -> void:
	money += amount
	EventBus.money_changed.emit(money, amount)


## Pay for something. Returns false (and changes nothing) if you can't afford it.
func spend(amount: int, reason := "") -> bool:
	if amount > money:
		return false
	add_money(-amount, reason)
	return true


func add_respect(n: int) -> void:
	respect = clampi(respect + n, 0, 100)
	EventBus.respect_changed.emit(respect)


func add_cleanliness(n: int) -> void:
	cleanliness = clampi(cleanliness + n, 0, 100)


## "Spotless", "Tidy", "Messy" or "Filthy".
func cleanliness_label() -> String:
	if cleanliness >= 80:
		return "Spotless"
	if cleanliness >= 55:
		return "Tidy"
	if cleanliness >= 30:
		return "Messy"
	return "Filthy"


func add_heat(n: int) -> void:
	if n > 0:
		add_stat("heat_gained_today", n)
	heat = clampi(heat + n, 0, 100)
	EventBus.heat_changed.emit(heat)


# ---- stock and prices ----------------------------------------------------------

func stock_of(id: String) -> int:
	return int(stock.get(id, 0))


func add_stock(id: String, n := 1) -> void:
	stock[id] = stock_of(id) + n
	EventBus.stock_changed.emit(id, stock_of(id))


## Use parts from stock. Returns false (and takes nothing) if there aren't enough.
func take_stock(id: String, n := 1) -> bool:
	if stock_of(id) < n:
		return false
	stock[id] = stock_of(id) - n
	EventBus.stock_changed.emit(id, stock_of(id))
	return true


func price_of(id: String) -> int:
	return int(prices.get(id, Economy.fair_price(id)))


func set_price(id: String, dollars: int) -> void:
	prices[id] = maxi(0, dollars)


# ---- loot (night run parts) ---------------------------------------------------

func add_loot(id: String, value: int) -> void:
	loot.append({"id": id, "value": value})


func has_loot(id: String) -> bool:
	for l in loot:
		if l.id == id:
			return true
	return false


## Take one part of this kind out of the loot (the most valuable one). Returns its value, or -1.
func take_loot(id: String) -> int:
	var best := -1
	for i in loot.size():
		if loot[i].id == id and (best == -1 or int(loot[i].value) > int(loot[best].value)):
			best = i
	if best == -1:
		return -1
	var v := int(loot[best].value)
	loot.remove_at(best)
	return v


# ---- stats -------------------------------------------------------------------

func stat(id: String) -> int:
	return int(stats.get(id, 0))


func add_stat(id: String, n := 1) -> void:
	stats[id] = stat(id) + n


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
