extends SceneTree
## Headless stress run: the same systems at about 1,000 Sims. The design requires
## this profile before V2 scope is approved. Run: godot --headless --script tests/stress.gd


func _init() -> void:
	var w: LTWorld = LTWorld.new()
	var t0: int = Time.get_ticks_msec()
	w.new_town(77, {"town_blocks_x": 9, "town_blocks_y": 8, "target_households": 330, "target_population": 1000, "house_lots": 200, "apartment_lots": 22, "apartment_units": 6, "city_start_cash": LTMoney.dollars(1500000.0)})
	var gen_ms: int = Time.get_ticks_msec() - t0
	var start_pop: int = w.alive_count()
	var worst: int = 0
	var total: int = 0
	var days: int = 90
	for i in days:
		var t: int = Time.get_ticks_usec()
		w.tick_day()
		var d: int = (Time.get_ticks_usec() - t) / 1000
		worst = maxi(worst, d)
		total += d
	var a: Dictionary = w.ledger.audit()
	# a storefront takes months to build, so a 90 day run mostly shows businesses
	# founded and under construction rather than open
	var tried: int = 0
	var unfunded: int = 0
	var building: int = 0
	for b in w.businesses:
		if str(b["type"]) == "landlord":
			continue
		tried += 1
		if str(b["status"]) == "never_opened":
			unfunded += 1
		elif str(b["status"]) != "open" and str(b["status"]) != "closed":
			building += 1
	var text: String = "STRESS RUN\nGenerated %d Sims in %d households on %d lots in %d ms.\n%d days: average tick %d ms, worst tick %d ms. Population now %d. Ledger %s.\nSims who tried to start a business: %d (%d could not raise the money, %d still being built). Businesses opened %d, bankruptcies %d, petitions %d." % [start_pop, w.households.size(), w.lots.size(), gen_ms, days, total / days, worst, w.alive_count(), "balanced" if bool(a["ok"]) else "NOT BALANCED", tried, unfunded, building, w.counters["businesses_opened"], w.counters["bankruptcies"], w.counters["petitions"]]
	print(text)
	var f: FileAccess = FileAccess.open("res://reports/stress_summary.txt", FileAccess.WRITE)
	if f != null:
		f.store_string(text + "\n")
		f.close()
	quit(0 if bool(a["ok"]) else 1)
