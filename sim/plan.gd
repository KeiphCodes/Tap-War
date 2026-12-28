class_name LTPlan
extends RefCounted
## What the mayor plans between petitions, the way a small town's year runs:
##
## - The town asks for its next step when something holds it back: families
##   turned away for want of house lots, children bused to the county school,
##   no grocery, money spent out of town for want of storefronts, a street
##   falling apart. Each ask says what is behind it and offers the usual way
##   to answer it; the mayor can also answer it by hand.
## - Every January the mayor proposes the year's budget: street upkeep, police
##   and fire, parks, the tax rate and paying down debt. The board votes on it
##   and residents speak at the hearing about what they see: potholes, crime,
##   a weedy park, the tax bill.
## - A few goals ahead, each with something real when it is reached: state road
##   money at 250 people, a Safe Routes to School grant for a school, Main
##   Street designation for a grocery, a better credit rating for two years in
##   the black, and block grant money at 500 people.

const ROAD_AID_PER_RESIDENT: float = 45.0   # dollars a year, the state's share of fuel tax


# ================================================================ asks

const ASK_TITLES: Dictionary = {
	"homes": "More house lots",
	"school": "A school in town",
	"grocery": "A grocery store",
	"shops": "Storefront lots",
	"roads": "Fix a worn street",
}


## What the town would ask for today: id -> {title, why, label}.
static func signals(w: LTWorld) -> Dictionary:
	var out: Dictionary = {}
	var pop: int = w.residents()
	var waiting: int = LTFounder.waiting(w)
	var free: int = LTFounder.free_house_lots(w)
	var cut: int = int(LTFounder.cut_off_lots(w)["n"])
	if waiting >= 2 and free - cut <= 3 and not _streets_underway(w):
		out["homes"] = {"why": "%d %s looked for a home in the last three months and went elsewhere. %s" % [waiting, "family" if waiting == 1 else "families", "Every house lot is taken." if free == 0 else "Only %d house %s left, and builders need more to work with." % [free, "lot is" if free == 1 else "lots are"]], "label": "Lay out a new street of house lots"}
	var kids: int = LTCivic.school_age_count(w)
	if kids >= 25 and not LTCivic.has_service(w, "school") and w.open_businesses("private_school").is_empty() and not LTCivic.civic_underway(w, "school"):
		out["school"] = {"why": "%d school-age children ride the bus to the county school, about 40 minutes each way. Families with children look elsewhere." % kids, "label": "Put a small school out to bid"}
	if pop >= 60 and w.open_businesses("grocery").is_empty() and LTCivic.open_need_for(w, "grocery").is_empty():
		out["grocery"] = {"why": "%d people drive out of town for groceries every week, and that money is spent in someone else's town." % pop, "label": "Ask for a grocer, with a free lot and a tax break"}
	var leak: int = 0
	for k in w.spend_book:
		leak += int(w.spend_book[k].get("last_latent", 0)) + int(w.spend_book[k].get("last_outside", 0))
	if pop >= 100 and leak > LTMoney.dollars(40000.0) and _free_lots(w, ["commercial", "mixed"]) == 0:
		out["shops"] = {"why": "Residents spend about %s a month out of town on things a shop here could sell, and there is no empty storefront lot for anyone to open one." % LTMoney.fmt(leak), "label": "Lay out a street of storefront lots"}
	var worst: int = -1
	var worst_c: float = 100.0
	for st in w.streets:
		if ["county", "highway", "alley"].has(str(st["kind"])):
			continue
		var c: float = LTGeography.street_condition(w, int(st["id"]))
		if c < worst_c and c > 0.0:
			worst_c = c
			worst = int(st["id"])
	if worst >= 0 and worst_c < 35.0 and not _repair_underway(w, worst):
		out["roads"] = {"why": "%s is at %d of 100: potholes, broken edges and complaints at every meeting. Patching only slows it now." % [w.streets[worst]["name"], maxi(1, roundi(worst_c))], "label": "Put a repair of %s out to bid" % w.streets[worst]["name"], "street": worst, "worst": worst_c}
	for k in out:
		out[k]["title"] = ASK_TITLES[k]
	return out


static func _streets_underway(w: LTWorld) -> bool:
	for p in w.projects:
		if str(p["ptype"]) == "road_build" and ["bidding", "review", "building"].has(str(p["status"])):
			return true
	return false


static func _repair_underway(w: LTWorld, street: int) -> bool:
	for p in w.projects:
		if int(p.get("street", -1)) == street and ["road_repair", "road_patch"].has(str(p["ptype"])) and not ["done", "cancelled"].has(str(p["status"])):
			return true
	return false


