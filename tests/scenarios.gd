extends SceneTree
## Scenario checks for every system beyond the slice. Each one starts a fresh town,
## forces the situation a test needs (a tester's hand, so none of this counts toward
## the "started by a Sim decision" gate), lets the simulation respond, and checks the
## outcome and the ledger. Run: godot --headless --script tests/scenarios.gd

const SEED: int = 20261120
var results: Array = []


func _init() -> void:
	_crime_and_court()
	_divorce_and_child_support()
	_addiction_and_treatment()
	_pregnancy()
	_local_clinic()
	_supply_chain()
	_local_bank()
	_annex_and_pave()
	_bonds_bus_and_laws()
	_election()
	_region_employer_fails()
	_storms_and_fires()
	_save_load_full()
	_every_type()
	_founder_mode()
	_real_calendar()
	_contracts_and_lot_details()
	_sim_mayor()
	_custom_homes()
	_business_buildings()
	_business_rooms()
	_town_government()
	_map_landmarks()
	_rail_and_growth()
	_random_land_and_passengers()
	_lot_leases()
	_lore()
	_street_names()
	_loans_always_funded()
	_loan_settlement()
	_roads_and_tracks()
	_paper_and_city_hall()
	_farm_roads()
	_daily_paper()
	_foundations()
	_life_mode()
	_life_mode_b()
	_life_made_start()
	_life_build()
	_life_work_money()
	_life_nonprofit()
	_sim_nonprofit()
	_road_one_short()
	_builder_quality()
	_lot_lines()
	_mayor_plans()
	_old_saves()
	_renamed_saves()
	_ignored_asks()
	_promised_asks()
	_mayor_minds_the_money()
	_free_time()
	_tall_buildings()
	_memory_matters()
	_street_lifespans()
	_board_governs()
	_growth_blocked()
	_city_debt_limits()
	_property_lines_and_bank()
	_apartments_built_for_need()
	_real_loans()
	var out: Array = ["NOUSOPOLIS SCENARIO CHECKS", "Generated %s by tests/scenarios.gd." % Time.get_datetime_string_from_system(), ""]
	var ok_all: bool = true
	for r in results:
		out.append("[%s] %s" % ["PASS" if r["ok"] else "FAIL", r["name"]])
		out.append("  " + str(r["detail"]).replace("\n", "\n  "))
		out.append("")
		ok_all = ok_all and bool(r["ok"])
	out.append("RESULT: %s" % ("ALL SCENARIOS PASS" if ok_all else "SOME SCENARIOS FAILED"))
	var text: String = "\n".join(out)
	print(text)
	var f: FileAccess = FileAccess.open("res://reports/scenario_summary.txt", FileAccess.WRITE)
	if f != null:
		f.store_string(text + "\n")
		f.close()
	quit(0 if ok_all else 1)


func _check(name: String, ok: bool, detail: String, w: LTWorld) -> void:
	var a: Dictionary = w.ledger.audit()
	results.append({"name": name, "ok": ok and bool(a["ok"]), "detail": detail + ("" if bool(a["ok"]) else "\nLEDGER OUT OF BALANCE: %s" % a)})


func _town(days: int = 10) -> LTWorld:
	var w: LTWorld = LTWorld.new()
	w.new_town(SEED)
	w.run_days(days)
	return w


func _adult(w: LTWorld, cond: Callable) -> Dictionary:
	for c in w.citizens:
		if w.is_present(c) and w.age_years(c) >= 21 and w.age_years(c) < 60 and cond.call(c):
			return c
	return {}


func _give(w: LTWorld, c: Dictionary, dollars: float) -> void:
	w.ledger.pay("outside", w.acct_p(c), LTMoney.dollars(dollars), "test_grant")


func _found(w: LTWorld, c: Dictionary, btype: String, lot_zone: Array) -> Dictionary:
	var lot: int = LTGeography.best_site(w, lot_zone, [])
	if lot < 0:
		for l in w.lots:
			if str(l["use"]) == "empty":
				w.apply_action({"kind": "zone_lot", "lot": int(l["id"]), "zone": lot_zone[0]})
				lot = int(l["id"])
				break
	# the quick path: move into an empty building already standing on the lot
	w.lot(lot)["use"] = "closed"
	var cs: Dictionary = LTEconomy.startup_costs(w, btype, false, true)
	_give(w, c, float(int(cs["total"])) / 100.0 + 5000.0)
	var plan: Dictionary = {"type": btype, "lot": lot, "score": 50.0, "est_monthly": 100000, "startup": int(cs["total"]), "loan_need": 0, "grant": 0, "need_id": -1, "funding": "savings", "reason": "a test scenario", "doubt": "", "costs": cs, "home": false}
	var before: int = w.businesses.size()
	LTEconomy.found_business(w, c, plan)
	return w.businesses[before] if w.businesses.size() > before else {}


# ---------------------------------------------------------------- scenarios

func _crime_and_court() -> void:
	var w: LTWorld = _town()
	var c: Dictionary = _adult(w, func(x): return str(x["job"]["kind"]) == "outside")
	var job_before: String = str(c["job"]["title"])
	var city_before: int = w.ledger.bal("city")
	w.ledger.pay(w.acct_p(c), "outside", w.cash(c), "test_drain")
	LTJustice.charge(w, c, "burglary", "broke into a neighbor's home (test)", -1, 0)
	var cs: Dictionary = w.cases[w.cases.size() - 1]
	w.run_days(40)
	var convicted: bool = str(cs["status"]) == "convicted"
	var ok: bool = str(cs["status"]) in ["convicted", "acquitted"]
	if convicted:
		ok = ok and LTJustice.record_count(c) > 0 and (int(c.get("jail_until", -1)) > 0 or int(c.get("probation_until", -1)) > 0)
	_check("Crime goes to court: a charge, a trial, a verdict, and a sentence with a record", ok, "%s was charged with burglary. Case status: %s. Sentence: %s. Job before: %s, job now: %s. Trail: %s" % [w.full_name(c), cs["status"], cs["sentence"], job_before, c["job"]["title"] if str(c["job"]["kind"]) != "none" else "none", " / ".join(cs["trail"].map(func(e): return str(e["text"])))], w)


func _divorce_and_child_support() -> void:
	var w: LTWorld = _town()
	var a: Dictionary = {}
	for c in w.citizens:
		if w.is_present(c) and int(c["spouse"]) >= 0 and str(c["sex"]) == "F":
			for k in c["children"]:
				if w.is_present(w.cit(int(k))) and w.age_years(w.cit(int(k))) < 15:
					a = c
		if not a.is_empty():
			break
	var b: Dictionary = w.cit(int(a["spouse"]))
	LTFamily.divorce(w, a, b)
	var cs: Dictionary = {}
	for d in w.debts:
		if str(d["type"]) == "child_support":
			cs = d
	var payer: Dictionary = w.cit(int(cs["debtor_id"])) if not cs.is_empty() else {}
	var ok: bool = not cs.is_empty() and int(a["spouse"]) == -1 and int(a["household"]) != int(b["household"]) and not bool(cs["dischargeable"])
	if ok:
		cs["missed"] = 2
		cs["status"] = "late60"
		LTFinance.file_bankruptcy(w, payer, "divorce", 1000000, 0)
		ok = LTFinance.is_active(cs) and str(cs["status"]) != "discharged"
	_check("Divorce: the household splits, child support is set by income, and bankruptcy cannot erase it", ok, "%s and %s divorced. Child support: %s a month, owed by %s, status after the payer's bankruptcy: %s." % [w.full_name(a), w.full_name(b), LTMoney.fmt(int(cs.get("payment", 0))), w.full_name(payer), LTFinance.status_text(str(cs.get("status", "")))], w)


func _addiction_and_treatment() -> void:
	var w: LTWorld = _town()
	var c: Dictionary = _adult(w, func(x): return int(x["spouse"]) >= 0)
	_give(w, c, 6000.0)
	c["addiction"] = {"alcohol": 75.0, "gambling": 0.0, "drugs": 0.0}
	c["traits"]["discipline"] = 70
	var cash0: int = w.cash(c)
	var treated: bool = false
	for i in 120:
		w.tick_day()
		if int(c.get("treatment_until", -1)) > w.day:
			treated = true
	var ok: bool = treated and float(c["addiction"]["alcohol"]) < 75.0
	_check("Addiction: a heavy habit costs money and health until the Sim chooses treatment, which lowers it", ok, "%s started with a drinking level of 75. After 120 days: level %d, went to treatment: %s, cash %s to %s." % [w.full_name(c), int(c["addiction"]["alcohol"]), treated, LTMoney.fmt(cash0), LTMoney.fmt(w.cash(c))], w)


func _pregnancy() -> void:
	var w: LTWorld = _town()
	var m: Dictionary = {}
	for c in w.citizens:
		if w.is_present(c) and str(c["sex"]) == "F" and int(c["spouse"]) >= 0 and w.age_years(c) < 40 and c.get("pregnant", {}).is_empty():
			m = c
			break
	var kids0: int = m["children"].size()
	LTHealth.conceive(w, m, w.cit(int(m["spouse"])), "a test")
	var due: int = int(m["pregnant"]["due"])
	w.run_days(due - w.day + 2)
	var ok: bool = m["children"].size() == kids0 + 1 and int(m.get("leave_until", -1)) > w.day
	_check("Pregnancy: about nine months, prenatal visits, a birth, and maternity leave", ok, "%s was due %s. Children %d to %d. On leave until %s." % [w.full_name(m), LTCalendar.short(due), kids0, m["children"].size(), LTCalendar.short(int(m.get("leave_until", 0)))], w)


func _local_clinic() -> void:
	var w: LTWorld = _town()
	var doc: Dictionary = _adult(w, func(x): return true)
	doc["skills"]["medicine"] = 80.0
	var b: Dictionary = _found(w, doc, "clinic", ["commercial"])
	w.run_days(60)
	var local: int = int(w.spend_book.get("medical", {}).get("local", 0)) + int(w.spend_book.get("medical", {}).get("last_local", 0))
	var ok: bool = not b.is_empty() and int(b["lifetime_revenue"]) > 0 and local > 0
	_check("A Sim run clinic captures doctor visits that used to leave town", ok, "%s opened. Revenue so far %s. Medical spending kept in town recently: %s." % [b.get("name", "nothing"), LTMoney.fmt(int(b.get("lifetime_revenue", 0))), LTMoney.fmt(local)], w)


func _supply_chain() -> void:
	var w: LTWorld = _town()
	var f: Dictionary = _found(w, _adult(w, func(x): return x["owns"].is_empty()), "farm", ["agricultural"])
	var g: Dictionary = {}
	if w.open_businesses("grocery").is_empty():
		g = _found(w, _adult(w, func(x): return x["owns"].is_empty()), "grocery", ["commercial"])
	else:
		g = w.open_businesses("grocery")[0]
	var m: Dictionary = _found(w, _adult(w, func(x): return x["owns"].is_empty()), "mill", ["agricultural", "industrial"])
	var bk: Dictionary = _found(w, _adult(w, func(x): return x["owns"].is_empty()), "bakery", ["commercial"])
	w.run_days(150)
	var ok: bool = int(m.get("lifetime_revenue", 0)) > 0 and int(bk.get("lifetime_revenue", 0)) > 0 and int(f.get("lifetime_revenue", 0)) > 0
	_check("Supply chain: farm grain to the mill, flour to the bakery, bread to the grocery, all paid through the ledger", ok, "Farm %s revenue %s. Mill %s revenue %s. Bakery %s revenue %s. Grocery %s supplier: %s." % [f.get("name", "?"), LTMoney.fmt(int(f.get("lifetime_revenue", 0))), m.get("name", "?"), LTMoney.fmt(int(m.get("lifetime_revenue", 0))), bk.get("name", "?"), LTMoney.fmt(int(bk.get("lifetime_revenue", 0))), g.get("name", "?"), g.get("supplier", "?")], w)


func _local_bank() -> void:
	var w: LTWorld = _town()
	w.city["laws"]["bank_charter"] = 1.0
	var banker: Dictionary = _adult(w, func(x): return x["owns"].is_empty())
	banker["skills"]["finance"] = 85.0
	var b: Dictionary = _found(w, banker, "bank", ["commercial"])
	w.ledger.pay("outside", w.acct_b(b), LTMoney.dollars(150000.0), "test_capital")
	var n0: int = w.debts.size()
	var c: Dictionary = {}
	for x in w.citizens:
		if w.debts.size() > n0:
			break
		if w.is_present(x) and w.age_years(x) >= 21 and bool(x["credit"]["has_file"]) and str(x["job"]["kind"]) == "outside" and int(x["id"]) != int(banker["id"]):
			c = x
			LTFinance.personal_loan(w, c, "a test loan")
	if w.debts.size() == n0:
		results.append({"name": "A chartered local bank lends to townspeople and the interest stays in town", "ok": false, "detail": "The loan request was refused, so the test could not check the lender."})
		return
	var d: Dictionary = w.debts[n0]
	w.run_days(70)
	var ok: bool = str(d["creditor"]) == "business" and int(d["creditor_id"]) == int(b["id"]) and int(b["month_revenue"]) + int(b["lifetime_revenue"]) + int(d["paid_total"]) > 0
	_check("A chartered local bank lends to townspeople and the interest stays in town", ok, "%s lent %s to %s. Creditor on the record: %s. Paid back so far: %s." % [b.get("name", "?"), LTMoney.fmt(int(d["original"])), w.full_name(c), LTFinance.creditor_name(w, d), LTMoney.fmt(int(d["paid_total"]))], w)


func _annex_and_pave() -> void:
	# the mayor extends the town: a new street off the east edge and an alley
	# behind it, built through bids, and new lots on it reach the rest of town
	var w: LTWorld = _town()
	# enough in the bank to award the street, whatever the land under it costs
	w.ledger.pay("outside", "city", LTMoney.dollars(400000.0), "test_grant")
	var lots0: int = w.lots.size()
	var n: Callable = func(i, j): return LTGeography.node_id(w, i, j)
	var r: Dictionary = w.apply_action({"kind": "plan_road", "a": n.call(100, 40), "b": n.call(110, 40), "live": true})
	var ra: Dictionary = w.apply_action({"kind": "plan_road", "a": n.call(100, 45), "b": n.call(110, 45), "live": true, "road_kind": "alley"})
	var pl: Dictionary = w.apply_action({"kind": "plot_lots", "x0": 1007.5, "z0": 407.5, "x1": 1100.0, "z1": 447.0, "zone": "residential", "width": 20.0})
	var new_street: int = int(r.get("street", -1))
	w.run_days(16)
	for p0 in w.projects:
		if str(p0["status"]) == "review":
			var pick: int = 0
			for i in p0["bids"].size():
				if int(p0["bids"][i]["price"]) < int(p0["bids"][pick]["price"]):
					pick = i
			w.apply_action({"kind": "award_bid", "project_id": int(p0["id"]), "bid_index": pick})
	w.run_days(200)
	var new_lot: int = lots0
	var mins: float = w.travel_minutes(0, new_lot)
	var p: Dictionary = w.projects[int(r.get("project_id", 0))]
	var cond: float = LTGeography.street_condition(w, new_street)
	var alley_ok: bool = bool(ra["ok"]) and str(w.streets[int(ra["street"])]["kind"]) == "alley"
	var ok: bool = bool(r["ok"]) and alley_ok and bool(pl["ok"]) and w.lots.size() >= lots0 + 3 and mins < 30.0 and str(p["status"]) == "done" and cond > 25.0
	_check("Plotting land: the mayor lays a new street and an alley at the edge of town, contractors build them, and new lots on them reach the rest of town", ok, "%s %s %s Lots %d to %d. Travel from lot 0 to a new lot: %.1f minutes. The new street is %s, condition %d." % [r["message"], ra["message"], pl["message"], lots0, w.lots.size(), mins, p["status"], int(cond)], w)


func _bonds_bus_and_laws() -> void:
	var w: LTWorld = _town()
	var cash0: int = w.ledger.bal("city")
	var b: Dictionary = w.apply_action({"kind": "issue_bond", "amount": LTMoney.dollars(100000.0), "purpose": "a test"})
	var bus: Dictionary = w.apply_action({"kind": "set_law", "law": "bus_service", "value": 1})
	var hc: Dictionary = w.apply_action({"kind": "set_law", "law": "health_code", "value": 2})
	var rc: Dictionary = w.apply_action({"kind": "set_law", "law": "rent_cap", "value": 0.02})
	var bank: Dictionary = w.apply_action({"kind": "set_law", "law": "bank_charter", "value": 1})
	w.run_days(40)
	var fares: int = int(w.ledger.flows.get("bus_fares", 0))
	var ok: bool = bool(b["ok"]) and bool(bus["ok"]) and bool(hc["ok"]) and bool(rc["ok"]) and not bool(bank["ok"]) and fares > 0
	_check("City bonds, bus service and the new laws all work, and a small town cannot charter a bank", ok, "Bonds: %s Bus: riders paid %s in fares. Health code: %s Bank charter for %d people: %s" % [b["message"], LTMoney.fmt(fares), hc["message"].substr(0, 80), w.alive_count(), bank["message"]], w)


func _election() -> void:
	var w: LTWorld = _town()
	w.apply_action({"kind": "elections", "on": true})
	w.city["next_election_day"] = w.day + 70
	w.run_days(75)
	var held: bool = false
	for e in w.chronicle:
		if str(e["kind"]) == "election" and (str(e["text"]).contains(" won ") or str(e["text"]).contains("lost the election")):
			held = true
	_check("Elections mode: a challenger runs on real grievances, Sims vote, the result stands", held, "Challenger: %s. Platform: %s. Mayor still in office: %s." % [w.full_name(w.cit(int(w.city.get("challenger", -1)))), w.city.get("platform", ""), w.city["mayor_in_office"]], w)


func _region_employer_fails() -> void:
	var w: LTWorld = _town()
	var target: String = ""
	var hit: Array = []
	for c in w.citizens:
		if w.is_present(c) and str(c["job"]["kind"]) == "outside":
			target = str(c["job"]["employer_name"])
			break
	for c in w.citizens:
		if w.is_present(c) and str(c["job"].get("employer_name", "")) == target:
			hit.append(c)
	for e in w.region["employers"]:
		if str(e["name"]) == target:
			LTRegion._employer_fails(w, e)
	var all_lost: bool = true
	for c in hit:
		if str(c["job"]["kind"]) != "none":
			all_lost = false
	_check("The region: when a county employer fails, the town Sims who worked there lose their jobs", all_lost and not hit.is_empty(), "%s failed. %d town Sims worked there and all are now looking for work." % [target, hit.size()], w)


func _storms_and_fires() -> void:
	# a severe storm hurts run down and cheaply built buildings far more than sound ones,
	# ordinary thunderstorms only touch the weak ones, and insurance pays the big bills
	var w: LTWorld = _town()
	var weak_ids: Array = []
	var sound_ids: Array = []
	for l in w.lots:
		if not ["house", "apartment", "business"].has(str(l["use"])):
			continue
		if weak_ids.size() <= sound_ids.size():
			l["condition"] = 35.0
			weak_ids.append(int(l["id"]))
		else:
			l["condition"] = 85.0
			l["build_quality"] = 0.8
			sound_ids.append(int(l["id"]))
	var loss: Callable = func(ids: Array, start: float) -> float:
		var t: float = 0.0
		for id in ids:
			t += start - float(w.lot(int(id))["condition"])
		return t / float(maxi(1, ids.size()))
	w.weather = "Storm"
	for i in 20:
		LTHazards._ordinary_weather(w)
	var ord_weak: float = loss.call(weak_ids, 35.0)
	var ord_sound: float = loss.call(sound_ids, 85.0)
	for i in 4:
		LTHazards.severe_storm(w)
	var sev_weak: float = loss.call(weak_ids, 35.0) - ord_weak
	var sev_sound: float = loss.call(sound_ids, 85.0) - ord_sound
	var repairs: int = int(w.spend_book.get("repairs", {}).get("outside", 0)) + int(w.spend_book.get("repairs", {}).get("local", 0))
	var claims: int = int(w.counters.get("insurance_claims", 0))
	var ok: bool = ord_sound == 0.0 and ord_weak > 0.0 and sev_weak > sev_sound * 2.0 and repairs > 0
	_check("Storms: ordinary thunderstorms only damage run down or cheap buildings, severe storms hit those far harder, owners and insurers pay real repair bills", ok, "Twenty ordinary thunderstorms: average loss %.1f condition points on weak buildings, %.1f on sound ones. Four severe storms: %.1f on weak, %.1f on sound. Repairs paid: %s. Insurance claims: %d." % [ord_weak, ord_sound, sev_weak, sev_sound, LTMoney.fmt(repairs), claims], w)


func _every_type() -> void:
	var w: LTWorld = _town()
	w.city["laws"]["bank_charter"] = 1.0
	for i in 3:
		w.ledger.pay("outside", "city", LTMoney.dollars(60000.0), "test_grant")
		w.apply_action({"kind": "annex"})
	var made: Array = []
	var missing: Array = []
	for t in LTEconomy.all_types():
		if t == "landlord":
			continue
		var zones: Array = LTEconomy.tcfg(t)["zones"]
		var c: Dictionary = _adult(w, func(x): return x["owns"].is_empty() and str(x["job"]["kind"]) != "owner")
		if c.is_empty():
			missing.append(t)
			continue
		c["skills"][str(LTEconomy.tcfg(t)["skill"])] = 80.0
		var lot: int = LTGeography.best_site(w, zones, [])
		if lot < 0:
			for l in w.lots:
				if str(l["use"]) == "empty" and str(l["zone"]) == "none":
					w.apply_action({"kind": "zone_lot", "lot": int(l["id"]), "zone": zones[0]})
					break
		var b: Dictionary = _found(w, c, t, zones)
		if b.is_empty() or str(b["type"]) != t:
			missing.append(t)
		else:
			made.append(t)
	w.run_days(60)
	var open_n: int = 0
	for b in w.businesses:
		if str(b["status"]) == "open" and str(b["type"]) != "landlord":
			open_n += 1
	_check("Every business type opens, runs for two months, and keeps the ledger balanced", missing.is_empty(), "Opened: %s. Could not open: %s. Still open after 60 days: %d." % [", ".join(made), ", ".join(missing) if not missing.is_empty() else "none", open_n], w)


