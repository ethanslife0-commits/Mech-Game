class_name ShopBusiness
extends Node
## The shop running day to day: customers pull in, you hear the problem and quote, the car
## goes into a bay, you do the work (mini-games), time passes, they pay and drive off.
## Also the apprentice in Bay 2, odd jobs and after-hours customers from the job board,
## and the police cruising past when your heat is up. Added by game.gd as node "Business".
##
##   queue_customer(job_id, opts)  send a customer in (job board, story). opts:
##       cast: String   a story character (Cast id) instead of a random person
##       car: String    car model (CarArt), e.g. "no_plates"
##       pay: int       agreed pay (job-board jobs; default the job's fair price)
##       now: bool      come right away, even at night and outside free play
##       bay: int       1 or 2, to use that bay
##   set_quiet(on)                  no arrivals, bubbles hidden (story scenes)
## Story scenes can also build their own customer from the pieces below (Scene 12 does).

## Patience while waiting to be talked to, in in-game minutes.
const BroomScript := preload("res://scripts/business/shop_broom.gd")
const PATIENCE := 120
const PATIENCE_UNEASY := 80
## Odd jobs: who comes, in what car.
const ODD_CUSTOMERS := {
	"odd_free_repair": ["customer_lady", "hatchback_taped"],
	"odd_shady_boss": ["shady_boss", "luxury_black"],
	"odd_crazy": ["crazy", "minivan_antennas"],
}
const AFTER_HOURS_CUSTOMER := ["after_hours", "no_plates"]
## Random people's voices (Audio.VOICES ids that sound like regular folks).
const VOICES := ["customer_flashback", "owner1", "owner2", "owner3", "customer_first", "boss",
	"customer_lady", "security"]
## After-hours customers show up at this hour or later.
const NIGHT_HOUR := 22

var game: Node
var director: Director
var actors: Node2D
var player: Player
var talk: ShopTalk
var visits: Array[CustomerVisit] = []
var apprentice: Apprentice
var police: PolicePatrol

var _layer: Node2D
var _ui: Control
var _quiet := false
var _hidden := false
## A story scene that uses the shop (Scene 12) turns this on so its bubbles still show.
var scene_uses_shop := false
## True while the player is talking to someone or working (one thing at a time).
var _busy := false
var _next_id := 1


func setup(g: Node) -> void:
	game = g
	add_to_group("shop_business")
	director = game.director
	actors = game.level_node("Actors") as Node2D
	player = actors.get_node_or_null("Player") as Player
	talk = ShopTalk.new(self)
	_layer = Node2D.new()
	_layer.name = "ShopBusiness"
	_layer.y_sort_enabled = true
	actors.add_child(_layer)
	_ui = Control.new()
	_ui.name = "ShopUI"
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.theme = UIStyle.theme()
	director.ui_root().add_child(_ui)
	police = PolicePatrol.new()
	police.name = "Police"
	police.y_sort_enabled = true
	_layer.add_child(police)
	var broom: Interactable = BroomScript.new()
	broom.position = Vector2(470, 300)
	broom.z_index = 5
	_layer.add_child(broom)
	broom.used.connect(_on_broom_used)
	_restore()
	_refresh_apprentice()
	Clock.minute_changed.connect(_on_minute)
	Clock.hour_changed.connect(_on_hour)


## Sweeping the shop. A dirty shop makes customers lose patience sooner and costs respect.
func _on_broom_used(_by: Node) -> void:
	if GameState.cleanliness >= 95:
		director.toast("The shop is already spotless.")
		return
	GameState.add_cleanliness(25)
	Audio.play("trash_drop", -8.0)
	director.toast("You swept up. The shop is: %s (%d%%)." % [GameState.cleanliness_label(), GameState.cleanliness])


func ui_root() -> Control:
	return _ui


func set_quiet(on: bool) -> void:
	_quiet = on


## Send a customer in for a job (job board, story).
func queue_customer(job_id: String, opts := {}) -> void:
	if not Economy.JOBS.has(job_id):
		push_error("ShopBusiness: no job " + job_id)
		return
	ShopRecords.queue().append({"job": job_id, "opts": opts})
	_try_arrivals()


