extends StoryScene
## After SCENE 15 (first time a guard spots you): the next morning a police cruiser rolls slowly
## past the shop, then Dante calls. Lines word for word.

const POLICE := "res://assets/cars/police_cruiser.png"


func play(d: Director) -> void:
	var me := d.actor("player")
	var cruiser := Ch1.street_car(d, "cruiser", POLICE, Color(0.9, 0.92, 1.0), Vector2(1700, 1052))
	d.sfx("police_pass", -2.0, 0.0)
	var look_at := Vector2(me.global_position.x, 980) if me else Vector2(700, 980)
	await d.cam(look_at, 1.8, 1.0)
	await d.animate(cruiser, "position", Vector2(look_at.x, 1052), 3.0)
	await d.wait(1.2)
	await d.animate(cruiser, "position", Vector2(-300, 1052), 3.0)
	d.remove_prop("cruiser")
	await d.phone_ring("dante")
	d.phone_start("dante")
	await d.say("dante", "Heard you got spotted. That's heat. Lay low a few days. Do clean work. Let it cool off.")
	d.sfx("phone_hangup", -4.0, 0.0)
	d.phone_end()
	d.cam_release(2.0)
