extends Node
## In-game time. One day is 20 real minutes: 14 minutes of shop hours (7 AM to 9 PM)
## and 6 minutes of night. Time only runs while you're playing on a map: cutscenes,
## menus and mini-games hold it (hold/release, counted by reason like input locks).
## The day and minute are stored in GameState so they save with the game.

signal minute_changed(minute: int)
signal hour_changed(hour: int)
signal day_started(day: int)
signal night_started

const OPEN_HOUR := 7
const CLOSE_HOUR := 21
## Real seconds per in-game hour.
const DAY_SECONDS_PER_HOUR := 60.0   # 14 h of shop hours = 14 min
const NIGHT_SECONDS_PER_HOUR := 36.0  # 10 h of night = 6 min

var _holds: Dictionary = {}
var _acc := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _process(delta: float) -> void:
	if not running():
		return
	var per_hour := NIGHT_SECONDS_PER_HOUR if is_night() else DAY_SECONDS_PER_HOUR
	_acc += delta * 60.0 / per_hour
	while _acc >= 1.0:
		_acc -= 1.0
		_tick()


## True when time is passing right now.
func running() -> bool:
	return GameState.in_game and GameState.has_flag("clock_on") and _holds.is_empty() \
		and not GameState.is_input_locked()


func hold(reason: String) -> void:
	_holds[reason] = int(_holds.get(reason, 0)) + 1


func release(reason: String) -> void:
	if not _holds.has(reason):
		return
	_holds[reason] = int(_holds[reason]) - 1
	if int(_holds[reason]) <= 0:
		_holds.erase(reason)


var day: int:
	get:
		return GameState.day

var minute: int:
	get:
		return GameState.minute


func hour() -> int:
	return GameState.minute / 60


func is_shop_hours() -> bool:
	return hour() >= OPEN_HOUR and hour() < CLOSE_HOUR


func is_night() -> bool:
	return not is_shop_hours()


## "7:30 AM"
func time_text(m: int = -1) -> String:
	if m < 0:
		m = GameState.minute
	var h := (m / 60) % 24
	var ampm := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, m % 60, ampm]


## Jump to a time today (or the next day if that time already passed and next_day is true).
func set_time(h: int, m := 0, next_day := false) -> void:
	var target := h * 60 + m
	if next_day and target <= GameState.minute:
		GameState.day += 1
		GameState.minute = target
		_after_new_day()
	else:
		var was_night := is_night()
		GameState.minute = target
		if not was_night and is_night():
			night_started.emit()
	_acc = 0.0
	minute_changed.emit(GameState.minute)
	hour_changed.emit(hour())


## Sit and wait: let up to `minutes` pass at once (cars in the bay finish, customers
## arrive) but never past closing time. Returns how many minutes actually passed.
func wait(minutes: int) -> int:
	if not is_shop_hours():
		return 0
	var n := mini(minutes, CLOSE_HOUR * 60 - GameState.minute)
	for i in n:
		_tick()
	_acc = 0.0
	return n


## Let time pass quickly (waiting at the desk, the admin panel). Runs every minute in
## turn, so jobs, customers and the day rollover all behave as if you'd waited.
func skip_minutes(n: int) -> void:
	for i in maxi(0, n):
		_tick()
	_acc = 0.0


## Go to sleep: 7 AM the next day.
func sleep() -> void:
	if GameState.minute >= OPEN_HOUR * 60:
		GameState.day += 1
	GameState.minute = OPEN_HOUR * 60
	_acc = 0.0
	_after_new_day()
	minute_changed.emit(GameState.minute)
	hour_changed.emit(hour())


func _tick() -> void:
	var old_hour := hour()
	GameState.minute += 1
	if GameState.minute >= 24 * 60:
		GameState.minute = 0
		GameState.day += 1
	minute_changed.emit(GameState.minute)
	if hour() != old_hour:
		hour_changed.emit(hour())
		if hour() == CLOSE_HOUR:
			night_started.emit()
		elif hour() == OPEN_HOUR:
			_after_new_day()


func _after_new_day() -> void:
	# Heat cools a little every morning; more if yesterday was all clean work.
	var clean := GameState.stat("heat_gained_today") == 0
	GameState.add_heat(-(Economy.HEAT_COOLDOWN_CLEAN_DAY if clean else Economy.HEAT_COOLDOWN_DAY))
	GameState.stats["heat_gained_today"] = 0
	day_started.emit(GameState.day)
	GameState.save_game()