# ================================================================ the clock
func _on_minute(_m: int) -> void:
	for v in visits.duplicate():
		_tick_visit(v)
	_refresh_apprentice()
	if apprentice:
		apprentice.on_minute(_car_of_apprentice())
	if Clock.minute % 30 == 0 and not police.is_passing() and not _quiet \
			and randf() < PolicePatrol.chance(GameState.heat):
		police.roll_by()
	_try_arrivals()
	ShopRecords.save_visits(visits)


func _on_hour(h: int) -> void:
	# Closing time: anyone still waiting to be seen gives up for today.
	if h == Clock.CLOSE_HOUR:
		for v in visits.duplicate():
			if v.state == CustomerVisit.State.WAIT_TALK and not v.is_arranged() and not v.scripted:
				_leave(v)


func _tick_visit(v: CustomerVisit) -> void:
	if v.scripted:
		return
	match v.state:
		CustomerVisit.State.WAIT_TALK:
			v.waited += 1
			if not v.nagged and v.waited >= v.patience / 2:
				v.nagged = true
				v.person.mutter(BizLines.WAITING.pick_random(), v.voice)
				if v.lane == 0 and apprentice and apprentice.mode != Apprentice.Mode.LUNCH:
					apprentice.speak(BizLines.EMPLOYEE_CUSTOMER)
			if v.waited >= v.patience:
				var gone := NamedCustomers.reply(v.named(), "skipped", BizLines.WAITING_GIVE_UP)
				v.person.mutter(gone, v.voice)
				GameState.add_respect(-1)
				_leave(v)
				return
			v.person.bubble.set_ring(1.0 - float(v.waited) / v.patience)
		CustomerVisit.State.TO_BAY, CustomerVisit.State.IN_BAY, CustomerVisit.State.FINISHING, CustomerVisit.State.APPRENTICE:
			v.waited += 1
			if v.waited == v.promised + 30:
				v.person.mutter(BizLines.fill(BizLines.WAITING_LATE, talk.values(v)), v.voice)
			elif v.waited % 97 == 0 and randf() < 0.5:
				v.person.mutter(BizLines.WAITING.pick_random(), v.voice)
			if v.state == CustomerVisit.State.IN_BAY and not v.parts_taken and v.waited >= v.promised * 2 + 120:
				# Nobody's touched it in ages: they take the car back.
				v.person.mutter(BizLines.WAITING_GIVE_UP, v.voice)
				GameState.add_respect(-2)
				drive_off(v)
				return
			if v.state == CustomerVisit.State.FINISHING:
				v.minutes_left -= 1
				v.car.bubble.set_ring(1.0 - float(v.minutes_left) / maxf(1.0, v.minutes()))
				if v.minutes_left <= 0:
					job_ready(v)
			elif v.state == CustomerVisit.State.APPRENTICE:
				var total := ceilf(v.minutes() * Apprentice.TIME_FACTOR)
				v.car.bubble.set_ring(1.0 - v.minutes_left / maxf(1.0, total))


func _process(_delta: float) -> void:
	# Bubbles hide while a story scene runs or the shop is quiet.
	var hide := (_quiet or director.is_running()) and not scene_uses_shop
	if hide != _hidden:
		_hidden = hide
		for v in visits:
			if v.person:
				v.person.bubble.set_suppressed(hide)
			if v.car:
				v.car.bubble.set_suppressed(hide)


# ================================================================ arrivals
## "now" customers (the story sending someone) come whatever is going on.
func _can_arrive(now: bool) -> bool:
	if now:
		return true
	if _quiet or director.is_running():
		return false
	return Story.free_play() and GameState.has_flag("open_for_business")


func _free_lane(want: int = -1) -> int:
	for i in ShopLot.LANES.size():
		if want >= 0 and i != want:
			continue
		if not ShopLot.lane_open(i):
			continue
		var taken := false
		for v in visits:
			if v.lane == i:
				taken = true
		if not taken:
			return i
	return -1


func _try_arrivals() -> void:
	var q := ShopRecords.queue()
	for i in q.size():
		var entry: Dictionary = q[i]
		var opts: Dictionary = entry.get("opts", {})
		var now := bool(opts.get("now", false))
		if not _can_arrive(now):
			continue
		var job_id := String(entry.job)
		if not now and Economy.JOBS[job_id].kind == "after_hours" \
				and Clock.hour() < NIGHT_HOUR and Clock.hour() >= Clock.OPEN_HOUR:
			continue
		var lane := _free_lane(int(opts.get("bay", 0)) - 1)
		if lane < 0:
			continue
		q.remove_at(i)
		arrive(make_visit(job_id, opts, lane))
		return
	if not _can_arrive(false) or not Clock.is_shop_hours():
		return
	var lane := _free_lane()
	if lane >= 0 and ShopRecords.take_due_arrival():
		_walk_in(lane)


