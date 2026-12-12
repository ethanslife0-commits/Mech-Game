extends StoryScene
## SCENE 7: CLEAN-UP (tutorial, gameplay). Tap the floor to walk, tap junk to pick it up.
## Trash goes in the dumpster and old tires on the tire stack, out in the lot's back corner.
## You can carry 3 things at a time. Cobwebs get swept on the spot. Digging out Reggie's
## workbench gives the first tool set. Rob hangs around the doorway commenting.
## Rob's lines are from the Story Dialogue tab, word for word.
## Goal: clear the shop (progress bar). Then Scene 8 unlocks.

signal _cleared

const CARRY_MAX := 3

var d: Director
var dress: ShopDressing
var player: Player
var carried: Array[String] = []
var said: Dictionary = {}
var total := 0

var _panel: PanelContainer
var _bar: ProgressBar
var _count: Label
var _hands: Label
var _carry_icons: Node2D


func play(director: Director) -> void:
	d = director
	dress = Ch1.dressing(d)
	player = d.actor("player") as Player
	Ch1.park_rob_car(d)
	Ch1.reggie_in_chair(d)
	var rob := d.spawn("rob", "rob", Vector2(462, 716), "up")
	if not GameState.has_flag("ch1_cleanup_started"):
		GameState.set_flag("ch1_cleanup_started")
		d.place("player", Vector2(780, 560), "down")
	d.set_skippable(false)
	d.cam_release(2.0)
	d.camera.reset_smoothing()

	total = dress.junk.size() + 1
	for j in dress.junk_left():
		j.enabled = true
	dress.workbench.enabled = not dress.workbench.is_clear()
	dress.dumpster.enabled = true
	dress.tire_stack.enabled = true
	_build_hud()
	_carry_icons = Node2D.new()
	_carry_icons.name = "Carrying"
	player.add_child(_carry_icons)
	_refresh()

	EventBus.interacted.connect(_on_interacted)
	d.get_tree().process_frame.connect(_tick)
	d.release_input()
	d.show_hint("Clean up the shop! Tap trash and old tires to pick them up.")
	d.bark("rob", "Tap where you wanna go. You walk there. Technology.")

	if not _is_done():
		await _cleared

	EventBus.interacted.disconnect(_on_interacted)
	d.get_tree().process_frame.disconnect(_tick)
	d.take_input()
	d.hide_hint()
	_carry_icons.queue_free()
	dress.dumpster.enabled = false
	dress.tire_stack.enabled = false
	_panel.queue_free()
	GameState.set_flag("ch1_shop_clean")
	d.face("rob", "player")
	rob.rig.set_facing(CharacterRig.Facing.DOWN)
	d.sfx("cleanup_done", -2.0, 0.0)
	await d.toast("The shop is clean!")
	await d.wait(1.2)
	# The day goes by; Scene 8 picks up at dusk.
	d.remove("rob")
	await d.fade_out(0.8)


# ================================================================ taps
func _on_interacted(obj: Node, _by: Node) -> void:
	if obj is Junk:
		_on_junk(obj as Junk)
	elif obj is Dropoff:
		_on_dropoff(obj as Dropoff)
	elif obj == dress.workbench:
		if dress.workbench.dig():
			d.bark("rob", "Reggie's old bench. He's had that thing longer than he's had teeth.")
			GameState.add_item("tool_set_basic")
			d.toast("Got: Reggie's old tool set")
			_progress_changed()
	_refresh()


func _on_junk(j: Junk) -> void:
	if j.kind == "cobweb":
		j.take()
		_progress_changed()
		return
	if carried.size() >= CARRY_MAX:
		d.toast("Your hands are full! Dump it first.")
		_update_hint()
		return
	carried.append(j.kind)
	j.take()
	if j.kind == "tire" and not said.has("tire"):
		said["tire"] = true
		d.bark("rob", "That tire's been there since 2009. Throw it out. No, wait, sell it. No, throw it out.")
	_progress_changed()