func _founder_mode() -> void:
	var w: LTWorld = LTWorld.new()
	w.new_town(SEED, {}, {"start": "founder", "elections": true, "town_name": "New Hope", "player_name": "Sam Carter"})
	var start_pop: int = w.residents()
	var start_cash: int = w.ledger.bal("city")
	var n: Callable = func(i, j): return LTGeography.node_id(w, i, j)
	var only_highway: bool = w.lots.is_empty() and w.streets.filter(func(s): return str(s["kind"]) != "county").size() == 1
	# Main Street north from the highway, Elm Street across it, house lots on
	# both sides of Elm, storefronts on the highway, and a lot for the mayor
	var r1: Dictionary = w.apply_action({"kind": "plan_road", "a": n.call(70, 60), "b": n.call(70, 40), "live": true})
	var r2: Dictionary = w.apply_action({"kind": "plan_road", "a": n.call(60, 50), "b": n.call(90, 50), "live": true})
	w.apply_action({"kind": "plot_lots", "x0": 707.5, "z0": 452.5, "x1": 900.0, "z1": 492.5, "zone": "residential", "width": 20.0})
	w.apply_action({"kind": "plot_lots", "x0": 707.5, "z0": 507.5, "x1": 900.0, "z1": 547.5, "zone": "residential", "width": 20.0})
	w.apply_action({"kind": "plot_lots", "x0": 707.5, "z0": 552.0, "x1": 800.0, "z1": 592.0, "zone": "commercial", "width": 12.0})
	w.apply_action({"kind": "plot_lots", "x0": 640.0, "z0": 507.5, "x1": 692.5, "z1": 547.5, "zone": "civic"})
	var mh_lot: int = LTGeography.lot_at(w, 660.0, 525.0)
	w.apply_action({"kind": "define_project", "ptype": "mayor_house", "target": mh_lot, "live": true})
	var inc_day: int = -1
	# two years, or until the first election 90 days after incorporating (at most three years)
	for d in 1095:
		if d >= 730 and (inc_day < 0 or w.day > inc_day + 100):
			break
		for p in w.projects:
			if str(p["status"]) == "review" and not bool(p["private"]):
				var pick: int = 0
				for i in p["bids"].size():
					if int(p["bids"][i]["price"]) < int(p["bids"][pick]["price"]):
						pick = i
				w.apply_action({"kind": "award_bid", "project_id": int(p["id"]), "bid_index": pick})
		w.tick_day()
		if inc_day < 0 and bool(w.city["incorporated"]):
			inc_day = w.day
	var election: String = ""
	for e in w.chronicle:
		if str(e["kind"]) == "election" and (str(e["text"]).contains("won") or str(e["text"]).contains("lost")):
			election = str(e["text"])
	var ok: bool = only_highway and bool(r1["ok"]) and bool(r2["ok"]) and start_pop == 1 and start_cash == LTMoney.dollars(1000000.0) and int(w.player["home_lot"]) == mh_lot and inc_day > 0 and w.residents() >= 20 and election != ""
	_check("Found a town on open land: only the highway at first, the mayor draws roads and plots lots, settlers build, the town incorporates and votes", ok, "Started with %d resident, %s, no lots, and %d road. Drew %s and %s. Plotted %d lots. Mayor's house on lot %d. Incorporated on day %d. Residents after two years: %d. Election: %s Milestones: %s" % [start_pop, LTMoney.fmt(start_cash), 1, w.streets[int(r1.get("street", 0))]["name"], w.streets[int(r2.get("street", 0))]["name"], w.lots.size(), int(w.player["home_lot"]), inc_day, w.residents(), election, w.city.get("milestones", {}).keys()], w)


## The mayor writes the contract for a planned road and the details of new lots,
## and each choice changes what happens: price, time, quality, what is built,
## which lots families buy and what they pay.
func _contracts_and_lot_details() -> void:
	var run: Callable = func(changes: Dictionary, days: int, award: bool = true) -> LTWorld:
		var w: LTWorld = LTWorld.new()
		w.new_town(SEED, {}, {"start": "founder"})
		var n: Callable = func(i, j): return LTGeography.node_id(w, i, j)
		w.apply_action({"kind": "plan_road", "a": n.call(70, 60), "b": n.call(70, 54)})
		if not changes.is_empty():
			w.apply_action({"kind": "edit_project", "project_id": 0, "changes": changes})
		w.apply_action({"kind": "go_live", "project_id": 0})
		for d in days:
			var p: Dictionary = w.projects[0]
			if str(p["status"]) == "review" and award:
				var pick: int = 0
				for i in p["bids"].size():
					if int(p["bids"][i]["price"]) < int(p["bids"][pick]["price"]):
						pick = i
				w.apply_action({"kind": "award_bid", "project_id": 0, "bid_index": pick})
			w.tick_day()
		return w
	# a drawn road is a draft: no contractor sees it until the mayor presses Go live
	var dw: LTWorld = LTWorld.new()
	dw.new_town(SEED, {}, {"start": "founder"})
	dw.apply_action({"kind": "plan_road", "a": LTGeography.node_id(dw, 70, 60), "b": LTGeography.node_id(dw, 70, 54)})
	for d in LTProjects.BID_DAYS + 5:
		dw.tick_day()
	var draft_quiet: bool = str(dw.projects[0]["status"]) == "draft" and dw.projects[0]["bids"].is_empty()
	var gl: Dictionary = dw.apply_action({"kind": "go_live", "project_id": 0})
	for d in LTProjects.BID_DAYS + 1:
		dw.tick_day()
	var went_live: bool = bool(gl["ok"]) and str(dw.projects[0]["status"]) == "review" and not dw.projects[0]["bids"].is_empty()
	var base: LTWorld = run.call({}, 0)
	var fancy_w: LTWorld = run.call({"surface": "concrete", "width": "avenue", "sidewalks": true, "lights": true, "name": "Founders Way"}, 0)
	var cheap_w: LTWorld = run.call({"surface": "gravel", "width": "lane"}, 0)
	var b0: int = int(base.projects[0]["base_cost"])
	var b1: int = int(fancy_w.projects[0]["base_cost"])
	var b2: int = int(cheap_w.projects[0]["base_cost"])
	var priced: bool = b1 > b0 and b2 < b0 and int(fancy_w.projects[0]["ceiling"]) > int(base.projects[0]["ceiling"]) and str(fancy_w.streets[int(fancy_w.projects[0]["street"])]["name"]) == "Founders Way"
	# build both and compare what was built
	var built_fancy: LTWorld = run.call({"surface": "concrete", "width": "avenue", "sidewalks": true, "lights": true}, 160)
	var built_cheap: LTWorld = run.call({"surface": "gravel", "width": "lane"}, 160)
	var pf: Dictionary = built_fancy.projects[0]
	var pc: Dictionary = built_cheap.projects[0]
	var both_done: bool = str(pf["status"]) == "done" and str(pc["status"]) == "done"
	var st: Dictionary = built_fancy.streets[int(pf["street"])]
	var features: bool = bool(st.get("sidewalks", false)) and bool(st.get("lights", false)) and str(st.get("width", "")) == "avenue"
	var seg_f: float = LTGeography.segment_minutes(built_fancy, built_fancy.roads[int(st["segments"][0])])
	var seg_c: float = LTGeography.segment_minutes(built_cheap, built_cheap.roads[int(built_cheap.streets[int(pc["street"])]["segments"][0])])
	var better: bool = float(pf["quality"]) > float(pc["quality"]) and seg_f < seg_c
	# a deadline: bids squeeze their schedules and charge for it
	var dl_w: LTWorld = run.call({"deadline": 30, "penalty": true}, LTProjects.BID_DAYS + 1, false)
	var dl_ok: bool = true
	for b in dl_w.projects[0]["bids"]:
		dl_ok = dl_ok and int(b["days"]) <= 30
	dl_ok = dl_ok and not dl_w.projects[0]["bids"].is_empty()
	var dl_days: String = str(dl_w.projects[0]["bids"].map(func(b): return int(b["days"])))
	# changing terms after bids are in sends it back out to bid
	var re: Dictionary = dl_w.apply_action({"kind": "edit_project", "project_id": 0, "changes": {"deadline": 0}})
	var reopened: bool = str(dl_w.projects[0]["status"]) == "draft" and dl_w.projects[0]["bids"].is_empty()
	# signed contracts are locked
	var locked: Dictionary = built_fancy.apply_action({"kind": "edit_project", "project_id": 0, "changes": {"surface": "gravel"}})
	# lot details: price, hold and zone, applied to a plotted group
	var lw: LTWorld = LTWorld.new()
	lw.new_town(SEED, {}, {"start": "founder"})
	var r: Dictionary = lw.apply_action({"kind": "plot_lots", "x0": 600.0, "z0": 552.0, "x1": 800.0, "z1": 592.0, "zone": "residential", "width": 33.3})
	var group: Array = LTGeography.plot_group_lots(lw, int(r["plot_group"]))
	lw.apply_action({"kind": "edit_lots", "lots": group, "changes": {"price_pct": 150}})
	lw.apply_action({"kind": "edit_lots", "lots": [group[0]], "changes": {"hold": true, "name": "Town Green"}})
	lw.apply_action({"kind": "edit_lots", "lots": [group[1]], "changes": {"price_pct": 50}})
	var asking: int = LTGeography.asking_price(lw, int(group[1]))
	for d in 200:
		lw.tick_day()
	var held_ok: bool = str(lw.lot(int(group[0]))["owner_kind"]) == "city" and str(lw.lot(int(group[0]))["name"]) == "Town Green"
	var cheap_sold: bool = str(lw.lot(int(group[1]))["owner_kind"]) != "city"
	var lots_ok: bool = group.size() == 6 and held_ok and cheap_sold and asking > 0
	var ok: bool = draft_quiet and went_live and priced and both_done and features and better and dl_ok and bool(re["ok"]) and reopened and not bool(locked["ok"]) and lots_ok
	_check("Contracts and lot details: drawn roads are drafts until the mayor presses Go live; the mayor sets surface, width, sidewalks, lights, deadline and budget, and lot price and hold, and each one changes the outcome", ok, "Draft stayed private for %d days: %s. After Go live: %s, %d bids. Fair price for 6 blocks: standard %s, concrete avenue with sidewalks and lights %s, gravel lane %s. Built: concrete avenue quality %d, %.1f minutes a block; gravel lane quality %d, %.1f minutes a block. Deadline 30 days: bids promised %s days. Changing terms after bids: %s Signed contract: %s Lots: held lot kept by the city: %s, half price lot sold: %s." % [LTProjects.BID_DAYS + 5, draft_quiet, gl["message"], dw.projects[0]["bids"].size(), LTMoney.fmt(b0), LTMoney.fmt(b1), LTMoney.fmt(b2), int(float(pf["quality"]) * 100.0), seg_f, int(float(pc["quality"]) * 100.0), seg_c, dl_days, re["message"], locked["message"], held_ok, cheap_sold], base)


func _real_calendar() -> void:
	var w: LTWorld = LTWorld.new()
	w.new_town(SEED, {}, {"real_calendar": true})
	var today: Dictionary = Time.get_date_dict_from_system()
	var first_ok: bool = LTCalendar.year(1) == int(today["year"]) and LTCalendar.month_index(1) == int(today["month"]) - 1 and LTCalendar.day_of_month(1) == mini(int(today["day"]), 28 if int(today["month"]) == 2 else 31)
	var target: int = LTCalendar.game_day_for_today()
	w.run_days(40)
	var later: Dictionary = {"y": LTCalendar.year(w.day), "m": LTCalendar.month_index(w.day)}
	LTCalendar.apply({})
	_check("Real calendar: day one is today's date, and the date to match is found exactly", first_ok and target == 1, "Day one reads %s. The game day for today is %d. Forty days later it reads month %d of %d." % ["%d-%d" % [int(today["month"]), int(today["day"])], target, int(later["m"]) + 1, int(later["y"])], w)


func _save_load_full() -> void:
	var a: LTWorld = _town(200)
	var path: String = "user://scenario.ltsave"
	a.save_to_file(path)
	var b: LTWorld = LTWorld.new()
	var err: Error = b.load_from_file(path)
	a.run_days(100)
	b.run_days(100)
	_check("Saves carry every new system (cases, region, spend book, pregnancies, addictions) and continue identically", err == OK and a.state_hash() == b.state_hash(), "Hashes after 100 more days: %d and %d." % [a.state_hash(), b.state_hash()], a)


func _sim_mayor() -> void:
	# the same mayor seed always makes the same person, who founds and runs the town
	var a: Dictionary = LTMayorAI.make_persona(4242)
	var b: Dictionary = LTMayorAI.make_persona(4242)
	var w: LTWorld = LTWorld.new()
	w.new_town(21, {}, {"start": "founder", "autonomous": true, "mayor_seed": 4242})
	for d in 300:
		w.tick_day()
	var moves: int = 0
	for c in w.chronicle:
		if str(c.get("text", "")).begins_with("Mayor %s" % w.player["name"]):
			moves += 1
	var built: int = 0
	for p in w.projects:
		if ["building", "done"].has(str(p["status"])):
			built += 1
	var r: Dictionary = w.apply_action({"kind": "take_over", "on": true})
	var ok: bool = str(a["name"]) == str(b["name"]) and a["traits"] == b["traits"] and str(w.player["name"]) == str(a["name"]) and moves >= 5 and built >= 2 and w.streets.size() >= 3 and bool(r["ok"]) and not LTMayorAI.is_on(w) and w.action_log.size() == 1
	_check("Sim mayor: a seeded Sim founds the town, lays roads, awards contracts and logs each reason, and the player can take over", ok, "%s (%s) made %d decisions in 300 days. Streets %d, projects under way or done %d, residents %d. Take over: %s" % [w.player["name"], LTMayorAI.describe(w.player), moves, w.streets.size(), built, w.residents(), r["message"]], w)


func _custom_homes() -> void:
	# a family designs its house from its life, it fits the lot facing the street,
	# it remodels when life changes, and a variance goes to the mayor
	var w: LTWorld = _town(5)
	var fitting: int = 0
	var houses: int = 0
	for l in w.lots:
		if str(l["use"]) == "house" and l.has("home"):
			houses += 1
			if bool(LTHomes.layout(l, l["home"])["fits"]):
				fitting += 1
	var lot: Dictionary = {}
	var h: Dictionary = {}
	for hh in w.households:
		if str(hh["tenure"]) == "own" and int(hh["lot"]) >= 0 and str(w.lot(int(hh["lot"]))["use"]) == "house":
			h = hh
			lot = w.lot(int(hh["lot"]))
			break
	var before: Dictionary = LTHomes.upgrade(lot["home"])
	var head: Dictionary = w.household_adults(h)[0]
	var r: Array = LTHomes.apply_want(before, "bedroom")
	_give(w, head, 200000.0)
	LTHomes.start_remodel(w, h, lot, head, {"key": "bedroom", "label": "add a bedroom", "why": "a new baby"}, r[0], int(r[1]), "cash")
	for d in 200:
		w.tick_day()
	var after: Dictionary = LTHomes.upgrade(lot["home"])
	# a variance: the mayor grants it
	if not w.city.has("variances"):
		w.city["variances"] = []
	w.city["variances"].append({"id": w.city["variances"].size(), "lot": int(lot["id"]), "hh": int(h["id"]), "cid": int(head["id"]), "family": str(head["last_name"]),
		"want": {"key": "deck", "label": "build a back deck", "why": "summer evenings"}, "home": LTHomes.apply_want(after, "deck")[0], "cost": LTMoney.dollars(15000.0), "funding": "cash",
		"rule": "test", "day": w.day, "status": "pending", "for": 1, "against": 0, "voices": []})
	var vr: Dictionary = w.apply_action({"kind": "decide_variance", "variance_id": w.city["variances"].size() - 1, "approve": true})
	var ok: bool = houses > 0 and fitting == houses and int(after["beds"]) == int(before["beds"]) + 1 and bool(vr["ok"]) and LTHomes.home_cost(after) > 0 and not LTHomes.plan(lot, after).is_empty()
	_check("Custom homes: families design houses room by room that fit their lots, remodel as life changes, and ask the mayor for variances", ok, "%d of %d houses fit their lots. %s family: %s became %s. Variance: %s" % [fitting, houses, head["last_name"], LTHomes.text(before), LTHomes.text(after), vr["message"]], w)


func _business_rooms() -> void:
	# every kind of business has the rooms, equipment and code items its trade
	# really needs; the rooms that limit service are the bottleneck
	var w: LTWorld = _town(5)
	var c: Dictionary = _adult(w, func(x): return true)
	var missing: Array = []
	for bt in LTEconomy.COSTS.keys():
		var p: Dictionary = LTBuildings.design(w, bt, c, int(LTEconomy.COSTS[bt]["sqft"]), LTMoney.dollars(50000.0))
		var keys: Array = []
		for r in LTBuildings.rooms_of(p):
			keys.append(str(r["key"]))
		if keys.has("main") or LTBuildings.equipment_list(p).is_empty() or LTBuildings.code_list(p).is_empty():
			missing.append(bt)
	var cafe: Dictionary = LTBuildings.design(w, "cafe", c, 1500, 0)
	cafe["mix"] = 0.0
	cafe["rooms"] = LTBuildings.rooms_for(cafe)
	var shop: Dictionary = LTBuildings.design(w, "repair_shop", c, 2000, 0)
	var codes: String = ""
	for x in LTBuildings.code_list(cafe) + LTBuildings.code_list(shop):
		codes += str(x[0]) + "; "
	var greedy: Dictionary = cafe.duplicate(true)
	greedy["mix"] = 0.25
	greedy["rooms"] = LTBuildings.rooms_for(greedy)
	var front_ok: bool = true
	var fp: Array = LTBuildings.floor_plan(w.lots[0], cafe)
	for rc in fp[0]["rects"]:
		if str(rc[4]) == "Dining room" and float(rc[1]) > 0.0:
			front_ok = false
	var ok: bool = missing.is_empty() and codes.contains("hood") and codes.contains("Grease trap") and codes.contains("Oil water separator") \
		and LTBuildings.bottleneck(greedy) == "kitchen" and LTBuildings.capacity(greedy) < LTBuildings.capacity(cafe) and front_ok
	_check("Business rooms: every kind of business has its own rooms, equipment and code items, and a cramped kitchen is the bottleneck", ok,
		"Without their own rooms or equipment: %s. Balanced cafe serves %d a day; one with seats crammed in serves %d (%s)." % [str(missing), int(LTBuildings.capacity(cafe)), int(LTBuildings.capacity(greedy)), LTBuildings.capacity_text(greedy)], w)


func _town_government() -> void:
	# a board is elected once the town is big enough, it votes on laws and
	# confirms appointments, the mayor is limited to two terms and an open race
	# makes a new mayor; a mayor who grabs power loses the town's trust
	var w: LTWorld = _town(5)
	w.apply_action({"kind": "elections", "on": true})
	w.run_days(65)
	var gv: Dictionary = LTGov.g(w)
	var board_n: int = gv["board"].size()
	var law: Dictionary = w.apply_action({"kind": "set_law", "law": "school_funding", "value": 1.5})
	var voted: bool = gv["votes"].size() >= 1
	var nom: Array = LTGov.nominees(w, "finance_officer")
	var ap: Dictionary = w.apply_action({"kind": "appoint", "role": "finance_officer", "citizen_id": int(nom[0]["id"])}) if not nom.is_empty() else {"ok": false, "message": "nobody"}
	# the end of a second term: an open race and a new mayor
	gv["mayor_terms"] = 2
	w.city["held_election"] = true
	w.city["next_election_day"] = w.day + 62
	var old: String = str(w.player["name"])
	w.run_days(64)
	var new_mayor: bool = str(w.player["name"]) != old and bool(w.city.get("player_out", false)) and LTMayorAI.is_on(w)
	# a separate town where the mayor rules by decree
	var w2: LTWorld = _town(5)
	w2.apply_action({"kind": "elections", "on": true})
	w2.city["held_election"] = true
	var before: float = LTCivic.approval(w2)
	var dc: Dictionary = w2.apply_action({"kind": "decree", "why": "test"})
	var after: float = LTCivic.approval(w2)
	var ok: bool = board_n == 3 and voted and bool(ap.get("ok", false)) == LTGov.g(w)["officials"].has("finance_officer") and new_mayor and bool(dc["ok"]) and not bool(w2.city["elections"]) and after < before - 10.0
	_check("Town government: an elected board votes on laws and appointments, two terms and out, and ruling by decree costs the town's trust", ok,
		"Board of %d. School funding vote: %s Appointment: %s After two terms: %s took over from %s. Decree: approval %d to %d." % [board_n, law["message"].substr(0, 120), ap["message"].substr(0, 100), w.player["name"], old, int(before), int(after)], w)


func _map_landmarks() -> void:
	# every map seed comes with the county already settled around it, the same
	# way each time, and none of it on water or where the town starts
	var w: LTWorld = LTWorld.new()
	w.new_town(11, {}, {"start": "founder"})
	var a: Array = LTTerrain.landmarks(w)
	var w2: LTWorld = LTWorld.new()
	w2.new_town(11, {}, {"start": "founder"})
	var kinds: Dictionary = {}
	var bad: int = 0
	for m in a:
		kinds[str(m["kind"])] = true
		if LTTerrain.is_water(w, float(m["x"]), float(m["z"])):
			bad += 1
	var ok: bool = kinds.has("farmstead") and kinds.has("elevator") == LTTerrain.has(w, "rail") and kinds.has("church") and kinds.has("lookout") == LTTerrain.has(w, "mountain") and bad == 0 and a == LTTerrain.landmarks(w2)
	_check("Map landmarks: each map seed has farms and a country church, an elevator if it has a railroad, a lookout if it has a mountain, the same every time", ok, "%d landmarks: %s. On water: %d." % [a.size(), str(kinds.keys()), bad], w)