func _walk_in(lane: int) -> void:
	if randf() < NamedCustomers.CHANCE and not _named_in_lot():
		var c := NamedCustomers.pick()
		if not c.is_empty():
			var nv := make_visit(NamedCustomers.job_of(c), {}, lane)
			nv.named_id = String(c.id)
			nv.regular = {}
			nv.patience = NamedCustomers.patience_minutes(c)
			nv.drop_line = String((c.get("call_lines", [""]) as Array)[0])
			arrive(nv)
			return
	var pick := BizLines.pick_drop_off()
	if pick.is_empty():
		return
	var job_id := String(pick[1])
	var v := make_visit("tire_install" if job_id == "tire_sale" else job_id, {}, lane)
	v.drop_line = pick[0]
	if job_id == "tire_sale":
		v.tire_sale = true
		v.count = 4
	arrive(v)


## True if a named customer is already here (so the same face doesn't show up twice at once).
func _named_in_lot() -> bool:
	for v in visits:
		if v.named_id != "":
			return true
	return false


## A new customer for a job (not on the map yet: arrive() brings them in).
## opts as in queue_customer, plus "scripted" (a story scene drives this one).
func make_visit(job_id: String, opts := {}, lane := 0) -> CustomerVisit:
	var v := CustomerVisit.new()
	v.id = _next_id
	_next_id += 1
	v.job_id = job_id
	v.lane = lane
	v.scripted = bool(opts.get("scripted", false))
	v.mood = randf_range(-0.1, 0.1)
	var uneasy := GameState.heat >= ShopRecords.UNEASY_HEAT
	if uneasy:
		v.mood -= 0.05
	v.patience = PATIENCE_UNEASY if uneasy else PATIENCE
	if GameState.cleanliness < 30:
		v.patience = int(v.patience * 0.7)   # a filthy shop: they give up sooner
	var who: Array = ODD_CUSTOMERS.get(job_id, AFTER_HOURS_CUSTOMER if v.kind() == "after_hours" else ["", ""])
	v.cast_id = String(opts.get("cast", who[0]))
	v.model = String(opts.get("car", who[1]))
	if v.is_arranged():
		v.fixed_pay = int(opts.get("pay", Economy.fair_price(job_id)))
		v.payer = "dante" if job_id == "odd_free_repair" else "customer"
		v.patience = 99999
	if v.cast_id != "":
		v.look = Cast.look(v.cast_id)
		v.voice = v.cast_id
		v.paint = Color.WHITE
	else:
		_random_person(v)
	if v.model == "":
		v.model = CarArt.random_model()
	visits.append(v)
	return v


## A new face, or one of your regulars coming back.
func _random_person(v: CustomerVisit) -> void:
	var regs := ShopRecords.regulars()
	if not regs.is_empty() and randf() < 0.3:
		var r: Dictionary = regs.pick_random()
		v.regular = r
		v.look = CharacterAppearance.from_dict(r.get("look", {}))
		v.voice = String(r.get("voice", "owner1"))
		if v.model == "":
			v.model = String(r.get("model", "sedan"))
		v.paint = Color(String(r.get("paint", "ffffff")))
		ShopRecords.count_regular_visit(r)
		return
	v.look = CharacterAppearance.random()
	v.voice = VOICES.pick_random()
	v.paint = CarArt.random_paint()


## The car pulls in, the customer gets out and waits in the lot. Await it if you like.
func arrive(v: CustomerVisit) -> void:
	v.state = CustomerVisit.State.ARRIVING
	var car := _spawn_car(v, ShopLot.arrive_from(), PI / 2.0)
	Audio.play("car_arrive", -6.0, 0.04)
	await car.drive(ShopLot.arrive_path(v.lane), CustomerCar.STREET_SPEED)
	if not is_instance_valid(car):
		return
	await get_tree().create_timer(0.5).timeout
	car.engine_on = false
	Audio.play("car_door", -4.0, 0.06)
	var p := _spawn_person(v, ShopLot.car_door(v.lane, car.center))
	# They wait right beside their car (no walking across the lot to the door).
	await get_tree().create_timer(0.4).timeout
	if not is_instance_valid(p):
		return
	p.face(Vector2.LEFT)
	_set_state(v, CustomerVisit.State.WAIT_TALK)


