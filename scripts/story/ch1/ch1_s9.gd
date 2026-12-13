extends StoryScene
## SCENE 9: THE JUNKYARD (first night run, the stealth tutorial). Sneak in through the
## fence, reach the truck Rob's buyer paid for, unbolt the exhaust (socket mini-game: the
## 9/16th is the right one), a bolt drops, hide in the tire pile while the guard looks,
## then sneak back out. It can't be failed: the guard can get suspicious but never spot you.
## Lines are from the Story Dialogue tab, word for word.

## Under 1: guards get suspicious ("?") but can't spot you.
const TUTORIAL_MAX_AWARENESS := 0.9
## Where the guard stops to look at the tire pile (east of it, past the last stack).
const LOOK_FROM_PILE := Vector2(140, 40)

var d: Director
var yard: JunkyardLevel
var m: NightMission
var guard: NightGuard
var said: Dictionary = {}
var _base_hint := ""
var _hint_left := 0.0


func play(director: Director) -> void:
	d = director
	yard = d.host.get("level") as JunkyardLevel
	m = yard.mission
	Clock.set_time(23, 30)
	m.max_awareness = TUTORIAL_MAX_AWARENESS
	var truck := yard.exhaust_spot()
	truck.enabled = false
	# The guard starts inside the shack, listening to the radio.
	guard = m.add_guard("guard", [])
	guard.global_position = JunkyardLevel.SHACK_DOOR + Vector2(0, 16)
	guard.visible = false
	d.add("guard", guard)

	await _arrive()
	await _sneak_to_truck(truck)
	await _take_exhaust(truck)
	await _hide_from_guard(truck)
	await _sneak_out()


## Through the hole in the fence, and a look around the yard.
func _arrive() -> void:
	d.place("player", JunkyardLevel.GAP + Vector2(14, 36), "up")
	d.cam(Vector2(420, 1000), 1.6)
	await d.fade_in(0.8)
	await d.wait(0.4)
	await d.cam(Vector2(1240, 520), 1.15, 2.8)
	await d.wait(0.8)
	await d.cam(JunkyardLevel.EXHAUST_TRUCK + Vector2(0, -40), 1.5, 1.8)
	await d.wait(0.8)
	await d.cam(JunkyardLevel.GAP + Vector2(40, -60), 1.8, 1.8)
	await d.walk("player", [JunkyardLevel.GAP + Vector2(0, 10), JunkyardLevel.GAP + Vector2(0, -24)], 60.0)
	await d.say("player", "(whispering) This is so stupid.")
	await d.cam(JunkyardLevel.SHACK_DOOR + Vector2(0, 20), 1.4, 1.6)
	await d.say("guard", "(from the shack, over the radio) ...and that's the weather for Carter Falls...")
	# He steps out with his flashlight and starts his round.
	guard.visible = true
	guard.start(JunkyardLevel.ROUTE_TUTORIAL)
	m.start()
	await d.wait(1.6)
	await d.cam(d.actor("player").global_position + Vector2(0, -30), 1.6, 1.4)
	d.cam_release(1.6)
	d.camera.reset_smoothing()


func _sneak_to_truck(truck: LootSpot) -> void:
	d.interactive()
	var goal := m.add_marker(MissionMarker.Kind.GOAL, truck.global_position, "Rob's truck", 74.0)
	goal.label_range = 0.0
	truck.enabled = true
	_set_hint("Tap the ground to sneak. Stay in the dark, out of the flashlight.")
	d.release_input()
	d.get_tree().process_frame.connect(_teach)
	await truck.used
	d.get_tree().process_frame.disconnect(_teach)
	d.take_input()
	goal.queue_free()
	d.hide_hint()