func _on_dropoff(drop: Dropoff) -> void:
	var kept: Array[String] = []
	var dropped := 0
	for k in carried:
		if k in drop.accepts:
			dropped += 1
		else:
			kept.append(k)
	carried = kept
	if dropped > 0:
		drop.bump()
	elif not carried.is_empty():
		d.toast("Tires go on the tire stack." if drop.accepts.has("trash") else "Trash goes in the dumpster.")
	_progress_changed()


func _progress_changed() -> void:
	_refresh()
	var done := _done_count()
	if done >= int(total * 0.75) and not said.has("business"):
		said["business"] = true
		d.bark("rob", "Look at that. It's starting to look like a business. A bad one. But a business.")
	if _is_done():
		_cleared.emit()


func _done_count() -> int:
	var n := total - dress.junk_left().size() - 1
	if dress.workbench.is_clear():
		n += 1
	return n


func _is_done() -> bool:
	return dress.junk_left().is_empty() and dress.workbench.is_clear() and carried.is_empty()


## "Careful in that corner" when you get near the dark back-left corner of the garage.
func _tick() -> void:
	if said.has("corner") or not is_instance_valid(player):
		return
	if player.global_position.distance_to(Vector2(245, 245)) < 70.0:
		said["corner"] = true
		d.bark("rob", "Careful in that corner. Something lives there.")


# ================================================================ HUD
func _build_hud() -> void:
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", UIStyle.box(Color(0.08, 0.1, 0.17, 0.9), 18, 4, 0))
	_panel.position = Vector2(24, 24)
	d.ui_root().add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_panel.add_child(col)
	var title := UIStyle.label("Clean up the shop", 26, UIStyle.ORANGE)
	col.add_child(title)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(300, 26)
	_bar.show_percentage = false
	var bg := UIStyle.box(Color(1, 1, 1, 0.15), 10, 3, 0)
	var fill := UIStyle.box(Color("2ecc71"), 10, 3, 0)
	bg.content_margin_top = 0
	bg.content_margin_bottom = 0
	fill.content_margin_top = 0
	fill.content_margin_bottom = 0
	_bar.add_theme_stylebox_override("background", bg)
	_bar.add_theme_stylebox_override("fill", fill)
	col.add_child(_bar)
	_count = UIStyle.label("", 22)
	col.add_child(_count)
	_hands = UIStyle.label("", 22)
	col.add_child(_hands)


func _refresh() -> void:
	var done := _done_count()
	_bar.max_value = total
	_bar.value = done
	_count.text = "%d / %d cleaned" % [done, total]
	_hands.text = "Carrying: %d / %d" % [carried.size(), CARRY_MAX]
	_hands.add_theme_color_override("font_color", Color("ff8a7a") if carried.size() >= CARRY_MAX else UIStyle.CREAM)
	# what you're carrying, stacked over your head
	for c in _carry_icons.get_children():
		c.queue_free()
	for i in carried.size():
		var s := Sprite2D.new()
		s.texture = load("res://assets/props/%s.png" % ("tire_old" if carried[i] == "tire" else "trash_bag_black"))
		s.scale = Vector2(0.55, 0.55)
		s.position = Vector2(-10 + i * 10, -70 - i * 6)
		_carry_icons.add_child(s)
	_update_hint()


func _update_hint() -> void:
	if carried.size() >= CARRY_MAX:
		d.show_hint("Hands full! Trash goes in the dumpster, tires on the tire stack (back corner of the lot).")
	elif dress.junk_left().is_empty() and not dress.workbench.is_clear():
		d.show_hint("Dig out Reggie's old workbench (back wall of the garage).")
	elif dress.junk_left().is_empty() and not carried.is_empty():
		d.show_hint("Take the last of it to the dumpster and the tire stack.")
	else:
		d.show_hint("Clean up the shop! Tap trash and old tires to pick them up.")
