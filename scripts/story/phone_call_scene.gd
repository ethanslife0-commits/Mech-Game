class_name PhoneCallScene
extends StoryScene
## A short phone call between goals: the phone rings, you answer, the lines play.
## The lines for each call id live in scripts/story/<chapter>/calls.gd (CALLS).

var call_id: String


func _init(id: String) -> void:
	call_id = id


func play(d: Director) -> void:
	var chapter := "ch1"
	var calls: Dictionary = (load("res://scripts/story/%s/calls.gd" % chapter) as GDScript).get_script_constant_map().get("CALLS", {})
	var c: Dictionary = calls.get(call_id, {})
	if c.is_empty():
		push_warning("No phone call " + call_id)
		return
	var who: String = c.who
	await d.phone_ring(who)
	d.phone_start(who)
	for line in c.lines:
		await d.say(line[0], line[1])
	d.sfx("phone_hangup", -4.0, 0.0)
	d.phone_end()
	if c.has("then"):
		(load("res://scripts/story/%s/calls.gd" % chapter) as GDScript).call(String(c.then))