func _spawn_car(v: CustomerVisit, center: Vector2, heading: float) -> CustomerCar:
	var car := CustomerCar.new(v)
	car.name = "Car%d" % v.id
	car.center = center
	car.heading = heading
	_layer.add_child(car)
	car.set_pose(center, heading)
	car.used.connect(_on_car_tapped.bind(v))
	car.bubble.set_suppressed(_hidden)
	v.car = car
	return car


func _spawn_person(v: CustomerVisit, at: Vector2) -> Customer:
	var p := Customer.new(v)
	p.position = at
	_layer.add_child(p)
	p.used.connect(_on_customer_tapped.bind(v))
	p.bubble.set_suppressed(_hidden)
	v.person = p
	if v.job_id == "odd_shady_boss":
		# The boss never goes anywhere without the big guy.
		var goon := ShopPerson.new()
		goon.enabled = false
		goon.position = Vector2(34, 4)
		p.add_child(goon)
		goon.set_look(Cast.look("shady_goon"))
		p.add_follower(goon)
	return p


## A free spot in the lot to wait at.
func _wait_spot(v: CustomerVisit) -> Vector2:
	for spot: Vector2 in ShopLot.WAIT_SPOTS:
		var free := true
		for o in visits:
			if o != v and o.person and is_instance_valid(o.person) and o.person.global_position.distance_to(spot) < 30.0:
				free = false
		if free:
			return spot
	return ShopLot.WAIT_SPOTS[v.id % ShopLot.WAIT_SPOTS.size()]


# ================================================================ taps
func _on_customer_tapped(_by: Node, v: CustomerVisit) -> void:
	if _busy or v.scripted:
		return
	match v.state:
		CustomerVisit.State.WAIT_TALK:
			_talk(v)
		CustomerVisit.State.READY:
			_pay(v)
		CustomerVisit.State.TO_BAY, CustomerVisit.State.IN_BAY, CustomerVisit.State.FINISHING, CustomerVisit.State.APPRENTICE:
			v.person.face_point(player.global_position)
			v.person.mutter(BizLines.WAITING.pick_random(), v.voice)


func _on_car_tapped(_by: Node, v: CustomerVisit) -> void:
	if _busy or v.scripted:
		return
	match v.state:
		CustomerVisit.State.WAIT_TALK:
			director.toast("Talk to the customer first. They're waiting in the lot.")
		CustomerVisit.State.IN_BAY:
			_work(v)
		CustomerVisit.State.FINISHING:
			director.toast("Almost done: %s left." % BizLines.duration(maxi(1, v.minutes_left)))
		CustomerVisit.State.APPRENTICE:
			director.toast("%s's on it: %s left." % [apprentice.display_name if apprentice else "The apprentice",
				BizLines.duration(maxi(1, v.minutes_left))])
		CustomerVisit.State.READY:
			director.toast("All done. Get paid: tap the customer with the $.")


# ================================================================ talking
func _talk(v: CustomerVisit) -> void:
	_busy = true
	_set_state(v, CustomerVisit.State.TALKING)
	var event := String(v.job().get("event", ""))
	var introduced := false
	if event != "":
		_face_each_other(v)
		introduced = await _story_intro(event)
	GameState.lock_input("business")
	_face_each_other(v)
	var deal := false
	if v.is_arranged():
		deal = await talk.arranged(v, introduced)
	else:
		deal = await talk.walk_in(v)
	if deal:
		await talk.promise(v)
	GameState.unlock_input("business")
	_busy = false
	if deal:
		v.waited = 0
		send_to_bay(v)
	else:
		_leave(v)


## The first time an odd job of this kind comes in, Story plays its intro scene (the
## customer explains the job) before they talk to you. Returns true if it played.
func _story_intro(event: String) -> bool:
	if GameState.has_flag("seen:" + event):
		return false
	Story.event(event)
	var t := 0.0
	while not GameState.has_flag("seen:" + event) and t < 3.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	while director.is_running():
		await get_tree().process_frame
	return GameState.has_flag("seen:" + event)


