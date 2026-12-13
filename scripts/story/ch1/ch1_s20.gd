extends StoryScene
## SCENE 20: THE JOB GOES SOUTH (finale night mission). Marco Vega's show garage: a guard
## inside, one in the back lot (they radio each other), two wall cameras and a dog.
## Take the sensors, the grille and the badge off the show car (a mini-game each). On the
## badge the alarm goes off: lights slam on, security shouts, and you run for the truck.
## Caught while sneaking = back to the last checkpoint (the parts you have stay taken).
## Caught in the chase = the chase starts over. Lines are word for word from the doc.

## The order the parts come off (the lines say the badge is last).
const ORDER := ["sensors", "grille", "badge"]
## Where the chase starts for each guard: the inside guard at the roll-up door (behind you),
## the outside guard across the back lot. Tuned so a straight run (side door, side yard,
## fence gap) gets out with him a few steps behind, and any hesitation gets you caught.
const CHASE_INSIDE := Vector2(1000, 560)
const CHASE_OUTSIDE := Vector2(900, 880)

var d: Director
var lot: VegaGarageLevel
var m: NightMission
var checkpoint := Vector2.ZERO
var chase_start := Vector2.ZERO
var _said_back_lot := false
## Times you were caught (sneaking, and in the chase).
var busted := 0
var chase_restarts := 0


func play(director: Director) -> void:
	d = director
	lot = d.host.get("level") as VegaGarageLevel
	m = lot.mission
	if not Clock.is_night():
		Clock.set_time(23, 45)
	lot.spawn_security()
	d.add("security", lot.inside_guard)
	checkpoint = VegaGarageLevel.GAP + Vector2(0, -24)

	await _intro()
	m.on_caught = _caught_sneaking
	m.start()
	d.interactive()
	for id in ORDER:
		await _take_part(id)
	await _alarm()
	await _chase()
	await _getaway()


func _intro() -> void:
	d.place("player", VegaGarageLevel.TRUCK + Vector2(60, 14), "up")
	d.cam(VegaGarageLevel.TURNTABLE, 1.1)
	await d.fade_in(0.8)
	await d.wait(1.0)
	await d.cam(Vector2(900, 800), 1.2, 2.2)
	await d.wait(0.6)
	await d.cam(VegaGarageLevel.GAP + Vector2(0, -60), 1.7, 1.8)
	await d.walk("player", [VegaGarageLevel.GAP + Vector2(0, 10), checkpoint], 60.0)
	d.cam_release(1.6)
	d.camera.reset_smoothing()


## Sneak to a part, take it (its own mini-game), say the line.
func _take_part(id: String) -> void:
	var spot: LootSpot = lot.parts[id]
	var goal := m.add_marker(MissionMarker.Kind.GOAL, spot.global_position, spot.part_name(), 70.0)
	goal.label_range = 0.0
	match id:
		"sensors":
			d.show_hint("Get inside through the side door and take the sensors. Watch the cameras and the dog.")
		"grille":
			d.show_hint("Now the grille, on the front of the car.")
		"badge":
			d.show_hint("Last one: the badge, on the back of the car.")
	spot.enabled = true
	d.release_input()
	var r: Dictionary = {"ok": false}
	while not r.ok:
		await spot.used
		d.take_input()
		d.hide_hint()
		if id == "badge":
			await d.say("player", "Badge. Last one. Easy...")
		var diff: float = VegaGarageLevel.PARTS[id].minigame_difficulty
		r = await m.take_loot(spot, {"title": "Take the " + spot.part_name(), "difficulty": diff}, false)
		if not r.ok:
			spot.enabled = true
			d.release_input()
	goal.queue_free()
	if id == "sensors":
		await d.say("player", "(whispering) Sensors. Got 'em.")
	elif id == "grille":
		await d.say("player", "Grille... come on... got it.")
	# Caught from here on: you start again inside the side door, with the parts you have.
	checkpoint = VegaGarageLevel.SIDE_DOOR + Vector2(44, 0)
	if id != "badge":
		d.release_input()


## Caught while sneaking: back to the checkpoint, guards back on their rounds.
func _caught_sneaking(_by: Node) -> void:
	busted += 1
	GameState.lock_input("caught")
	d.sfx("fail", -2.0, 0.0)
	await d.caption("Busted!", 1.0, "Try that again.")
	await d.fade_out(0.5)
	m.unhide()
	d.place("player", checkpoint, "up")
	m.reset_guards()
	d.camera.reset_smoothing()
	await d.fade_in(0.5)
	GameState.unlock_input("caught")
	m.active = true


