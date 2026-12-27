class_name LTFounder
extends RefCounted
## Founding a town from nothing. The player bought prairie and has money to build on it.
## Settlers come on their own when the land is zoned, cheap and within reach of work.
## They buy a lot from the town fund and hire a builder; the bank carries the
## construction loan and it becomes their mortgage. At 25 residents the town
## incorporates: city taxes and services begin, and in elected mode a vote follows.

const INCORPORATE_AT: int = 25
const MILESTONES: Array = [
	["home", "The mayor's house is built"],
	["first_settler", "The first settler family moves in"],
	["first_business", "A Sim opens the first business"],
	["incorporated", "The town incorporates"],
	["pop_50", "50 residents"],
	["grocery", "A grocery opens in town"],
	["pop_100", "100 residents"],
	["school", "The town has a school"],
	["clinic", "The town has a clinic"],
	["paved", "Every street paved and in good shape"],
	["balanced", "A full year with income above spending"],
	["pop_250", "250 residents"],
	["bank", "A local bank opens"],
	["pop_500", "500 residents"],
	["pop_1000", "1,000 residents"],
]


static func setup(w: LTWorld) -> void:
	# empty prairie: unzoned land owned by the town fund, township gravel roads
	for l in w.lots:
		l["zone"] = "none"
		l["use"] = "empty"
		l["value"] = LTGeography.land_value("none")
		l["district"] = "Founders' Plat"
	for s in w.roads:
		if str(w.streets[int(s["street"])]["kind"]) == "highway":
			continue   # the state highway is paved and kept up by the state
		s["condition"] = w.rng.randf_range(18.0, 28.0)
		s["quality"] = 0.2
	for d in w.config["districts"]:
		d["name"] = "Founders' Plat"
	w.city["incorporated"] = false
	w.city["next_election_day"] = 99999999
	w.city["name"] = str(w.mode.get("town_name", "New Hope"))
	# the city clerk job waits for a real city
	w.city["jobs"] = []
	w.city["income_12m"] = 0
	w.city["spend_12m"] = 0
	w.ledger.pay("outside", "city", int(w.mode["lottery"]), "founder's starting money")


static func daily(w: LTWorld) -> void:
	if LTCalendar.day_of_month(w.day) == 5:
		_settlers(w)
	if not bool(w.city.get("incorporated", true)) and w.residents() >= INCORPORATE_AT:
		_incorporate(w)
	# checked every day, so a milestone is announced the day it happens
	_milestones(w)


# ---------------------------------------------------------------- settlers

static func settler_pull(w: LTWorld) -> float:
	var pull: float = LTRegion.index(w) * 25.0
	pull += 15.0 if not w.open_businesses("grocery").is_empty() else 0.0
	pull += 10.0 if LTCivic.has_service(w, "school") else 0.0
	pull += 5.0 if LTCivic.has_service(w, "clinic") else 0.0
	pull += float(LTEconomy.open_positions(w)) * 3.0
	pull += LTCivic.safety_level(w) * 0.1
	pull += LTGeography.amenity_share(w, "sidewalks") * 8.0
	pull += 6.0 if LTRail.passenger_service(w) else 0.0
	pull += LTPlan.pull_bonus(w)
	# cheap land and a fresh start draw people early on
	pull += clampf(30.0 - float(w.residents()) * 0.1, 5.0, 30.0)
	var paved: float = 0.0
	for st in w.streets:
		paved = maxf(paved, LTGeography.street_condition(w, int(st["id"])))
	if paved < 30.0:
		pull -= 10.0
	if bool(w.city.get("incorporated", false)):
		pull -= LTCivic.total_property_tax(w) * 300.0
	return pull