func _face_each_other(v: CustomerVisit) -> void:
	if player and v.person:
		player.stop()
		player.rig.face_direction(v.person.global_position - player.global_position)
		v.person.face_point(player.global_position)


# ================================================================ the work
## Deal done: the car pulls into its bay (onto the lift in Bay 1). Await it if you like.
func send_to_bay(v: CustomerVisit) -> void:
	_set_state(v, CustomerVisit.State.TO_BAY)
	var car := v.car
	car.engine_on = true
	Audio.play("car_start", -8.0, 0.04)
	await car.drive(ShopLot.into_bay_path(v.lane), 70.0)
	if not is_instance_valid(car):
		return
	car.engine_on = false
	if v.lane == Placeables.lift_bay():
		car.set_lifted(true)
		_show_lift(true)
	if v.state == CustomerVisit.State.TO_BAY:
		_set_state(v, CustomerVisit.State.IN_BAY)


## You tapped a car in a bay: work on it (or hand it to the apprentice in Bay 2).
func _work(v: CustomerVisit) -> void:
	if v.lane == 1 and apprentice and apprentice.is_free() and Apprentice.can_do(v):
		_busy = true
		GameState.lock_input("business")
		var pick := await ChoicePopup.ask(_ui, v.job_name(),
			["Do it myself", "Give it to %s" % apprentice.display_name, "Not now"])
		GameState.unlock_input("business")
		_busy = false
		if pick == 2:
			return
		if pick == 1:
			give_to_apprentice(v)
			return
	await work_on(v)


## The player does the job: parts off the shelf, the mini-games, then time passes.
## Returns true when the work got done.
func work_on(v: CustomerVisit) -> bool:
	if not v.missing_parts().is_empty():
		_busy = true
		GameState.lock_input("business")
		await talk.player_says(v, BizLines.fill(BizLines.PLAYER_NEED_PART,
			{"PART": String(Economy.PARTS[v.missing_parts().keys()[0]].name).to_lower()}))
		GameState.unlock_input("business")
		_busy = false
		director.toast(JobRunner.missing_text(v), 3.2)
		_refresh_bubbles(v)
		return false
	JobRunner.take_parts(v)
	_busy = true
	_set_state(v, CustomerVisit.State.WORKING)
	if player:
		player.stop()
		player.rig.face_direction(v.car.center - player.global_position)
	var r := await JobRunner.play(self, v)
	_busy = false
	if not r.ok:
		JobRunner.return_parts(v)
		_set_state(v, CustomerVisit.State.IN_BAY)
		director.toast("You stopped. The car's still waiting in the bay.")
		return false
	v.quality = float(r.score)
	v.minutes_left = v.minutes()
	Audio.play("success", -6.0, 0.0)
	_set_state(v, CustomerVisit.State.FINISHING)
	return true


func give_to_apprentice(v: CustomerVisit) -> void:
	if not v.missing_parts().is_empty():
		if v.missing_parts().has("oil_filter"):
			apprentice.speak(BizLines.EMPLOYEE_NO_FILTERS)
		director.toast(JobRunner.missing_text(v), 3.2)
		_refresh_bubbles(v)
		return
	JobRunner.take_parts(v)
	apprentice.assign(v, v.car)
	_refresh_bubbles(v)
	ShopRecords.save_visits(visits)


func _car_of_apprentice() -> CustomerCar:
	if apprentice and apprentice.current:
		return apprentice.current.car
	return null


## Story scenes (time is held there): run the clock forward quickly while the car's
## progress ring fills, then the job's ready.
func fast_forward(v: CustomerVisit, minutes: int) -> void:
	v.minutes_left = minutes
	v.car.bubble.show_kind("clock", 0.0)
	for i in minutes:
		var m := GameState.minute + 1
		Clock.set_time((m / 60) % 24, m % 60)
		v.minutes_left -= 1
		v.car.bubble.set_ring(float(i + 1) / minutes)
		if i % 6 == 0:
			Audio.play(["ratchet", "socket_click", "air_hiss"].pick_random(), -12.0, 0.08)
		await get_tree().create_timer(0.07).timeout
	job_ready(v)