static func _free_lots(w: LTWorld, zones: Array) -> int:
	var n: int = 0
	for l in w.lots:
		if str(l["use"]) == "empty" and not bool(l.get("removed", false)) and zones.has(str(l["zone"])) and LTGeography.connected(w, int(l["id"])):
			n += 1
	return n


## The asks open now, oldest first.
static func open_asks(w: LTWorld) -> Array:
	var out: Array = []
	for a in w.city.get("asks", []):
		if str(a["status"]) == "open":
			out.append(a)
	return out


static func _refresh_asks(w: LTWorld) -> void:
	if not w.city.has("asks"):
		w.city["asks"] = []
	var sig: Dictionary = signals(w)
	for a in w.city["asks"]:
		if str(a["status"]) != "open":
			continue
		# families turned away come and go month to month; the ask for lots stands
		# until there are lots to offer or a street is being built
		var still: bool = sig.has(str(a["id"]))
		if not still and str(a["id"]) == "homes" and w.day - int(a["day"]) < 180:
			still = LTFounder.free_house_lots(w) - int(LTFounder.cut_off_lots(w)["n"]) <= 3 and not _streets_underway(w)
		if not still:
			a["status"] = "met"
			a["met_day"] = w.day
			w.chronicle_add("The town's ask for %s is met." % str(a["title"]).to_lower(), "city", false, [])
		elif sig.has(str(a["id"])):
			a["why"] = sig[str(a["id"])]["why"]
			a["label"] = sig[str(a["id"])]["label"]
			a["data"] = sig[str(a["id"])]
	for id in sig:
		var open: bool = false
		for a in w.city["asks"]:
			if str(a["id"]) == id and str(a["status"]) == "open":
				open = true
			# people who gave up asking take half a year to ask again
			if str(a["id"]) == id and str(a["status"]) == "lapsed" and w.day - int(a.get("lapsed_day", 0)) < 180:
				open = true
		if open:
			continue
		var s: Dictionary = sig[id]
		w.city["asks"].append({"id": id, "title": s["title"], "why": s["why"], "label": s["label"], "data": s, "status": "open", "day": w.day})
		w.chronicle_add("The town asks the mayor for %s. %s" % [str(s["title"]).to_lower(), s["why"]], "city", true, [])
	while w.city["asks"].size() > 40:
		w.city["asks"].remove_at(0)


## Answers an ask the usual way. The mayor can also do it by hand.
static func answer(w: LTWorld, id: String) -> Dictionary:
	var sig: Dictionary = signals(w)
	var standing: bool = false
	for a in open_asks(w):
		if str(a["id"]) == id:
			standing = true
	if not sig.has(id) and not (standing and id == "homes"):
		return {"ok": false, "message": "The town no longer asks for that."}
	var r: Dictionary = {"ok": false, "message": ""}
	match id:
		"homes":
			r = new_street(w, "residential", 20.0)
		"shops":
			r = new_street(w, "mixed", 12.0)
		"school":
			var site: int = LTGeography.best_site(w, ["civic"], [])
			if site < 0:
				site = _any_city_lot(w)
				if site >= 0:
					LTCivic.zone_lot(w, site, "civic")
			if site < 0:
				return {"ok": false, "message": "No empty city lot to put a school on. Lay out a new street first."}
			r = LTProjects.define_project(w, "school_small", site, int(float(LTProjects.BASE_COST["school_small"]) * 1.45), -1)
		"grocery":
			r = LTCivic.publish_need(w, "grocery", -1, {"free_lot": true, "tax_break": true}, -1)
		"roads":
			var st: int = int(sig["roads"]["street"])
			r = LTProjects.define_project(w, "road_repair", st, int(float(LTProjects.BASE_COST["road_repair"]) * 1.45), -1)
	if bool(r.get("ok", false)):
		for a in w.city.get("asks", []):
			if str(a["id"]) == id and str(a["status"]) == "open":
				a["answered_day"] = w.day
	return r


## The honest answer when the money is not there: the ask goes into next
## year's plan, said out loud at a meeting. People give a mayor a year on a
## promise; a promise that comes to nothing costs more than silence.
const PROMISE_DAYS: int = 365


