extends SceneTree

var fails: int = 0
## Drives the real game scene headless: plays two months, opens every tab and every
## kind of inspector, uses the new mayor actions, and fails on any script error.
## Run: godot --headless --script tests/ui_smoke.gd

func _init() -> void:
	var main: Node = load("res://town/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	for card in main.hud.root.get_children():
		if card is PanelContainer and card != main.hud.top_bar and card != main.hud.left and card != main.hud.rail and card != main.hud.right and card != main.hud.notice and card != main.hud.tool_bar and card != main.hud.steps_card and card != main.hud.feed_card and card != main.hud.bot_bar and card != main.hud.follow_bar:
			card.queue_free()
	main.new_town(20261120, {"start": "founder", "elections": true, "real_calendar": true})
	await process_frame
	var n: Callable = func(i, j): return LTGeography.node_id(main.world, i, j)
	print("road: ", main.act({"kind": "plan_road", "a": n.call(70, 60), "b": n.call(70, 54)})["message"])
	print("plot: ", main.act({"kind": "plot_lots", "x0": 707.5, "z0": 552.0, "x1": 787.5, "z1": 592.0, "zone": "residential", "width": 20.0})["message"])
	main.act({"kind": "define_project", "ptype": "mayor_house", "target": 0})
	# the road tool: a quick drag moves the map, a hold then drag draws a road
	var vw: Node = main.view
	main.hud._set_tool("road")
	var mid: Vector2 = Vector2(main.get_viewport().get_visible_rect().size) * Vector2(0.62, 0.5)
	var ev: Callable = func(kind: String, pos: Vector2, rel: Vector2 = Vector2.ZERO) -> void:
		if kind == "move":
			var m := InputEventMouseMotion.new()
			m.position = pos
			m.relative = rel
			m.button_mask = MOUSE_BUTTON_MASK_LEFT
			vw._unhandled_input(m)
		else:
			var b := InputEventMouseButton.new()
			b.button_index = MOUSE_BUTTON_LEFT
			b.pressed = kind == "down"
			b.position = pos
			vw._unhandled_input(b)
	var streets0: int = main.world.streets.size()
	var cam0: Vector3 = vw.g_target
	ev.call("down", mid)
	for k in 6:
		ev.call("move", mid + Vector2(20.0 * (k + 1), 0), Vector2(20, 0))
	ev.call("up", mid + Vector2(120, 0))
	var panned: bool = vw.g_target.distance_to(cam0) > 1.0 and main.world.streets.size() == streets0
	ev.call("down", mid)
	await create_timer(0.45).timeout
	await process_frame
	var started: bool = vw._tool_drag_on
	for k in 6:
		ev.call("move", mid + Vector2(0, 25.0 * (k + 1)), Vector2(0, 25))
	ev.call("up", mid + Vector2(0, 150))
	var road_drawn: bool = main.world.streets.size() > streets0
	# one finger holds and starts a road, then a second finger lands: the map moves and no road is left
	var streets1: int = main.world.streets.size()
	var touch: Callable = func(i: int, pos: Vector2, down: bool) -> void:
		var t := InputEventScreenTouch.new()
		t.index = i
		t.position = pos
		t.pressed = down
		vw._unhandled_input(t)
	var drag2: Callable = func(i: int, pos: Vector2, rel: Vector2) -> void:
		var d := InputEventScreenDrag.new()
		d.index = i
		d.position = pos
		d.relative = rel
		vw._unhandled_input(d)
	touch.call(0, mid, true)
	ev.call("down", mid)
	await create_timer(0.45).timeout
	await process_frame
	var two_started: bool = vw._tool_drag_on
	ev.call("move", mid + Vector2(0, 30), Vector2(0, 30))
	var p1: Vector2 = mid + Vector2(150, 0)
	touch.call(1, p1, true)
	var cam1: Vector3 = vw.g_target
	for k in 6:
		drag2.call(0, mid + Vector2(0, 30 + 20 * (k + 1)), Vector2(0, 20))
		drag2.call(1, p1 + Vector2(0, 20 * (k + 1)), Vector2(0, 20))
		ev.call("move", mid + Vector2(0, 30 + 20 * (k + 1)), Vector2(0, 20))
	touch.call(1, p1 + Vector2(0, 120), false)
	ev.call("up", mid + Vector2(0, 150))
	touch.call(0, mid + Vector2(0, 150), false)
	var two_ok: bool = two_started and vw.g_target.distance_to(cam1) > 1.0 and main.world.streets.size() == streets1 and not vw._tool_drag_on
	print("road tool: two fingers pan %s and leave no road (%d -> %d streets)" % [str(two_ok), streets1, main.world.streets.size()])
	if not two_ok:
		fails += 1
		push_error("road tool: a second finger must cancel drawing and move the map")
	main.hud._set_tool("look")
	print("road tool: quick drag pans %s, hold then drag draws %s (hold started %s; %s)" % [str(panned), str(road_drawn), str(started), main.hud.toast.text])
	if not (panned and road_drawn):
		fails += 1
		push_error("road tool: a quick drag must move the map and a hold then drag must draw")
	for t in ["road", "plot", "unplot", "look"]:
		main.hud._set_tool(t)
		main.view._ta = Vector3(700.0, 0, 560.0)
		main.view._tb = Vector3(790.0, 0, 590.0)
		main.view._show_preview()
	main.hud.inspect("lot", 0)
	main.hud.inspect("road", 1)
	main.hud.inspect("proj", 0)
	print("contract: ", main.act({"kind": "edit_project", "project_id": 0, "changes": {"surface": "concrete", "sidewalks": true, "lights": true, "deadline": 90, "penalty": true}})["message"])
	main.hud.inspect("road", 1)
	print("go live: ", main.act({"kind": "go_live", "project_id": 0})["message"])
	print("go live house: ", main.act({"kind": "go_live", "project_id": 1})["message"])
	main.hud.inspect("road", 1)
	main.hud.inspect("road", 0)
	# undo: a drawn road comes back off the map the same day
	var streets_before: int = main.world.streets.size()
	var roads_before: int = main.world.projects.size()
	main.act({"kind": "plan_road", "a": n.call(30, 60), "b": n.call(30, 50)})
	var drew: bool = main.world.streets.size() == streets_before + 1
	print("undo: ", main.undo(), " drew ", drew, " back to ", main.world.streets.size() == streets_before and main.world.projects.size() == roads_before)
	if not drew or main.world.streets.size() != streets_before:
		fails += 1
		push_error("undo did not restore the town")
	main.autosave()
	var aw: LTWorld = LTWorld.new()
	print("autosave: ", aw.load_from_file(main.AUTOSAVE_PATH) == OK and aw.day == main.world.day)
	for k in main.view.OVERLAYS:
		main.view.set_overlay(k)
	main.view.set_overlay("")
	main.hud.show_profile()
	print("profile: ", main.act({"kind": "set_profile", "name": "Jordan Reyes", "pronouns": "she", "age": 45, "hometown": "Mitchell", "color": "green", "town_name": "Prairie Rose"})["message"], " | ", main.world.player["name"], ", ", main.world.player_age(), ", ", main.world.player_pronoun("subject"), ", ", main.world.city["name"])
	main.hud._tab_mayor()
	main.view.refresh_all()
	print("lots: ", main.act({"kind": "edit_lots", "lots": [2, 3], "changes": {"price_pct": 75, "hold": false}})["message"])
	main.hud.inspect("lot", 2)
	main.view.select_road(1)
	main.view.focus_street(1)
	print("street level sound: ", main.view.street_level(), " at distance ", main.view.dist)
	print("unplot: ", main.act({"kind": "unplot", "lot": 1})["message"])
	main.view.focus_lot(0)
	for i in 30:
		main._advance(1)
	main.view.animate(0.5, 12.0, false)
	print("match: ", main.match_real_time())
	main.set_speed(0)
	main.new_town(20261120)
	await process_frame
	main.world.city["laws"]["bank_charter"] = 1.0
	main.act({"kind": "annex"})
	main.view.rebuild()
	main.act({"kind": "set_law", "law": "bus_service", "value": 1})
	main.act({"kind": "issue_bond", "amount": 10000000})
	main.act({"kind": "elections", "on": true})
	for i in 60:
		main._advance(1)
	main.view.animate(0.016, 8.0, true)
	main.view.animate(0.016, 17.5, true)
	var hud: Node = main.hud
	for t in hud.TABS.size():
		hud.tabs.current_tab = t
		hud.refresh_tab()
		await process_frame
	var w: LTWorld = main.world
	var shown: int = 0
	for c in w.citizens.slice(0, 40):
		hud.inspect("sim", int(c["id"]))
		shown += 1
	for b in w.businesses:
		hud.inspect("biz", int(b["id"]))
	for l in w.lots:
		hud.inspect("lot", int(l["id"]))
	for p in w.petitions:
		hud.inspect("pet", int(p["id"]))
	for p in w.projects:
		hud.inspect("proj", int(p["id"]))
	for d in w.debts.slice(0, 30):
		hud.inspect("debt", int(d["id"]))
	# the 3D view shows the free time a Sim chose, not a dice roll
	var vc: Dictionary = {}
	var vlot: int = -1
	for c in w.citizens:
		if w.is_present(c) and w.age_years(c) >= 25 and int(w.hh(int(c["household"]))["lot"]) >= 0:
			vc = c.duplicate(true)
			break
	for l in w.lots:
		if str(l["use"]) == "house" and int(l["id"]) != int(w.hh(int(vc["household"]))["lot"]):
			vlot = int(l["id"])
			break
	var free_seen: String = ""
	if not vc.is_empty() and vlot >= 0:
		vc["retired"] = true
		vc["sick_days"] = 0
		vc["free"] = {"day": w.day, "do": "visit", "with": -1, "lot": vlot, "place": "Earl Test", "spot": "", "why": "Feeling lonely, going to see Earl this afternoon."}
		free_seen = str(main.view.sim_plan(vc, 16.6).get("doing", ""))
	print("free time in view: ", free_seen)
	if not (free_seen.contains("Earl Test")):
		fails += 1
		push_error("the 3D view did not show the Sim's free time choice")
	main.focus_sim(0)
	main.focus_lot(w.lots.size() - 1)
	hud.show_interrupt(w.chronicle.slice(maxi(0, w.chronicle.size() - 3)))
	# Live a life: trouble at home stops Turbo even with events skipped (the Jamie case:
	# out of work, $1,666 cash, $786 rent), and Pause stops within a day
	var lw: LTWorld = null
	var jamie: Dictionary = {}
	# a renter living alone, 22 to 40, who owns nothing: the town mix decides who
	# lives where, so look through a few towns for one
	for sd in [20261220, 20261221, 20261222, 20261223, 20261224, 20261225]:
		lw = LTWorld.new()
		lw.new_town(sd, {}, {"start": "classic", "autonomous": true, "life": {"cid": -1, "cards": [], "lives": []}, "real_calendar": false})
		lw.run_days(20)
		for c in lw.citizens:
			var hh0: Dictionary = lw.hh(int(c["household"])) if int(c["household"]) >= 0 else {}
			if lw.is_present(c) and lw.age_years(c) >= 22 and lw.age_years(c) <= 40 and not hh0.is_empty() and str(hh0["tenure"]) == "rent" and lw.household_members(hh0).size() == 1 and c["owns"].is_empty():
				jamie = c
				break
		if not jamie.is_empty():
			break
	var jh: Dictionary = lw.hh(int(jamie["household"]))
	LTLife.start(lw, jamie)
	LTEconomy.leave_job(lw, jamie, "the shop cut hours")
	# out of work long enough that the 26 weeks of state benefits have run out
	jamie["days_unemployed"] = 200
	# and no family or close friend in town to call on (the Jamie case)
	for k in jamie["rel"].keys():
		var o: Dictionary = lw.cit(int(k))
		jamie["rel"].erase(k)
		if not o.is_empty():
			o["rel"].erase(int(jamie["id"]))
	LTLife.L(lw)["searching"] = false
	lw.ledger.pay(lw.acct_p(jamie), "outside", maxi(0, lw.cash(jamie) - LTMoney.dollars(1666.0)), "test")
	lw.ledger.pay("outside", lw.acct_p(jamie), maxi(0, LTMoney.dollars(1666.0) - lw.cash(jamie)), "test")
	jh["rent"] = LTMoney.dollars(786.0)
	jh["rent_late"] = 0
	LTLife.L(lw)["cards"].clear()
	lw.mode["stop_level"] = 0
	lw.mode["turbo_asked"] = true
	main.adopt_world(lw)
	main.set_speed(5)
	var halted_kind: String = ""
	var late_at_halt: int = -1
	for f in 4000:
		main._accum = 9.0
		await process_frame
		if main.speed == 0:
			var cards: Array = LTLife.L(lw)["cards"]
			var k: String = str(cards[-1]["kind"]) if not cards.is_empty() else "none"
			for cd0 in cards:
				if str(cd0["kind"]) == "d_rent":
					k = "d_rent"
			if k == "d_rent" or int(jh["rent_late"]) >= 1:
				halted_kind = k
				late_at_halt = int(jh["rent_late"])
				var ks: Array = []
				for cd in cards:
					ks.append(str(cd["kind"]))
				print("cards at halt: ", ks)
				break
			# earlier trouble (the pantry, the power bill): take the last choice and go on
			if not cards.is_empty():
				LTLife.resolve(lw, int(cards[-1]["id"]), str(cards[-1]["options"][-1][0]))
			main.set_speed(5)
	var jamie_ok: bool = halted_kind == "d_rent" and late_at_halt == 1
	print("life turbo stop: halted on %s with %d month(s) late on day %d" % [halted_kind, late_at_halt, lw.day])
	if not jamie_ok:
		fails += 1
		push_error("Turbo did not halt at the first missed rent in Live a life")
	main.set_speed(5)
	main._accum = 9.0
	await process_frame
	main.set_speed(0)
	var d0: int = lw.day
	for f in 5:
		main._accum = 9.0
		await process_frame
	print("pause in turbo: %d days ran after Pause" % (lw.day - d0))
	if lw.day != d0:
		fails += 1
		push_error("Pause during Turbo let days keep running")
	# the player's own apartment building: the designer opens with the building, the price and the bank
	var me_c: Dictionary = LTLife.me(main.world)
	if not me_c.is_empty():
		var alot: Dictionary = {}
		for x in main.world.lots:
			if str(x["use"]) == "empty" and ["residential", "mixed"].has(str(x["zone"])):
				alot = x
				break
		if not alot.is_empty():
			var was: Array = [alot["owner_kind"], alot["owner_id"]]
			alot["owner_kind"] = "sim"
			alot["owner_id"] = int(me_c["id"])
			main.hud._apt_designer(int(alot["id"]), 0)
			await process_frame
			main.hud._apt_designer(int(alot["id"]), 40)
			await process_frame
			var pv: Dictionary = LTApartments.player_preview(main.world, me_c, int(alot["id"]), 40)
			print("apartment designer: %s; bank: %s" % [LTApartments.text(pv["spec"]) if bool(pv["ok"]) else str(pv["message"]), ("yes" if bool(pv["finance"]["ok"]) else str(pv["finance"]["why"])) if bool(pv["ok"]) else "-"])
			main.hud._life_close_shell()
			alot["owner_kind"] = was[0]
			alot["owner_id"] = was[1]
	# the phone layout: sections along the bottom, one panel at a time, one speed key
	main.settings["layout"] = "phone"
	await process_frame
	await process_frame
	var ph: Node = main.hud
	ph._show_tab("City")
	await process_frame
	var one_a: bool = ph.left.visible and not ph.right.visible
	ph.inspect("sim", int(main.world.citizens[0]["id"]))
	await process_frame
	var one_b: bool = ph.right.visible and not ph.left.visible
	ph.build_btn.emit_signal("pressed")
	await process_frame
	var tools_ok: bool = ph.tool_bar.visible
	var phone_ok: bool = ph.phone and ph.bot_bar.visible and not ph.rail.visible and ph.speed_one.visible and not (ph.speed_btns[2] as Button).visible and one_a and one_b and tools_ok
	print("phone layout: ", phone_ok, " (one panel ", one_a, "/", one_b, ", build tools ", tools_ok, ")")
	if not phone_ok:
		fails += 1
		push_error("the phone layout did not come up right")
	main.settings["layout"] = "computer"
	await process_frame
	await process_frame
	if ph.phone or not ph.rail.visible or not ph.tool_bar.visible:
		fails += 1
		push_error("the computer layout did not come back")
	main.settings["layout"] = "auto"
	print("UI SMOKE %s: day %d, %d Sims inspected, %d lots, newspaper editions %d, ledger %s" % ["OK" if fails == 0 else "FAIL (%d checks)" % fails, w.day, shown, w.lots.size(), w.city["newspapers"].size(), w.ledger.audit()["ok"]])
	quit(0)