## The work's finished: the customer comes to pay.
func job_ready(v: CustomerVisit) -> void:
	if v.lane == Placeables.lift_bay() and v.car:
		v.car.set_lifted(false)
		_show_lift(false)
		Audio.play("air_hiss", -8.0, 0.05)
	_set_state(v, CustomerVisit.State.READY)
	if not v.scripted:
		director.toast("%s is done. Get paid!" % v.job_name())


# ================================================================ getting paid
func _pay(v: CustomerVisit) -> void:
	_busy = true
	GameState.lock_input("business")
	_face_each_other(v)
	await talk.pickup(v)
	GameState.unlock_input("business")
	_busy = false
	drive_off(v)


## Money, respect, heat and stats for a finished job. Returns what the customer paid
## (Dante pays for his free repairs). tip goes on top.
func settle(v: CustomerVisit, tip := 0) -> int:
	var job := v.job()
	var amount := v.price
	if v.payer == "dante":
		GameState.add_money(amount, "dante")
		director.toast("Dante paid %s for the job." % BizLines.money(amount))
	else:
		GameState.add_money(amount + tip, "job")
	_float_text(v.person.global_position + Vector2(0, -90) if v.person else v.car.center,
		"+" + BizLines.money(amount + tip))
	var ratio := 1.1 if v.is_arranged() else v.ratio()
	GameState.add_respect(QuoteJudge.respect_for_job(ratio, v.quality, int(job.get("respect", 1))))
	if int(job.get("heat", 0)) > 0:
		GameState.add_heat(int(job.heat))
	GameState.add_stat("jobs_done")
	GameState.add_cleanliness(-4)   # every job tracks in a little dirt
	if GameState.cleanliness >= 80:
		GameState.add_respect(1)
	elif GameState.cleanliness < 30:
		GameState.add_respect(-1)
	if v.kind() == "engine":
		GameState.add_stat("engine_jobs")
	if v.kind() == "after_hours":
		GameState.add_stat("after_hours_jobs")
	EventBus.job_finished.emit(v.job_id, amount + tip, v.quality)
	_set_state(v, CustomerVisit.State.LEAVING)
	return amount + tip


## A "+$45" floating up and fading, so you see the money land.
func _float_text(at: Vector2, text: String) -> void:
	var l := UIStyle.label(text, 30, Color("7ee081"))
	l.theme = UIStyle.theme()
	l.scale = Vector2(0.5, 0.5)
	l.position = at + Vector2(-20, 0)
	l.z_index = 40
	_layer.add_child(l)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", at.y - 40.0, 1.4).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 1.4).set_delay(0.5)
	tw.chain().tween_callback(l.queue_free)


# ================================================================ leaving
## They didn't leave the car (no deal, gave up, closing time): back to the car and off.
func _leave(v: CustomerVisit) -> void:
	drive_off(v)


## The customer walks to their car (parked or in the bay), gets in and drives away.
func drive_off(v: CustomerVisit) -> void:
	if v.state != CustomerVisit.State.LEAVING:
		JobRunner.return_parts(v)
		_set_state(v, CustomerVisit.State.LEAVING)
	var car := v.car
	if v.person and is_instance_valid(v.person):
		v.person.bubble.show_kind("")
		await v.person.walk_to(ShopLot.walk_to_car(v.lane, car.center))
		Audio.play("car_door", -4.0, 0.06)
		var p := v.person
		var tw := p.create_tween()
		tw.tween_property(p, "modulate:a", 0.0, 0.25)
		tw.tween_callback(p.queue_free)
		v.person = null
	if v.lane == Placeables.lift_bay() and car.center.y < 600.0:
		_show_lift(false)
	await get_tree().create_timer(0.6).timeout
	Audio.play("car_start", -6.0, 0.04)
	car.engine_on = true
	await car.drive(ShopLot.back_out_path(v.lane), 80.0, true)
	visits.erase(v)
	ShopRecords.save_visits(visits)
	_try_arrivals()
	await car.drive(ShopLot.drive_away_path(), CustomerCar.STREET_SPEED)
	car.queue_free()


# ================================================================ state and bubbles
func _set_state(v: CustomerVisit, s: CustomerVisit.State) -> void:
	v.state = s
	_refresh_bubbles(v)
	ShopRecords.save_visits(visits)