static func defer(w: LTWorld, id: String, reason: String = "") -> Dictionary:
	for a in open_asks(w):
		if str(a["id"]) != id:
			continue
		if int(a.get("answered_day", -1)) >= 0:
			return {"ok": false, "message": "That ask is already being answered."}
		if a.has("deferred_day"):
			return {"ok": false, "message": "It is already in next year's plan, promised %s." % LTCalendar.short(int(a["deferred_day"]))}
		a["deferred_day"] = w.day
		var why: String = reason if reason != "" else "the money is not there this year"
		w.chronicle_add("Mayor %s put the town's ask for %s in next year's plan. Reason: %s. People will hold the mayor to it." % [w.player["name"], str(a["title"]).to_lower(), why], "city", true, [])
		return {"ok": true, "message": "Promised for next year. People wait a year on a promise; if nothing happens by %s it counts against you more than silence would." % LTCalendar.short(w.day + PROMISE_DAYS)}
	return {"ok": false, "message": "The town no longer asks for that."}


static func _any_city_lot(w: LTWorld) -> int:
	for l in w.lots:
		if str(l["use"]) == "empty" and str(l["owner_kind"]) == "city" and not bool(l.get("removed", false)) and LTGeography.connected(w, int(l["id"])) and not bool(l.get("hold", false)):
			return int(l["id"])
	return -1


## Finds open ground beside the town for one more block: a street 100 meters
## long running out from a corner of an existing street, with room for lots on
## both sides, then puts the street out to bid and plats the lots along it.
static func new_street(w: LTWorld, zone: String, lot_w: float) -> Dictionary:
	var sites: Array = street_sites(w)
	if sites.is_empty():
		return {"ok": false, "message": "There is no open ground beside a street for a new block. Annex land or draw a street by hand."}
	# the best spot first; one the road rules refuse (along the railroad, say)
	# gives way to the next
	var r: Dictionary = {}
	for site in sites.slice(0, 12):
		# a Sim mayor sends it straight out to bid; a player mayor gets a draft to look over
		r = w.apply_action({"kind": "plan_road", "a": int(site["a"]), "b": int(site["b"]), "live": LTMayorAI.is_on(w)})
		if bool(r.get("ok", false)):
			break
	if not bool(r.get("ok", false)):
		return r
	var st: int = int(r.get("street", -1))
	if st >= 0:
		var r2: Dictionary = w.apply_action({"kind": "plot_street", "street": st, "zone": zone, "width": lot_w})
		r["message"] = "%s %s" % [str(r.get("message", "")), str(r2.get("message", ""))]
	return r


static func find_street_site(w: LTWorld) -> Dictionary:
	var all: Array = street_sites(w)
	return {} if all.is_empty() else all[0]


## Every place a new block fits, best first.
static func street_sites(w: LTWorld) -> Array:
	var out: Array = []
	var center: Vector2 = Vector2.ZERO
	var n: int = 0
	for l in w.lots:
		if not bool(l.get("removed", false)):
			center += Vector2((float(l["x0"]) + float(l["x1"])) * 0.5, (float(l["z0"]) + float(l["z1"])) * 0.5)
			n += 1
	if n > 0:
		center /= float(n)
	var seen: Dictionary = {}
	for sg in w.roads:
		if bool(sg.get("removed", false)) or bool(sg.get("planned", false)):
			continue
		if ["county", "highway", "alley"].has(str(w.streets[int(sg["street"])]["kind"])) and str(w.streets[int(sg["street"])]["kind"]) != "county":
			continue
		for nid in [int(sg["a"]), int(sg["b"])]:
			if seen.has(nid):
				continue
			seen[nid] = true
			var nd: Dictionary = w.road_nodes[nid]
			for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var ok: Dictionary = _street_fits(w, int(nd["x"]), int(nd["y"]), dv)
				if ok.is_empty():
					continue
				var mid: Vector2 = (LTGeography.node_pos(w, nid) + LTGeography.node_pos(w, int(ok["b"]))) * 0.5
				var s: float = -mid.distance_to(center) + (40.0 if LTGeography.reaches_exit(w, nid) else -1000.0)
				out.append({"a": nid, "b": int(ok["b"]), "score": s})
	out.sort_custom(func(x, y): return float(x["score"]) > float(y["score"]))
	return out


