class_name Luckys
extends Node2D
## Lucky's Pit Stop, the night hangout (scenes/levels/luckys.tscn). Builds the props,
## lights and the crowd: night-shift mechanics, street racers and tow drivers hanging
## out, plus the parts guy on his tarp, and Rob and Dante some nights.
## Tap people to hear rumors, buy used parts or sell loot (parts guy, full price), or take
## odd jobs from Dante and Rob (the same offers as the office job board).
## The first visit fires Story.event("first_visit:luckys") (Scene 16).

## The night tint (CanvasModulate in the scene). Keep in sync with the scene file.
const NIGHT := Color(0.3, 0.34, 0.55)
const CROWD_SIZE := 11
const CROWD_KINDS := ["mechanic", "mechanic", "racer", "racer", "racer", "tow", "tow"]

var props: LuckysProps
var crowd: Array[CrowdNPC] = []
var dealer: CrowdNPC
var rng := RandomNumberGenerator.new()
var _talk: TalkCard


## Multiply something by this and it shows its own colors under the night tint (lit things).
static func unlit() -> Color:
	return Color(1.0 / NIGHT.r, 1.0 / NIGHT.g, 1.0 / NIGHT.b)


func _ready() -> void:
	rng.seed = hash("luckys:%d" % GameState.day)
	var player := $Actors/Player as Node2D
	if GameState.player_position == null:
		player.global_position = ($Start as Node2D).global_position
	var actors := $Actors as Node2D
	props = LuckysProps.new(actors, $WalkArea as WalkArea)
	props.build()
	props.jukebox.used.connect(_on_jukebox)
	add_child(LuckysLights.new(actors))
	_spawn_people.call_deferred()
	_after_game_ready.call_deferred()


## Once the game screen around this level is set up (it has the director and UI).
func _after_game_ready() -> void:
	Story.event("first_visit:luckys")
	Clock.day_started.connect(func(_d: int) -> void: _settle_wages())
	_settle_wages()


func _settle_wages() -> void:
	var notes := Payroll.settle()
	var d := _director()
	if d and not notes.is_empty():
		d.toast(" ".join(notes), 3.5)


# ================================================================ people
func _spawn_people() -> void:
	var walk := $WalkArea as WalkArea
	if not walk.is_walk_ready:
		await walk.became_ready
	dealer = _person("dealer", "Parts Guy", "Used parts, no receipts", _dealer_look())
	dealer.stays = true
	dealer.position = LuckysProps.DEALER_AT
	dealer.talk_spot = LuckysProps.DEALER_TALK
	for i in CROWD_SIZE:
		var kind: String = CROWD_KINDS[rng.randi_range(0, CROWD_KINDS.size() - 1)]
		var name_pick: String = CrowdPeople.NAMES[rng.randi_range(0, CrowdPeople.NAMES.size() - 1)]
		var npc := _person(kind, name_pick, CrowdPeople.role_of(kind), CrowdPeople.look(kind, rng))
		var spot := props.spots.claim(npc, rng)
		if spot == -1:
			npc.queue_free()
			continue
		npc.place_at_spot(spot)
		crowd.append(npc)
	dealer.rig.face_direction(Vector2.DOWN)
	# Rob and Dante show up some nights once you know them (not on the first visit:
	# Scene 16 brings them in itself).
	if GameState.has_flag("heat_on") and GameState.has_flag("seen:first_visit:luckys"):
		if rng.randf() < 0.6:
			_regular("rob")
		if rng.randf() < 0.5:
			_regular("dante")


func _person(kind: String, who: String, role: String, look: CharacterAppearance) -> CrowdNPC:
	var npc := CrowdNPC.new()
	npc.kind = kind
	npc.person_name = who
	npc.role = role
	npc.look = look
	npc.spots = props.spots
	npc.rng.seed = rng.randi()
	npc.name = "Person_" + who.replace(" ", "_")
	npc.talk_requested.connect(_on_talk)
	$Actors.add_child(npc)
	return npc


func _regular(cast_id: String) -> void:
	var npc := _person(cast_id, Cast.display_name(cast_id), "", Cast.look(cast_id))
	var spot := props.spots.claim(npc, rng)
	if spot == -1:
		npc.queue_free()
		return
	npc.place_at_spot(spot)
	npc.stays = true
	crowd.append(npc)


func _dealer_look() -> CharacterAppearance:
	var a := CharacterAppearance.new()
	a.parts = {"head": "long", "eyes": "narrow", "brows": "straight", "nose": "hooked", "mouth": "smirk",
		"facial_hair": "stubble", "hair": "slick", "hat": "beanie", "top": "puffer", "bottom": "cargo",
		"shoes": "boots", "gloves": "fingerless"}
	var colors := {"skin": "d29a5c", "hair": "2b1d14", "facial_hair": "2b1d14", "hat": "34383f",
		"top": "3d5a2a", "top2": "222226", "bottom": "4a4a4e", "shoes": "5a3d2b", "gloves": "222226"}
	for k in colors:
		a.colors[k] = Color(colors[k])
	return a


# ================================================================ talking
func _on_talk(npc: CrowdNPC) -> void:
	var line := ""
	var choices: Array = []
	match npc.kind:
		"dealer":
			line = Rumors.DEALER[rng.randi_range(0, Rumors.DEALER.size() - 1)]
			choices = [["See his stuff", _open_dealer]]
		"rob", "dante":
			var lines: Array = Rumors.ROB if npc.kind == "rob" else Rumors.DANTE
			line = lines[rng.randi_range(0, lines.size() - 1)]
			Audio.speak(npc.kind, line)
			if JobOffers.is_open("odd") or JobOffers.is_open("after_hours"):
				choices = [["Any work?", _open_offers.bind(npc.kind)]]
		_:
			line = Rumors.next_rumor()
			Audio.play("blip", -8.0, 0.1)
	_talk = TalkCard.new(npc.look, npc.person_name, npc.role, line, choices)
	_talk.closed.connect(func() -> void:
		Audio.stop_speaking()
		npc.release_talk())
	_add_ui(_talk)


func _open_dealer() -> void:
	_open_menu(OfficeMenu.new("Parts Guy", ["dealer", "sell"], {"sell_rate": 1.0, "buyer": "The parts guy"}))


func _open_offers(who: String) -> void:
	_open_menu(OfficeMenu.new("%s's Work" % Cast.display_name(who), ["jobs"], {"offers_only": true}))


func _open_menu(m: OfficeMenu) -> void:
	m.director = _director()
	var ui := get_parent().get("ui") as CanvasLayer if get_parent() else null
	if ui:
		OfficeMenu.attach(ui, m, get_parent().get("hud") as Control)
	else:
		add_child(m)


func _on_jukebox(_by: Node) -> void:
	Audio.play("blip", -4.0, 0.0)
	var d := _director()
	if d:
		d.toast("The jukebox only knows one song. Nobody's complaining.")
	for npc in crowd:
		if npc.global_position.distance_to(props.jukebox.global_position) < 260.0:
			npc.say("Turn it up!")


# ================================================================ game screen
func _director() -> Director:
	return get_parent().get("director") as Director if get_parent() else null


func _add_ui(c: Control) -> void:
	var ui := get_parent().get("ui") as CanvasLayer if get_parent() else null
	if ui:
		OfficeMenu.attach(ui, c)
	else:
		add_child(c)