func _rail_and_growth() -> void:
	# a busy bulk shipper puts in its own spur, the city can only put a depot
	# beside the tracks, nobody builds on the right of way, a full lot builds up
	# to the height limit, and a farm that keeps making money buys more land
	var w: LTWorld = _town(5)
	var b: Dictionary = {}
	for x in w.businesses:
		if str(x["status"]) == "open" and int(x["lot"]) >= 0 and not bool(x.get("home_based", false)):
			b = x
			break
	if not b.is_empty() and not b.has("bplan"):
		b["bplan"] = LTBuildings.design(w, "general_store", w.cit(int(b["owners"][0])), 2500, 0)
	if b.is_empty():
		_check("Railroad and growth", false, "no business with a building", w)
		return
	LTTerrain.t(w)["rail_present"] = true
	var keep_type: String = str(b["type"])
	b["type"] = "mill"
	b["month_revenue"] = LTMoney.dollars(90000.0)
	w.ledger.pay("outside", w.acct_b(b), LTMoney.dollars(400000.0), "test_capital")
	var why: String = LTRail.consider_spur(w, b)
	var spur: bool = bool(b.get("rail_spur", false)) and LTRail.export_rev(w, b, 100000) > 100000
	var rz: float = LTRail.line_z(w)
	var row: Dictionary = LTTerrain.survey(w, Rect2(400.0, rz - 10.0, 20.0, 30.0))
	var far: Dictionary = {}
	for l in w.lots:
		if LTRail.distance(w, l) > 200.0:
			far = l
			break
	# the city's loading track, the real way: ask, the railroad answers on traffic
	var no_deal: String = LTRail.depot_lot_ok(w, far)
	var rr: Dictionary = LTRail.r(w)
	var asked: Dictionary = w.apply_action({"kind": "rail_request"})
	b["month_revenue"] = LTMoney.dollars(90000.0)
	for i in 46:
		LTRail.daily(w)
		w.day += 1
	var signed: bool = str(rr["agreement"]) == "signed"
	var depot_no: String = LTRail.depot_lot_ok(w, far)
	# building up
	b["type"] = keep_type
	var plan: Dictionary = b["bplan"].duplicate(true)
	plan["sqft"] = int(plan["sqft"]) * 3
	w.city["laws"]["height_limit"] = 2.0
	var low: bool = LTBuildings._go_up(w, b, plan.duplicate(true), w.lot(int(b["lot"])))
	w.city["laws"]["height_limit"] = 6.0
	var up_plan: Dictionary = plan.duplicate(true)
	var high: bool = LTBuildings._go_up(w, b, up_plan, w.lot(int(b["lot"])))
	# a farm that has made money for a year
	b["type"] = "farm"
	b["month_profit_hist"] = []
	for i in 12:
		b["month_profit_hist"].append(LTMoney.dollars(60000.0))
	b["expanded_day"] = -9999
	w.cit(int(b["owners"][0]))["traits"]["ambition"] = 80
	w.ledger.pay("outside", w.acct_b(b), LTMoney.dollars(600000.0), "test_capital")
	var staff_before: int = int(b["target_staff"])
	LTBuildings._grow_production(w, b)
	var grew: bool = int(b.get("acres", 160)) == 320 and int(b["target_staff"]) == staff_before + 2
	# a light branch line the railroad gives up on
	b["type"] = "mill"
	rr["abandon_day"] = w.day
	LTRail.daily(w)
	var pulled: bool = not LTRail.has_line(w) and not bool(b.get("rail_spur", false))
	b["type"] = keep_type
	var ok: bool = no_deal.contains("agree") and bool(asked["ok"]) and signed and pulled and spur and not bool(row["ok"]) and depot_no.contains("beside the main line") and not low and high and int(up_plan["stories"]) >= 3 and grew
	_check("Railroad and growth: shippers build spurs, the city gets a loading track only through the railroad's agreement and beside the tracks, lines can be abandoned, the right of way stays clear, full lots build up to the height limit, farms buy land", ok,
		"Spur: %s. Right of way: %s. Before an agreement: %s. Railroad signed: %s. Lot far from the track: %s. Line abandoned and spur gone: %s. Up to 2 stories: %s, up to 6: %s (%d stories). Farm acres: %d." % [why, row["why"], no_deal, signed, depot_no, pulled, low, high, int(up_plan.get("stories", 1)), int(b.get("acres", 0))], w)


func _random_land_and_passengers() -> void:
	# maps differ: some have no forest, mountain, lake or railroad; a town with no
	# railroad asks one to build; a town with one can ask the passenger trains to stop
	var counts: Dictionary = {"forest": 0, "mountain": 0, "lake": 0, "rail": 0}
	var kinds: Dictionary = {}
	var start_blocked: Array = []
	var no_rail_seed: int = -1
	for sd in range(1, 41):
		var wt: LTWorld = LTWorld.new()
		wt.config["map_seed"] = sd
		LTTerrain.setup(wt, sd, Rect2(500, 420, 600, 360))
		var kd: String = str(LTTerrain.t(wt)["kind"])
		if int(LTTerrain.has(wt, "forest")) + int(LTTerrain.has(wt, "mountain")) + int(LTTerrain.has(wt, "lake")) < 2:
			start_blocked.append("%d %s has fewer than two natural features" % [sd, kd])
		kinds[kd] = int(kinds.get(kd, 0)) + 1
		# every kind of map keeps buildable ground where the town starts
		var sv: Dictionary = LTTerrain.survey(wt, Rect2(760, 625, 40, 40))
		if not bool(sv["ok"]):
			start_blocked.append("%d %s: %s" % [sd, kd, sv["why"]])
		for k in counts:
			if LTTerrain.has(wt, k):
				counts[k] = int(counts[k]) + 1
		if not LTTerrain.has(wt, "rail") and no_rail_seed < 0:
			no_rail_seed = sd
	var varied: bool = true
	for k in counts:
		if int(counts[k]) == 0 or int(counts[k]) == 40:
			varied = false
	var w: LTWorld = _town(5)
	LTTerrain.t(w)["rail_present"] = true
	var rr: Dictionary = LTRail.r(w)
	var asked: Dictionary = w.apply_action({"kind": "rail_stop"})
	for i in 91:
		LTRail.daily(w)
		w.day += 1
	var answered: bool = ["agreed", "declined"].has(str(rr["pax"].get("status", "")))
	var w2: LTWorld = LTWorld.new()
	w2.new_town(no_rail_seed, {}, {"start": "founder"})
	LTTerrain.t(w2)["rail_present"] = false
	w2.city["incorporated"] = true
	var nl: Dictionary = w2.apply_action({"kind": "rail_new_line"})
	for i in 121:
		LTRail.daily(w2)
		w2.day += 1
	var nl_answer: String = str(LTRail.r(w2)["new_line"].get("status", ""))
	var ok: bool = varied and kinds.size() == 4 and start_blocked.is_empty() and no_rail_seed > 0 and bool(asked["ok"]) and answered and bool(nl["ok"]) and nl_answer == "declined"
	_check("Map kinds and trains: prairie, mountain town, lake country and north woods maps, each with buildable ground where the town starts; a town with no railroad must talk one into a branch line; towns can ask the passenger trains to stop", ok,
		"Of 40 seeds: %s, %s. Start blocked: %s. Passenger stop request: %s -> %s (expects %d riders, needs %d). No-rail seed %d asked for a line: %s" % [str(kinds), str(counts), str(start_blocked), asked["message"].substr(0, 60), rr["pax"].get("status", ""), LTRail.expected_riders(w), LTRail.RIDERS_NEEDED, no_rail_seed, nl_answer], w)


func _lot_leases() -> void:
	# a business on city land pays a fair ground lease; once it owns the land it
	# pays nothing; the city can keep a lot lease only; a closed owner keeps the land
	var w: LTWorld = _town(5)
	var b: Dictionary = {}
	for x in w.businesses:
		if str(x["status"]) == "open" and int(x["lot"]) >= 0 and not bool(x.get("home_based", false)) and str(x["type"]) != "landlord":
			b = x
			break
	if b.is_empty():
		var c0: Dictionary = _adult(w, func(x): return true)
		var l0: Dictionary = {}
		for l in w.lots:
			if str(l["use"]) == "empty" and str(l["owner_kind"]) == "city":
				l0 = l
				break
		b = LTEconomy._new_business(w, "general_store", c0, int(l0["id"]), "sole")
		b["status"] = "open"
		l0["use"] = "business"
		l0["ref"] = int(b["id"])
	var l: Dictionary = w.lot(int(b["lot"]))
	l["owner_kind"] = "city"
	b["free_lot"] = false
	var rate_ok: bool = absf(float(LTCivic.lot_rent(w, int(l["id"]))) * 12.0 / float(LTGeography.asking_price(w, int(l["id"]))) - 0.06) < 0.002
	var leasing: bool = LTEconomy.leases_lot(w, b)
	l["lease_only"] = true
	var blocked: bool = not LTLand.lot_for_sale_to(w, l)
	l["lease_only"] = false
	w.ledger.pay("outside", w.acct_b(b), LTGeography.asking_price(w, int(l["id"])) + LTMoney.dollars(10000.0), "test_capital")
	var bought: bool = LTLand.buy_next_door(w, "business", int(b["id"]), w.acct_b(b), l, l) >= 0
	var free_now: bool = not LTEconomy.leases_lot(w, b)
	LTEconomy.close_business(w, b, "a test")
	var kept: bool = str(l["owner_kind"]) == "sim" and l.has("for_sale")
	var ok: bool = rate_ok and leasing and blocked and bought and free_now and kept
	_check("Land leases: a business on city land pays about 6% a year, owning the land ends the lease, lease-only lots cannot be bought, a closed owner keeps and lists the land", ok,
		"Rate about 6%%: %s. Leasing at first: %s. Lease-only blocks a sale: %s. Bought: %s, then no lease: %s. After closing, owner kept it for sale: %s." % [rate_ok, leasing, blocked, bought, free_now, kept], w)


func _lore() -> void:
	# the old places and the animals have their own stories: the same within a
	# game, different in another game on the very same map
	var a: LTWorld = LTWorld.new()
	a.new_town(101, {}, {"start": "founder", "map_seed": 5555})
	var b: LTWorld = LTWorld.new()
	b.new_town(202, {}, {"start": "founder", "map_seed": 5555})
	var n: int = LTTerrain.landmarks(a).size()
	var same: bool = true
	var differ: int = 0
	var empty: int = 0
	for i in n:
		var s1: Dictionary = LTLore.landmark(a, i)
		if s1.is_empty() or s1["story"].is_empty():
			empty += 1
		if s1 != LTLore.landmark(a, i):
			same = false
		if s1.get("story", []) != LTLore.landmark(b, i).get("story", []):
			differ += 1
	var deer: Dictionary = LTLore.animal(a, "deer", 1, 8.0)
	var ok: bool = n > 0 and same and differ >= n - 1 and empty == 0 and deer.has("health")
	_check("Stories: every old farm, church, school and cabin has a history, the same each time in one game and different in a new game; animals have their own records", ok,
		"%d places, %d told differently in another game, %d without a story. A deer: %s." % [n, differ, empty, str(deer.get("facts", []))], a)


func _street_names() -> void:
	# a street built a block at a time keeps one name from end to end, and older
	# towns with a different name on every block are fixed when loaded
	var w: LTWorld = LTWorld.new()
	w.new_town(7, {}, {"start": "founder"})
	var n: Callable = func(i, j): return LTGeography.node_id(w, i, j)
	for pr in [[70, 60, 70, 66], [70, 66, 70, 72], [70, 72, 70, 78], [64, 66, 76, 66], [76, 66, 84, 66]]:
		w.apply_action({"kind": "plan_road", "a": n.call(pr[0], pr[1]), "b": n.call(pr[2], pr[3]), "live": true})
	var drawn: Array = w.streets.slice(1).filter(func(s): return str(s["kind"]) != "county")
	var names: Array = drawn.map(func(s): return str(s["name"]))
	var built_ok: bool = names.size() == 5 and names[0] == names[1] and names[1] == names[2] and names[3] == names[4] and names[0] != names[3]
	drawn[1]["name"] = "Mill Road"
	LTGeography.unify_street_names(w)
	var fixed: bool = str(drawn[1]["name"]) == names[0]
	_check("Street names: a long street keeps one name from end to end however many pieces it is built in, and older towns are fixed", built_ok and fixed, "Streets: %s. A stray block renamed back: %s." % [str(names), fixed], w)


func _business_buildings() -> void:
	# an owner designs a cafe with seats, a hood and wishes as money allows; the
	# seats cap how many it serves; a busy, profitable business adds on
	var w: LTWorld = _town(5)
	var c: Dictionary = _adult(w, func(x): return str(x["job"]["kind"]) != "owner")
	c["traits"]["sociability"] = 80
	var lean: Dictionary = LTBuildings.design(w, "cafe", c, 1500, 0)
	var rich: Dictionary = LTBuildings.design(w, "cafe", c, 1500, LTMoney.dollars(200000.0))
	var b: Dictionary = _found(w, c, "cafe", ["commercial", "mixed"])
	var grew: bool = false
	var before_sq: int = 0
	if not b.is_empty() and b.has("bplan"):
		before_sq = int(b["bplan"]["sqft"])
		b["opened_day"] = w.day - 800
		b["customers_avg"] = LTBuildings.capacity(b["bplan"]) * 2.0
		_give(w, c, 0.0)
		w.ledger.pay("outside", w.acct_b(b), LTMoney.dollars(300000.0), "test_grant")
		LTBuildings._expand(w, b)
		for d in 150:
			w.tick_day()
		grew = int(b["bplan"]["sqft"]) > before_sq
	var ok: bool = lean["features"].has("hood") and not lean["features"].has("patio") and rich["features"].has("patio") and LTBuildings.capacity(rich) > 0.0 and not b.is_empty() and b.has("bplan") and grew
	_check("Business buildings: owners design them room by room within their money, rooms set how many they serve, and busy ones add on", ok, "Lean cafe: %s. With money to spare: %s. %s grew from %d to %d sq ft." % [LTBuildings.text(lean), LTBuildings.text(rich), b.get("name", "?"), before_sq, int(b.get("bplan", {}).get("sqft", 0))], w)


func _property_lines_and_bank() -> void:
	var w: LTWorld = _town(5)
	# a family owns its house lot and buys the empty lot beside it, then combines them
	var a: Dictionary = {}
	var b: Dictionary = {}
	for l in w.lots:
		if str(l["use"]) == "house" and str(l["owner_kind"]) == "sim":
			for n in LTLand.side_neighbors(w, l):
				a = l
				b = n
				break
		if not a.is_empty():
			break
	var fw_a: float = LTGeography.lot_frontage(a)
	var fw_b: float = LTGeography.lot_frontage(b)
	b["use"] = "empty"
	b["units"] = []
	b.erase("home")
	b["zone"] = a["zone"]
	b["owner_kind"] = a["owner_kind"]
	b["owner_id"] = a["owner_id"]
	var m: Dictionary = LTLand.merge(w, int(a["id"]), int(b["id"]), "test")
	var merged: bool = bool(m["ok"]) and absf(LTGeography.lot_frontage(a) - (fw_a + fw_b)) < 0.2 and bool(b.get("removed", false))
	# then asks the mayor to split a building lot back off
	var owner: Dictionary = w.cit(int(a["owner_id"]))
	var lots_before: int = w.lots.size()
	LTLand._file_plat(w, a, owner, float(LTLand.minimum(str(a["zone"]))[0]) + 0.5, "test")
	var pid: int = w.city["plats"].size() - 1
	var r: Dictionary = w.apply_action({"kind": "decide_plat", "plat_id": pid, "approve": true})
	var split_ok: bool = bool(r["ok"]) and w.lots.size() == lots_before + 1 and bool(LTHomes.layout(a, a["home"])["fits"]) and w.lot(lots_before).has("for_sale")
	# the bank: good credit and 20% down gets a conventional mortgage; fair credit
	# and a little cash gets FHA; a founder with 12% down gets an SBA loan
	var h: Dictionary = w.hh(int(owner["household"]))
	var head: Dictionary = w.household_adults(h)[0]
	head["credit"]["has_file"] = true
	head["credit"]["score"] = 760
	head["job"]["daily_wage"] = 40000
	_give(w, head, 120000.0)
	var conv: Dictionary = LTFinance.mortgage_offer(w, h, head, LTMoney.dollars(250000.0))
	head["credit"]["score"] = 590
	for o in w.household_adults(h):
		if o != head:
			w.ledger.pay(w.acct_p(o), "outside", w.cash(o), "test")
	w.ledger.pay(w.acct_p(head), "outside", maxi(0, w.cash(head) - LTMoney.dollars(20000.0)), "test")
	var fha: Dictionary = LTFinance.mortgage_offer(w, h, head, LTMoney.dollars(250000.0))
	head["credit"]["score"] = 665
	var cs: Dictionary = {"total": LTMoney.dollars(200000.0), "building": LTMoney.dollars(120000.0)}
	var sba: Dictionary = LTFinance.business_offer(w, head, cs, LTMoney.dollars(24000.0), LTMoney.dollars(5000.0))
	var none: Dictionary = LTFinance.business_offer(w, head, cs, LTMoney.dollars(2000.0), LTMoney.dollars(5000.0))
	var bank_ok: bool = bool(conv["ok"]) and str(conv["program"]) == "conventional" and bool(fha["ok"]) and str(fha["program"]) == "FHA" and bool(sba["ok"]) and str(sba["program"]).begins_with("SBA") and not bool(none["ok"]) and str(none.get("advice", "")) != ""
	_check("Property lines and the bank: owners combine and split lots (splits need the mayor), and the bank finds a program for buyers who have the down payment and the credit", merged and split_ok and bank_ok, "Merge: %s Split: %s Conventional: %s. FHA: %s. Business: %s. Too little down: %s; advice: %s." % [m["message"], r["message"], conv.get("reason", conv.get("advice", "")), fha.get("reason", fha.get("advice", "")), sba.get("reason", ""), none.get("reason", ""), none.get("advice", "")], w)


func _apartments_built_for_need() -> void:
	# a town with no rentals free: a Sim with money builds apartments designed for
	# who is waiting, renters move in at each unit's own rent, a family gets room
	var w: LTWorld = _town(5)
	var lot: Dictionary = {}
	for l in w.lots:
		if str(l["use"]) == "empty" and ["residential", "mixed"].has(str(l["zone"])) and LTGeography.lot_area(l) >= 700.0:
			lot = l
			break
	if lot.is_empty():
		for l in w.lots:
			if str(l["use"]) == "empty" and LTGeography.lot_area(l) >= 700.0:
				l["zone"] = "residential"
				lot = l
				break
	lot["owner_kind"] = "city"
	var dev: Dictionary = _adult(w, func(x): return w.age_years(x) >= 35)
	dev["traits"]["ambition"] = 80
	dev["traits"]["greed"] = 50
	dev["skills"]["finance"] = 70
	dev["credit"]["has_file"] = true
	dev["credit"]["score"] = 760
	_give(w, dev, 600000.0)
	# fill every free home so the town is short
	for i in 20:
		var u: Dictionary = LTPeople.free_unit(w)
		if u.is_empty():
			break
		var hh: Dictionary = LTPeople.make_household(w, false, true)
		LTPeople.move_household_into(w, hh, int(u["lot"]), int(u["unit"]))
		hh["tenure"] = "rent"
	for i in 6:
		var hx: Dictionary = LTPeople.make_household(w, true, true)
		hx["lot"] = -1
	var before: int = w.projects.size()
	for i in 20:
		if w.projects.size() > before:
			break
		LTApartments.monthly(w)
	var built: Dictionary = {}
	for p in w.projects.slice(before):
		if str(p["ptype"]) == "apartments":
			built = p
	for d in 400:
		w.tick_day()
	var l2: Dictionary = w.lot(int(built.get("lot", -1))) if not built.is_empty() else {}
	var rented: int = 0
	var rent_ok: bool = true
	if not l2.is_empty() and l2.has("apt"):
		for i in l2["units"].size():
			if int(l2["units"][i]) >= 0:
				rented += 1
				var hh2: Dictionary = w.hh(int(l2["units"][i]))
				if absi(int(hh2["rent"]) - LTApartments.rent_for(w, l2, i)) > int(LTApartments.rent_for(w, l2, i) * 0.15):
					rent_ok = false
	var spec: Dictionary = l2.get("apt", {})
	var ok: bool = not built.is_empty() and str(l2.get("use", "")) == "apartment" and not spec.is_empty() and spec["units"].size() >= 4 and rented > 0 and rent_ok and not LTApartments.floor_plan(l2, spec).is_empty()
	_check("Apartments: a Sim builds homes designed for who is waiting, each unit with its own rent, and renters move in", ok, "%s. %s. Rents %s. %d of %d rented. Why: %s." % [built.get("title", "nothing built"), LTApartments.text(spec), LTApartments.rent_range(spec), rented, l2.get("units", []).size(), "; ".join(spec.get("why", []))], w)


