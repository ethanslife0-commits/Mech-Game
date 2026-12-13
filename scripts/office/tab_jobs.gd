extends OfficeTab
## The job board (the corkboard): part requests from phone calls, and once they open up,
## odd jobs and after-hours jobs offered each day (see JobOffers). With the option
## "offers_only" it shows only the offers (Dante and Rob at Lucky's).

const HIGH_HEAT := 60


func _init() -> void:
	title = "Job Board"
	subtitle = "Parts people asked for, and side work. New offers every day."


func build() -> void:
	var shown := false
	if not menu.options.get("offers_only", false):
		shown = _requests() or shown
	if JobOffers.is_open("odd"):
		shown = _offers("odd", "Odd Jobs", "Favors for people who pay cash.") or shown
	if JobOffers.is_open("after_hours"):
		if GameState.heat >= HIGH_HEAT:
			note("Your heat is %d. Another night job could bring the cops around." % GameState.heat, OfficeTab.BAD)
		shown = _offers("after_hours", "After Hours", "Pays big. Draws heat.") or shown
	if not shown:
		note("Nothing on the board right now. Check back tomorrow.")


# ---------------------------------------------------------------- part requests
func _requests() -> bool:
	var ids := PartRequests.ids()
	if ids.is_empty():
		return false
	section("Part Requests", "Bring the part from a night run.")
	for id in ids:
		var r := PartRequests.info(id)
		var have := PartRequests.best_value(id)
		var lines: Array = [
			"For %s. Pays %s-%s. Cleaner parts pay more." % [PartRequests.for_whom(String(r.get("from", ""))),
				money(int(r.get("pay_min", 0))), money(int(r.get("pay_max", 0)))],
		]
		if String(r.get("extra", "")) != "":
			lines.append("They'll throw in a %s too." % r.extra)
		lines.append(["You have one." if have >= 0 else "You don't have one yet.",
			OfficeTab.GOOD if have >= 0 else OfficeTab.MUTED])
		var row := card()
		text_block(row, PartRequests.part_name(id), lines)
		var id_name := "Deliver_" + id
		if have >= 0:
			action(row, "Deliver\n+" + money(PartRequests.pay_for(id)), id_name, OfficeTab.GREEN, 190) \
				.pressed.connect(_deliver.bind(id))
		else:
			blocked(row, "Need it", id_name,
				"No %s yet. Look for one on a night run." % PartRequests.part_name(id), 190)
	return true


func _deliver(id: String) -> void:
	var part := PartRequests.part_name(id)
	var got := PartRequests.deliver(id)
	if got.is_empty():
		return
	Audio.play("success", -4.0, 0.0)
	var thanks := "%s says thanks! +%s" % [PartRequests.for_whom(String(got.from)), money(int(got.paid))]
	menu.tell("Delivered the %s." % part)
	if String(got.extra) != "":
		thanks += " Got: a %s" % String(got.extra)
	menu.toast(thanks, 3.0)
	changed("delivered:" + id)


# ---------------------------------------------------------------- daily offers
func _offers(kind: String, heading: String, about: String) -> bool:
	section(heading, about)
	var list := JobOffers.offers(kind)
	if list.is_empty():
		note("No offers today.")
		return true
	for i in list.size():
		var o: Dictionary = list[i]
		var job: Dictionary = Economy.JOBS.get(String(o.job), {})
		var heat := int(job.get("heat", 0))
		var taken: bool = o.get("taken", false)
		var lines: Array = ["From %s. Pays about %s." % [Cast.display_name(String(o.from)), money(int(job.get("fair", 0)))]]
		if heat > 0:
			lines.append(["Heat +%d" % heat, OfficeTab.BAD if kind == "after_hours" else OfficeTab.WARN])
		if not job.get("parts", {}).is_empty():
			lines.append(_parts_line(String(o.job)))
		var row := card(taken)
		text_block(row, String(job.get("name", o.job)), lines)
		var id_name := "Take_%s_%d" % [kind, i]
		if taken:
			var l := UIStyle.label("Taken", 30, OfficeTab.MUTED)
			l.name = id_name
			l.custom_minimum_size = Vector2(170, 0)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(l)
		else:
			action(row, "Take it", id_name, UIStyle.ORANGE, 170).pressed.connect(_take.bind(kind, i))
	return true


## Which parts the job uses, and whether you have them in stock.
func _parts_line(job_id: String) -> Array:
	var missing: Array[String] = []
	var need: Dictionary = Economy.JOBS[job_id].get("parts", {})
	for p in need:
		if GameState.stock_of(p) < int(need[p]):
			missing.append(String(Economy.PARTS[p].name))
	if missing.is_empty():
		return ["Parts in stock.", OfficeTab.GOOD]
	return ["Needs: " + ", ".join(missing), OfficeTab.WARN]


func _take(kind: String, i: int) -> void:
	var msg := JobOffers.accept(kind, i)
	if msg == "":
		return
	Audio.play("paper", -4.0, 0.0)
	menu.toast(msg)
	changed("took:" + kind)