static func _street_fits(w: LTWorld, i: int, j: int, dv: Vector2i) -> Dictionary:
	var len: int = 10
	var bi: int = i + dv.x * len
	var bj: int = j + dv.y * len
	if bi < 1 or bj < 1 or bi >= LTGeography.MAP_COLS - 1 or bj >= LTGeography.MAP_ROWS - 1:
		return {}
	for k in range(1, len + 1):
		if LTGeography._has_road(w, i + dv.x * k, j + dv.y * k):
			return {}
		var pa: Vector2 = Vector2(float(i + dv.x * (k - 1)), float(j + dv.y * (k - 1))) * 10.0
		var pb: Vector2 = Vector2(float(i + dv.x * k), float(j + dv.y * k)) * 10.0
		var rc: Dictionary = LTTerrain.road_cost(w, pa, pb)
		if not bool(rc["ok"]) or str(rc["kind"]) == "bridge":
			return {}
	# room for 40 m deep lots on both sides, clear of other lots and roads
	var a: Vector2 = Vector2(float(i), float(j)) * 10.0
	var b: Vector2 = Vector2(float(bi), float(bj)) * 10.0
	var box: Rect2 = Rect2(a, Vector2.ZERO).expand(b).grow(48.0)
	if dv.x != 0:
		box = Rect2(Vector2(minf(a.x, b.x) + 8.0, a.y - 48.0), Vector2(absf(b.x - a.x) - 8.0, 96.0))
	else:
		box = Rect2(Vector2(a.x - 48.0, minf(a.y, b.y) + 8.0), Vector2(96.0, absf(b.y - a.y) - 8.0))
	if LTGeography._rect_hits_lots(w, box):
		return {}
	for sg in w.roads:
		if bool(sg.get("removed", false)):
			continue
		var m: Vector2 = (LTGeography.node_pos(w, int(sg["a"])) + LTGeography.node_pos(w, int(sg["b"]))) * 0.5
		if box.grow(-6.0).has_point(m):
			return {}
	return {"b": LTGeography.node_id(w, bi, bj)}


# ================================================================ the budget

const BUDGET_LINES: Array = [
	["road_funding", "Street upkeep", "patching and plowing; less and streets wear faster"],
	["police_funding", "Police", "the sheriff's contract; less and crime goes up"],
	["fire_funding", "Fire protection", "the volunteer department; less and fires do more harm"],
	["parks_funding", "Parks", "mowing, playgrounds and the park keeper; families notice"],
	["property_tax", "Property tax rate", "what pays for it all"],
]


static func budget(w: LTWorld) -> Dictionary:
	return w.city.get("budget_plan", {})


## Opens budget season in January: the mayor proposes, the board votes by the
## end of the month, residents speak at the hearing.
static func _budget_season(w: LTWorld) -> void:
	if not bool(w.city.get("incorporated", false)):
		return
	var yr: int = LTCalendar.year(w.day)
	var bp: Dictionary = budget(w)
	if LTCalendar.month_index(w.day) == 0 and int(bp.get("year", -1)) != yr:
		w.city["budget_plan"] = {"year": yr, "status": "open", "day": w.day, "hearing": hearing(w)}
		w.chronicle_add("Budget season: the board needs the Year %d budget by the end of January. At the hearing, residents said: %s" % [yr, "; ".join(w.city["budget_plan"]["hearing"])], "city", true, [])
	elif str(bp.get("status", "")) == "open" and w.day - int(bp["day"]) > 31:
		# the board keeps last year's budget going when none is passed
		bp["status"] = "continued"
		w.chronicle_add("No budget passed in January, so the board kept last year's going. Residents grumbled that the mayor let it slide.", "city", true, [])
		for c in w.citizens:
			if w.is_present(c) and w.age_years(c) >= 18:
				c["trust_city"] = clampf(float(c["trust_city"]) - 2.0, 0.0, 100.0)


## What residents say at the budget hearing, from what they live with.
static func hearing(w: LTWorld) -> Array:
	var out: Array = []
	var worst: float = 100.0
	var worst_name: String = ""
	for st in w.streets:
		if ["county", "highway", "alley"].has(str(st["kind"])):
			continue
		var c: float = LTGeography.street_condition(w, int(st["id"]))
		if c > 0.0 and c < worst:
			worst = c
			worst_name = str(st["name"])
	if worst < 50.0:
		out.append("potholes on %s (%d of 100)" % [worst_name, maxi(1, roundi(worst))])
	var crimes: int = int(w.counters.get("thefts", 0)) - int(w.city.get("thefts_last_year", 0))
	w.city["thefts_last_year"] = int(w.counters.get("thefts", 0))
	if crimes >= 4:
		out.append("%d thefts last year, and they want more patrols" % crimes)
	if LTCivic.has_service(w, "park") and LTCivic.law(w, "parks_funding") < 1.0:
		out.append("the park is weedy and the swings are broken")
	var tax: float = LTCivic.law(w, "property_tax")
	if tax > 0.006:
		out.append("the property tax bill is too high")
	elif tax < 0.003 and worst < 50.0:
		out.append("a low tax rate is no bargain if the streets fall apart")
	var gap: int = int(w.city.get("income_12m", 0)) - int(w.city.get("spend_12m", 0))
	if gap < 0:
		out.append("the city spent %s more than it took in last year" % LTMoney.fmt(-gap))
	if LTFounder.waiting(w) >= 2:
		out.append("their grown children cannot find a place to live here")
	if out.is_empty():
		out.append("things are going well; keep it steady")
	return out