## Families who wanted to move here this month and found no house lot or unit.
## Kept for three months; the mayor hears about it when growth is blocked.
static func turned_away(w: LTWorld, n: int) -> void:
	var hist: Array = w.city.get("turned_away", [])
	var month: int = w.day / 30
	if hist.is_empty() or not (hist[-1] is Dictionary) or int(hist[-1]["m"]) != month:
		hist.append({"m": month, "n": 0})
	hist[-1]["n"] = int(hist[-1]["n"]) + n
	while hist.size() > 3:
		hist.remove_at(0)
	w.city["turned_away"] = hist
	if n > 0 and not bool(hist[-1].get("told", false)):
		hist[-1]["told"] = true
		var taken: int = 0
		for l in w.lots:
			if not bool(l.get("removed", false)) and ["residential", "mixed"].has(str(l["zone"])) and str(l["use"]) != "empty":
				taken += 1
		var fam: String = "%d %s" % [waiting(w), "family" if waiting(w) == 1 else "families"]
		var cut: Dictionary = cut_off_lots(w)
		if int(cut["n"]) > 0:
			w.chronicle_add("%s looked for a place lately and went elsewhere. %s" % [fam, cut["text"]], "city", true, [])
		elif taken == 0:
			w.chronicle_add("The town has no house lots yet, and %s looked for a place lately and went elsewhere. Plot a street of lots to let them in." % fam, "city", true, [])
		else:
			w.chronicle_add("%s taken, and %s looked for a place lately and went elsewhere. Plot a new street of lots to let them in." % ["The only house lot is" if taken == 1 else "All %d house lots are" % taken, fam], "city", true, [])


## Empty house lots no road reaches from the highway: nobody can drive to
## them, so nobody buys them. {n, street, join, text}
static func cut_off_lots(w: LTWorld) -> Dictionary:
	var n: int = 0
	var street: String = ""
	var at: Vector2 = Vector2.ZERO
	for l in w.lots:
		if str(l["use"]) != "empty" or bool(l.get("removed", false)) or not ["residential", "mixed"].has(str(l["zone"])):
			continue
		if LTGeography.connected(w, int(l["id"])):
			continue
		n += 1
		if street == "":
			street = str(LTGeography.lot_street(w, int(l["id"])).get("name", ""))
			at = Vector2((float(l["x0"]) + float(l["x1"])) * 0.5, (float(l["z0"]) + float(l["z1"])) * 0.5)
	if n == 0:
		return {"n": 0, "street": "", "join": "", "text": ""}
	var join: String = LTGeography.nearest_road_name(w, at)
	var what: String = "%d house %s on %s" % [n, "lot" if n == 1 else "lots", street] if street != "" else "%d house %s" % [n, "lot" if n == 1 else "lots"]
	return {"n": n, "street": street, "join": join, "text": "%s %s no finished road to the highway, so families cannot get to %s. Join %s to %s, or finish the road that does." % [what, "has" if n == 1 else "have", "it" if n == 1 else "them", street if street != "" else "their street", join]}


## Empty house lots a family could buy today.
static func free_house_lots(w: LTWorld) -> int:
	var n: int = 0
	for l in w.lots:
		if str(l["use"]) == "empty" and not bool(l.get("removed", false)) and not bool(l.get("hold", false)) and ["residential", "mixed"].has(str(l["zone"])):
			n += 1
	return n


static func waiting(w: LTWorld) -> int:
	var t: int = 0
	for x in w.city.get("turned_away", []):
		if x is Dictionary and w.day / 30 - int(x["m"]) < 3:
			t += int(x["n"])
	return t