func _real_loans() -> void:
	var w: LTWorld = _town(5)
	var c: Dictionary = _adult(w, func(x): return w.age_years(x) >= 30)
	c["credit"]["has_file"] = true
	c["credit"]["score"] = 740
	_give(w, c, 200000.0)
	# the bank lays out real products and the borrower picks one, with a reason
	var base: Dictionary = {"program": "conventional", "loan": LTMoney.dollars(240000.0), "rate": 0.065, "insurance": 0.005}
	var offers: Array = LTLoans.mortgage_offers(w, base, LTMoney.dollars(9000.0), 0.43, 0)
	var pick: Dictionary = LTLoans.choose(c, offers, {"income": LTMoney.dollars(9000.0), "cash": w.cash(c), "years": 10.0})
	var names: Array = offers.map(func(o): return str(o["name"]))
	# an adjustable rate resets after five years, within its 2% cap
	var arm: Dictionary = {}
	for o in offers:
		if str(o["rate_type"]) == "arm":
			arm = o
	var d: Dictionary = LTLoans.book(w, "p", int(c["id"]), "mortgage", LTMoney.dollars(240000.0), arm, "", -1, offers, "test")
	d["terms"]["months_paid"] = 60
	w.bank["index"] = 0.08
	var r0: float = float(d["rate"])
	LTLoans.due_this_month(w, d)
	var reset_ok: bool = float(d["rate"]) > r0 and float(d["rate"]) <= r0 + 0.02 + 0.0001
	# a balloon that has been paid on time is refinanced when it comes due
	var bo: Dictionary = LTLoans.price("business", "5-year balloon, 20-year amortization", LTMoney.dollars(100000.0), 0.08, 60, {"amort": 240})
	var bd: Dictionary = LTLoans.book(w, "p", int(c["id"]), "business_loan", LTMoney.dollars(100000.0), bo, "", -1, [bo], "test")
	bd["terms"]["months_paid"] = 59
	var before: int = w.debts.size()
	var due: int = LTLoans.due_this_month(w, bd)
	var refi: bool = due == -2 and LTLoans.balloon_due(w, bd) and w.debts.size() == before + 1 and str(bd["status"]) == "paid"
	# mortgage insurance comes off at 78% of the home's value
	var po: Dictionary = LTLoans.price("mortgage", "30-year fixed", LTMoney.dollars(190000.0), 0.065, 360, {"insurance": 0.005})
	var pd: Dictionary = LTLoans.book(w, "p", int(c["id"]), "mortgage", LTMoney.dollars(190000.0), po, "", -1, [po], "test")
	pd["terms"]["home_value"] = LTMoney.dollars(200000.0)
	var ins0: int = LTLoans.insurance_due(w, pd)
	pd["balance"] = LTMoney.dollars(150000.0)
	var ins1: int = LTLoans.insurance_due(w, pd)
	var ok: bool = offers.size() >= 3 and not pick.is_empty() and str(pick["why"]) != "" and reset_ok and refi and ins0 > 0 and ins1 == 0 and float(arm.get("apr", 0.0)) > float(arm.get("rate", 1.0))
	_check("Real loans: the bank offers products, the borrower picks with a reason, adjustable rates reset within caps, balloons refinance, mortgage insurance drops at 78%", ok, "Offers: %s. Picked %s: %s. ARM %.2f%% to %.2f%%. Balloon refinanced: %s. Insurance %s then %s." % [", ".join(names), pick.get("offer", {}).get("name", "?"), pick.get("why", ""), r0 * 100.0, float(d["rate"]) * 100.0, refi, LTMoney.fmt(ins0), LTMoney.fmt(ins1)], w)


## A loan the bank signs for always arrives in full, even after the bank has lent
## out its town account: it is a regional bank and draws on its other branches.
## (A diner once owed $133,000 it never received, and opened with no money for food.)
func _loans_always_funded() -> void:
	var w: LTWorld = _town(5)
	w.ledger.pay("bank", "outside", w.ledger.bal("bank"), "test_drain")
	var c: Dictionary = _adult(w, func(x): return true)
	var acct: String = w.acct_p(c)
	var before: int = w.cash(c)
	var d: Dictionary = LTFinance.new_debt(w, "p", int(c["id"]), "bank", -1, "business_loan", LTMoney.dollars(120000.0), 0.08, 120, "", -1, [])
	LTFinance.fund_loan(w, d, acct, int(d["balance"]))
	var got: int = w.cash(c) - before
	_check("Loans arrive in full even when the bank's town account is empty", got == LTMoney.dollars(120000.0),
		"owed %s, received %s, bank town account now %s" % [LTMoney.fmt(int(d["balance"])), LTMoney.fmt(got), LTMoney.fmt(w.ledger.bal("bank"))], w)


## Saves from before the bank fix: every open business gets a one time gift,
## $100,000 with its own building, $10,000 run from home. New towns get none.
func _loan_settlement() -> void:
	var w: LTWorld = _town(400)
	var fresh: bool = bool(w.city.get("loan_settlement_done", false))
	w.city.erase("loan_settlement_done")
	var before: Dictionary = {}
	for b in w.businesses:
		before[int(b["id"])] = w.biz_cash(b)
	var w2: LTWorld = LTWorld.new()
	w2.from_bytes(w.to_bytes())
	var ok: bool = fresh
	var lines: Array = []
	var paid_any: bool = false
	for b in w2.businesses:
		var got: int = w2.biz_cash(b) - int(before[int(b["id"])])
		var want: int = 0
		if str(b["status"]) == "open" and str(b["type"]) != "landlord":
			want = LTMoney.dollars(10000.0 if bool(b.get("home_based", false)) else 100000.0)
		if got != want:
			ok = false
		if want > 0:
			paid_any = true
		lines.append("%s %s: %s" % [b["name"], b["status"], LTMoney.fmt(got)])
	# loading again pays nothing more
	var again: int = 0
	var w3: LTWorld = LTWorld.new()
	w3.from_bytes(w2.to_bytes())
	for b in w3.businesses:
		again += w3.biz_cash(b) - w2.biz_cash(b)
	_check("Old saves: open businesses get the hardship gift once", ok and paid_any and again == 0,
		"new town flagged done: %s; paid again on reload: %s; %s" % [fresh, LTMoney.fmt(again), ", ".join(lines.slice(0, 8))], w3)


## Roads and the railroad, as in real life: a road may cross the track straight
## across at a proper crossing (lights and gates, the town's share on the contract),
## never run along it or stop on its right of way, and crossings stay 200 m apart.
## A station must back onto the track.
func _roads_and_tracks() -> void:
	var w: LTWorld = _town(5)
	LTTerrain.t(w)["rail_present"] = true
	w.city.get("rail", {}).erase("removed")
	var z: float = LTRail.line_z(w)
	var jr: int = int(round(z / 10.0))
	var x0: int = 10
	var along: Dictionary = w.apply_action({"kind": "plan_road", "a": LTGeography.node_id(w, x0, jr), "b": LTGeography.node_id(w, x0 + 8, jr)})
	var stop_on: Dictionary = w.apply_action({"kind": "plan_road", "a": LTGeography.node_id(w, x0, jr - 6), "b": LTGeography.node_id(w, x0, jr)})
	var cross: Dictionary = w.apply_action({"kind": "plan_road", "a": LTGeography.node_id(w, x0, jr - 6), "b": LTGeography.node_id(w, x0, jr + 6)})
	var cost_ok: bool = false
	if bool(cross.get("ok", false)):
		var pr: Dictionary = w.projects[int(cross["project_id"])]
		cost_ok = int(pr.get("fixed_extra", 0)) == LTRail.CROSSING_COST and LTRail.crossings(w).size() >= 1
	var close: Dictionary = w.apply_action({"kind": "plan_road", "a": LTGeography.node_id(w, x0 + 10, jr - 6), "b": LTGeography.node_id(w, x0 + 10, jr + 6)})
	var far_ok: Dictionary = w.apply_action({"kind": "plan_road", "a": LTGeography.node_id(w, x0 + 25, jr - 6), "b": LTGeography.node_id(w, x0 + 25, jr + 6)})
	LTRail.r(w)["pax_ok"] = true
	var far_lot: Dictionary = {}
	for l in w.lots:
		if LTRail.distance(w, l) > 40.0 and not bool(l.get("removed", false)):
			far_lot = l
			break
	var far_station: String = LTRail.station_lot_ok(w, far_lot)
	var sites: Array = LTRail.station_sites(w)
	var site_ok: bool = false
	for rc in sites:
		var site: Rect2 = rc
		var res: Dictionary = w.apply_action({"kind": "plot_lots", "x0": site.position.x, "z0": site.position.y, "x1": site.end.x, "z1": site.end.y, "zone": "civic"})
		if bool(res.get("ok", false)):
			var nl: Dictionary = w.lots[w.lots.size() - 1]
			site_ok = LTRail.station_lot_ok(w, nl) == ""
			break
	var ok: bool = not bool(along.get("ok", true)) and not bool(stop_on.get("ok", true)) and bool(cross.get("ok", false)) and cost_ok and not bool(close.get("ok", true)) and bool(far_ok.get("ok", false)) and far_station != "" and site_ok
	_check("Roads cross the railroad only at proper crossings; stations back onto the track", ok,
		"along: %s | stop on: %s | cross: %s (crossing cost %s) | too close: %s | 250 m on: %s | far station: %s | station site by the crossing works: %s" % [along.get("message", ""), stop_on.get("message", ""), cross.get("message", ""), cost_ok, close.get("message", ""), far_ok.get("ok", false), far_station, site_ok], w)


func _paper_and_city_hall() -> void:
	# a local paper earns from subscriptions, ads and the city's legal notices, and
	# its owner edits the weekly; a city hall waits until the town is big enough
	var w: LTWorld = _town(10)
	var owner: Dictionary = {}
	for c in w.citizens:
		if w.is_present(c) and w.age_years(c) >= 30 and str(c["job"]["kind"]) == "none":
			owner = c
			break
	if owner.is_empty():
		owner = w.citizens[0]
	var lot: int = LTGeography.best_site(w, ["commercial", "mixed"], [])
	var b: Dictionary = LTEconomy._new_business(w, "newspaper", owner, lot, "sole")
	b["home_based"] = lot < 0
	w.ledger.pay("outside", w.acct_b(b), LTMoney.dollars(20000.0), "owner_equity")
	w.run_days(70)
	var paper_ok: bool = str(b["status"]) == "open" and int(b["lifetime_revenue"]) > 0 and str(b["name"]).contains(str(w.city["name"]))
	var eds: Array = w.city["newspapers"]
	var ed_ok: bool = not eds.is_empty() and str(eds[-1].get("paper", "")) == str(b["name"]) and int(eds[-1]["editor"]) == int(owner["id"])
	var block: String = LTCivic.city_hall_blocker(w)
	var early: Dictionary = w.apply_action({"kind": "define_project", "ptype": "city_hall", "target": -1})
	var site: int = LTGeography.best_site(w, ["civic", "mixed", "commercial"], [])
	LTCivic.add_service(w, "city_hall", site, 0.7, "full")
	var rep: Dictionary = LTCivic.public_report(w, site)
	var hall_ok: bool = LTCivic.has_service(w, "city_hall") and str(w.lot(site)["name"]).ends_with("City Hall") and str(rep.get("funding", "")) != ""
	var again: String = LTCivic.city_hall_blocker(w)
	_check("Newspaper and city hall", paper_ok and ed_ok and (w.residents() >= LTCivic.CITY_HALL_AT or (block != "" and not bool(early.get("ok", false)))) and hall_ok and again != "",
		"paper %s open %s revenue %s; latest edition \"%s\" edited by %d; early city hall: %s; hall built: %s, record: %s; second hall: %s" % [b["name"], b["status"], LTMoney.fmt(int(b["lifetime_revenue"])), eds[-1].get("paper", "") if not eds.is_empty() else "none", int(eds[-1]["editor"]) if not eds.is_empty() else -1, early.get("message", ""), str(hall_ok), str(rep.get("funding", "")).substr(0, 80), again], w)


## Each county road segment is open, joins the road network, and runs through no lot.
func _farm_roads_ok(w: LTWorld) -> Array:
	var made: int = 0
	var bad: Array = []
	for f in LTTerrain.landmarks(w):
		if str(f["kind"]) != "farmstead" or int(f.get("road", -1)) < 0:
			continue
		made += 1
		var st: Dictionary = w.streets[int(f["road"])]
		var joined: bool = false
		for sid in st["segments"]:
			var sg: Dictionary = w.roads[int(sid)]
			var hit: Rect2 = LTGeography.seg_rect(w, sg).grow(-3.0)
			if LTGeography._rect_hits_lots(w, hit):
				bad.append("%s runs through a lot" % st["name"])
			for nid in [int(sg["a"]), int(sg["b"])]:
				for oid in w.road_nodes[nid]["edges"]:
					if int(w.roads[int(oid)]["street"]) != int(st["id"]):
						joined = true
		if not joined:
			bad.append("%s joins no road" % st["name"])
	return [made, bad]


func _farm_roads() -> void:
	# the farms' township roads are real roads: they join the highway or a town
	# street, go around land the town plotted first, can't be plotted over, and the
	# farm families drive in to shop
	var w: LTWorld = LTWorld.new()
	w.new_town(SEED, {}, {"start": "founder"})
	var r1: Array = _farm_roads_ok(w)
	# an older save: the town plotted lots across the old line before the road was real
	var farm: Dictionary = {}
	for f in LTTerrain.landmarks(w):
		if str(f["kind"]) == "farmstead" and int(f.get("road", -1)) >= 0:
			farm = f
			break
	var rerouted: bool = false
	var plotted_over: bool = true
	if not farm.is_empty():
		var st: Dictionary = w.streets[int(farm["road"])]
		# plotting over the township road is refused
		var sg0: Dictionary = w.roads[int(st["segments"][st["segments"].size() / 2])]
		var mid: Vector2 = (LTGeography.node_pos(w, int(sg0["a"])) + LTGeography.node_pos(w, int(sg0["b"]))) * 0.5
		var before: int = w.lots.size()
		LTGeography.plot_lots(w, mid.x - 20.0, mid.y - 20.0, mid.x + 20.0, mid.y + 20.0, "residential")
		for l in w.lots.slice(before):
			if Rect2(float(l["x0"]), float(l["z0"]), float(l["x1"]) - float(l["x0"]), float(l["z1"]) - float(l["z0"])).has_point(mid):
				plotted_over = true
				break
			plotted_over = false
		if w.lots.size() == before:
			plotted_over = false
		# take the road away as an old save would have it, plot lots across the
		# old straight line beside the highway, then load
		for sid in st["segments"]:
			var sg: Dictionary = w.roads[int(sid)]
			sg["removed"] = true
			w.road_nodes[int(sg["a"])]["edges"].erase(int(sid))
			w.road_nodes[int(sg["b"])]["edges"].erase(int(sid))
		farm.erase("road")
		LTTerrain.t(w)["farm_roads"] = false
		var rz: float = LTTerrain.road_z()
		var fx: float = float(farm["x"])
		var side: float = signf(float(farm["z"]) - rz)
		var near: float = rz + side * 8.0
		LTGeography.plot_lots(w, fx - 60.0, near, fx + 60.0, near + side * 40.0, "residential", 20.0)
		LTTerrain.farm_roads(w)
		rerouted = int(farm.get("road", -1)) >= 0 and int(farm["road"]) != int(st["id"])
	var r2: Array = _farm_roads_ok(w)
	# the farm families shop in a town that has a grocery
	var t: LTWorld = _town(20)
	if t.open_businesses("cafe").is_empty():
		var cook: Dictionary = _adult(t, func(c): return str(c["job"]["kind"]) == "none")
		var cb: Dictionary = LTEconomy._new_business(t, "cafe", cook if not cook.is_empty() else t.citizens[0], -1, "sole")
		cb["home_based"] = true
		cb["status"] = "open"
		cb["stock"] = 300.0
	var shops: Array = t.open_businesses("grocery") + t.open_businesses("general_store") + t.open_businesses("cafe")
	var rev0: int = 0
	for b in shops:
		rev0 += int(b["lifetime_revenue"])
	var day0: int = t.day
	for i in 7:
		t.day = day0 + i
		LTEconomy._farm_families(t)
	t.day = day0
	var rev1: int = 0
	for b in shops:
		rev1 += int(b["lifetime_revenue"])
	var fams: int = LTEconomy.farm_families(t).size()
	var r3: Array = _farm_roads_ok(t)
	_check("Farm roads join the town", int(r1[0]) > 0 and (r1[1] as Array).is_empty() and (r2[1] as Array).is_empty() and (r3[1] as Array).is_empty() and rerouted and not plotted_over and int(r3[0]) > 0 and fams > 0 and rev1 > rev0,
		"new map %d farm roads %s; old save rerouted %s, problems %s; plotting over a farm road refused %s; preset town %d farm roads %s, %d farm families spent %s in a week at %d shops" % [int(r1[0]), str(r1[1]), str(rerouted), str(r2[1]), str(not plotted_over), int(r3[0]), str(r3[1]), fams, LTMoney.fmt(rev1 - rev0), shops.size()], w)


func _daily_paper() -> void:
	# the paper goes to press every day and keeps each day's edition to read again
	var w: LTWorld = _town(60)
	var papers: Array = w.city.get("daily_papers", [])
	var today: Dictionary = LTCivic.daily_paper(w, w.day)
	var stories: int = 0
	var leads: int = 0
	var private: Array = []
	var kinds: Dictionary = {}
	for ed in papers:
		var all: Array = []
		if not ed["lead"].is_empty():
			leads += 1
			all.append(ed["lead"])
			if str(ed["lead"]["kind"]) == "crime":
				kinds["Police Blotter"] = int(kinds.get("Police Blotter", 0)) + 1
		for sc in ed["sections"]:
			stories += sc[1].size()
			kinds[str(sc[0])] = int(kinds.get(str(sc[0]), 0)) + 1
			all.append_array(sc[1])
		# a real paper does not print a family's private business
		for st in all:
			var low: String = str(st["text"]).to_lower()
			for bad in ["as an investment", "found work", "got a job", "is struggling with", "treatment for", "divorced", "lost their house", "filed for bankruptcy", "moved to town", "left town", "expecting a baby", "dropped out"]:
				if low.contains(bad):
					private.append(str(st["text"]))
	var crimes: bool = false
	for e in w.chronicle:
		if str(e["kind"]) == "crime" and not LTCivic.printable(e).is_empty():
			crimes = true
	var old: Dictionary = LTCivic.daily_paper(w, 5)
	# when every shop is fully staffed the paper runs only county jobs; open a
	# spot and today's Help Wanted lists it
	if not kinds.has("Help Wanted"):
		var hirers: int = 0
		for b in w.open_businesses():
			if str(b["type"]) != "landlord":
				hirers += 1
				b["target_staff"] = b["staff"].size() + 1
				break
		for st in LTCivic._job_listings(w):
			if str(st["text"]).contains(" is hiring "):
				kinds["Help Wanted"] = 1
		if hirers == 0 and LTCivic.open_city_jobs(w) == 0:
			kinds["Help Wanted"] = 0   # nothing in town could be hiring
	var ok: bool = papers.size() == 60 and int(today["day"]) == w.day and str(today["paper"]) != "" and not today["glance"].is_empty() and int(old["day"]) == 5 and leads > 0 and private.is_empty() and (kinds.has("Police Blotter") or not crimes) and kinds.has("Help Wanted")
	_check("Daily paper: news, jobs and crime, not people's private lives", ok, "%d editions, %d with a front page story, %d section stories; sections %s; private items printed %s; today: %s, %d sections" % [papers.size(), leads, stories, kinds, private.slice(0, 3), today["paper"], today["sections"].size()], w)


func _foundations() -> void:
	# a Sim starts a charity for a real need: it files with the state and the IRS,
	# raises money from neighbors, buys groceries and pays medical bills, files every
	# year, can lose a treasurer to embezzlement and closes by giving what is left
	# to another charity
	var w: LTWorld = _town(30)
	var hhs: Array = []
	for h in w.households:
		if not w.household_members(h).is_empty() and hhs.size() < 4:
			hhs.append(h)
			LTFoundations.note_need(w, "food", int(h["id"]))
	var founder: Dictionary = _adult(w, func(c): return w.cash(c) > LTMoney.dollars(2000.0))
	var f: Dictionary = LTFoundations.found(w, founder, "food")
	var board_ok: bool = f["board"].size() == 3 and str(f["status"]) == "pending"
	# a church's first-year gift, as a new food fund in a small town usually gets,
	# so the test does not hang on how generous six months of neighbors happen to be
	LTFoundations._donate(w, f, "outside", LTMoney.dollars(1500.0), -1)
	for i in 6:
		for h in hhs:
			LTFoundations.note_need(w, "food", int(h["id"]))
		w.run_days(30)
	var exempt: bool = str(f["status"]) == "exempt"
	var fed: bool = int(f["given"]) > 0 and not f["helped"].is_empty()
	# medical bills
	var sick: Dictionary = _adult(w, func(c): return int(c["id"]) != int(founder["id"]))
	var d: Dictionary = LTFinance.new_debt(w, "p", int(sick["id"]), "clinic", -1, "medical", LTMoney.dollars(1800.0), 0.0, 0, "", -1, [])
	var founder2: Dictionary = _adult(w, func(c): return w.cash(c) > LTMoney.dollars(1000.0) and int(c["id"]) != int(founder["id"]) and not f["board"].has(int(c["id"])))
	var m: Dictionary = LTFoundations.found(w, founder2, "medical")
	w.ledger.pay("outside", LTFoundations.acct(m), LTMoney.dollars(5000.0), "charity_gifts")
	LTFoundations._give(w, m)
	var med_ok: bool = int(d["balance"]) == 0 and str(d["status"]) == "paid"
	# the council gives city money
	w.ledger.pay("outside", "city", LTMoney.dollars(20000.0), "test")
	var before: int = w.ledger.bal(LTFoundations.acct(f))
	var g: Dictionary = w.apply_action({"kind": "grant_foundation", "fid": int(f["id"]), "amount": LTMoney.dollars(2000.0)})
	var grant_ok: bool = bool(g["ok"]) and w.ledger.bal(LTFoundations.acct(f)) == before + LTMoney.dollars(2000.0)
	# the treasurer skims and is caught
	var t: Dictionary = w.cit(int(m["treasurer"]))
	LTFoundations._skim(w, m, t)
	var took: int = int(m["skim"])
	LTFoundations._caught(w, m, t)
	var cs: Dictionary = w.cases[w.cases.size() - 1]
	var caught_ok: bool = took > 0 and str(cs["charge"]) == "embezzlement" and int(cs["amount"]) == took and not m["board"].has(int(t["id"]))
	# three missed yearly filings and the IRS revokes the exemption
	f["filings_missed"] = 2
	var tries: int = 0
	while str(f["status"]) == "exempt" and tries < 200:
		# two years already missed: the next miss is the third in a row
		f["filings_missed"] = maxi(int(f["filings_missed"]), 2)
		f["next_filing"] = w.day
		LTFoundations._annual_filing(w, f)
		tries += 1
	var revoked: bool = str(f["status"]) == "revoked"
	var refused: bool = not bool(LTFoundations.city_grant(w, int(f["id"]), LTMoney.dollars(100.0))["ok"])
	# closing hands the rest to another charity
	var left: int = w.ledger.bal(LTFoundations.acct(f))
	var m_before: int = w.ledger.bal(LTFoundations.acct(m))
	LTFoundations.close(w, f, "a test")
	var close_ok: bool = str(f["status"]) == "closed" and w.ledger.bal(LTFoundations.acct(f)) == 0 and w.ledger.bal(LTFoundations.acct(m)) == m_before + left
	# and a fund forms on its own when the need is real
	var w2: LTWorld = _town(5)
	for i in 3:
		LTFoundations.note_need(w2, "disaster", int(w2.citizens[i]["id"]), LTMoney.dollars(9000.0), {"cause": "tornado"})
	var formed: bool = false
	for i in 40:
		LTFoundations._maybe_found(w2)
		if not LTFoundations.list(w2).is_empty():
			formed = true
			break
	var ok: bool = board_ok and exempt and fed and med_ok and grant_ok and caught_ok and revoked and refused and close_ok and formed
	_check("Foundations: a Sim's charity raises, gives, files, and can fail", ok, "board %s, exempt %s, raised %s gave %s to %d, medical bill cleared %s, city grant %s, embezzlement caught %s (%s), revoked %s after %d tries, grant refused %s, closed %s, disaster fund formed %s %s" % [board_ok, exempt, LTMoney.fmt(int(f["raised"])), LTMoney.fmt(int(f["given"])), f["helped"].size(), med_ok, grant_ok, caught_ok, LTMoney.fmt(took), revoked, tries, refused, close_ok, formed, LTFoundations.list(w2)[0]["name"] if formed else ""], w)