## The mayor's budget goes to the board. Changes were made through the laws on
## each line; this is the vote that adopts them for the year.
static func adopt(w: LTWorld) -> Dictionary:
	var bp: Dictionary = budget(w)
	if str(bp.get("status", "")) != "open":
		return {"ok": false, "message": "There is no budget waiting for a vote."}
	var gap: int = LTFinance.city_regular_income(w) - LTFinance.city_regular_spend(w)
	var passed: bool = true
	var txt: String = "The mayor adopted the budget."
	if LTGov.board_seated(w):
		var v: Array = LTGov.vote(w, "the Year %d budget" % int(bp["year"]), "property_tax", gap < 0)
		passed = bool(v[0])
		txt = str(v[3])
	if not passed:
		bp["tries"] = int(bp.get("tries", 0)) + 1
		return {"ok": false, "message": "%s Change a line and bring it back before the end of January." % txt}
	bp["status"] = "adopted"
	bp["adopted_day"] = w.day
	bp["gap"] = gap * 12
	w.chronicle_add("The Year %d budget is adopted. It plans %s %s for the year." % [int(bp["year"]), LTMoney.fmt(absi(gap * 12)), "to spare" if gap >= 0 else "short, made up from savings"], "city", true, [])
	return {"ok": true, "message": txt}


## The state's small-town street program: towns under 2,500 get back 60% of a
## street rebuild, one grant a year, as small Plains towns really pay for them.
const STREET_GRANT_SHARE: float = 0.6
const STREET_GRANT_TOWN: int = 2500


static func street_grant(w: LTWorld, p: Dictionary) -> void:
	if str(p["ptype"]) != "road_repair" or bool(p["private"]) or w.residents() >= STREET_GRANT_TOWN:
		return
	var yr: int = LTCalendar.year(w.day)
	if int(w.city.get("street_grant_year", -1)) == yr:
		return
	var amt: int = int(float(int(p["price"]) + int(p.get("change_orders", 0))) * STREET_GRANT_SHARE)
	if amt <= 0:
		return
	w.city["street_grant_year"] = yr
	w.ledger.pay("outside", "city", amt, "state aid")
	w.chronicle_add("The state's small-town street program paid back %s, 60%% of the cost to rebuild %s. One grant a year; the next one can come next year." % [LTMoney.fmt(amt), str(p["title"]).replace("Rebuild ", "")], "city", true, [])


## Pays down city debt early from cash: what is left of the oldest loan first.
static func pay_down(w: LTWorld, amount: int) -> Dictionary:
	var left: int = mini(amount, maxi(0, w.ledger.bal("city") - LTMoney.dollars(20000.0)))
	if left <= 0:
		return {"ok": false, "message": "The city needs to keep at least $20,000 in the bank."}
	var paid: int = 0
	for d in LTFinance.debts_of(w, "city", 0):
		if left <= 0:
			break
		var x: int = mini(left, int(d["balance"]))
		x = w.ledger.pay("city", LTFinance.creditor_acct(w, d), x, "debt_paydown")
		d["balance"] = int(d["balance"]) - x
		paid += x
		left -= x
		LTFinance._dhist(w, d, "The city paid %s extra toward the balance." % LTMoney.fmt(x))
		if int(d["balance"]) <= 0:
			d["balance"] = 0
			d["status"] = "paid"
			LTFinance._dhist(w, d, "Paid off early.")
	if paid <= 0:
		return {"ok": false, "message": "The city owes nothing."}
	w.chronicle_add("The city paid down %s of its debt early." % LTMoney.fmt(paid), "city", false, [])
	return {"ok": true, "message": "Paid %s off the city's debt." % LTMoney.fmt(paid)}


# ================================================================ goals

const GOALS: Array = [
	{"id": "pop_250", "label": "250 residents", "reward": "Second-class city status: the state shares its fuel tax for streets, about $45 a resident a year"},
	{"id": "school", "label": "A school in town", "reward": "A state Safe Routes to School grant: $80,000 for sidewalks near the school"},
	{"id": "grocery", "label": "A grocery store", "reward": "State Main Street designation: a $25,000 storefront grant, and visitors who stop to shop"},
	{"id": "balanced", "label": "Two years in the black", "reward": "An A credit rating: cheaper loans and bonds"},
	{"id": "pop_500", "label": "500 residents", "reward": "A Community Development Block Grant: $250,000 for a public project"},
]