static func _settlers(w: LTWorld) -> void:
	var p: float = clampf(settler_pull(w) / 100.0, 0.05, 0.9)
	# a finished house for sale is the quickest way in: a family may buy one outright
	for hl in w.lots:
		if str(hl["use"]) == "house" and hl.has("for_sale") and int(hl["units"][0]) == -1 and w.rng.randf() < p * 0.6:
			_settler_buys_house(w, hl)
	var lots: Array = []
	for l in w.lots:
		if str(l["use"]) != "empty" or bool(l.get("hold", false)) or not ["residential", "mixed"].has(str(l["zone"])) or not LTGeography.connected(w, int(l["id"])):
			continue
		# from the city, or from an investor who listed it
		if str(l["owner_kind"]) == "city" or l.has("for_sale"):
			lots.append(l)
	# families look at the cheapest lots first
	lots.sort_custom(func(a, b): return _lot_price(w, a) < _lot_price(w, b) or (_lot_price(w, a) == _lot_price(w, b) and int(a["id"]) < int(b["id"])))
	if lots.is_empty():
		# families came looking and found no lot: count them and tell the mayor
		var looked: int = 0
		while looked < 3 and w.rng.randf() < p:
			looked += 1
		turned_away(w, looked)
		return
	turned_away(w, 0)
	var bought: int = 0
	while bought < 3 and not lots.is_empty() and w.rng.randf() < p:
		var l: Dictionary = lots.pop_front()
		var price: int = _lot_price(w, l)
		var pct: int = int(float(price) / float(maxi(1, int(l["value"]))) * 100.0)
		if pct > 100 and w.rng.randf() < clampf(float(pct - 100) / 200.0, 0.0, 0.9):
			# too dear: this family keeps looking
			p *= 0.8
			continue
		var seller: String = LTCivic.owner_acct(w, l)
		var sold_by: String = "the city" if seller == "city" else ("%s, who bought it to sell" % w.full_name(w.cit(int(l["owner_id"]))) if str(l["owner_kind"]) == "sim" else "its owner")
		LTCivic.property_sale(w, "outside", seller, price, int(l["id"]))
		if seller != "city" and str(l["owner_kind"]) == "sim":
			var inv: Dictionary = w.cit(int(l["owner_id"]))
			if w.is_present(inv):
				var gain: int = price - int(l.get("bought_for", price))
				w.log_sim(inv, "Sold %s for %s, %s %s on what it cost." % [LTGeography.lot_label(w, int(l["id"])), LTMoney.fmt(price), "a gain of" if gain >= 0 else "a loss of", LTMoney.fmt(absi(gain))], true)
		l.erase("bought_for")
		w.chronicle_add("A settler family bought %s from %s for %s." % [LTGeography.lot_label(w, int(l["id"])), sold_by, LTMoney.fmt(price)], "housing", false, [])
		l["owner_kind"] = "outside"
		var family: String = LTPeople.LAST_NAMES[w.rng.randi_range(0, LTPeople.LAST_NAMES.size() - 1)]
		# who is coming: mostly young couples and families
		var roll: float = w.rng.randf()
		var adults: int = 2 if roll < 0.78 else 1
		var kids: int = 0
		if roll < 0.55:
			kids = [1, 1, 2, 2, 2, 3, 3, 4][w.rng.randi_range(0, 7)]
		elif roll >= 0.78 and roll < 0.9:
			kids = w.rng.randi_range(1, 2)
		var income: int = LTMoney.dollars(w.rng.randf_range(38000.0, 62000.0) * (1.6 if adults == 2 else 1.0))
		var spec: Dictionary = LTGeography.choose_home(w, adults, kids, income, w.rng.randf_range(25.0, 80.0), w.rng.randf_range(25.0, 80.0), l)
		var cost: int = LTGeography.home_cost(spec)
		var r: Dictionary = LTProjects.define_project(w, "house", int(l["id"]), int(float(cost) * 1.3), -1, false,
			{"kind": "settler", "id": -1, "name": "the %s family" % family, "acct": "bank", "family": family, "adults": adults, "kids": kids, "home": spec},
			cost, LTGeography.home_sqft(spec))
		if not bool(r["ok"]):
			continue
		var pr: Dictionary = w.projects[int(r["project_id"])]
		pr["title"] = "The %s family's house" % family
		pr["home"] = spec
		w.chronicle_add("The %s family bought %s for %s and hired a builder for a %s house (%s). They will move in when it is done." % [family, LTGeography.lot_label(w, int(l["id"])), LTMoney.fmt(price), LTMoney.fmt(cost), LTGeography.home_text(spec)], "move", true, [])
		bought += 1
		p *= 0.6


static func _lot_price(w: LTWorld, l: Dictionary) -> int:
	return int(l["for_sale"]) if l.has("for_sale") else LTGeography.asking_price(w, int(l["id"]))