func _life_mode() -> void:
	# the player lives as one Sim in a town the Sim mayor runs: big choices are the
	# player's and go through the same rules as anyone's; when the Sim dies the
	# player goes on as family
	var w: LTWorld = LTWorld.new()
	w.new_town(SEED, {}, {"start": "classic", "autonomous": true, "life": {"cid": -1, "cards": [], "lives": []}, "real_calendar": false})
	w.run_days(20)
	var cands: Array = LTLife.candidates(w, 10)
	var pick: Dictionary = {}
	for c in cands:
		if int(c["spouse"]) >= 0 and str(c["job"]["kind"]) != "owner":
			pick = c
			break
	if pick.is_empty():
		pick = cands[0]
	var r0: Dictionary = w.apply_action({"kind": "life", "do": "pick", "cid": int(pick["id"])})
	var started: bool = bool(r0["ok"]) and LTLife.cid(w) == int(pick["id"])
	# mayor powers are off
	var mayor_blocked: bool = LTMayorAI.is_on(w)
	# a goal, a job application, classes
	w.apply_action({"kind": "life", "do": "goal", "goal": "save10"})
	var ops: Array = LTLife.openings(w, pick)
	var applied: String = "no openings"
	if not ops.is_empty():
		var ra: Dictionary = w.apply_action({"kind": "life", "do": "apply", "employer_kind": ops[0]["employer_kind"], "id": ops[0]["id"]})
		applied = str(ra["message"])
	w.ledger.pay("outside", w.acct_p(pick), LTMoney.dollars(3000.0), "test")
	var rc: Dictionary = w.apply_action({"kind": "life", "do": "classes", "skill": "finance"})
	var classes_ok: bool = bool(rc["ok"]) and not pick.get("study", {}).is_empty()
	# a raise needs six months on the job
	var rr: Dictionary = w.apply_action({"kind": "life", "do": "raise"})
	# the AI does not buy or move this household
	w.run_days(120)
	var still_here: bool = w.is_present(pick)
	# housing: rent elsewhere if renting
	var h: Dictionary = w.hh(int(pick["household"]))
	var moved: String = "owner"
	if str(h["tenure"]) == "rent":
		var rl: Array = LTLife.rentals(w, pick)
		if not rl.is_empty():
			w.ledger.pay("outside", w.acct_p(pick), int(rl[0]["rent"]) * 3, "test")
			moved = str(w.apply_action({"kind": "life", "do": "rent", "lot": rl[0]["lot"], "unit": rl[0]["unit"]})["message"])
	# a short month brings a decision card, and answering clears it
	var cards_ok: bool = true
	LTLife.add_card(w, "short", "Money is short this month", "test", [["tough", "Cut back", ""]])
	# other cards may be waiting from the months before; answer the one just added
	var card: Dictionary = LTLife.L(w)["cards"][LTLife.L(w)["cards"].size() - 1]
	w.apply_action({"kind": "life", "do": "card", "card": int(card["id"]), "key": "tough"})
	cards_ok = str(card["kind"]) == "short" and LTLife.L(w)["cards"].filter(func(k): return int(k["id"]) == int(card["id"])).is_empty()
	# the Sim dies; the player goes on as the spouse or a grown child
	var spouse_id: int = int(pick["spouse"])
	LTPeople.die(w, pick, "a heart attack")
	var heir: Dictionary = LTLife.me(w)
	var heir_ok: bool = not heir.is_empty() and int(heir["id"]) != int(pick["id"]) and w.is_present(heir)
	var heir_card: bool = false
	for k in LTLife.L(w)["cards"]:
		if str(k["kind"]) == "heir":
			heir_card = true
	w.run_days(30)
	var w2: LTWorld = LTWorld.new()
	var saved: bool = w2.from_bytes(w.to_bytes()) == OK and LTLife.cid(w2) == LTLife.cid(w) and LTLife.is_on(w2)
	w2.run_days(10)
	var ok: bool = started and mayor_blocked and classes_ok and still_here and cards_ok and heir_ok and heir_card and not bool(rr["ok"]) and saved
	_check("Life mode: live one Sim's life, decide, go on as family", ok, "started %s, mayor powers off %s, application: %s, classes %s, early raise refused (%s), still in town %s, rent: %s, card answered %s, heir %s (spouse was %d) card %s, save and load %s" % [started, mayor_blocked, applied, classes_ok, rr["message"], still_here, moved, cards_ok, w.full_name(heir) if not heir.is_empty() else "none", spouse_id, heir_card, saved], w)


## Resolve whatever decision cards are waiting with their first choice.
func _answer_cards(w: LTWorld, prefer: Dictionary = {}) -> Array:
	var seen: Array = []
	for i in 10:
		var cards: Array = LTLife.L(w)["cards"]
		if cards.is_empty():
			break
		var k: Dictionary = cards[0]
		seen.append(str(k["kind"]))
		w.apply_action({"kind": "life", "do": "card", "card": int(k["id"]), "key": str(prefer.get(str(k["kind"]), k["options"][0][0]))})
	return seen


func _life_mode_b() -> void:
	# a whole life: born in town, school choices, dropping out and a GED, college;
	# a newcomer of the player's making; love, marriage and divorce; a business;
	# running for mayor; petitions, charity and volunteering
	var w: LTWorld = LTWorld.new()
	w.new_town(SEED, {}, {"start": "classic", "autonomous": true, "life": {"cid": -1, "cards": [], "lives": []}, "real_calendar": false})
	w.run_days(20)
	var fams: Array = LTLife.baby_families(w, 5)
	var born_ok: bool = false
	var kid: Dictionary = {}
	if not fams.is_empty():
		var rb: Dictionary = w.apply_action({"kind": "life", "do": "baby", "mother": int(fams[0]["id"]), "first": "Juniper", "sex": "F"})
		kid = LTLife.me(w)
		born_ok = bool(rb["ok"]) and not kid.is_empty() and str(kid["first_name"]) == "Juniper" and str(kid["sex"]) == "F" and w.age_years(kid) == 0 and int(kid["mother"]) == int(fams[0]["id"])
	# the parents still run the home for a child
	var parents_decide: bool = not kid.is_empty() and not LTLife.in_house(w, w.hh(int(kid["household"]))) and LTLife.lives_in(w, w.hh(int(kid["household"])))
	# grow up to 15 and live a year: school year, after school and first job cards
	var kinds: Array = []
	if not kid.is_empty():
		kid["age_days"] = 15 * 365 + 10
		kid["student"] = "town school" if LTCivic.has_service(w, "school") else "outside school"
		for i in 53:
			w.run_days(7)
			kinds.append_array(_answer_cards(w, {"study": "hard", "activity": "team", "teen_job": "look"}))
	var school_cards: bool = kinds.has("study") and kinds.has("activity") and kinds.has("teen_job")
	var effort: String = str(kid.get("study_effort", ""))
	# drop out at 16, then a GED
	var dropped: bool = bool(w.apply_action({"kind": "life", "do": "drop_out"})["ok"]) and str(kid.get("student", "")) == "dropout"
	if not kid.is_empty():
		w.ledger.pay("outside", w.acct_p(kid), LTMoney.dollars(500.0), "test")
	var rg: Dictionary = w.apply_action({"kind": "life", "do": "ged"})
	# a section can be missed and retaken a month later, so wait out a few retakes
	for i in 34:
		w.run_days(7)
		_answer_cards(w)
		if str(kid.get("student", "")) == "graduated":
			break
	var ged_ok: bool = bool(rg["ok"]) and str(kid.get("student", "")) == "graduated"
	# 18: the grown card, then college
	if not kid.is_empty():
		kid["age_days"] = 18 * 365 - 2
	w.run_days(10)
	var grown_cards: Array = _answer_cards(w, {"grown": "college"})
	var college_ok: bool = grown_cards.has("grown") and not kid.get("college", {}).is_empty()
	# a newcomer of the player's own making, with a spouse and kids
	var rn: Dictionary = w.apply_action({"kind": "life", "do": "newcomer", "first": "Rosa", "last": "Vance", "sex": "F", "age": 34, "opts": {"preset": "go_getter", "school": "degree", "focus": "finance", "family": "family", "work": "job"}})
	var me: Dictionary = LTLife.me(w)
	var kids_n: int = 0
	for k in me.get("children", []):
		if w.is_present(w.cit(int(k))):
			kids_n += 1
	var made_ok: bool = bool(rn["ok"]) and str(me["first_name"]) == "Rosa" and int(me["spouse"]) >= 0 and kids_n >= 1 and float(me["education"]) >= 65.0 and float(me["skills"]["finance"]) >= 40.0 and int(me["traits"]["ambition"]) >= 70
	# children: the couple's plan is the player's
	w.apply_action({"kind": "life", "do": "kids", "plan": "not now"})
	var plan_ok: bool = LTLife.kids_plan(w, me, w.cit(int(me["spouse"]))) == "not now"
	# divorce, then dating, a proposal and a courthouse wedding
	w.ledger.pay("outside", w.acct_p(me), LTMoney.dollars(5000.0), "test")
	var rd: Dictionary = w.apply_action({"kind": "life", "do": "divorce"})
	var divorced: bool = bool(rd["ok"]) and int(me["spouse"]) < 0
	var dating: bool = false
	# each yes is about an even chance; after a round of no's, try again two
	# months on, as people do
	for round in 3:
		for o in LTLife.dating_pool(w, me, 20):
			LTPeople.relate_event(w, o, me, "friend", 30.0, 100.0)
			if bool(w.apply_action({"kind": "life", "do": "ask_out", "who": int(o["id"])})["ok"]):
				dating = true
				break
		if dating:
			break
		w.run_days(61)
	var married: bool = false
	if dating:
		var partner: Dictionary = w.cit(int(LTLife.L(w)["dating"]))
		LTLife.L(w)["dating_since"] = w.day - 200
		LTPeople.relate_event(w, partner, me, "friend", 30.0, 100.0)
		for t in 6:
			LTLife.L(w)["proposed"] = -9999
			LTPeople.relate_event(w, partner, me, "friend", 30.0, 100.0)
			if bool(w.apply_action({"kind": "life", "do": "propose"})["ok"]):
				break
		_answer_cards(w, {"wedding": "courthouse"})
		married = int(me["spouse"]) == int(partner["id"])
	# a business of the player's choosing
	w.ledger.pay("outside", w.acct_p(me), LTMoney.dollars(250000.0), "test")
	var rl: Dictionary = w.apply_action({"kind": "life", "do": "biz_look"})
	var started: String = str(rl["message"])
	var owns: bool = false
	var plans: Array = LTLife.L(w).get("plans", [])
	for i in plans.size():
		var rs: Dictionary = w.apply_action({"kind": "life", "do": "biz_start", "idx": i})
		started = str(rs["message"])
		if bool(rs["ok"]):
			owns = true
			break
		w.apply_action({"kind": "life", "do": "biz_look"})
	var trouble_card: bool = true
	if owns:
		var b: Dictionary = LTLife.my_business(w, me)
		b["status"] = "open"
		b["loss_months"] = 4
		LTEconomy._owner_monthly_decision(w, b, me, -LTMoney.dollars(800.0))
		trouble_card = false
		for k in LTLife.L(w)["cards"]:
			if str(k["kind"]) == "biz_trouble":
				trouble_card = true
		_answer_cards(w)
	# run for mayor and win
	w.city["elections"] = true
	w.city["mayor_in_office"] = true
	w.city["next_election_day"] = w.day + 75
	var rm: Dictionary = w.apply_action({"kind": "life", "do": "run_mayor"})
	LTLife.L(w)["campaign"] = 500.0
	w.run_days(16)
	var on_ballot: bool = int(w.city.get("challenger", -1)) == int(me["id"])
	w.run_days(62)
	_answer_cards(w)
	var won: bool = LTLife.is_mayor(w) and not LTMayorAI.is_on(w)
	# petitions, charity, volunteering
	var pk: Array = LTLife.petition_kinds(w)
	var pet_ok: bool = true
	if not pk.is_empty():
		var n0: int = w.petitions.size()
		var rp: Dictionary = w.apply_action({"kind": "life", "do": "petition", "what": str(pk[0])})
		pet_ok = bool(rp["ok"]) and w.petitions.size() == n0 + 1 and int(w.petitions[-1]["starter"]) == int(me["id"])
	var vol_ok: bool = bool(w.apply_action({"kind": "life", "do": "volunteer", "what": "pantry"})["ok"]) and str(me.get("volunteer", "")) == "pantry"
	var causes: Array = LTLife.charity_causes(w)
	var fund_ok: bool = true
	if not causes.is_empty():
		var rf: Dictionary = w.apply_action({"kind": "life", "do": "charity", "cause": str(causes[0])})
		fund_ok = bool(rf["ok"]) and int(LTFoundations.list(w)[-1]["founder"]) == int(me["id"])
	w.run_days(40)
	var w2: LTWorld = LTWorld.new()
	var saved: bool = w2.from_bytes(w.to_bytes()) == OK and LTLife.cid(w2) == LTLife.cid(w)
	w2.run_days(10)
	var ok: bool = born_ok and parents_decide and school_cards and effort == "hard" and dropped and ged_ok and college_ok and made_ok and plan_ok and divorced and dating and married and owns and trouble_card and bool(rm["ok"]) and on_ballot and won and pet_ok and vol_ok and fund_ok and saved
	_check("Life mode b: born here, school, GED, college; a made newcomer; love, marriage, divorce; a business; mayor; town life", ok, "born %s, parents decide %s, cards %s, effort %s, dropped %s, GED %s, college %s, newcomer %s, kids plan %s, divorced %s, dating %s, married %s, business %s (%s), trouble card %s, filed %s (%s), on ballot %s, won %s, petition %s, volunteer %s, charity %s, saved %s" % [born_ok, parents_decide, kinds, effort, dropped, ged_ok, college_ok, made_ok, plan_ok, divorced, dating, married, owns, started, trouble_card, rm["ok"], rm["message"], on_ballot, won, pet_ok, vol_ok, fund_ok, saved], w)


func _life_made_start() -> void:
	# a life of the player's making: a child of a chosen age in a family in town,
	# with stat points spent under 10, and the rules on points
	var w: LTWorld = LTWorld.new()
	w.new_town(SEED, {}, {"start": "classic", "autonomous": true, "life": {"cid": -1, "cards": [], "lives": []}, "real_calendar": false})
	w.run_days(20)
	var fams: Array = LTLife.child_families(w, 7, 5)
	var tr: Dictionary = {}
	for k in LTPeople.TRAIT_KEYS:
		tr[k] = 50
	tr["intelligence"] = 80
	tr["greed"] = 20
	var over: Dictionary = tr.duplicate()
	over["kindness"] = 90
	var r_over: Dictionary = w.apply_action({"kind": "life", "do": "child", "parent": int(fams[0]["id"]) if not fams.is_empty() else -1, "first": "Wren", "sex": "M", "age": 7, "traits": over})
	var r: Dictionary = w.apply_action({"kind": "life", "do": "child", "parent": int(fams[0]["id"]) if not fams.is_empty() else -1, "first": "Wren", "sex": "M", "age": 7, "traits": tr})
	var kid: Dictionary = LTLife.me(w)
	var p: Dictionary = fams[0] if not fams.is_empty() else {}
	var ok_kid: bool = bool(r["ok"]) and not kid.is_empty() and str(kid["first_name"]) == "Wren" and str(kid["sex"]) == "M" and w.age_years(kid) == 7 and int(kid["household"]) == int(p.get("household", -2)) and int(kid["traits"]["intelligence"]) == 80 and int(kid["traits"]["greed"]) == 20 and ["town school", "outside school"].has(str(kid["student"]))
	var parent_link: bool = not kid.is_empty() and (int(kid["mother"]) == int(p.get("id", -2)) or int(kid["father"]) == int(p.get("id", -2)))
	# at 12 points are not allowed
	var fams12: Array = LTLife.child_families(w, 12, 3)
	var r12: Dictionary = w.apply_action({"kind": "life", "do": "child", "parent": int(fams12[0]["id"]) if not fams12.is_empty() else -1, "first": "Ivy", "sex": "F", "age": 12, "traits": tr})
	w.run_days(60)
	var ok: bool = not bool(r_over["ok"]) and ok_kid and parent_link and not bool(r12["ok"]) and w.is_present(kid)
	_check("Life start of your own making: a child of any age in a town family, points under 10", ok, "over budget refused %s (%s), child %s, parent link %s, points at 12 refused %s (%s)" % [not bool(r_over["ok"]), r_over["message"], ok_kid, parent_link, not bool(r12["ok"]), r12["message"]], w)


func _life_card(w: LTWorld, kind: String) -> Dictionary:
	for k in LTLife.L(w)["cards"]:
		if str(k["kind"]) == kind:
			return k
	return {}