static func goal_progress(w: LTWorld, id: String) -> Array:
	match id:
		"pop_250":
			return [w.residents(), 250]
		"pop_500":
			return [w.residents(), 500]
		"school":
			return [1 if (LTCivic.has_service(w, "school") or not w.open_businesses("private_school").is_empty()) else 0, 1]
		"grocery":
			return [1 if not w.open_businesses("grocery").is_empty() else 0, 1]
		"balanced":
			return [int(w.city.get("black_years", 0)), 2]
	return [0, 1]


static func goal_met(w: LTWorld, id: String) -> bool:
	return w.city.get("goals_met", {}).has(id)


static func _goals(w: LTWorld) -> void:
	if not w.city.has("goals_met"):
		w.city["goals_met"] = {}
	var met: Dictionary = w.city["goals_met"]
	for g in GOALS:
		var id: String = str(g["id"])
		if met.has(id):
			continue
		var pr: Array = goal_progress(w, id)
		if int(pr[0]) < int(pr[1]):
			continue
		met[id] = w.day
		match id:
			"pop_250":
				w.city["status"] = "second-class city"
			"school":
				w.ledger.pay("outside", "city", LTMoney.dollars(80000.0), "state grants")
			"grocery":
				w.ledger.pay("outside", "city", LTMoney.dollars(25000.0), "state grants")
				w.city["main_street"] = true
			"balanced":
				w.city["rating_boost"] = true
			"pop_500":
				w.ledger.pay("outside", "city", LTMoney.dollars(250000.0), "state grants")
		w.chronicle_add("Goal reached: %s. %s." % [g["label"], g["reward"]], "milestone", true, [])


## Extra pull on newcomers and shoppers from goals met.
static func pull_bonus(w: LTWorld) -> float:
	var b: float = 6.0 if bool(w.city.get("main_street", false)) else 0.0
	# word gets around: a town whose mayor sits on what people ask for, or let
	# their asks lapse in the last year, looks like a place that does not listen
	return b - ignored_penalty(w)


## What months of unanswered asks cost the town's appeal to families thinking
## of moving in: 4 for each ask left unanswered three months or more, 5 for
## each one that lapsed in the last year, at most 20.
static func ignored_penalty(w: LTWorld) -> float:
	var pen: float = 0.0
	for a in w.city.get("asks", []):
		if str(a["status"]) == "open" and int(a.get("answered_day", -1)) < 0 and a.has("deferred_day"):
			pen += 1.5
		elif str(a["status"]) == "open" and int(a.get("answered_day", -1)) < 0 and w.day - int(a["day"]) >= IGNORED_DAYS:
			pen += 4.0
		elif str(a["status"]) == "lapsed" and w.day - int(a.get("lapsed_day", 0)) < 365:
			pen += 5.0
	return minf(20.0, pen)


const IGNORED_DAYS: int = 90
const LAPSE_DAYS: int = 365


## An ask the mayor has not answered wears on people: each month past three it
## costs some trust, and after a year people stop asking and say so.
static func _ignored(w: LTWorld) -> void:
	for a in w.city.get("asks", []):
		if str(a["status"]) != "open" or int(a.get("answered_day", -1)) >= 0:
			continue
		var age: int = w.day - int(a["day"])
		var hit: float = 1.0
		if a.has("deferred_day"):
			var promised: int = int(a["deferred_day"])
			# a promise holds people's patience for a year; broken, it costs more
			if w.day - promised < PROMISE_DAYS:
				continue
			a["status"] = "lapsed"
			a["lapsed_day"] = w.day
			w.chronicle_add("A year after the mayor promised %s for next year, nothing has happened. People say the mayor's word is no good." % str(a["title"]).to_lower(), "city", true, [])
			# remembered for about a year, so it weighs on trust that long
			LTMemory.town_remembers(w, "promise_broken", -1, "Remembers that the mayor promised %s and did not deliver." % str(a["title"]).to_lower())
			continue
		if age < IGNORED_DAYS:
			continue
		if age >= LAPSE_DAYS:
			a["status"] = "lapsed"
			a["lapsed_day"] = w.day
			w.chronicle_add("People have stopped asking the mayor for %s. At the cafe they say the mayor does not listen. (%s)" % [str(a["title"]).to_lower(), a["why"]], "city", true, [])
			LTMemory.town_remembers(w, "ask_ignored", -1, "Remembers that the mayor never answered the town's ask for %s." % str(a["title"]).to_lower())
			continue
		elif age < IGNORED_DAYS + 31:
			w.chronicle_add("Three months on, the town's ask for %s has no answer from the mayor. People are starting to notice." % str(a["title"]).to_lower(), "city", true, [])
		for c in w.citizens:
			if w.is_present(c) and w.age_years(c) >= 18:
				c["trust_city"] = clampf(float(c["trust_city"]) - hit, 0.0, 100.0)