func _refresh_bubbles(v: CustomerVisit) -> void:
	if v.person and is_instance_valid(v.person):
		match v.state:
			CustomerVisit.State.WAIT_TALK:
				v.person.bubble.show_kind("talk", 1.0 - float(v.waited) / maxf(1.0, v.patience))
			CustomerVisit.State.READY:
				v.person.bubble.show_kind("pay")
			_:
				v.person.bubble.show_kind("")
	if v.car and is_instance_valid(v.car):
		match v.state:
			CustomerVisit.State.IN_BAY:
				v.car.bubble.show_kind("part" if not v.missing_parts().is_empty() else "work")
			CustomerVisit.State.FINISHING, CustomerVisit.State.APPRENTICE:
				v.car.bubble.show_kind("clock", 0.0)
			_:
				v.car.bubble.show_kind("")


# ================================================================ the lift and the apprentice
## Raise or lower the Bay 1 lift (the office's prop; it plays its own sounds).
func _show_lift(up: bool) -> void:
	var lift := get_tree().get_first_node_in_group("lift")
	if lift and lift.has_method("set_lift_raised"):
		lift.set_lift_raised(up)


## Hires show up (and people who quit go home) within a minute of the change.
func _refresh_apprentice() -> void:
	var hire: Dictionary = {}
	for e in GameState.employees:
		if String(e.get("role", "")) == "apprentice":
			hire = e
	if hire.is_empty():
		if apprentice and apprentice.is_free():
			apprentice.queue_free()
			apprentice = null
		return
	if apprentice:
		return
	apprentice = Apprentice.new()
	apprentice.name = "Apprentice"
	apprentice.employee = hire
	apprentice.director = director
	apprentice.position = Apprentice.HOME
	_layer.add_child(apprentice)
	apprentice.job_done.connect(job_ready)


## Check right away for a new hire (the office calls this, or tests).
func refresh_staff() -> void:
	_refresh_apprentice()


# ================================================================ saving
## Puts back the customers that were here when the game was saved (or before a trip away).
## Time spent away counts: jobs finish, and anyone left waiting too long has gone home.
func _restore() -> void:
	var loaded := ShopRecords.load_visits()
	var away: int = loaded[1]
	for v: CustomerVisit in loaded[0]:
		if not ShopLot.lane_open(v.lane):
			continue
		_next_id = maxi(_next_id, v.id + 1)
		match v.state:
			CustomerVisit.State.ARRIVING, CustomerVisit.State.TALKING:
				v.state = CustomerVisit.State.WAIT_TALK
			CustomerVisit.State.TO_BAY, CustomerVisit.State.WORKING:
				v.state = CustomerVisit.State.IN_BAY
		v.waited += away
		if v.state == CustomerVisit.State.WAIT_TALK and v.waited >= v.patience:
			continue
		if v.state == CustomerVisit.State.FINISHING or v.state == CustomerVisit.State.APPRENTICE:
			v.minutes_left -= away
			if v.minutes_left <= 0:
				if v.state == CustomerVisit.State.APPRENTICE:
					v.quality = randf_range(Apprentice.QUALITY_MIN, Apprentice.QUALITY_MAX)
				v.state = CustomerVisit.State.READY
		visits.append(v)
		var in_bay := v.state != CustomerVisit.State.WAIT_TALK
		_spawn_car(v, ShopLot.bay_spot(v.lane) if in_bay else ShopLot.park_spot(v.lane), 0.0)
		var stand := ShopLot.car_door(v.lane, ShopLot.park_spot(v.lane)) if not in_bay else _wait_spot(v)
		_spawn_person(v, stand).face(Vector2.LEFT)
		if in_bay and v.lane == Placeables.lift_bay() and v.state != CustomerVisit.State.READY:
			v.car.set_lifted(true)
			_show_lift(true)
		_refresh_bubbles(v)
	# The apprentice picks his job back up (after he's hired back in by _refresh_apprentice).
	_resume_apprentice.call_deferred()


func _resume_apprentice() -> void:
	for v in visits:
		if v.state == CustomerVisit.State.APPRENTICE:
			if apprentice:
				apprentice.resume(v, v.car)
			else:
				v.state = CustomerVisit.State.IN_BAY
			_refresh_bubbles(v)