## (The alarm blares.) Lights slam on, security shouts.
func _alarm() -> void:
	m.stop()
	d.hide_hint()
	Audio.loop_start("alarm", "alarm", -6.0)
	d.sfx("lights_on", 0.0, 0.0)
	lot.set_alarm(true)
	d.shake(6.0, 0.5)
	chase_start = m.player_feet()
	_place_chasers()
	await d.wait(0.8)
	d.face("player", "down")
	await d.say("security", "We got somebody in the garage!")
	await d.say("security", "Lock the gate! LOCK THE GATE!")
	await d.say("player", "Oh no. Oh no no no.")


func _place_chasers() -> void:
	lot.inside_guard.global_position = CHASE_INSIDE
	lot.outside_guard.global_position = CHASE_OUTSIDE
	for g in [lot.inside_guard, lot.outside_guard]:
		(g as NightGuard).reset_calm()
		(g as NightGuard).radio_alert(chase_start)


## (Chase) Run for the truck. Security closes in; get caught and the chase starts over.
func _chase() -> void:
	m.chase_mode = true
	m.running = true
	m.player.walk_speed = NightMission.RUN_SPEED
	m.on_caught = _caught_chasing
	var goal := m.add_marker(MissionMarker.Kind.GOAL, VegaGarageLevel.GAP, "Your truck!", 70.0)
	goal.label_range = 0.0
	d.show_hint("RUN! Out the side door and back to your truck!")
	m.start()
	d.release_input()
	while not _escaped():
		if not _said_back_lot and m.active and m.player_feet().x < VegaGarageLevel.SIDE_DOOR.x - 20.0:
			_said_back_lot = true
			d.bark("security", "He's heading for the back lot!")
		await d.get_tree().process_frame
	d.take_input()
	m.stop()
	goal.queue_free()
	d.hide_hint()


func _escaped() -> bool:
	var p := m.player_feet()
	return m.active and p.y > VegaGarageLevel.GAP.y - 8.0 and absf(p.x - VegaGarageLevel.GAP.x) < 60.0


func _caught_chasing(_by: Node) -> void:
	chase_restarts += 1
	GameState.lock_input("caught")
	d.sfx("fail", -2.0, 0.0)
	await d.caption("They grabbed you!", 1.0, "Shake them off. Try again.")
	await d.fade_out(0.4)
	d.place("player", chase_start, "down")
	_place_chasers()
	d.camera.reset_smoothing()
	await d.fade_in(0.4)
	GameState.unlock_input("caught")
	m.running = true
	m.player.walk_speed = NightMission.RUN_SPEED
	m.active = true


## (He makes it to the truck and peels out.) Then Dante calls.
func _getaway() -> void:
	var player := d.actor("player") as Player
	player.stop()
	await d.walk("player", [VegaGarageLevel.TRUCK + Vector2(30, 8)], NightMission.RUN_SPEED)
	d.sfx("car_door", 0.0)
	player.visible = false
	await d.wait(0.3)
	d.sfx("peel_out", 0.0, 0.0)
	d.shake(5.0, 0.6)
	d.cam(VegaGarageLevel.TRUCK + Vector2(120, -40), 1.6, 0.6, false)
	await d.animate(lot.truck, "position", VegaGarageLevel.TRUCK + Vector2(-420, 0), 1.3)
	Audio.loop_stop("alarm")
	await d.wait(0.8)
	await d.say("player", "(out of breath) I'm never listening to Dante again.")
	await d.phone_ring("dante")
	d.phone_start("dante")
	await d.say("dante", "You got it?")
	await d.say("player", "I got it. I almost got shot, but I got it.")
	await d.say("dante", "Then you did good. Now disappear.")
	d.sfx("phone_hangup", -4.0, 0.0)
	d.phone_end()
	# Dante takes the parts and pays. Vega's people saw plenty: heat to the max.
	GameState.add_heat(100)
	GameState.add_money(3000, "dante_big_job")
	EventBus.mission_finished.emit("ch1_s20", "done")
	await d.toast("Dante paid you $3,000")
	await d.wait(2.2)
	await d.fade_out(0.9)