# ================================================================ the month

static func monthly(w: LTWorld) -> void:
	_refresh_asks(w)
	_ignored(w)
	_goals(w)
	_budget_season(w)
	if str(w.city.get("status", "")) == "second-class city":
		var aid: int = int(float(w.residents()) * float(LTMoney.dollars(ROAD_AID_PER_RESIDENT)) / 12.0)
		w.ledger.pay("outside", "city", aid, "state road aid")
	# a year in the black counts toward the credit goal
	if LTCalendar.month_index(w.day) == 11 and bool(w.city.get("incorporated", false)):
		if int(w.city.get("income_12m", 0)) > int(w.city.get("spend_12m", 0)):
			w.city["black_years"] = int(w.city.get("black_years", 0)) + 1
		else:
			w.city["black_years"] = 0


## Decisions waiting on the mayor now, for counting how often there is one.
static func decisions_waiting(w: LTWorld) -> int:
	var n: int = open_asks(w).size() + LTLand.pending_plats(w).size() + LTHomes.pending_variances(w).size()
	if str(budget(w).get("status", "")) == "open":
		n += 1
	for p in w.petitions:
		if str(p.get("status", "")) == "open" and bool(p.get("delivered", false)):
			n += 1
	for p in w.projects:
		if ["draft", "review"].has(str(p["status"])) and not bool(p["private"]):
			n += 1
	return n


## A Sim mayor answers the town's asks by temperament and what the city can pay.
static func ai(w: LTWorld, t: Dictionary) -> void:
	var cash: int = w.ledger.bal("city")
	# growth first: new lots add to the tax base that pays for everything else
	var order: Array = ["homes", "grocery", "shops", "school", "roads"]
	var asks: Array = open_asks(w)
	# promises made come first, then growth
	asks.sort_custom(func(x, y): return (x.has("deferred_day") and not y.has("deferred_day")) or ((x.has("deferred_day")) == (y.has("deferred_day")) and order.find(str(x["id"])) < order.find(str(y["id"]))))
	var homes_waiting: bool = false
	for a in asks:
		if str(a["id"]) == "homes":
			homes_waiting = true
	for a in asks:
		# what is free to spend: the bank, less signed contracts and two months of bills
		cash = LTMayorAI.spare_cash(w)
		var behind: bool = LTMayorAI.contracts_late(w)
		if int(a.get("answered_day", -1)) >= 0 and w.day - int(a["answered_day"]) < 120:
			continue
		var id: String = str(a["id"])
		var ok: bool = false
		match id:
			"homes", "shops":
				# a block of street is about $150,000 to $250,000 and its lots sell back
				# for most of that; a careful mayor keeps more in hand first
				# the lots are the city's to sell, so a new street pays itself back as
				# builders buy them; the street goes out to bid when cash and what the
				# bank will lend cover it, and the award borrows the difference
				var room: int = LTFinance.city_borrow_room(w, 0.06, 180) if LTFinance.city_credit_rating(w) != "D" and not behind and LTMayorAI.debt_ok(w, LTMoney.dollars(150000.0)) else 0
				var need: float = 200000.0 if float(t["risk"]) > 50.0 else 260000.0
				# even a careful council acts once families have been turned away for months
				if w.day - int(a["day"]) > 120:
					need -= 60000.0
				ok = cash + room > LTMoney.dollars(need) and not LTMayorAI.big_job_underway(w)
			"school":
				# a caring or driven mayor builds soon; any mayor does after a year of asking
				# a promised school is kept: the state pays most of a schoolhouse, and the
				# award borrows the town's share if the bank will lend it
				var kept: bool = a.has("deferred_day") and cash + (LTFinance.city_borrow_room(w, 0.06, 180) if LTMayorAI.debt_ok(w, LTMoney.dollars(60000.0)) else 0) > LTMoney.dollars(90000.0)
				ok = not behind and not LTMayorAI.big_job_underway(w) and (kept or cash > LTMoney.dollars(150000.0)) and (kept or float(t["kindness"]) + float(t["ambition"]) > 90.0 or w.day - int(a["day"]) > 365)
			"grocery":
				ok = true
			"roads":
				if homes_waiting and not a.has("deferred_day") and float(a["data"].get("worst", 30.0)) > 20.0:
					continue
				var growth_unpaid: bool = false
				for p in w.projects:
					if str(p["status"]) == "review" and ["road_build", "school", "school_small"].has(str(p["ptype"])):
						growth_unpaid = true
				if growth_unpaid and not a.has("deferred_day") and float(a["data"].get("worst", 30.0)) > 10.0:
					continue
				if behind or LTMayorAI.big_job_underway(w):
					continue
				# a promise half a year old with no money for a rebuild: patch it now,
				# the way a council keeps its word on a small budget
				if a.has("deferred_day") and w.day - int(a["deferred_day"]) > 180 and cash < LTMoney.dollars(160000.0) and cash > LTMoney.dollars(45000.0):
					var pr: Dictionary = LTProjects.define_project(w, "road_patch", int(a["data"]["street"]), int(float(LTProjects.BASE_COST["road_patch"]) * 1.3), -1)
					if bool(pr.get("ok", false)):
						a["answered_day"] = w.day
						w.chronicle_add("Mayor %s kept the promise on %s with a patch for now: a full rebuild is more than the city can pay this year." % [w.player["name"], str(a["title"]).to_lower()], "city", false, [])
					continue
				ok = cash > LTMoney.dollars(160000.0)
				if not ok and LTFinance.city_credit_rating(w) != "D" and cash > LTMoney.dollars(40000.0) and LTMayorAI.debt_ok(w, LTMoney.dollars(150000.0)):
					var rl: int = mini(LTMoney.dollars(150000.0), LTFinance.city_borrow_room(w, 0.06, 120))
					if rl >= LTMoney.dollars(80000.0):
						ok = bool(w.apply_action({"kind": "city_borrow", "amount": rl, "purpose": "street repair"}).get("ok", false))
		if not ok:
			continue
		var r: Dictionary = answer(w, id)
		if bool(r.get("ok", false)):
			w.chronicle_add("Mayor %s answered the town's ask for %s. Reason: %s" % [w.player["name"], str(a["title"]).to_lower(), a["why"]], "city", false, [])
	# what it cannot do this year it says so, before people give up asking
	for a in open_asks(w):
		if int(a.get("answered_day", -1)) < 0 and not a.has("deferred_day") and w.day - int(a["day"]) >= 200:
			var why: String = "the city is behind on what it owes contractors" if LTMayorAI.contracts_late(w) else ("one big job at a time, and one is under way" if LTMayorAI.big_job_underway(w) else "the money is not there this year")
			defer(w, str(a["id"]), why)
	var bp: Dictionary = budget(w)
	if str(bp.get("status", "")) == "open":
		_ai_balance(w, t)
		adopt(w)