## A settler family buys a finished house for sale and moves straight in, with a
## bank mortgage for most of it.
static func _settler_buys_house(w: LTWorld, l: Dictionary) -> void:
	var price: int = int(l["for_sale"])
	var seller: String = LTCivic.owner_acct(w, l)
	var roll: float = w.rng.randf()
	var adults: int = 2 if roll < 0.78 else 1
	var kids: int = [0, 1, 2, 2, 3][w.rng.randi_range(0, 4)] if adults == 2 else w.rng.randi_range(0, 2)
	var h: Dictionary = LTPeople.make_family(w, adults, kids)
	line_up_work(w, h)
	var head: Dictionary = w.household_adults(h)[0]
	var loan: int = LTFinance.settler_loan(w, h, price, 0.064)
	var down: int = price - loan
	w.ledger.pay("outside", seller, down, "house_purchases")
	var d: Dictionary = LTFinance.new_debt(w, "p", int(head["id"]), "bank", -1, "mortgage", price - down, 0.064, 360, "house", int(l["id"]), [])
	LTLoans.attach(w, d, "30-year fixed", "mortgage", {"insurance": 0.005})
	LTFinance.fund_loan(w, d, seller, price - down)
	LTCivic.transfer_tax(w, seller, price, int(l["id"]))
	var b: Dictionary = w.biz(int(l["owner_id"])) if str(l["owner_kind"]) == "business" else {}
	if not b.is_empty():
		w.log_biz(b, "Sold the house on %s for %s, %s over what it cost to build." % [LTGeography.lot_label(w, int(l["id"])), LTMoney.fmt(price), LTMoney.fmt(price - int(l.get("bought_for", price)))])
	l.erase("bought_for")
	LTPeople.move_household_into(w, h, int(l["id"]), 0)
	h["tenure"] = "own"
	h["rent"] = 0
	h["mortgage"] = int(d["id"])
	LTFinance.settler_reserves(w, h, int(d["payment"]))
	l["owner_kind"] = "sim"
	l["owner_id"] = int(head["id"])
	for m in w.household_members(h):
		m["moved_in"] = w.day
		w.counters["moved_in"] = int(w.counters["moved_in"]) + 1
		w.log_sim(m, "Moved to %s into a newly built house on %s, bought for %s." % [w.city["name"], LTGeography.lot_label(w, int(l["id"])), LTMoney.fmt(price)], true)
	w.chronicle_add("The %s family bought the new house on %s and moved in. %s now has %d residents." % [head["last_name"], LTGeography.lot_street(w, int(l["id"]))["name"], w.city["name"], w.residents()], "move", true, h["members"].duplicate())


## Called when a settler's house is finished: the family arrives and owns it.
static func settler_moves_in(w: LTWorld, p: Dictionary, l: Dictionary) -> void:
	var dev: Dictionary = p["developer"]
	var h: Dictionary = LTPeople.make_household(w, true, true, true) if not dev.has("adults") else LTPeople.make_family(w, int(dev["adults"]), int(dev["kids"]))
	line_up_work(w, h)
	if p.has("home"):
		l["home"] = p["home"]
	var fam: String = str(p["developer"].get("family", ""))
	if fam != "":
		for m in w.household_members(h):
			m["last_name"] = fam
	LTPeople.move_household_into(w, h, int(l["id"]), 0)
	h["tenure"] = "own"
	h["rent"] = 0
	var adults: Array = w.household_adults(h)
	if adults.is_empty():
		return
	var head: Dictionary = adults[0]
	l["owner_kind"] = "sim"
	l["owner_id"] = int(head["id"])
	# the bank sized the loan to the family's income before the first nail; the
	# rest, change orders included, is their own money from the home they sold
	var price: int = int(p["price"]) + int(p["change_orders"])
	var loan: int = LTFinance.settler_loan(w, h, price, 0.062)
	# the family's own share pays back what the bank advanced to the builder
	if str(dev.get("acct", "")) == "bank":
		w.ledger.pay("outside", "bank", price - loan, "house_purchases")
	var d: Dictionary = LTFinance.new_debt(w, "p", int(head["id"]), "bank", -1, "mortgage", loan, 0.062, 360, "house", int(l["id"]), [])
	LTLoans.attach(w, d, "30-year fixed construction to permanent loan", "mortgage")
	h["mortgage"] = int(d["id"])
	LTFinance.settler_reserves(w, h, int(d["payment"]))
	LTFinance._dhist(w, d, "The bank's construction loan became the mortgage when the family moved in.")
	for m in w.household_members(h):
		m["moved_in"] = w.day
		w.counters["moved_in"] = int(w.counters["moved_in"]) + 1
		w.log_sim(m, "Moved to %s into a new house on %s. Reason: cheap land, a fresh start, and work within driving distance." % [w.city["name"], LTGeography.lot_label(w, int(l["id"]))], true)
	w.chronicle_add("The %s family moved into their new house. %s now has %d residents." % [head["last_name"], w.city["name"], w.residents()], "move", true, h["members"].duplicate())


