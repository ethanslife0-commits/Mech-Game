class_name ShelfPanel
extends ColorRect
## What opens when you tap a shelf: the parts it shows, and a stash where you can put your
## own things (night-run parts and keepsakes) and take them back later.
## Saved in GameState.flags["shelf_store"][shelf_uid] = [{"kind": "loot"|"item", "id", "value"}].

signal closed

## Story items that must stay with the player (they get hung up in scenes).
const KEEP := ["certificate", "certificate2"]

var uid := ""
var title := "Shelf"
var parts: Array = []

var _stash_box: VBoxContainer
var _mine_box: VBoxContainer
var _stock_label: Label


static func store(shelf_uid: String) -> Array:
	if not GameState.flags.has("shelf_store") or not GameState.flags["shelf_store"] is Dictionary:
		GameState.flags["shelf_store"] = {}
	var all: Dictionary = GameState.flags["shelf_store"]
	if not all.has(shelf_uid) or not all[shelf_uid] is Array:
		all[shelf_uid] = []
	return all[shelf_uid]


static func part_name(id: String) -> String:
	if Economy.PARTS.has(id):
		return String(Economy.PARTS[id].name)
	return id.replace("_", " ").capitalize()


func _ready() -> void:
	color = Color(0, 0, 0, 0.6)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIStyle.theme()
	GameState.lock_input("shelf")
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	var box := UIStyle.box(UIStyle.PANEL, 26, 4, 0)
	box.content_margin_left = 30
	box.content_margin_right = 30
	box.content_margin_top = 22
	box.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", box)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	col.custom_minimum_size = Vector2(760, 0)
	panel.add_child(col)
	var head := UIStyle.label(title, 44, UIStyle.ORANGE)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(head)
	_stock_label = UIStyle.label("", 24)
	_stock_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_stock_label)
	col.add_child(UIStyle.label("On the shelf (tap to take back)", 26, UIStyle.ORANGE))
	_stash_box = VBoxContainer.new()
	_stash_box.add_theme_constant_override("separation", 6)
	col.add_child(_stash_box)
	col.add_child(UIStyle.label("You're carrying (tap to put on the shelf)", 26, UIStyle.ORANGE))
	_mine_box = VBoxContainer.new()
	_mine_box.add_theme_constant_override("separation", 6)
	col.add_child(_mine_box)
	var done := UIStyle.button("Close", UIStyle.ORANGE, 34)
	done.custom_minimum_size = Vector2(260, UIStyle.TAP)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.pressed.connect(_close)
	col.add_child(done)
	_refresh()


func _exit_tree() -> void:
	GameState.unlock_input("shelf")


func _close() -> void:
	closed.emit()
	queue_free()


func _label_of(e: Dictionary) -> String:
	var n := part_name(String(e.id))
	if String(e.kind) == "loot":
		return "%s (worth $%d)" % [n, int(e.value)]
	return n


func _refresh() -> void:
	var lines: Array[String] = []
	for p in parts:
		var n := GameState.stock_of(String(p))
		if n > 0:
			lines.append("%s x%d" % [part_name(String(p)), n])
	_stock_label.text = "Stocked here: " + (", ".join(lines) if not lines.is_empty() else "nothing yet. Buy parts at the office desk.")
	for c in _stash_box.get_children():
		c.queue_free()
	for c in _mine_box.get_children():
		c.queue_free()
	var stash := store(uid)
	if stash.is_empty():
		_stash_box.add_child(UIStyle.label("Empty.", 24, UIStyle.GREY))
	for i in stash.size():
		var e: Dictionary = stash[i]
		var b := UIStyle.button(_label_of(e), UIStyle.CREAM, 26)
		b.custom_minimum_size = Vector2(0, 64)
		b.pressed.connect(_take_back.bind(i))
		_stash_box.add_child(b)
	var any := false
	for i in GameState.loot.size():
		var l: Dictionary = GameState.loot[i]
		var b := UIStyle.button(_label_of({"kind": "loot", "id": l.id, "value": l.value}), UIStyle.ORANGE, 26)
		b.custom_minimum_size = Vector2(0, 64)
		b.pressed.connect(_put_loot.bind(i))
		_mine_box.add_child(b)
		any = true
	for id in GameState.items:
		if id in KEEP:
			continue
		var b := UIStyle.button("%s x%d" % [part_name(String(id)), int(GameState.items[id])], UIStyle.ORANGE, 26)
		b.custom_minimum_size = Vector2(0, 64)
		b.pressed.connect(_put_item.bind(String(id)))
		_mine_box.add_child(b)
		any = true
	if not any:
		_mine_box.add_child(UIStyle.label("Nothing to put away.", 24, UIStyle.GREY))


func _put_loot(i: int) -> void:
	if i >= GameState.loot.size():
		return
	var l: Dictionary = GameState.loot[i]
	GameState.loot.remove_at(i)
	store(uid).append({"kind": "loot", "id": String(l.id), "value": int(l.value)})
	_refresh()


func _put_item(id: String) -> void:
	if not GameState.has_item(id):
		return
	GameState.remove_item(id)
	store(uid).append({"kind": "item", "id": id, "value": 0})
	_refresh()


func _take_back(i: int) -> void:
	var stash := store(uid)
	if i >= stash.size():
		return
	var e: Dictionary = stash[i]
	stash.remove_at(i)
	if String(e.kind) == "loot":
		GameState.add_loot(String(e.id), int(e.value))
	else:
		GameState.add_item(String(e.id))
	_refresh()