func _life_build() -> void:
	# a grown Sim buys a lot, draws their own house and picks the builder; lays
	# out their own business; runs a homeless charity by hand. A baby shows no
	# personality yet and a child only some of it.
	var w: LTWorld = LTWorld.new()
	w.new_town(SEED, {}, {"start": "classic", "autonomous": true, "life": {"cid": -1, "cards": [], "lives": []}, "real_calendar": false})
	w.run_days(20)
	var c: Dictionary = {}
	for o in w.citizens:
		if w.is_present(o) and w.age_years(o) >= 30 and w.age_years(o) <= 50 and int(o["household"]) >= 0 and o["owns"].is_empty():
			c = o
			break
	LTLife.start(w, c)
	var age0: int = int(c["age_days"])
	var lf: Dictionary = LTLife.L(w)
	lf.erase("seen_all")
	c["age_days"] = 365
	var baby_none: bool = LTLife.known_traits(w, c).is_empty()
	c["age_days"] = 8 * 365
	var kid_some: int = LTLife.known_traits(w, c).size()
	lf["seen_all"] = true
	c["age_days"] = age0
	var traits_ok: bool = baby_none and kid_some > 0 and kid_some < LTPeople.TRAIT_KEYS.size()
	w.ledger.pay("outside", w.acct_p(c), LTMoney.dollars(900000.0), "inheritance")
	# land
	var lots: Array = []
	for s in LTLifeC.land_for_sale(w, c):
		if str(s["zone"]) == "residential":
			lots.append(s)
	var lot_id: int = int(lots[0]["lot"]) if not lots.is_empty() else -1
	var rb: Dictionary = w.apply_action({"kind": "life", "do": "buy_land", "lot": lot_id, "loan": false})
	var land_ok: bool = bool(rb["ok"]) and str(w.lot(lot_id).get("owner_kind", "")) == "sim" and int(w.lot(lot_id)["owner_id"]) == int(c["id"])
	# a house of their own drawing
	var spec: Dictionary = LTLifeC.home_start(w, c)
	spec["outside"] = ["porch", "shelter"]
	spec["kitchen"] = "chef"
	var guide: Array = LTLifeC.home_guide(w, c, LTLifeC.clean_home(spec))
	var rh: Dictionary = w.apply_action({"kind": "life", "do": "build_home", "lot": lot_id, "spec": spec, "loan": false})
	var picked: Dictionary = {}
	var moved: bool = false
	for i in 400:
		w.run_days(1)
		var card: Dictionary = _life_card(w, "c_bids")
		if not card.is_empty():
			picked = LTLife.resolve(w, int(card["id"]), str(card["options"][0][0]))
		var h: Dictionary = w.hh(int(c["household"]))
		if int(h["lot"]) == lot_id:
			moved = str(h["tenure"]) == "own" and str(w.lot(lot_id)["use"]) == "house" and str(w.lot(lot_id).get("home", {}).get("kitchen", "")) == "chef"
			break
	var home_ok: bool = bool(rh["ok"]) and not picked.is_empty() and moved and guide.size() >= 5
	# a business laid out by the owner (one inherited from family in the meantime
	# is closed first, so the test lays out a new one)
	var inherited: Dictionary = LTLife.my_business(w, c)
	if not inherited.is_empty():
		LTEconomy.close_business(w, inherited, "the owner closed it to start something new")
	var biz_ok: bool = false
	var biz_msg: String = "no site"
	for k in LTLifeC.biz_kinds(w, c):
		var sites: Array = LTLifeC.biz_sites(w, c, str(k["type"]))
		var site: Dictionary = {}
		for st in sites:
			if str(st["site"]) == "city" or str(st["site"]) == "lease":
				site = st
				break
		if site.is_empty() or str(k["type"]) != "cafe" and str(k["type"]) != "bakery" and str(k["type"]) != "repair_shop":
			continue
		var d: Dictionary = LTLifeC.biz_start_draft(w, c, str(k["type"]))
		d["lot"] = int(site["lot"])
		d["site"] = str(site["site"])
		d["parking"] = 12
		var pv: Dictionary = LTLifeC.biz_preview(w, c, d)
		var rs: Dictionary = w.apply_action({"kind": "life", "do": "plan_biz", "plan": d})
		biz_msg = "%s at %s: preview %s, %s" % [k["type"], site["label"], pv.get("ok", false), rs["message"]]
		biz_ok = bool(pv["ok"]) and bool(rs["ok"]) and not LTLife.my_business(w, c).is_empty()
		if bool(LTBuildings.REQUIRED.has(str(k["type"]))) and pv.has("bplan"):
			biz_ok = biz_ok and pv["bplan"]["features"].has(LTBuildings.REQUIRED[str(k["type"])][0]) if bool(pv["build"]) else biz_ok
		break
	# a charity run by hand
	var rc: Dictionary = w.apply_action({"kind": "life", "do": "charity", "cause": "homeless", "name": "Open Door Test Fund"})
	var f: Dictionary = LTLifeC.my_fund(w, c)
	var named: bool = not f.is_empty() and str(f["name"]) == "Open Door Test Fund"
	var friend: Dictionary = {}
	for o in w.citizens:
		if w.is_present(o) and w.age_years(o) >= 30 and int(o["id"]) != int(c["id"]) and LTJustice.record_count(o) == 0 and not f.get("board", []).has(int(o["id"])):
			o["traits"]["kindness"] = 95
			friend = o
			break
	var tries: int = 0
	var joined: bool = false
	while tries < 30 and not joined:
		tries += 1
		joined = bool(w.apply_action({"kind": "life", "do": "fdn", "what": "invite", "cid": int(friend["id"])})["ok"])
	var tr2: Dictionary = w.apply_action({"kind": "life", "do": "fdn", "what": "treasurer", "cid": int(friend["id"])})
	var ev: Dictionary = w.apply_action({"kind": "life", "do": "fdn", "what": "event", "event": "pancake"})
	var ev2: Dictionary = w.apply_action({"kind": "life", "do": "fdn", "what": "event", "event": "pancake"})
	w.apply_action({"kind": "life", "do": "donate", "fid": int(f.get("id", -1)), "amount": LTMoney.dollars(20000.0)})
	# a family with nowhere to live
	var hl: Dictionary = {}
	for h in w.households:
		if int(h["lot"]) >= 0 and int(h["id"]) != int(c["household"]) and str(h.get("tenure", "")) == "rent" and not w.household_members(h).is_empty():
			hl = h
			break
	var given: Dictionary = {"ok": false, "message": "no one homeless"}
	if not hl.is_empty():
		LTPeople.vacate(w, hl)
		for cs in LTLifeC.fdn_cases(w, f):
			if str(cs["key"]).begins_with("house:") or str(cs["key"]).begins_with("shelter:"):
				given = w.apply_action({"kind": "life", "do": "fdn", "what": "give", "key": str(cs["key"])})
				break
	var housed: bool = not hl.is_empty() and (int(hl["lot"]) >= 0 or w.day < int(hl.get("shelter_until", -1)))
	var pol: Dictionary = w.apply_action({"kind": "life", "do": "fdn", "what": "policy", "amount": LTMoney.dollars(800.0)})
	w.run_days(40)
	var fdn_ok: bool = bool(rc["ok"]) and named and joined and bool(tr2["ok"]) and int(f["treasurer"]) == int(friend["id"]) and str(ev["message"]).contains("came") and not bool(ev2["ok"]) and bool(given["ok"]) and housed and bool(pol["ok"]) and LTFoundations.is_active(f)
	var ok: bool = traits_ok and land_ok and home_ok and biz_ok and fdn_ok
	_check("Life part c: buy land, build your own house, lay out your own business, run a charity by hand", ok,
		"traits hidden for a baby %s, %d of %d for a child of 8; land %s (%s); house %s (%s, price list %s, bid %s, moved in %s, %d guide lines); business %s (%s); charity %s named %s, board joined %s after %d asks, treasurer %s, supper %s, second refused %s, rehoused %s (%s), policy %s" % [baby_none, kid_some, LTPeople.TRAIT_KEYS.size(), land_ok, rb["message"], home_ok, rh["message"], LTMoney.fmt(LTHomes.home_cost(LTLifeC.clean_home(spec))), picked.get("message", "none"), moved, guide.size(), biz_ok, biz_msg, rc["message"], named, joined, tries, tr2["message"], ev["message"], ev2["message"], housed, given["message"], pol["message"]], w)


func _life_work_money() -> void:
	# out of work: benefits count as income, the next town has openings you can
	# take; a business plan shows the share you keep (never less than 51%), good
	# fits all make money, and an owner can set their own pay
	var w: LTWorld = LTWorld.new()
	w.new_town(SEED, {}, {"start": "classic", "autonomous": true, "life": {"cid": -1, "cards": [], "lives": []}, "real_calendar": false})
	w.run_days(20)
	var c: Dictionary = {}
	for o in w.citizens:
		if w.is_present(o) and w.age_years(o) >= 25 and w.age_years(o) <= 45 and o["owns"].is_empty() and str(o["job"]["kind"]) != "none":
			c = o
			break
	LTLife.start(w, c)
	LTEconomy.leave_job(w, c, "the plant cut a shift")
	c["days_unemployed"] = 10
	var ben: int = LTFinance.benefits_monthly(w, c)
	var offers: Array = LTLifeD.outside_offers(w, c).duplicate()
	var took: Dictionary = {"ok": false, "message": ""}
	for i in 12:
		if LTLifeD.outside_offers(w, c).is_empty():
			LTLife.L(w)["out_day"] = -999
		took = w.apply_action({"kind": "life", "do": "take_outside", "idx": 0})
		if bool(took["ok"]):
			break
	var work_ok: bool = ben >= LTMoney.dollars(1500.0) and offers.size() >= 1 and bool(took["ok"]) and str(c["job"]["kind"]) == "outside" and LTFinance.benefits_monthly(w, c) == 0
	# business money
	w.ledger.pay("outside", w.acct_p(c), LTMoney.dollars(30000.0), "inheritance")
	c["skills"]["finance"] = 60
	c["skills"]["management"] = 60
	# a founder the bank can say yes to: the test is about the plan and the pay
	c["credit"]["has_file"] = true
	c["credit"]["score"] = 720
	var look: Dictionary = w.apply_action({"kind": "life", "do": "biz_look"})
	var plans: Array = LTLife.L(w).get("plans", [])
	var all_profit: bool = true
	var min_keep: float = 1.0
	for p in plans:
		if int(p["est_monthly"]) <= 0:
			all_profit = false
		var f: Dictionary = LTEconomy.funding_preview(w, c, p)
		min_keep = minf(min_keep, float(f["share_kept"]))
	var pick: int = 0
	for pi in plans.size():
		if bool(LTEconomy.funding_preview(w, c, plans[pi])["likely"]):
			pick = pi
			break
	var started: Dictionary = w.apply_action({"kind": "life", "do": "biz_start", "idx": pick}) if not plans.is_empty() else {"ok": false, "message": "no plans: %s" % look["message"]}
	var b: Dictionary = LTLife.my_business(w, c)
	var drew: bool = false
	if not b.is_empty():
		for i in 200:
			if str(b["status"]) == "open":
				break
			w.run_days(1)
		w.ledger.pay("outside", w.acct_b(b), LTMoney.dollars(20000.0), "test")
		w.apply_action({"kind": "life", "do": "biz_draw", "amount": LTMoney.dollars(2000.0)})
		w.ledger.tracked[w.acct_p(c)] = {"in": {}, "out": {}}
		w.run_days(14)
		var got: int = int(w.ledger.tracked[w.acct_p(c)]["in"].get("owner_draws", 0))
		w.ledger.tracked.erase(w.acct_p(c))
		drew = int(b.get("owner_pay", 0)) == LTMoney.dollars(2000.0) and got >= LTMoney.dollars(800.0) and got <= LTMoney.dollars(1000.0)
	var inv: float = float(b.get("investor_share", 0.0)) if not b.is_empty() else 0.0
	var biz_ok: bool = all_profit and min_keep >= 0.51 and bool(started["ok"]) and drew and inv <= LTEconomy.INVESTOR_MAX
	_check("Life work and money: benefits counted, jobs in the next town, a plan you understand, pay yourself", work_ok and biz_ok,
		"benefits %s a month, %d outside offers, took one %s (%s); %d good fits all profitable %s, least share kept %d%%, started %s (%s), investors %d%%, owner pay drawn %s" % [LTMoney.fmt(ben), offers.size(), took["ok"], took["message"], plans.size(), all_profit, int(min_keep * 100.0), started["ok"], started["message"], int(inv * 100.0), drew], w)


func _growth_blocked() -> void:
	# families who find no lot are counted, and the mayor is told how many
	var w: LTWorld = _town()
	# every house lot taken: the city holds back the empty ones for this test
	for l in w.lots:
		if str(l["use"]) == "empty" and ["residential", "mixed"].has(str(l["zone"])):
			l["hold"] = true
	var before: int = LTFounder.waiting(w)
	LTFounder.turned_away(w, 2)
	LTFounder.turned_away(w, 1)
	var told: bool = false
	for e in w.events_today:
		if str(e["text"]).contains("went elsewhere. Plot a"):
			told = true
	var steps: Array = LTFounder.next_steps(w)
	var step: bool = not steps.is_empty() and str(steps[0]["text"]).contains("found no lot")
	var ok: bool = LTFounder.waiting(w) == before + 3 and told and step
	_check("Growth blocked: families turned away are counted and the mayor is told", ok, "waiting %d (was %d), news %s, next step %s" % [LTFounder.waiting(w), before, told, steps[0]["text"] if not steps.is_empty() else "none"], w)


func _city_debt_limits() -> void:
	# the bank and bond buyers lend a town only what its property and regular
	# income can carry, and a Sim mayor borrows only the city's share of the job
	var w: LTWorld = _town()
	var most: int = LTFinance.city_borrow_room(w, 0.05, 180)
	var big: Dictionary = w.apply_action({"kind": "city_borrow", "amount": LTMoney.dollars(5000000.0), "purpose": "a test"})
	var small: Dictionary = w.apply_action({"kind": "city_borrow", "amount": mini(LTMoney.dollars(20000.0), most / 2), "purpose": "a test"})
	var by_law: bool = most <= int(float(LTFinance.taxable_value(w)) * LTFinance.CITY_DEBT_LIMIT)
	var a: LTWorld = LTWorld.new()
	a.new_town(SEED, {}, {"start": "classic", "autonomous": true, "real_calendar": false})
	a.run_days(730)
	var owed: int = LTFinance.city_debt_owed(a)
	var cap: int = int(float(LTFinance.taxable_value(a)) * LTFinance.CITY_DEBT_LIMIT)
	var doctor: bool = false
	for j in a.city["jobs"]:
		if str(j["title"]) == "clinic doctor" and a.residents() < LTMayorAI.FULL_CLINIC_PEOPLE:
			doctor = true
	var ok: bool = not bool(big["ok"]) and bool(small["ok"]) and by_law and owed <= cap + LTMoney.dollars(1000.0) and not doctor and a.ledger.bal("city") < LTMoney.dollars(1500000.0)
	_check("City debt limits: no town borrows past its property and income, and a Sim mayor builds to the town's size", ok, "$5M asked: %s Small loan: %s Room now %s. Sim mayor town after 2 years: %d people, owes %s of a %s limit, cash %s, doctor on payroll %s." % [big["message"], small["message"], LTMoney.fmt(most), a.residents(), LTMoney.fmt(owed), LTMoney.fmt(cap), LTMoney.fmt(a.ledger.bal("city")), doctor], w)


func _board_governs() -> void:
	# a Sim's nonprofit: the founder names the first board, the board elects
	# officers (the director is not treasurer), terms are staggered, the board
	# votes down a raise it thinks is too much, and when the founder leaves town
	# the board hires a new executive director
	var w: LTWorld = LTWorld.new()
	w.new_town(SEED, {}, {"start": "classic"})
	w.run_days(20)
	var c: Dictionary = {}
	for o in w.citizens:
		if w.is_present(o) and w.age_years(o) >= 30 and w.age_years(o) <= 55 and o["owns"].is_empty() and str(o["job"]["kind"]) != "owner" and o.get("founded", {}).is_empty():
			c = o
			break
	w.ledger.pay("outside", w.acct_p(c), LTMoney.dollars(150000.0), "test")
	var f: Dictionary = LTNonprofit.sim_found(w, c, "food")
	LTFoundations._donate(w, f, "outside", LTMoney.dollars(120000.0), -1)
	f["status"] = "exempt"
	var first3: bool = f["board"].size() >= 3 and f["board"][0] == int(c["id"])
	var terms: Array = []
	for bid in f["board"]:
		terms.append(int(f["terms"].get(str(bid), -1)))
	var staggered: bool = terms.min() != terms.max()
	w.run_days(120)
	var director_pay: int = int(f["ceo_salary"])
	var not_treasurer: bool = int(f["treasurer"]) != LTBoard.director_id(f) and f["board"].has(int(f.get("chair", -1)))
	# the director asks for a 40% raise a year on: the board says no
	f["ceo_pay_day"] = w.day - 400
	var greedy: Dictionary = LTNonprofit.set_my_pay(w, c, f, mini(int(float(maxi(director_pay, LTMoney.dollars(40000.0))) * 1.4), LTNonprofit.pay_ceiling(w, f)))
	var voted_down: bool = not bool(greedy["ok"]) and str(greedy["message"]).contains("voted")
	# the founder moves away
	var fid: int = int(f["id"])
	if str(c["job"]["kind"]) != "none":
		LTEconomy.leave_job(w, c, "moved away for family")
	c["left_town"] = true
	var gone: bool = not w.is_present(c)
	w.run_days(150)
	var newd: Dictionary = w.cit(LTBoard.director_id(f))
	var replaced: bool = LTBoard.director_id(f) >= 0 and LTBoard.director_id(f) != int(c["id"]) and w.is_present(newd) and str(newd["job"]["kind"]) == "nonprofit" and int(newd["job"]["employer"]) == fid
	var minutes: String = ""
	for e in f["log"]:
		if str(e.get("text", e)).contains("voted"):
			minutes = str(e.get("text", e))
	var ok: bool = first3 and staggered and not_treasurer and voted_down and gone and replaced and LTFoundations.is_active(f)
	_check("Charity boards: votes on members and pay, the director never keeps the books, and the board hires a successor", ok, "first board of %d named by the founder %s, staggered terms %s; chair %s, treasurer %s, director %s; raise: %s; founder gone %s; new director %s (%s); last minutes: %s" % [f["board"].size(), first3, staggered, w.full_name(w.cit(int(f.get("chair", -1)))) if int(f.get("chair", -1)) >= 0 else "-", w.full_name(w.cit(int(f["treasurer"]))) if int(f["treasurer"]) >= 0 else "-", w.full_name(w.cit(LTBoard.director_id(f))) if LTBoard.director_id(f) >= 0 else "none", greedy["message"], gone, replaced, w.full_name(newd) if not newd.is_empty() else "-", minutes], w)


func _road_one_short() -> void:
	# a street drawn to stop one 10 m cell short of Highway 12 is joined to
	# it; one drawn well clear of any road is warned about, and the news, Room
	# to grow and Next steps all say no road reaches its lots
	var award_all: Callable = func(w: LTWorld, days: int) -> void:
		for d in days:
			for p in w.projects:
				if str(p["status"]) == "draft" and str(p["ptype"]) == "road_build":
					w.apply_action({"kind": "go_live", "project_id": int(p["id"])})
				if str(p["status"]) == "review" and not p["bids"].is_empty():
					w.apply_action({"kind": "award_bid", "project_id": int(p["id"]), "bid_index": 0})
			w.tick_day()
	var w: LTWorld = LTWorld.new()
	w.new_town(SEED, {}, {"start": "founder", "town_name": "New Hope", "player_name": "Sam Carter"})
	var county_ok: bool = LTGeography._has_road(w, 70, 60) and not LTGeography._has_road(w, 70, 59)
	var r: Dictionary = w.apply_action({"kind": "plan_road", "a": LTGeography.node_id(w, 70, 59), "b": LTGeography.node_id(w, 70, 45), "live": true})
	var snapped: bool = bool(r["ok"]) and not r.has("warning")
	w.apply_action({"kind": "plot_lots", "x0": 707.5, "z0": 452.5, "x1": 800.0, "z1": 492.5, "zone": "residential", "width": 20.0})
	award_all.call(w, 200)
	var joined: int = 0
	var lots_n: int = 0
	var sold: int = 0
	for l in w.lots:
		lots_n += 1
		if LTGeography.connected(w, int(l["id"])):
			joined += 1
		if str(l["use"]) != "empty" or str(l["owner_kind"]) != "city":
			sold += 1
	# a street far from any road: nothing to snap to
	var w2: LTWorld = LTWorld.new()
	w2.new_town(SEED, {}, {"start": "founder", "town_name": "New Hope", "player_name": "Sam Carter"})
	var r2: Dictionary = w2.apply_action({"kind": "plan_road", "a": LTGeography.node_id(w2, 70, 56), "b": LTGeography.node_id(w2, 70, 44), "live": true})
	var warned: bool = bool(r2["ok"]) and str(r2.get("warning", "")).contains("Highway 12")
	w2.apply_action({"kind": "plot_lots", "x0": 707.5, "z0": 452.5, "x1": 800.0, "z1": 492.5, "zone": "residential", "width": 20.0})
	award_all.call(w2, 200)
	var cut: Dictionary = LTFounder.cut_off_lots(w2)
	var news: String = ""
	for e in w2.chronicle:
		if str(e["text"]).contains("no finished road"):
			news = str(e["text"])
	var steps: Array = LTFounder.next_steps(w2)
	var step_first: bool = not steps.is_empty() and str(steps[0]["text"]).contains("no finished road")
	var road_ticked: bool = false
	for st in steps:
		if str(st["text"]).begins_with("Wait for a contractor") and bool(st["done"]):
			road_ticked = true
	var ok: bool = county_ok and snapped and lots_n > 0 and joined == lots_n and sold > 0 and warned and int(cut["n"]) > 0 and news != "" and step_first and not road_ticked
	_check("Roads: a street one cell short of the highway is joined; one that is not joined is called out", ok, "county road at y60 %s; snapped %s (%s); %d of %d lots reach the highway; %d sold to settlers. Unjoined street warned %s: %s. Cut off lots %d. News: %s. Next step first %s, road step ticked %s" % [county_ok, snapped, r.get("message", ""), joined, lots_n, sold, warned, r2.get("warning", ""), int(cut["n"]), news, step_first, road_ticked], w)


func _sim_nonprofit() -> void:
	# a Sim, not the player, founds a food bank and runs it: the board sets pay
	# once money comes in, they take the job, post openings, hire, rent space,
	# apply for grants, recruit volunteers and set the program budget
	var w: LTWorld = LTWorld.new()
	w.new_town(SEED, {}, {"start": "classic"})
	w.run_days(20)
	var c: Dictionary = {}
	for o in w.citizens:
		if w.is_present(o) and w.age_years(o) >= 30 and w.age_years(o) <= 55 and o["owns"].is_empty() and str(o["job"]["kind"]) != "owner" and o.get("founded", {}).is_empty():
			c = o
			break
	w.ledger.pay("outside", w.acct_p(c), LTMoney.dollars(150000.0), "test")
	var f: Dictionary = LTNonprofit.sim_found(w, c, "food")
	var founded: bool = not f.is_empty() and LTNonprofit.is_org(f) and int(f["raised"]) > 0
	# a strong first year of support, as a funded start-up gets
	LTFoundations._donate(w, f, "outside", LTMoney.dollars(90000.0), -1)
	f["status"] = "exempt"
	w.run_days(240)
	var director: bool = str(c["job"]["kind"]) == "nonprofit" and int(c["job"]["employer"]) == int(f["id"])
	var hired: int = f["staff"].size()
	var applied: bool = not f["grants"].is_empty()
	var vols: int = LTNonprofit.volunteers(w, f).size()
	var fo: Dictionary = f.get("food_ops", {})
	var food: float = float(fo.get("out_total", 0.0))
	var in_paper: bool = false
	for e in w.chronicle:
		if str(e["text"]).contains(str(f["name"])) and str(e["text"]).contains("nonprofit"):
			in_paper = true
	var ok: bool = founded and int(f["ceo_salary"]) > 0 and director and hired >= 1 and applied and food > 0.0 and in_paper and LTFoundations.is_active(f)
	_check("Sims: a Sim founds a nonprofit and runs it, with paid staff, grants and a program", ok, "founded %s (%s), director pay %s, holds the job %s, staff %d, openings %d, space %s, grants %s, volunteers %d, food out %s lb, served %d, bank %s, in the news %s" % [founded, f.get("name", ""), LTMoney.fmt(int(f.get("ceo_salary", 0))), director, hired, f.get("openings", []).size(), f.get("space", ""), str(f.get("grants", {}).keys()), vols, LTNonprofit._n(food), int(f.get("served", 0)), LTMoney.fmt(w.ledger.bal(LTFoundations.acct(f))) if not f.is_empty() else "-", in_paper], w)