# ---------------------------------------------------------------- incorporation

static func _incorporate(w: LTWorld) -> void:
	w.city["incorporated"] = true
	w.city["incorporated_day"] = w.day
	w.city["jobs"].append({"id": w.city["jobs"].size(), "title": "city clerk", "skill": "finance", "service": "hall", "wage": LTMoney.dollars(128.0), "holder": -1})
	var text: String = "%s incorporated as a town with %d residents. City taxes and services begin, and petitions now go to a real city hall." % [w.city["name"], w.residents()]
	if bool(w.city.get("elections", false)):
		w.city["next_election_day"] = w.day + 90
		text += " The first election for mayor is in 90 days."
	else:
		text += " %s stays mayor." % w.player["name"]
	w.player["title"] = "mayor"
	w.chronicle_add(text, "election" if bool(w.city.get("elections", false)) else "city", true, [])


# ---------------------------------------------------------------- milestones

static func _milestones(w: LTWorld) -> void:
	# a town saved by the version that mixed up this record gets a clean one, and
	# what it has already reached is not announced again
	var repair: bool = w.city.has("milestones") and not (w.city["milestones"] is Dictionary)
	if not w.city.has("milestones") or repair:
		w.city["milestones"] = {}
	w.city.erase("goals_seen")
	var got: Dictionary = w.city["milestones"]
	var pop: int = w.residents()
	var checks: Dictionary = {
		"home": int(w.player.get("home_lot", -1)) >= 0,
		"first_settler": str(w.mode.get("start", "")) == "founder" and w.alive_count() > 0,
		"first_business": int(w.counters["businesses_opened"]) > 0,
		"incorporated": bool(w.city.get("incorporated", false)) and str(w.mode.get("start", "")) == "founder",
		"pop_50": pop >= 50, "pop_100": pop >= 100, "pop_250": pop >= 250, "pop_500": pop >= 500, "pop_1000": pop >= 1000,
		"grocery": not w.open_businesses("grocery").is_empty(),
		"school": LTCivic.has_service(w, "school") or not w.open_businesses("private_school").is_empty(),
		"clinic": LTCivic.has_service(w, "clinic") or not w.open_businesses("clinic").is_empty(),
		"bank": not w.open_businesses("bank").is_empty(),
		"paved": _all_paved(w),
		"balanced": w.day > 365 and int(w.city["income_12m"]) > int(w.city["spend_12m"]),
	}
	for m in MILESTONES:
		var id: String = m[0]
		if not got.has(id) and bool(checks.get(id, false)):
			got[id] = w.day
			if not repair:
				w.chronicle_add("Milestone: %s." % m[1], "milestone", true, [])


