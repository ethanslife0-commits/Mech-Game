extends StoryScene
## SCENE 18: AFTER HOURS (cutscene). The shop at midnight, the door half closed. A car with
## no plates and no headlights rolls up slowly. Dante's night shift starts.
## Lines are from the Story Dialogue tab, word for word.

const CAR_ART := "res://assets/cars/no_plates.png"


func play(d: Director) -> void:
	var dress := Ch1.dressing(d)
	d.place("player", Vector2(700, 600), "down")
	d.cam(Vector2(700, 600), 2.4)
	await d.fade_in(0.6)
	await d.phone_ring("dante")
	d.phone_start("dante")
	await d.say("dante", "You do good work in the daytime. Time you learned the night shift. Got somebody coming by. Don't ask his name.")
	d.sfx("phone_hangup", -4.0, 0.0)
	d.phone_end()
	await d.fade_out(0.6)

	# Midnight. The door's pulled half down.
	Clock.set_time(0, 5, true)
	if dress and dress.bay1_door:
		dress.bay1_door.region_enabled = false
		dress.bay1_door.visible = true
	d.place("player", Vector2(360, 700), "down")
	var car := Ch1.street_car(d, "night_car", CAR_ART, Color(0.16, 0.16, 0.2), Vector2(1600, 1052))
	d.cam(Vector2(520, 880), 2.0)
	d.ambience("loop_night", -4.0)
	await d.fade_in(0.8)
	await d.wait(0.6)
	d.sfx("car_arrive", -14.0, 0.0)
	await d.animate(car, "position", Vector2(560, 1052), 4.0)
	await d.wait(1.0)
	d.sfx("car_door", -6.0)
	d.spawn("stranger", "after_hours", Vector2(560, 1000), "up")
	await d.walk("player", [Vector2(360, 760), Vector2(420, 850)], 70.0)
	await d.walk("stranger", [Vector2(500, 900)], 60.0)
	d.face("stranger", "player")
	d.face("player", "stranger")
	await d.cam(Vector2(460, 870), 3.0, 1.0)

	await d.say("after_hours", "I hear you do... specialty work.")
	await d.say("player", "Depends what kind.")
	await d.say("after_hours", "The kind where the VIN number's a little different when I leave.")
	d.sfx("cash", -6.0, 0.0)
	await d.wait(0.6)

	GameState.set_flag("after_hours")
	d.remove("stranger")
	d.remove_prop("night_car")
	if dress:
		dress.refresh_bay1()
	d.ambience("loop_street", -6.0)
	# His car is the first after-hours job.
	var biz := Ch1.business(d)
	if biz and biz.has_method("queue_customer"):
		biz.queue_customer("vin_change", {"cast": "after_hours", "car": "no_plates", "now": true})
	await d.toast("After-hours jobs unlocked: VIN changes, plates, neon, tints, loud exhausts. They all raise heat.", 3.6)
	d.cam_release(2.0)