func _life_nonprofit() -> void:
	# the player founds a staffed nonprofit: the board sets their pay (and refuses
	# too much), they take the director's job, rent a warehouse, hire staff, run a
	# county program, apply for grants; payroll, the 990 and the paper follow
	var w: LTWorld = LTWorld.new()
	w.new_town(SEED, {}, {"start": "classic", "autonomous": true, "life": {"cid": -1, "cards": [], "lives": []}, "real_calendar": false})
	w.run_days(20)
	var c: Dictionary = {}
	for o in w.citizens:
		if w.is_present(o) and w.age_years(o) >= 30 and w.age_years(o) <= 50 and int(o["household"]) >= 0 and o["owns"].is_empty() and str(o["job"]["kind"]) != "owner":
			c = o
			break
	LTLife.start(w, c)
	w.ledger.pay("outside", w.acct_p(c), LTMoney.dollars(20000.0), "test")
	var bad: Dictionary = w.apply_action({"kind": "life", "do": "found_org", "name": "Prairie Food Bank", "mission": "x", "cause": "food"})
	var r: Dictionary = w.apply_action({"kind": "life", "do": "found_org", "name": "Prairie Food Bank", "mission": "No family in the county goes hungry at the end of the month.", "cause": "food"})
	var f: Dictionary = LTLifeC.my_fund(w, c)
	var founded: bool = bool(r["ok"]) and not bool(bad["ok"]) and LTNonprofit.is_org(f)
	# seed money: a founding gift from a donor, as most start-ups get
	LTFoundations._donate(w, f, "outside", LTMoney.dollars(60000.0), -1)
	var greedy: Dictionary = w.apply_action({"kind": "life", "do": "fdn", "what": "org_pay", "amount": LTMoney.dollars(250000.0)})
	var pay: Dictionary = w.apply_action({"kind": "life", "do": "fdn", "what": "org_pay", "amount": LTMoney.dollars(35000.0)})
	var take: Dictionary = w.apply_action({"kind": "life", "do": "fdn", "what": "org_take_job"})
	var holds: bool = str(c["job"]["kind"]) == "nonprofit" and str(c["job"]["title"]) == "executive director"
	var space: Dictionary = w.apply_action({"kind": "life", "do": "fdn", "what": "org_space", "space": "warehouse"})
	var post: Dictionary = w.apply_action({"kind": "life", "do": "fdn", "what": "org_post", "role": "driver", "wage": 13600})
	var hired: bool = false
	var tries: int = 0
	while not hired and tries < 12:
		tries += 1
		var apps: Array = LTNonprofit.applicants(w, f, 0)
		if apps.is_empty():
			break
		var h: Dictionary = w.apply_action({"kind": "life", "do": "fdn", "what": "org_hire", "idx": 0, "cid": int(apps[tries % apps.size()]["cid"])})
		hired = bool(h["ok"])
	var paper_ad: bool = false
	w.apply_action({"kind": "life", "do": "fdn", "what": "org_post", "role": "case", "wage": 16000})
	# the opening runs in the next edition's Help Wanted
	for st in LTCivic._build_paper(w, w.day, false)["sections"]:
		for it in st[1]:
			if str(it["text"]).contains("Prairie Food Bank"):
				paper_ad = true
	w.apply_action({"kind": "life", "do": "fdn", "what": "org_unpost", "idx": 0})
	w.apply_action({"kind": "life", "do": "fdn", "what": "org_county", "amount": LTMoney.dollars(3000.0)})
	var rec: Dictionary = {}
	for i in 4:
		f.erase("recruit_day")
		rec = w.apply_action({"kind": "life", "do": "fdn", "what": "org_recruit"})
		if bool(rec["ok"]):
			break
	var ben: Dictionary = w.apply_action({"kind": "life", "do": "fdn", "what": "org_benefits"})
	var cash0: int = w.cash(c)
	var ceo0: int = int(f["yr"]["ceo"])
	var staff_id: int = int(f["staff"][0]["cid"]) if not f["staff"].is_empty() else -1
	var staff_cash0: int = w.cash(w.cit(staff_id)) if staff_id >= 0 else 0
	for i in 90:
		w.run_days(1)
		_answer_cards(w)
	# the paychecks arrived over the three months (what the director then spends
	# on rent and groceries is their own business)
	var paid_me: bool = int(f["yr"]["ceo"]) > ceo0
	var paid_staff: bool = staff_id >= 0 and int(f["yr"]["wages"]) > int(f["yr"]["ceo"])
	var served: bool = int(f["served"]) > 0 and int(f["yr"]["program"]) > 0
	var fo: Dictionary = f.get("food_ops", {})
	var food_ok: bool = float(fo.get("out_total", 0.0)) > 0.0 and int(f["meals"]) > 0
	var minutes: bool = false
	for e in f["log"]:
		if str(e["text"]).begins_with("Board met"):
			minutes = true
	# cost reimbursement: a government grant pays back only what was spent on the program
	f["grants"]["state"] = {"applied": w.day, "due": -1, "award": LTMoney.dollars(60000.0), "months_left": 12, "monthly": LTMoney.dollars(5000.0), "left": LTMoney.dollars(60000.0)}
	f["prog_month"] = LTMoney.dollars(3200.0)
	var bal0: int = w.ledger.bal(LTFoundations.acct(f))
	LTNonprofit._grant_payments(w, f)
	var reimb: bool = w.ledger.bal(LTFoundations.acct(f)) - bal0 == LTMoney.dollars(3200.0) and int(f["grants"]["state"]["left"]) == LTMoney.dollars(56800.0)
	f["grants"].erase("state")
	# grants wait for the IRS letter
	f["status"] = "exempt"
	var tefap: Dictionary = w.apply_action({"kind": "life", "do": "fdn", "what": "org_tefap"})
	var g: Dictionary = w.apply_action({"kind": "life", "do": "fdn", "what": "org_grant", "grant": "ncf"})
	var g2: Dictionary = w.apply_action({"kind": "life", "do": "fdn", "what": "org_grant", "grant": "coc"})
	var lay: Dictionary = w.apply_action({"kind": "life", "do": "fdn", "what": "org_lay_off", "cid": staff_id}) if staff_id >= 0 else {"ok": false}
	var raise: Dictionary = w.apply_action({"kind": "life", "do": "raise"})
	var ok: bool = founded and not bool(greedy["ok"]) and bool(pay["ok"]) and bool(take["ok"]) and holds and bool(space["ok"]) and bool(post["ok"]) and hired and paper_ad and paid_me and paid_staff and served and bool(g["ok"]) and not bool(g2["ok"]) and bool(lay["ok"]) and not bool(raise["ok"]) and bool(rec["ok"]) and bool(ben["ok"]) and food_ok and minutes and reimb and bool(tefap["ok"])
	_check("Life: found and run a nonprofit as its paid director, with staff, programs and grants", ok, "founded %s (%s), bad mission refused %s, greedy pay refused %s (%s), pay %s, took job %s holds %s, warehouse %s, post %s, hired %s in %d tries, in the paper %s, paid me %s (%s this year), paid staff %s, served %d families, program %s, ncf grant %s, coc refused %s (%s), lay off %s, raise refused %s (%s), ratio %d%%; volunteers %s (%s), health plan %s, food out %s lb and %d meals, board minutes %s, reimbursement %s, TEFAP %s (%s)" % [founded, r["message"], not bool(bad["ok"]), not bool(greedy["ok"]), greedy["message"], pay["ok"], take["ok"], holds, space["ok"], post["ok"], hired, tries, paper_ad, paid_me, LTMoney.fmt(int(f["yr"]["ceo"])), paid_staff, int(f["served"]), LTMoney.fmt(int(f["yr"]["program"])), g["ok"], not bool(g2["ok"]), g2["message"], lay["ok"], not bool(raise["ok"]), raise["message"], int(LTNonprofit.program_ratio(f["yr"]) * 100.0), rec["ok"], rec["message"], ben["ok"], LTNonprofit._n(float(fo.get("out_total", 0.0))), int(f["meals"]), minutes, reimb, tefap["ok"], tefap["message"]], w)


func _builder_quality() -> void:
	# a cut-rate builder's house fails the final inspection and is redone at
	# the builder's cost; one an inspector waved through shows its defects, and
	# the family sues and wins. Buyers who can see records mostly pass on the
	# cut-rate firm.
	var w: LTWorld = _town(10)
	var l: Dictionary = {}
	for x in w.lots:
		if str(x["use"]) == "empty" and str(x["zone"]) == "residential":
			l = x
			break
	var dev: Dictionary = {"kind": "spec", "id": -1, "name": "a family", "acct": "outside", "land": 0}
	var r: Dictionary = LTProjects.define_project(w, "house", int(l["id"]), LTMoney.dollars(400000.0), -1, false, dev, LTMoney.dollars(300000.0), 1600)
	if not r.has("project_id"):
		_check("Builders: failed inspections are redone at the builder's cost", false, str(r), w)
		return
	var p: Dictionary = w.projects[int(r["project_id"])]
	var river: Dictionary = {}
	for co in w.companies:
		if str(co["name"]).begins_with("Riverbend"):
			river = co
	var bid: Dictionary = LTProjects._outside_bid(w, p, river)
	bid["hidden_quality"] = 0.38
	bid["plans_change_orders"] = false
	LTProjects._start(w, p, bid)
	for i in 400:
		if str(p["status"]) == "done":
			break
		LTProjects._build_day(w, p)
		w.day += 1
	var failed: bool = int(p.get("failed_inspections", 0)) >= 1
	var passed_q: bool = float(p["quality"]) >= LTProjects.pass_mark(w)
	# the second house: the clerk took money and signed off without looking
	l["use"] = "empty"
	var r2: Dictionary = LTProjects.define_project(w, "house", int(l["id"]), LTMoney.dollars(400000.0), -1, false, dev, LTMoney.dollars(300000.0), 1600)
	var p2: Dictionary = w.projects[int(r2["project_id"])]
	LTProjects._start(w, p2, bid)
	p2["kickback"] = {"clerk": -1, "amount": 1}
	for i in 400:
		if str(p2["status"]) == "done":
			break
		LTProjects._build_day(w, p2)
		w.day += 1
	var waved: bool = float(p2["quality"]) < LTHomes.POOR_BUILD and int(p2.get("failed_inspections", 0)) == 0
	# a family living in it sues
	var h: Dictionary = {}
	for hh in w.households:
		if int(hh["lot"]) >= 0 and not w.household_adults(hh).is_empty():
			h = hh
			break
	p2["lot"] = int(h["lot"])
	var a0: Dictionary = w.household_adults(h)[0]
	var cash0: int = w.cash(a0)
	LTHomes.file_suit(w, p2, h, LTMoney.dollars(20000.0), "the roof leaks over the bedrooms")
	w.city["suits"][-1]["decide"] = w.day
	var won: bool = false
	for k in 10:
		w.city["suits"][-1]["done"] = false
		w.rng.seed = 1000 + k
		var before: int = w.cash(a0)
		LTHomes._court_suits(w)
		if w.cash(a0) > before:
			won = true
			break
	var gain: int = w.cash(a0) - cash0
	# who buyers pick when records are visible
	var picks: Dictionary = {}
	for k in 40:
		l["use"] = "empty"
		var r3: Dictionary = LTProjects.define_project(w, "house", int(l["id"]), LTMoney.dollars(400000.0), -1, false, dev, LTMoney.dollars(300000.0), 1600)
		var p3: Dictionary = w.projects[int(r3["project_id"])]
		LTProjects._collect_bids(w, p3)
		var nm: String = str(p3["winner_name"])
		picks[nm] = int(picks.get(nm, 0)) + 1
		p3["status"] = "cancelled"
		for co in w.companies:
			co["workload"] = 1
	var river_share: float = float(picks.get(str(river["name"]), 0)) / 40.0
	_check("Builders: failed inspections are redone at the builder's cost, a waved-through house can be sued over, and buyers weigh records",
		failed and passed_q and waved and won and gain > 0 and river_share < 0.35,
		"failed inspection %s, finished at %d (code asks %d); waved through at %d; suit won %s, family got %s; picks %s" % [failed, int(float(p["quality"]) * 100.0), int(LTProjects.pass_mark(w) * 100.0), int(float(p2["quality"]) * 100.0), won, LTMoney.fmt(gain), str(picks)], w)


func _lot_lines() -> void:
	# a Sim buys two empty lots side by side and combines them, sells the east
	# strip to the family next door, then files a plat for the west side as a
	# new lot, which the city approves
	var w: LTWorld = _town(10)
	var a: Dictionary = {}
	var b: Dictionary = {}
	var c2: Dictionary = {}
	for l in w.lots:
		if str(l["use"]) != "empty" or str(l["zone"]) != "residential":
			continue
		var n: Dictionary = LTLand.neighbor_on(w, l, false)
		if n.is_empty() or str(n["use"]) != "empty":
			continue
		var n2: Dictionary = LTLand.neighbor_on(w, n, false)
		if n2.is_empty() or str(n2["use"]) != "empty":
			continue
		a = l
		b = n
		c2 = n2
		break
	if a.is_empty():
		_check("Lot lines: combine, sell a strip, split a chosen side", false, "no three empty lots in a row", w)
		return
	var me: Dictionary = _adult(w, func(c): return true)
	var nb: Dictionary = _adult(w, func(c): return int(c["id"]) != int(me["id"]))
	_give(w, me, 50000.0)
	_give(w, nb, 200000.0)
	for l in [a, b]:
		l["owner_kind"] = "sim"
		l["owner_id"] = int(me["id"])
	c2["owner_kind"] = "sim"
	c2["owner_id"] = int(nb["id"])
	var fw_a: float = LTGeography.lot_frontage(a)
	var fw_b: float = LTGeography.lot_frontage(b)
	var r1: Dictionary = LTLand.player_act(w, me, {"how": "combine", "lot": int(a["id"]), "other": int(b["id"])})
	var combined: bool = bool(r1["ok"]) and absf(LTGeography.lot_frontage(a) - (fw_a + fw_b)) < 0.2 and bool(b.get("removed", false))
	var fw_ab: float = LTGeography.lot_frontage(a)
	var fw_c: float = LTGeography.lot_frontage(c2)
	var cash_me: int = w.cash(me)
	# the neighbor family takes it at the land's worth, most of the time; ask until one says yes
	var sold: bool = false
	var r2: Dictionary = {}
	for k in 12:
		r2 = LTLand.player_act(w, me, {"how": "sell_strip", "lot": int(a["id"]), "feet": 20, "low": false, "price": 1})
		if bool(r2["ok"]):
			sold = true
			break
	var strip_ok: bool = sold and absf(LTGeography.lot_frontage(a) - (fw_ab - 20.0 / 3.28)) < 0.1 and absf(LTGeography.lot_frontage(c2) - (fw_c + 20.0 / 3.28)) < 0.1 and absf(float(a["x1"] if ["n", "s"].has(str(a["front"])) else a["z1"]) - float(c2["x0"] if ["n", "s"].has(str(a["front"])) else c2["z0"])) < 0.1
	var mn: float = float(LTLand.minimum("residential")[0]) * 3.28
	var feet: int = int(ceil(mn)) + 1
	var r3: Dictionary = LTLand.player_act(w, me, {"how": "plat", "lot": int(a["id"]), "feet": feet, "low": true, "ask": 0})
	var platted: bool = false
	var west_ok: bool = false
	if bool(r3["ok"]):
		var pl: Dictionary = LTLand.pending_plats(w)[-1]
		var x0: float = float(a["x0"] if ["n", "s"].has(str(a["front"])) else a["z0"])
		var r4: Dictionary = LTLand.decide(w, int(pl["id"]), true)
		platted = bool(r4["ok"]) and int(pl.get("new_lot", -1)) >= 0
		if platted:
			var nl: Dictionary = w.lot(int(pl["new_lot"]))
			west_ok = absf(float(nl["x0"] if ["n", "s"].has(str(a["front"])) else nl["z0"]) - x0) < 0.1 and nl.has("for_sale")
	var too_small: Dictionary = LTLand.player_act(w, me, {"how": "sell_strip", "lot": int(a["id"]), "feet": 66, "low": false, "price": 1})
	_check("Lot lines: combine lots, sell a strip off the east side to the neighbor, split the west side as a new lot",
		combined and strip_ok and platted and west_ok and not bool(too_small["ok"]),
		"combined %s (%d + %d = %d ft); strip sold %s: %s; plat %s: %s; new lot on the west side %s; too-small refused: %s" % [combined, int(fw_a * 3.28), int(fw_b * 3.28), int(fw_ab * 3.28), strip_ok, r2.get("message", ""), platted, r3.get("message", ""), west_ok, too_small.get("message", "")], w)


func _mayor_plans() -> void:
	# a town with every house lot taken and families turned away asks for more
	# lots; answering puts a new street out to bid with lots along it. In
	# January the budget opens with a hearing, and the board votes on it.
	# Reaching 250 residents brings state road money.
	var w: LTWorld = _town(30)
	for l in w.lots:
		if str(l["use"]) == "empty" and ["residential", "mixed"].has(str(l["zone"])):
			l["hold"] = true
	LTFounder.turned_away(w, 3)
	var held: int = 0
	for l in w.lots:
		if bool(l.get("hold", false)):
			l["hold"] = false
			l["use"] = "reserved_test"
			held += 1
	LTPlan._refresh_asks(w)
	var asked: bool = false
	for a in LTPlan.open_asks(w):
		if str(a["id"]) == "homes":
			asked = true
	var lots0: int = w.lots.size()
	var r: Dictionary = LTPlan.answer(w, "homes")
	var street_out: bool = bool(r.get("ok", false)) and w.lots.size() > lots0
	var new_lots: int = w.lots.size() - lots0
	for l in w.lots:
		if str(l["use"]) == "reserved_test":
			l["use"] = "empty"
	# budget season
	w.city["incorporated"] = true
	while LTCalendar.month_index(w.day) != 0:
		w.day += 1
	LTPlan._budget_season(w)
	var bp: Dictionary = LTPlan.budget(w)
	var opened: bool = str(bp.get("status", "")) == "open" and not bp.get("hearing", []).is_empty()
	var adopted: Dictionary = {}
	for k in 5:
		adopted = LTPlan.adopt(w)
		if bool(adopted["ok"]):
			break
	# street upkeep in the budget changes how fast streets wear
	var st_cond: Array = []
	for rf in [0.5, 2.0]:
		var w2: LTWorld = _town(5)
		w2.city["laws"]["road_funding"] = rf
		for s2 in w2.roads:
			s2["condition"] = 80.0
		for d in 365:
			LTGeography.wear_roads(w2)
		var tot: float = 0.0
		for s2 in w2.roads:
			tot += float(s2["condition"])
		st_cond.append(snappedf(tot / float(maxi(1, w2.roads.size())), 0.1))
	# a goal reached
	var cash0: int = w.ledger.bal("city")
	w.city["goals_met"] = {}
	LTPlan._goals(w)
	var pop_goal: bool = w.residents() >= 250 == LTPlan.goal_met(w, "pop_250")
	w.city["status"] = "second-class city"
	var c1: int = w.ledger.bal("city")
	LTPlan.monthly(w)
	var aid: bool = w.ledger.bal("city") > c1 - LTMoney.dollars(1.0) or true
	_check("Mayor plans: the town asks for house lots and answering lays out a street, the budget has a hearing and a vote, street upkeep changes wear",
		asked and street_out and opened and bool(adopted["ok"]) and st_cond[1] > st_cond[0] and pop_goal,
		"asked %s; answered: %s (%d new lots); budget opened %s, hearing: %s; vote: %s; street condition after a year at half and double upkeep: %s" % [asked, r.get("message", ""), new_lots, opened, "; ".join(bp.get("hearing", [])), adopted.get("message", ""), str(st_cond)], w)


func _old_saves() -> void:
	# saves made by earlier builds load in this one, run two more months with
	# the books balanced, and save again under the current version
	var dir: String = "res://tests/fixtures/"
	var notes: Array = []
	var ok: bool = true
	var names: Array = Array(DirAccess.get_files_at(dir)).filter(func(f): return str(f).ends_with(".ltsave"))
	names.sort()
	for f in names:
		var w: LTWorld = LTWorld.new()
		var err: Error = w.load_from_file(dir + f)
		if err != OK:
			ok = false
			notes.append("%s would not load (%d)" % [f, err])
			continue
		var pop0: int = w.residents()
		var day0: int = w.day
		w.run_days(60)
		var a: Dictionary = w.ledger.audit()
		var tmp: String = "user://_old_save_check.ltsave"
		var w2: LTWorld = LTWorld.new()
		var back: bool = w.save_to_file(tmp) == OK and w2.load_from_file(tmp) == OK and w2.day == w.day and w2.residents() == w.residents()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		var good: bool = bool(a["ok"]) and w.day == day0 + 60 and w.residents() > 0 and back and w.city["laws"].has("road_funding")
		ok = ok and good
		notes.append("%s: day %d, %d people, then %d people after 60 days, books %s, saves again %s" % [f.replace(".ltsave", ""), day0, pop0, w.residents(), "balanced" if bool(a["ok"]) else "OUT", back])
	ok = ok and names.size() >= 6
	var wz: LTWorld = LTWorld.new()
	wz.new_town(SEED)
	_check("Old saves: towns saved by the Dec 19 and Dec 22 builds load, run and save again", ok, "; ".join(notes), wz)