## A Sim mayor writes the budget the way a small-town council does: a year in
## the red with little in the bank means a levy step up and a trim of parks;
## a fat surplus means a levy step down; a worn street gets more upkeep.
static func _ai_balance(w: LTWorld, t: Dictionary) -> void:
	var gap: int = LTFinance.city_regular_income(w) - LTFinance.city_regular_spend(w)
	var cash: int = w.ledger.bal("city")
	var laws: Dictionary = w.city["laws"]
	var step: Callable = func(key: String, dir: int) -> void:
		var cfg: Dictionary = LTCivic.LAWS[key]
		var nv: float = clampf(float(laws[key]) + float(dir) * float(cfg["step"]), float(cfg["min"]), float(cfg["max"]))
		if nv != float(laws[key]):
			w.apply_action({"kind": "set_law", "law": key, "value": nv})
	if gap < 0 and cash < LTMoney.dollars(250000.0) + absi(gap) * 12:
		step.call("property_tax", 1)
		if float(t["kindness"]) < 50.0:
			step.call("parks_funding", -1)
	elif gap * 12 > LTMoney.dollars(80000.0) and LTMayorAI.spare_cash(w) > LTMoney.dollars(400000.0) and not LTMayorAI.contracts_late(w):
		step.call("property_tax", -1)
	var worst: float = 100.0
	for st in w.streets:
		if not ["county", "highway", "alley"].has(str(st["kind"])):
			var c: float = LTGeography.street_condition(w, int(st["id"]))
			if c > 0.0:
				worst = minf(worst, c)
	# upkeep money comes after paying the bills: a town short of cash patches less
	if LTMayorAI.spare_cash(w) < 0 and float(laws["road_funding"]) > 1.0:
		step.call("road_funding", -1)
	elif worst < 50.0 and float(laws["road_funding"]) < 1.5 and gap > 0:
		step.call("road_funding", 1)
	elif worst > 80.0 and float(laws["road_funding"]) > 1.0:
		step.call("road_funding", -1)
