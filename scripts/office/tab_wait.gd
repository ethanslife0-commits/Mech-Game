extends OfficeTab
## Sit at the desk and let time pass, so you don't have to wait a whole day for the
## junkyard (or for a car in the bay to finish). Skips whole hours.

const CHOICES := [["Wait 1 hour", 1], ["Wait 3 hours", 3], ["Wait 6 hours", 6]]


func _init() -> void:
	title = "Wait"
	subtitle = "Sit back and let the clock run."


func build() -> void:
	if not Story.free_play():
		note("Not now. There's something you need to deal with first.")
		return
	var row := card()
	text_block(row, "Day %d, %s" % [GameState.day, Clock.time_text()],
		["Cars in the bays keep working while you wait. Customers still come in."])
	for c in CHOICES:
		var b := action(row, String(c[0]), "Wait_%d" % int(c[1]), OfficeTab.GREEN, 200)
		b.pressed.connect(_wait.bind(int(c[1])))


func _wait(hours: int) -> void:
	Clock.skip_minutes(hours * 60)
	Audio.play("ui_tap", -4.0, 0.0)
	menu.toast("%d hour%s later. It's %s." % [hours, "" if hours == 1 else "s", Clock.time_text()])
	changed("waited:%d" % hours)