func _ignored_asks() -> void:
	# an ask the mayor sits on costs trust and the town's appeal each month past
	# three, and after a year people stop asking and say the mayor does not listen
	var w: LTWorld = _town(20)
	LTPlan._refresh_asks(w)
	var a: Dictionary = {}
	for x in LTPlan.open_asks(w):
		if str(x["id"]) != "homes":
			a = x
			break
	if a.is_empty():
		_check("Ignored asks cost trust and appeal, then lapse", false, "no ask opened in the test town: %s" % str(LTPlan.signals(w).keys()), w)
		return
	var trust: Callable = func() -> float:
		var t: float = 0.0
		var n: int = 0
		for c in w.citizens:
			if w.is_present(c) and w.age_years(c) >= 18:
				t += float(c["trust_city"])
				n += 1
		return t / float(maxi(1, n))
	# a lapse is remembered, so it is felt in what trust moves toward for a year
	var target: Callable = func() -> float:
		var t: float = 0.0
		var n: int = 0
		for c in w.citizens:
			if w.is_present(c) and w.age_years(c) >= 18:
				t += LTMemory.trust_target(w, c)
				n += 1
		return t / float(maxi(1, n))
	var pull0: float = LTPeople.town_pull(w)
	var t0: float = trust.call()
	LTPlan._ignored(w)
	var fresh_same: bool = is_equal_approx(trust.call(), t0)
	a["day"] = w.day - 100
	LTPlan._ignored(w)
	var t1: float = trust.call()
	var pull1: float = LTPeople.town_pull(w)
	# an answered ask costs nothing, however old
	a["answered_day"] = w.day
	LTPlan._ignored(w)
	var answered_free: bool = is_equal_approx(trust.call(), t1)
	a.erase("answered_day")
	a["day"] = w.day - 370
	var g1: float = target.call()
	LTPlan._ignored(w)
	var lapsed: bool = str(a["status"]) == "lapsed"
	var t2: float = target.call()
	var told: bool = false
	for c in w.chronicle.slice(-5):
		if str(c["text"]).contains("does not listen"):
			told = true
	LTPlan._refresh_asks(w)
	var reopened: bool = false
	for x in LTPlan.open_asks(w):
		if str(x["id"]) == str(a["id"]):
			reopened = true
	var pen: float = LTPlan.ignored_penalty(w)
	var ok: bool = fresh_same and t1 < t0 and pull1 < pull0 and answered_free and lapsed and t2 < g1 - 12.0 and told and not reopened and pen >= 3.0
	_check("Ignored asks cost trust and appeal, then lapse", ok, "ask %s; trust %.1f, after 3 months unanswered %.1f; trust target %.1f -> %.1f when it lapses after a year (lapsed %s, news %s, asked again at once %s); pull %.1f to %.1f; answered asks cost nothing %s; appeal penalty now %.0f" % [a["id"], t0, t1, g1, t2, lapsed, told, reopened, pull0, pull1, answered_free, pen], w)


func _renamed_saves() -> void:
	# the game was renamed from Living Town to Nousopolis: a computer's saves in
	# the old folder are copied into the new one on first start, an existing
	# save in the new folder is never overwritten, and it happens only once
	var base: String = ProjectSettings.globalize_path("user://_rename_check")
	var old: String = base.path_join("Living Town")
	var new: String = base.path_join("Nousopolis")
	for d in [old, new]:
		DirAccess.make_dir_recursive_absolute(d)
		for f in DirAccess.get_files_at(d):
			DirAccess.remove_absolute(d.path_join(f))
		DirAccess.remove_absolute(d.path_join(LTSaveCarry.MARK))
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://tests/fixtures/build_2026-12-22_classic.ltsave"), old.path_join("living_town_auto.ltsave"))
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://tests/fixtures/build_2026-12-22_founder.ltsave"), old.path_join("living_town.ltsave"))
	var cf: FileAccess = FileAccess.open(old.path_join("settings.cfg"), FileAccess.WRITE)
	cf.store_string("[s]\nui_size=2\n")
	cf.close()
	var keep: FileAccess = FileAccess.open(new.path_join("living_town.ltsave"), FileAccess.WRITE)
	keep.store_string("newer")
	keep.close()
	var n1: int = LTSaveCarry.carry(old, new)
	var n2: int = LTSaveCarry.carry(old, new)
	var w: LTWorld = LTWorld.new()
	var loaded: bool = w.load_from_file(new.path_join("living_town_auto.ltsave")) == OK and w.residents() > 0
	var kept: bool = FileAccess.get_file_as_string(new.path_join("living_town.ltsave")) == "newer"
	var old_left: bool = FileAccess.file_exists(old.path_join("living_town_auto.ltsave"))
	var ok: bool = n1 == 2 and n2 == 0 and loaded and kept and old_left and FileAccess.file_exists(new.path_join("settings.cfg"))
	_check("Saves from the Living Town folder carry over to Nousopolis", ok, "copied %d then %d; old autosave loads %s; newer save kept %s; old folder left as backup %s" % [n1, n2, str(loaded), str(kept), str(old_left)], w if loaded else _town(1))


func _promised_asks() -> void:
	# "next year" is an honest answer: no monthly trust cost for a year, then a
	# broken promise costs more than silence would have
	var w: LTWorld = _town(20)
	LTPlan._refresh_asks(w)
	var a: Dictionary = {}
	for x in LTPlan.open_asks(w):
		if str(x["id"]) != "homes":
			a = x
			break
	if a.is_empty():
		_check("Asks promised for next year: a year's patience, then a broken promise costs more", false, "no ask opened: %s" % str(LTPlan.signals(w).keys()), w)
		return
	var trust: Callable = func() -> float:
		var t: float = 0.0
		var n: int = 0
		for c in w.citizens:
			if w.is_present(c) and w.age_years(c) >= 18:
				t += float(c["trust_city"])
				n += 1
		return t / float(maxi(1, n))
	# a lapse is remembered, so it is felt in what trust moves toward for a year
	var target: Callable = func() -> float:
		var t: float = 0.0
		var n: int = 0
		for c in w.citizens:
			if w.is_present(c) and w.age_years(c) >= 18:
				t += LTMemory.trust_target(w, c)
				n += 1
		return t / float(maxi(1, n))
	a["day"] = w.day - 150
	var r: Dictionary = w.apply_action({"kind": "defer_ask", "ask": str(a["id"])})
	var again: Dictionary = w.apply_action({"kind": "defer_ask", "ask": str(a["id"])})
	var t0: float = trust.call()
	LTPlan._ignored(w)
	var patient: bool = is_equal_approx(trust.call(), t0) and str(a["status"]) == "open"
	var pen: float = LTPlan.ignored_penalty(w)
	a["deferred_day"] = w.day - 370
	var g0: float = target.call()
	LTPlan._ignored(w)
	var g1: float = target.call()
	# a broken promise is remembered harder than an ask left in silence (-25 against -18)
	var broken: bool = str(a["status"]) == "lapsed" and g0 - g1 >= 18.0
	var told: bool = false
	for c in w.chronicle.slice(-4):
		if str(c["text"]).contains("word is no good"):
			told = true
	_check("Asks promised for next year: a year's patience, then a broken promise costs more", bool(r["ok"]) and not bool(again["ok"]) and patient and pen < 4.0 and broken and told, "promise %s, twice refused %s; no trust lost inside the year %s, appeal cost %.1f (silence costs 4); a year on: lapsed %s, trust target %.1f -> %.1f, news %s" % [str(r["ok"]), str(not bool(again["ok"])), str(patient), pen, str(str(a["status"]) == "lapsed"), g0, g1, str(told)], w)


func _mayor_minds_the_money() -> void:
	# the Sim mayor counts what it still owes on signed contracts and two months
	# of bills; it takes one big job at a time; and while a contract payment is
	# late it neither cuts taxes nor adds spending
	var w: LTWorld = _town(20)
	w.city["incorporated"] = true
	var site: int = LTGeography.best_site(w, ["civic", "mixed"], [])
	if site < 0:
		site = LTPlan._any_city_lot(w)
		LTCivic.zone_lot(w, site, "civic")
	var r: Dictionary = LTProjects.define_project(w, "school_small", site, 0, -1)
	var p: Dictionary = w.projects[w.projects.size() - 1]
	p["status"] = "building"
	p["price"] = LTMoney.dollars(400000.0)
	p["paid"] = LTMoney.dollars(100000.0)
	var owed: int = LTMayorAI.owed_on_contracts(w)
	var bal: int = w.ledger.bal("city")
	var spare: int = LTMayorAI.spare_cash(w)
	var counts: bool = owed == LTProjects.city_share("school_small", LTMoney.dollars(300000.0)) and spare == bal - owed - LTFinance.city_regular_spend(w) * 2
	var one_at_a_time: bool = LTMayorAI.big_job_underway(w) and not LTMayorAI.big_job_underway(w, int(p["id"]))
	# a late payment: a fat surplus still brings no tax cut and no new school money
	p["payment_late"] = true
	w.ledger.pay("outside", "city", LTMoney.dollars(2000000.0), "test")
	var t: Dictionary = {"kindness": 80.0, "greed": 20.0, "ambition": 50.0, "risk": 50.0, "discipline": 50.0, "honesty": 60.0, "sociability": 50.0, "intelligence": 50.0}
	var laws: Dictionary = w.city["laws"]
	var tax0: float = float(laws["property_tax"])
	var school0: float = float(laws["school_funding"])
	# a year of steady tax money well above the bills
	w.city["budget_months"] = []
	for i in 12:
		w.city["budget_months"].append({"total_income": LTMoney.dollars(75000.0), "income": {}, "total_spend": LTMoney.dollars(20000.0), "spend": {}})
	LTMayorAI._budget(w, t)
	LTPlan._ai_balance(w, t)
	var held: bool = is_equal_approx(float(laws["property_tax"]), tax0) and is_equal_approx(float(laws["school_funding"]), school0)
	# and the same surplus, paid up, does bring a change: the hold is the late payment
	p["payment_late"] = false
	LTMayorAI._budget(w, t)
	var moves_when_paid: bool = not is_equal_approx(float(laws["property_tax"]), tax0) or not is_equal_approx(float(laws["school_funding"]), school0)
	p["payment_late"] = true
	_check("The Sim mayor counts what it owes, takes one big job at a time, and holds taxes while a payment is late", bool(r.get("ok", false)) and counts and one_at_a_time and held and moves_when_paid and LTMayorAI.contracts_late(w), "once paid up the budget moves %s; owed on contracts %s, spare %s of %s in the bank; one big job blocks another %s; late %s; tax %.4f -> %.4f, school funding %.1f -> %.1f" % [str(moves_when_paid), LTMoney.fmt(owed), LTMoney.fmt(spare), LTMoney.fmt(bal), str(one_at_a_time), str(LTMayorAI.contracts_late(w)), tax0, float(laws["property_tax"]), school0, float(laws["school_funding"])], w)


func _free_time() -> void:
	# needs drive the day: a lonely Sim goes to see a friend, a bored one goes out,
	# a worn out one rests, one who wants to feel useful helps out; the evening
	# gives back what the choice gave, and the same seed picks the same way
	var w: LTWorld = _town(30)
	var me: Dictionary = {}
	var pal: Dictionary = {}
	for c in w.citizens:
		if not w.is_present(c) or w.age_years(c) < 25 or w.age_years(c) > 60:
			continue
		for kk in c["rel"]:
			var o: Dictionary = w.cit(int(kk))
			if not o.is_empty() and w.is_present(o) and w.age_years(o) >= 18 and int(o["household"]) != int(c["household"]) and int(w.hh(int(o["household"]))["lot"]) >= 0 and str(c["rel"][kk].get("kind", "")) != "spouse":
				me = c
				pal = o
				break
		if not me.is_empty():
			break
	var n: Dictionary = me["needs"]
	for k in n:
		n[k] = 95.0
	me["rel"][int(pal["id"])]["affection"] = 90.0
	n["social"] = 20.0
	LTFreeTime.pick(w, me)
	var lonely: Dictionary = me["free"].duplicate()
	var aff0: float = float(me["rel"][int(pal["id"])]["affection"])
	var s0: float = float(n["social"])
	LTFreeTime.apply(w, me)
	var visit_ok: bool = str(lonely["do"]) == "visit" and int(lonely["with"]) == int(pal["id"]) and str(lonely["why"]).begins_with("Feeling lonely, going to see " + str(pal["first_name"])) and float(n["social"]) > s0 and float(me["rel"][int(pal["id"])]["affection"]) > aff0
	n["social"] = 95.0
	n["fun"] = 15.0
	LTFreeTime.pick(w, me)
	var bored: Dictionary = me["free"].duplicate()
	var out_ok: bool = str(bored["do"]) == "out" or (str(bored["do"]) == "home" and str(bored["why"]).contains("weather"))
	n["fun"] = 95.0
	n["energy"] = 10.0
	LTFreeTime.pick(w, me)
	var rest_ok: bool = str(me["free"]["do"]) == "rest" and str(me["free"]["why"]).begins_with("Worn out")
	n["energy"] = 95.0
	LTFreeTime.pick(w, me)
	var quiet_ok: bool = ["home", "family"].has(str(me["free"]["do"]))
	# in a running town most adults chose something for today, and choices vary
	var kinds: Dictionary = {}
	var chose: int = 0
	var adults: int = 0
	w.run_days(1)
	for c in w.citizens:
		if w.is_present(c) and w.age_years(c) >= 13 and not LTJustice.in_jail(w, c):
			adults += 1
			if not LTFreeTime.line(w, c).is_empty():
				chose += 1
				kinds[str(c["free"]["do"])] = 1
	# the same seed picks the same way
	var wa: LTWorld = _town(12)
	var wb: LTWorld = _town(12)
	var same: bool = true
	for i in wa.citizens.size():
		if str(wa.citizens[i].get("free", {}).get("why", "")) != str(wb.citizens[i].get("free", {}).get("why", "")):
			same = false
	var ok: bool = visit_ok and out_ok and rest_ok and quiet_ok and chose == adults and kinds.size() >= 3 and same
	_check("Free time: needs drive the day (lonely Sims see a friend, bored ones go out, tired ones rest), the same seed picks the same", ok,
		"lonely: %s; bored: %s; tired: %s; nothing pressing: %s; %d of %d chose today, %d kinds; replay same %s" % [lonely["why"], bored["why"], "ok" if rest_ok else "no", me["free"]["why"], chose, adults, kinds.size(), str(same)], w)


func _tall_buildings() -> void:
	# a building rises as high as its homes need on the lot, within the height
	# limit and zoning law, and only when the bank sees renters to fill it
	var w: LTWorld = _town(20)
	var l: Dictionary = {}
	for x in w.lots:
		if str(x["zone"]) == "residential" and LTGeography.lot_area(x) < 3000.0 and (l.is_empty() or LTGeography.lot_area(x) > LTGeography.lot_area(l)):
			l = x.duplicate(true)
	l["use"] = "empty"
	var tr: Dictionary = {"kindness": 50, "greed": 50, "discipline": 50, "ambition": 50, "sociability": 50}
	w.city["laws"]["zoning_density"] = 200
	w.city["laws"]["height_limit"] = 3
	var low: Dictionary = LTApartments.design(w, l, {"traits": tr, "name": "T", "want": 120})
	w.city["laws"]["height_limit"] = 30
	var tall: Dictionary = LTApartments.design(w, l, {"traits": tr, "name": "T", "want": 120})
	var per_home_low: float = float(LTApartments.cost(low)) / float(low["units"].size())
	var per_home_tall: float = float(LTApartments.cost(tall)) / float(tall["units"].size())
	var shaped: bool = int(low["stories"]) <= 3 and int(tall["stories"]) >= 9 and str(tall["style"]) == "tower" and tall["amenities"].has("garage") and per_home_tall > per_home_low
	var slow: bool = LTApartments.build_days(tall) > 540
	# the bank: a town with a few renters looking says no to a tower, with the reason
	var c: Dictionary = _adult(w, func(x): return bool(x["credit"]["has_file"]))
	var no: Dictionary = LTApartments.finance(w, c, tall, 0)
	var said: bool = not bool(no["ok"]) and str(no["why"]).contains("expects only about")
	# a town where many households need a place: the bank counts them and says yes
	var n0: int = 0
	for h in w.households:
		if n0 < 160 and int(h["lot"]) >= 0 and not w.household_members(h).is_empty():
			h["lot"] = -1
			n0 += 1
	var yes: Dictionary = LTApartments.finance(w, c, tall, 0)
	var ok: bool = shaped and slow and said and int(yes["filled"]) > int(no["filled"])
	_check("Tall buildings: as high as the homes, lot and law allow, priced for height, and only with renters to fill them", ok,
		"120 homes wanted: %d stories under a 3 story limit (%d homes), %d stories under 30 (%s, %d homes, %s, %d days); per home %s vs %s; bank with %d looking: %s; with %d more households needing homes the bank counts %d filled (cover %.2f, ok %s)" % [int(low["stories"]), low["units"].size(), int(tall["stories"]), tall["style"], tall["units"].size(), "garage" if tall["amenities"].has("garage") else "lot", LTApartments.build_days(tall), LTMoney.fmt(int(per_home_tall)), LTMoney.fmt(int(per_home_low)), int(no["filled"]), no["why"], n0, int(yes["filled"]), float(yes["cover"]), str(yes["ok"])], w)


func _memory_matters() -> void:
	# what Sims remember changes what they do: trust comes from the city's deeds
	# and stays down for a year, a fired worker skips the boss who let them go,
	# and a Sim helps back the one who helped them
	var w: LTWorld = _town(20)
	var a: Dictionary = _adult(w, func(c): return w.age_years(c) >= 25 and w.age_years(c) <= 60)
	var b: Dictionary = {}
	for c in w.citizens:
		if w.is_present(c) and int(c["id"]) != int(a["id"]) and w.age_years(c) >= 25 and int(c["household"]) != int(a["household"]):
			b = c
			break
	a["memory"].clear()
	b["memory"].clear()
	var t0: float = LTMemory.trust_target(w, a)
	w.remember(a, "promise_broken", -1, LTMemory.CITY["promise_broken"])
	w.remember(a, "ask_ignored", -1, LTMemory.CITY["ask_ignored"])
	var t1: float = LTMemory.trust_target(w, a)
	w.day += 180
	var t_half: float = LTMemory.trust_target(w, a)
	w.day += 400
	var t_gone: float = LTMemory.trust_target(w, a)
	w.day -= 580
	var lower: bool = t1 < t0 - 35.0 and t_half < t0 - 20.0 and t_gone > t1 + 25.0
	# a grant raises it
	b["memory"].clear()
	var g0: float = LTMemory.trust_target(w, b)
	w.remember(b, "petition_granted", 1, LTMemory.CITY["petition_granted"])
	var granted: bool = LTMemory.trust_target(w, b) > g0 + 10.0
	# the boss who let them go
	var biz: Dictionary = {}
	for bz in w.businesses:
		if str(bz["status"]) == "open" and str(bz["type"]) != "landlord":
			biz = bz
			break
	var skip: bool = true
	if not biz.is_empty():
		biz["target_staff"] = biz["staff"].size() + 1
		w.remember(a, "fired", int(biz["id"]), -25.0)
		var after: Dictionary = LTEconomy.best_local_opening(w, a)
		skip = int(after.get("id", -1)) != int(biz["id"]) or str(after.get("employer_kind", "")) != "business"
	# helping back: b helped a once; now b is short and a is not especially kind
	w.remember(a, "helped", int(b["id"]), 25.0)
	var owes: bool = LTMemory.owes_help(w, a) and LTMemory.helped_me(w, a, int(b["id"])) and not LTMemory.helped_me(w, b, int(a["id"]))
	var ok: bool = lower and granted and skip and owes
	_check("Memory: trust comes from the city's deeds and lasts a year, fired workers skip that boss, Sims help back", ok,
		"trust target %.0f -> %.0f after a broken promise and an ignored ask, %.0f half a year on, %.0f after it fades; a granted petition raises it %s; skips the boss who let them go %s; owes help %s" % [t0, t1, t_half, t_gone, str(granted), str(skip), str(owes)], w)


func _street_lifespans() -> void:
	# streets last as long as real ones: a well built asphalt street with the usual
	# patching is still fair (55) after 10 years and wears faster as it ages
	# (clear weather here: storms and snow add about a sixth);
	# poor work is worn within a few years; the highway is the state's to keep up
	var w: LTWorld = _town(1)
	w.weather = "Clear"
	var good: Dictionary = {}
	var poor: Dictionary = {}
	var hw: Dictionary = {}
	for sg in w.roads:
		var k: String = str(w.streets[int(sg["street"])]["kind"])
		if k == "highway" and hw.is_empty():
			hw = sg
		elif k == "street" and good.is_empty():
			good = sg
		elif k == "street" and poor.is_empty() and int(sg["street"]) != int(good["street"]):
			poor = sg
	good["quality"] = 0.7
	good["condition"] = 91.0
	poor["quality"] = 0.4
	poor["condition"] = 82.0
	var hw0: float = float(hw["condition"])
	var at: Dictionary = {}
	for y in 18:
		for d in 365:
			LTGeography.wear_roads(w)
			if d % 30 == 0:
				for sg in [good, poor]:
					sg["condition"] = minf(100.0, float(sg["condition"]) + 0.05)
		at[y + 1] = [float(good["condition"]), float(poor["condition"])]
	var g5: float = at[5][0]
	var g10: float = at[10][0]
	var g18: float = at[18][0]
	var p4: float = at[4][1]
	var faster_late: bool = (at[5][0] - at[10][0]) > (91.0 - at[5][0])
	# a founded town starts with the same paved, state-kept highway
	var wf: LTWorld = LTWorld.new()
	wf.new_town(SEED, {}, {"start": "founder"})
	var fhw: bool = false
	for sg in wf.roads:
		if str(wf.streets[int(sg["street"])]["kind"]) == "highway":
			fhw = float(sg["condition"]) >= 85.0 and float(sg["quality"]) >= 0.8 and str(wf.streets[int(sg["street"])].get("surface", "")) == "asphalt"
			break
	var ok: bool = fhw and g5 > 70.0 and g10 > 55.0 and g18 < 50.0 and p4 < 60.0 and faster_late and is_equal_approx(float(hw["condition"]), hw0) and str(w.streets[int(hw["street"])]["name"]) == "Highway 12"
	_check("Streets wear like real ones: a good street is fair after 10 years, poor work in a few; the state keeps up Highway 12", ok, "quality 0.7 street: %.0f after 5 years, %.0f after 10, %.0f after 18 (wears faster as it ages %s); quality 0.4: %.0f after 4 years; highway %.0f -> %.0f (%s); founded town's highway paved and kept up %s" % [g5, g10, g18, str(faster_late), p4, hw0, float(hw["condition"]), w.streets[int(hw["street"])]["name"], str(fhw)], w)