## Short hints the first time something happens (he glimpses you, you step into the floodlight,
## you get close to the truck). Each shows for a few seconds, then the main hint comes back.
func _teach() -> void:
	var dt := d.get_process_delta_time()
	if _hint_left > 0.0:
		_hint_left -= dt
		if _hint_left <= 0.0:
			d.show_hint(_base_hint)
	var p := m.player_feet()
	if not said.has("seen") and guard.awareness > 0.2:
		_flash_hint("seen", "He almost saw you! The bubble over his head fills up while you're in his light.")
	elif not said.has("flood") and m.is_lit(p):
		_flash_hint("flood", "The floodlight makes you easy to spot. Stick to the shadows behind the car stacks.")
	elif not said.has("near") and p.distance_to(JunkyardLevel.EXHAUST_TRUCK) < 230.0:
		_set_hint("Tap the truck to unbolt the exhaust.")
		said["near"] = true


func _set_hint(text: String) -> void:
	_base_hint = text
	_hint_left = 0.0
	d.show_hint(text)


func _flash_hint(key: String, text: String) -> void:
	said[key] = true
	_hint_left = 4.5
	d.show_hint(text)


## The socket mini-game (the 9/16th), then the bolt hits the ground.
func _take_exhaust(truck: LootSpot) -> void:
	guard.scripted = true
	var r: Dictionary = {"ok": false}
	while not r.ok:
		r = await m.take_loot(truck, {"title": "Unbolt the exhaust", "bolts": 4, "right": "9/16",
			"force_drop": true, "difficulty": 0.2})
	d.toast("Got: Exhaust System ($%d)" % int(r.value))
	await d.say("player", "(quietly, smiling) 9/16th.")
	d.sfx("bolt_drop", 0.0, 0.0)
	m.make_noise(truck.global_position, 520.0)
	d.shake(4.0, 0.35)
	guard.look_at_point(truck.global_position)
	guard.state = NightGuard.State.SUSPICIOUS
	guard.awareness = 0.6
	await d.wait(0.6)
	await d.say("guard", "Hello? ...Somebody out there?")


## Hide in the tire pile; he walks over and his light passes over it.
func _hide_from_guard(truck: LootSpot) -> void:
	var pile := yard.pile_near(truck.global_position)
	var goal := m.add_marker(MissionMarker.Kind.GOAL, pile.global_position, "Hide!", 66.0)
	goal.label_range = 0.0
	_set_hint("Tap the tire pile to hide!")
	d.release_input()
	if not m.player_hidden():
		await m.player_hid
	d.take_input()
	goal.queue_free()
	d.hide_hint()
	await d.wait(0.5)
	# He comes around the stacks toward where the clang came from, and sweeps his light
	# right over the pile you're in.
	var look_from := pile.global_position + LOOK_FROM_PILE
	var route := m.path(guard.global_position, look_from)
	guard.look_override = false
	d.cam(pile.global_position + Vector2(60, -40), 1.8, 1.2, false)
	await d.walk("guard", Array(route), 80.0)
	var at_pile := (pile.global_position - guard.global_position).angle()
	guard.look_override = true
	guard.look_angle = at_pile - 0.7
	await d.animate(guard, "look_angle", at_pile + 0.7, 2.6)
	await d.wait(0.4)
	await d.say("guard", "Stupid raccoons. I'm getting too old for this.")
	# Back to his round. Once he's gone, you can come out.
	guard.state = NightGuard.State.PATROL
	guard.reset_calm()
	await d.wait(2.4)
	d.cam_release(1.6)


func _sneak_out() -> void:
	var goal := m.add_marker(MissionMarker.Kind.GOAL, JunkyardLevel.GAP, "Way out", 70.0)
	goal.label_range = 0.0
	_set_hint("Sneak back out through the hole in the fence. Tap anywhere to leave the tire pile.")
	d.release_input()
	while m.player_feet().distance_to(JunkyardLevel.GAP) > 40.0:
		await d.get_tree().process_frame
	d.take_input()
	m.stop()
	goal.queue_free()
	d.hide_hint()
	var player := d.actor("player") as Player
	player.stop()
	d.face("player", "down")
	await d.say("player", "(back at the fence, out of breath) Never again. ...Probably.")
	GameState.set_flag("junkyard_open")
	GameState.set_flag("has_truck")
	EventBus.mission_finished.emit("ch1_s9", "done")
	await d.fade_out(0.8)