## The next things to do, worked out from the town as it is right now: the first
## steps of a new town, then the milestones still ahead. [{text, done}]
static func next_steps(w: LTWorld) -> Array:
	var out: Array = []
	var founder: bool = str(w.mode.get("start", "")) == "founder"
	if founder:
		var drawn: bool = false
		var live: bool = false
		var awarded: bool = false
		var built_road: bool = false
		var house_live: bool = false
		for p in w.projects:
			if str(p["ptype"]) == "road_build" and str(p["status"]) != "cancelled":
				drawn = true
				if str(p["status"]) != "draft":
					live = true
				if ["building", "done"].has(str(p["status"])):
					awarded = true
				if str(p["status"]) == "done":
					# finished and joined to the highway
					var st: Dictionary = w.streets[int(p.get("street", p.get("target", -1)))] if int(p.get("street", p.get("target", -1))) >= 0 and int(p.get("street", p.get("target", -1))) < w.streets.size() else {}
					if not st.is_empty() and not st["segments"].is_empty() and LTGeography.reaches_exit(w, int(w.roads[int(st["segments"][0])]["a"])):
						built_road = true
			if str(p["ptype"]) == "mayor_house" and not ["draft", "cancelled"].has(str(p["status"])):
				house_live = true
		var homes: bool = false
		for l in w.lots:
			if not bool(l.get("removed", false)) and ["residential", "mixed"].has(str(l["zone"])):
				homes = true
				break
		var steps: Array = [
			["Draw your first road off the highway (Draw road, right side)", drawn],
			["Tap the road, write its contract, and press Go live", live],
			["When bids arrive, award one on the Projects tab", awarded],
			["Plot house lots beside your road (Plot lots; pick a lot width to cut a strip into several)", homes],
			["Draft the mayor's house on the Projects tab and send it live", house_live or int(w.player.get("home_lot", -1)) >= 0],
			["Wait for a contractor to finish your first road", built_road],
			["Welcome your first settler family", w.alive_count() > 0],
			["Reach %d residents so the town incorporates" % INCORPORATE_AT, bool(w.city.get("incorporated", false))],
		]
		for st in steps:
			out.append({"text": st[0], "done": bool(st[1])})
	var cut: Dictionary = cut_off_lots(w)
	var blocked: bool = int(cut["n"]) > 0 or (waiting(w) > 0 and free_house_lots(w) == 0)
	if int(cut["n"]) > 0:
		out.push_front({"text": str(cut["text"]), "done": false})
	elif waiting(w) > 0 and free_house_lots(w) == 0:
		out.push_front({"text": "%d %s wanted to move in lately and found no lot. Plot a new street of house lots" % [waiting(w), "family" if waiting(w) == 1 else "families"], "done": false})
	# the town's asks come right after what blocks growth outright
	for ask in LTPlan.open_asks(w):
		if str(ask["id"]) != "homes" or int(cut["n"]) == 0:
			out.insert(mini(1, out.size()), {"text": "The town asks for %s (Mayor's office)" % str(ask["title"]).to_lower(), "done": false})
	if str(LTPlan.budget(w).get("status", "")) == "open":
		# due this month, but what keeps families out comes first
		out.insert(1 if blocked else 0, {"text": "Send the Year %d budget to the board by the end of January (Budget)" % int(LTPlan.budget(w)["year"]), "done": false})
	var gm = w.city.get("milestones", {})
	var got: Dictionary = gm if gm is Dictionary else {}
	for m in MILESTONES:
		if founder and ["home", "first_settler", "incorporated"].has(str(m[0])):
			continue
		if not founder and ["home", "first_settler", "incorporated"].has(str(m[0])):
			continue
		out.append({"text": str(m[1]), "done": got.has(str(m[0]))})
	return out


static func _all_paved(w: LTWorld) -> bool:
	for st in w.streets:
		if str(st["kind"]) == "county":
			continue
		if LTGeography.street_condition(w, int(st["id"])) < 60.0:
			return false
	return true


## A family buying a house in a brand new town has its work lined up first: a
## bank will not write the mortgage without income, and few people move to a
## prairie town of twenty on hope. About nine in ten working-age adults arrive
## with a job in the county; the rest (a spouse between jobs, a new graduate)
## arrive looking, as people really do.
static func line_up_work(w: LTWorld, h: Dictionary) -> void:
	for c in w.household_adults(h):
		if str(c["job"]["kind"]) != "none" or w.age_years(c) >= 65 or c.get("retired", false) == true:
			continue
		if w.rng.randf() < 0.88:
			var j: Dictionary = LTPeople.pick_outside_job(w, c)
			LTPeople.set_job(w, c, "outside", -1, str(j["title"]), LTPeople._outside_wage(w, c, j), str(j["skill"]))
			c["days_unemployed"] = 0
			w.log_sim(c, "Took a job in the county as a %s before moving. Reason: the family would not buy a house out here without work lined up." % c["job"]["title"], true)
