class_name LTFoundations
## Local charities that Sims start for a real need they see in town.
##
## How it works, as in a real small town:
## - Someone with a big heart, or someone who went through the need themselves,
##   files articles of incorporation with the State of Northland ($30) and asks
##   two people they trust to sit on the board with them.
## - They apply to the IRS for tax exempt status (Form 1023-EZ, $275, or the full
##   Form 1023, $600, for a big building goal). The letter takes months. Neighbors
##   still give while they wait; businesses and grant makers wait for the letter.
## - Money comes from neighbors, businesses, a pancake supper or a 5K, a yearly
##   grant from the Northland Community Foundation, and city money if the council
##   agrees to give some.
## - Money goes to the need itself: groceries, medical bills, repairs after a
##   storm, tuition, a park, the old schoolhouse.
## - Things go wrong too: donors tire, a treasurer steals now and then and goes to
##   court, a board that skips the yearly IRS filing three years running loses its
##   exempt status. When the need is gone the board closes the fund, and what is
##   left must go to another charity, as the law requires.

const STATE_FILING_FEE: int = 3000          # articles of incorporation
const IRS_EZ_FEE: int = 27500               # Form 1023-EZ
const IRS_FULL_FEE: int = 60000             # Form 1023
const MONTHLY_OVERHEAD: int = 5500          # bank fees and liability insurance
const RESERVE: int = 30000                  # kept back for the bills
const STATE_GRANT_MAKER: String = "the Northland Community Foundation"

const CAUSES: Dictionary = {
	"food": {"label": "groceries for families who run short", "goal": 0},
	"medical": {"label": "medical bills for neighbors who cannot pay them", "goal": 0},
	"disaster": {"label": "repairs for families the storm left without insurance", "goal": 0},
	"scholarship": {"label": "college tuition for young people and workers", "goal": 0},
	"park": {"label": "a park for the town's children", "goal": 3000000},
	"schoolhouse": {"label": "restoring the old one room schoolhouse", "goal": 7500000},
	"homeless": {"label": "shelter and a way back into a home for people with nowhere to live", "goal": 0},
}


## The founder the player is living as runs the fund by hand: who sits on the
## board, who keeps the books, when to hold a fundraiser, who to ask, and every
## gift that goes out. The town's own giving still comes in on its own.
static func played(w: LTWorld, f: Dictionary) -> bool:
	return LTLife.is_on(w) and int(f["founder"]) == LTLife.cid(w)


## Households with no home at all, and who is in them.
static func homeless_households(w: LTWorld) -> Array:
	var out: Array = []
	for h in w.households:
		if int(h["lot"]) < 0 and not w.household_members(h).is_empty():
			var here: bool = false
			for m in w.household_members(h):
				if w.is_present(m):
					here = true
			if here:
				out.append(h)
	return out


static func list(w: LTWorld) -> Array:
	if not w.city.has("foundations"):
		w.city["foundations"] = []
	return w.city["foundations"]


static func get_f(w: LTWorld, fid: int) -> Dictionary:
	var fl: Array = list(w)
	if fid < 0 or fid >= fl.size():
		return {}
	return fl[fid]


static func acct(f: Dictionary) -> String:
	return "f:%d" % int(f["id"])


static func is_active(f: Dictionary) -> bool:
	return ["filing", "pending", "exempt", "revoked"].has(str(f["status"]))


static func status_text(f: Dictionary) -> String:
	match str(f["status"]):
		"filing":
			return "Incorporated, applying to the IRS"
		"pending":
			return "Waiting on the IRS letter"
		"exempt":
			return "Tax exempt charity"
		"revoked":
			return "Lost tax exempt status"
		"closed":
			return "Closed"
	return str(f["status"])


static func _log(w: LTWorld, f: Dictionary, text: String) -> void:
	f["log"].append({"day": w.day, "text": text})
	if f["log"].size() > 80:
		f["log"].remove_at(0)


## The economy and the hazards report real hardship here, so a founder has
## something true to answer.
static func note_need(w: LTWorld, kind: String, key: int, amount: int = 0, extra: Dictionary = {}) -> void:
	if not w.city.has("fdn_need"):
		w.city["fdn_need"] = {"food": {}, "disaster": []}
	var n: Dictionary = w.city["fdn_need"]
	match kind:
		"food":
			n["food"][str(key)] = w.day
		"disaster":
			var e: Dictionary = {"cid": key, "amount": amount, "day": w.day, "helped": 0}
			e.merge(extra)
			n["disaster"].append(e)
			if n["disaster"].size() > 120:
				n["disaster"].remove_at(0)


# ---------------------------------------------------------------- what the town needs

static func _food_households(w: LTWorld, within: int) -> Array:
	var out: Array = []
	var n: Dictionary = w.city.get("fdn_need", {})
	for k in n.get("food", {}):
		if w.day - int(n["food"][k]) > within:
			continue
		var h: Dictionary = w.hh(int(k))
		if h.is_empty() or w.household_members(h).is_empty():
			continue
		out.append(h)
	return out


static func _medical_debts(w: LTWorld) -> Array:
	var out: Array = []
	for d in w.debts:
		if str(d["type"]) != "medical" or not LTFinance.is_active(d) or str(d["debtor_kind"]) != "p":
			continue
		if int(d["balance"]) < LTMoney.dollars(200.0):
			continue
		var c: Dictionary = w.cit(int(d["debtor_id"]))
		if w.is_present(c):
			out.append(d)
	return out


static func _disaster_cases(w: LTWorld, within: int) -> Array:
	var out: Array = []
	for e in w.city.get("fdn_need", {}).get("disaster", []):
		if w.day - int(e["day"]) > within or int(e["helped"]) >= int(e["amount"]):
			continue
		if w.is_present(w.cit(int(e["cid"]))):
			out.append(e)
	return out


static func _schoolhouse(w: LTWorld) -> Dictionary:
	for m in LTTerrain.landmarks(w):
		if str(m.get("kind", "")) == "schoolhouse" and not m.has("restored_day"):
			return m
	return {}


## How strong the need is now, by cause. Zero means there is nothing to answer.
static func need_strength(w: LTWorld, cause: String) -> float:
	match cause:
		"food":
			return float(_food_households(w, 120).size())
		"medical":
			var tot: int = 0
			for d in _medical_debts(w):
				tot += int(d["balance"])
			return float(tot) / float(LTMoney.dollars(1000.0))
		"disaster":
			var tot2: int = 0
			for e in _disaster_cases(w, 180):
				tot2 += int(e["amount"]) - int(e["helped"])
			return float(tot2) / float(LTMoney.dollars(2000.0))
		"scholarship":
			var kids: int = 0
			for c in w.citizens:
				if w.is_present(c) and w.age_years(c) >= 14 and w.age_years(c) <= 17:
					kids += 1
			return float(kids) * 0.3
		"park":
			if LTCivic.has_service(w, "park"):
				return 0.0
			var a: Dictionary = LTCivic._affected_for(w, "park")
			return 0.0 if a.is_empty() else float(a["strength"]) * 0.5
		"schoolhouse":
			if _schoolhouse(w).is_empty() or w.citizens.size() < 120:
				return 0.0
			return 2.0
		"homeless":
			return float(homeless_households(w).size()) * 3.0
	return 0.0


# ---------------------------------------------------------------- the monthly round

static func monthly(w: LTWorld) -> void:
	_maybe_found(w)
	for f in list(w):
		if not is_active(f):
			continue
		_board_upkeep(w, f)
		if not is_active(f):
			continue
		_irs(w, f)
		_raise(w, f)
		_give(w, f)
		LTNonprofit.maybe_grow_up(w, f)
		if LTNonprofit.is_org(f):
			LTNonprofit.monthly(w, f)
		_treasurer(w, f)
		_annual_filing(w, f)
		_maybe_close(w, f)
	if LTMayorAI.is_on(w):
		_sim_mayor_grants(w)


static func _maybe_found(w: LTWorld) -> void:
	var active: int = 0
	var covered: Dictionary = {}
	for f in list(w):
		if is_active(f):
			active += 1
			covered[str(f["cause"])] = true
	var present: int = 0
	for c in w.citizens:
		if w.is_present(c):
			present += 1
	# a town carries only so many charities: about one for every 120 people
	if active >= clampi(present / 120, 1, 5):
		return
	var causes: Array = CAUSES.keys()
	causes.shuffle()
	for cause in causes:
		if covered.has(cause):
			continue
		var s: float = need_strength(w, cause)
		if s < 3.0:
			continue
		# a disaster draws people together in weeks; other needs take years to find a champion
		var chance: float = {"disaster": 0.3, "food": 0.04, "medical": 0.03, "scholarship": 0.012, "park": 0.03, "schoolhouse": 0.01, "homeless": 0.03}[cause]
		chance *= clampf(s / 8.0, 0.4, 1.5)
		if w.rng.randf() >= chance:
			continue
		var founder: Dictionary = _pick_founder(w, cause)
		if founder.is_empty():
			continue
		# some founders build a staffed nonprofit; most start a volunteer fund
		if LTNonprofit.sim_wants_org(w, founder, cause) and not LTNonprofit.sim_found(w, founder, cause).is_empty():
			return
		found(w, founder, cause)
		return


## People who lived the need themselves count it for a lot.
static func _lived(w: LTWorld, c: Dictionary, cause: String) -> bool:
	match cause:
		"food":
			return int(w.hh(int(c["household"])).get("charity_days", 0)) > 0
		"medical":
			for d in w.debts:
				if str(d["type"]) == "medical" and str(d["debtor_kind"]) == "p" and int(d["debtor_id"]) == int(c["id"]):
					return true
		"disaster":
			for e in w.city.get("fdn_need", {}).get("disaster", []):
				if int(e["cid"]) == int(c["id"]):
					return true
		"scholarship":
			return float(c["education"]) < 45.0 and float(c["traits"]["ambition"]) > 55.0
		"park":
			for k in c["rel"]:
				if str(c["rel"][k]["kind"]) == "child":
					var kid: Dictionary = w.cit(int(k))
					if w.is_present(kid) and w.age_years(kid) < 13:
						return true
		"schoolhouse":
			return w.age_years(c) >= 60
		"homeless":
			return bool(c["homeless"]) or c.has("was_homeless")
	return false


static func _pick_founder(w: LTWorld, cause: String) -> Dictionary:
	var best: Dictionary = {}
	var best_s: float = 0.0
	for c in w.citizens:
		if not w.is_present(c) or w.age_years(c) < 25 or LTJustice.in_jail(w, c):
			continue
		if c.has("founded") and not c["founded"].is_empty():
			continue
		if LTJustice.record_count(c) > 0:
			continue
		var t: Dictionary = c["traits"]
		var cash: int = w.cash(c)
		if cash < STATE_FILING_FEE + IRS_EZ_FEE + LTMoney.dollars(300.0):
			continue
		var s: float = float(t["kindness"]) * 0.5 + float(t["sociability"]) * 0.3 + float(t["discipline"]) * 0.2
		if _lived(w, c, cause):
			s += 15.0
		if cash > LTMoney.dollars(60000.0):
			s += 8.0
		if cause == "schoolhouse" and w.age_years(c) < 50:
			s -= 20.0
		s += w.rng.randf_range(-6.0, 6.0)
		if s > best_s:
			best_s = s
			best = c
	if best_s < 68.0:
		return {}
	return best


static func _name_for(w: LTWorld, c: Dictionary, cause: String) -> String:
	var town: String = str(w.city["name"])
	var last: String = str(c["last_name"])
	match cause:
		"food":
			return "%s Community Food Fund" % town
		"medical":
			return "%s Family Medical Relief Fund" % last
		"disaster":
			var last_cause: String = "Storm"
			var dl: Array = w.city.get("fdn_need", {}).get("disaster", [])
			if not dl.is_empty():
				last_cause = str(dl[dl.size() - 1].get("cause", "storm")).capitalize()
			return "%s %s Relief Fund" % [town, last_cause]
		"scholarship":
			return "%s Scholarship Fund" % last
		"park":
			return "Friends of %s Park" % town
		"schoolhouse":
			return "%s Historical Society" % town
		"homeless":
			return "Open Door %s" % town
	return "%s Fund" % town


static func found(w: LTWorld, c: Dictionary, cause: String, fname: String = "") -> Dictionary:
	var fl: Array = list(w)
	var big: bool = int(CAUSES[cause]["goal"]) >= LTMoney.dollars(50000.0)
	var f: Dictionary = {
		"id": fl.size(), "name": fname if fname.length() >= 3 else _name_for(w, c, cause), "cause": cause, "founder": int(c["id"]),
		"board": [int(c["id"])], "treasurer": -1, "status": "filing", "founded_day": w.day,
		"irs_form": "1023" if big else "1023-EZ", "irs_due": -1, "exempt_day": -1, "closed_day": -1,
		"raised": 0, "given": 0, "helped": [], "donors": {}, "biz_gifts": {}, "log": [],
		"year_in": 0, "filings_missed": 0, "next_filing": -1, "fatigue": 0.0, "scandal_until": -1,
		"goal": int(CAUSES[cause]["goal"]), "stage": "", "stage_day": -1, "last_gift_day": w.day,
		"city_grants": 0, "skim": 0, "skim_found": false, "lived": _lived(w, c, cause),
	}
	fl.append(f)
	w.ledger.open(acct(f))
	c["founded"] = {"fid": int(f["id"])}
	# the founder pays the filing fees and seeds the fund
	w.ledger.pay(w.acct_p(c), "outside", STATE_FILING_FEE, "charity_fees")
	var fee: int = IRS_FULL_FEE if big else IRS_EZ_FEE
	w.ledger.pay(w.acct_p(c), "outside", fee, "charity_fees")
	var seed: int = clampi(int(float(w.cash(c)) * 0.04), LTMoney.dollars(100.0), LTMoney.dollars(5000.0))
	seed = int(float(seed) * (0.5 + float(c["traits"]["kindness"]) / 100.0))
	_donate(w, f, w.acct_p(c), seed, int(c["id"]))
	# two people the founder trusts join the board
	var picks: Array = []
	for k in c["rel"]:
		var o: Dictionary = w.cit(int(k))
		if not w.is_present(o) or w.age_years(o) < 21 or LTJustice.in_jail(w, o):
			continue
		var r: Dictionary = c["rel"][k]
		picks.append([float(r["trust"]) + float(o["traits"]["kindness"]) * 0.3 + w.rng.randf_range(0.0, 10.0), o])
	picks.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	for p in picks:
		if f["board"].size() >= 3:
			break
		f["board"].append(int(p[1]["id"]))
	_fill_board(w, f)
	_pick_treasurer(w, f)
	f["irs_due"] = w.day + (w.rng.randi_range(90, 240) if big else w.rng.randi_range(30, 120))
	f["status"] = "pending"
	var why: String = lived_text(f) if bool(f["lived"]) else "because they saw neighbors who needed it"
	_log(w, f, "Founded by %s %s. Filed articles of incorporation with the State of Northland (%s) and Form %s with the IRS (%s)." % [w.full_name(c), why, LTMoney.fmt(STATE_FILING_FEE), f["irs_form"], LTMoney.fmt(fee)])
	w.log_sim(c, "Started %s to raise money for %s, %s. Paid %s in filing fees and put in %s to get it going." % [f["name"], CAUSES[cause]["label"], why, LTMoney.fmt(STATE_FILING_FEE + fee), LTMoney.fmt(seed)], true)
	for bid in f["board"]:
		if int(bid) != int(c["id"]):
			var b: Dictionary = w.cit(int(bid))
			w.log_sim(b, "Joined the board of %s at %s's request." % [f["name"], c["first_name"]], true)
			LTPeople.relate_event(w, b, c, "friend", 4.0, 4.0)
	c["needs"]["respect"] = minf(100.0, float(c["needs"]["respect"]) + 10.0)
	w.chronicle_add("%s started %s, a new charity for %s." % [w.full_name(c), f["name"], CAUSES[cause]["label"]], "charity", true, [c["id"]])
	w.counters["foundations"] = int(w.counters.get("foundations", 0)) + 1
	return f


## A board needs three people. Empty seats go to the most generous donors, then to kind neighbors.
static func _fill_board(w: LTWorld, f: Dictionary) -> void:
	var cands: Array = []
	for k in f["donors"]:
		var o: Dictionary = w.cit(int(k))
		if w.is_present(o) and not f["board"].has(int(k)) and w.age_years(o) >= 21 and LTJustice.record_count(o) == 0 and not f.get("banned", []).has(int(k)):
			cands.append([float(f["donors"][k]) / 100.0 + float(o["traits"]["kindness"]), o])
	if cands.size() < 3 - f["board"].size():
		for o in w.citizens:
			if w.is_present(o) and not f["board"].has(int(o["id"])) and w.age_years(o) >= 25 and float(o["traits"]["kindness"]) > 60.0 and LTJustice.record_count(o) == 0 and not f.get("banned", []).has(int(o["id"])):
				cands.append([float(o["traits"]["kindness"]) + float(o["traits"]["sociability"]) * 0.3 + w.rng.randf_range(0.0, 20.0) - 50.0, o])
	cands.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	for p in cands:
		if f["board"].size() >= 3:
			break
		if f["board"].has(int(p[1]["id"])):
			continue
		f["board"].append(int(p[1]["id"]))
		if int(f["founder"]) != int(p[1]["id"]) and w.day != int(f["founded_day"]):
			_log(w, f, "%s joined the board." % w.full_name(p[1]))
			w.log_sim(p[1], "Joined the board of %s." % f["name"], false)


## Whoever on the board is best with money keeps the books.
static func _pick_treasurer(w: LTWorld, f: Dictionary) -> void:
	var best: int = -1
	var bs: float = -1e9
	for bid in f["board"]:
		var b: Dictionary = w.cit(int(bid))
		var s: float = float(b["skills"].get("finance", 30.0)) + float(b["traits"]["discipline"]) * 0.5 + w.rng.randf_range(0.0, 10.0)
		if s > bs:
			bs = s
			best = int(bid)
	f["treasurer"] = best


static func _board_upkeep(w: LTWorld, f: Dictionary) -> void:
	var kept: Array = []
	for bid in f["board"]:
		var b: Dictionary = w.cit(int(bid))
		if w.is_present(b) and not LTJustice.in_jail(w, b):
			kept.append(int(bid))
		elif not b.is_empty():
			_log(w, f, "%s left the board%s." % [w.full_name(b), " after they died" if not bool(b["alive"]) else ""])
	f["board"] = kept
	if played(w, f):
		if not f["board"].has(int(f["founder"])):
			f["board"].push_front(int(f["founder"]))
		if not f["board"].has(int(f["treasurer"])):
			f["treasurer"] = int(f["founder"])
		return
	if kept.size() < 3:
		_fill_board(w, f)
	if f["board"].size() < 2:
		close(w, f, "nobody was left to serve on the board")
		return
	if not f["board"].has(int(f["treasurer"])):
		_pick_treasurer(w, f)


static func _irs(w: LTWorld, f: Dictionary) -> void:
	if str(f["status"]) != "pending" or w.day < int(f["irs_due"]):
		return
	f["status"] = "exempt"
	f["exempt_day"] = w.day
	f["next_filing"] = w.day + 365
	_log(w, f, "The IRS letter came: %s is a 501(c)(3) public charity, and gifts to it are tax deductible back to the day it was founded." % f["name"])
	w.chronicle_add("%s is now a tax exempt charity." % f["name"], "charity", false, [f["founder"]])


# ---------------------------------------------------------------- money in

static func _donate(w: LTWorld, f: Dictionary, from_acct: String, amount: int, donor: int) -> int:
	var got: int = w.ledger.pay(from_acct, acct(f), amount, "charity_gifts")
	if got <= 0:
		return 0
	f["raised"] = int(f["raised"]) + got
	f["year_in"] = int(f["year_in"]) + got
	f["last_gift_day"] = w.day
	if f.has("yr"):
		f["yr"]["gifts"] = int(f["yr"]["gifts"]) + got
	if donor >= 0:
		f["donors"][str(donor)] = int(f["donors"].get(str(donor), 0)) + got
	return got


## How warm the town is toward this fund right now.
static func goodwill(w: LTWorld, f: Dictionary) -> float:
	var g: float = 1.0 - clampf(float(f["fatigue"]), 0.0, 0.6)
	if w.day < int(f["scandal_until"]):
		g *= 0.2
	if str(f["status"]) == "revoked":
		g *= 0.5
	return g


static func _raise(w: LTWorld, f: Dictionary) -> void:
	var exempt: bool = str(f["status"]) == "exempt"
	var month: int = LTCalendar.month_index(w.day)
	var good: float = goodwill(w, f)
	# year end giving: about a third of what charities raise comes in December
	var season: float = 2.5 if month == 11 else 1.0
	if w.day - int(f["founded_day"]) > 365:
		f["fatigue"] = minf(0.6, float(f["fatigue"]) + 0.012)
	# a fund that already has its goal in hand stops asking
	var still: float = 0.3 if str(f["stage"]) == "pledged" else 1.0
	var board: Array = f["board"]
	var count: int = 0
	var total: int = 0
	for c in w.citizens:
		if not w.is_present(c) or w.age_years(c) < 18 or board.has(int(c["id"])):
			continue
		var cash: int = w.cash(c)
		if cash < LTMoney.dollars(400.0) or float(c["needs"]["money_security"]) < 30.0:
			continue
		var t: Dictionary = c["traits"]
		var p: float = 0.012 + float(t["kindness"]) / 100.0 * 0.035
		for bid in board:
			if c["rel"].has(int(bid)) and float(c["rel"][int(bid)]["trust"]) > 50.0:
				p += 0.04
				break
		if f["helped"].has(int(c["id"])):
			p += 0.06
		if f["donors"].has(str(c["id"])):
			p += 0.02
		if not exempt:
			p *= 0.6
		p *= good * season * still * 0.75
		if w.rng.randf() >= p:
			continue
		# most gifts are $20 to $100; a well off, generous neighbor may write a bigger check
		var share: float = w.rng.randf_range(0.001, 0.004) * (0.6 + float(t["kindness"]) / 100.0)
		var amt: int = int(float(cash) * share)
		var cap: float = 1000.0 if cash > LTMoney.dollars(50000.0) and float(t["kindness"]) > 70.0 else 200.0
		amt = clampi(amt, LTMoney.dollars(10.0), LTMoney.dollars(cap))
		amt = int(round(float(amt) / 500.0)) * 500
		var got: int = _donate(w, f, w.acct_p(c), amt, int(c["id"]))
		if got > 0:
			count += 1
			total += got
			c["needs"]["respect"] = minf(100.0, float(c["needs"]["respect"]) + 1.0)
			if got >= LTMoney.dollars(500.0):
				w.log_sim(c, "Gave %s to %s." % [LTMoney.fmt(got), f["name"]], false)
	# board members give too, and are expected to
	for bid in board:
		var b: Dictionary = w.cit(int(bid))
		if w.cash(b) > LTMoney.dollars(800.0) and w.rng.randf() < 0.25 * season * still:
			var bg: int = _donate(w, f, w.acct_p(b), LTMoney.dollars(w.rng.randf_range(25.0, 100.0)), int(b["id"]))
			count += 1 if bg > 0 else 0
			total += bg
	if count > 0:
		_log(w, f, "%d %s from neighbors this month, %s in all." % [count, "gift" if count == 1 else "gifts", LTMoney.fmt(total)])
	if still < 1.0 or played(w, f):
		return
	if exempt:
		_business_gifts(w, f, good)
		_grant(w, f)
	_fundraiser(w, f, good)


static func _business_gifts(w: LTWorld, f: Dictionary, good: float) -> void:
	for b in w.open_businesses():
		var key: String = str(b["id"])
		if w.day - int(f["biz_gifts"].get(key, -9999)) < 365:
			continue
		if int(b.get("month_revenue", 0)) - int(b.get("month_costs", 0)) <= 0 or w.ledger.bal(w.acct_b(b)) < LTMoney.dollars(3000.0):
			continue
		var kind: float = 50.0
		if not b["owners"].is_empty():
			var o: Dictionary = w.cit(int(b["owners"][0]))
			if not o.is_empty():
				kind = float(o["traits"]["kindness"])
		if w.rng.randf() >= 0.03 * kind / 50.0 * good:
			continue
		var amt: int = LTMoney.dollars(float(w.rng.randi_range(2, 10) * 50))
		var got: int = _donate(w, f, w.acct_b(b), amt, -1)
		if got > 0:
			f["biz_gifts"][key] = w.day
			_log(w, f, "%s gave %s." % [b["name"], LTMoney.fmt(got)])


## Once a year a fund that has its IRS letter can ask the state community foundation.
static func _grant(w: LTWorld, f: Dictionary) -> void:
	if LTCalendar.month_index(w.day) != 2 or w.day - int(f["exempt_day"]) < 120:
		return
	if w.day < int(f["scandal_until"]):
		return
	var chance: float = 0.3 + (0.1 if int(f["given"]) > LTMoney.dollars(2000.0) else 0.0) + (0.1 if int(f["filings_missed"]) == 0 else -0.2)
	var big: bool = str(f["cause"]) == "schoolhouse" or str(f["cause"]) == "park"
	var amt: int = LTMoney.dollars(float(w.rng.randi_range(4, 20) * 500)) if not big else LTMoney.dollars(float(w.rng.randi_range(5, 25) * 1000))
	if w.rng.randf() >= chance:
		_log(w, f, "Applied for a grant from %s. Turned down this year." % STATE_GRANT_MAKER)
		return
	_donate(w, f, "outside", amt, -1)
	_log(w, f, "Won a %s grant from %s." % [LTMoney.fmt(amt), STATE_GRANT_MAKER])
	w.chronicle_add("%s won a %s grant from %s." % [f["name"], LTMoney.fmt(amt), STATE_GRANT_MAKER], "charity", false, [f["founder"]])


## A pancake supper in spring and fall, a 5K in summer.
static func _fundraiser(w: LTWorld, f: Dictionary, good: float) -> void:
	var month: int = LTCalendar.month_index(w.day)
	var what: String = ""
	if month == 3 or month == 9:
		what = "pancake supper"
	elif month == 6:
		what = "5K fun run"
	if what == "" or w.rng.randf() > 0.6:
		return
	var adults: int = 0
	for c in w.citizens:
		if w.is_present(c) and w.age_years(c) >= 14:
			adults += 1
	var came: int = int(float(adults) * w.rng.randf_range(0.06, 0.16) * good)
	if came < 8:
		return
	var ticket: float = 10.0 if what == "pancake supper" else 25.0
	var cost: float = 4.0 if what == "pancake supper" else 9.0
	var gross: int = LTMoney.dollars(float(came) * (ticket + w.rng.randf_range(2.0, 8.0)))
	if w.rng.randf() < 0.35:
		gross += LTMoney.dollars(float(w.rng.randi_range(5, 25) * 100))
	var spent: int = LTMoney.dollars(float(came) * cost)
	_donate(w, f, "outside", gross, -1)
	var store: Array = w.open_businesses("grocery")
	w.ledger.pay(acct(f), w.acct_b(store[0]) if not store.is_empty() else "outside", spent, "charity_costs")
	f["year_in"] = int(f["year_in"]) - spent
	f["raised"] = int(f["raised"]) - spent
	_log(w, f, "Held a %s: %d people came, %s raised after %s in costs." % [what, came, LTMoney.fmt(gross - spent), LTMoney.fmt(spent)])
	w.chronicle_add("%d people came out for the %s %s and raised %s." % [came, f["name"], what, LTMoney.fmt(gross - spent)], "charity", false, [f["founder"]])


## The city council can give a charity public money. The board takes it unless it lost its standing.
static func city_grant(w: LTWorld, fid: int, amount: int) -> Dictionary:
	var f: Dictionary = get_f(w, fid)
	if f.is_empty() or not is_active(f):
		return {"ok": false, "message": "That charity is not operating."}
	if amount <= 0:
		return {"ok": false, "message": "Pick an amount."}
	if w.ledger.bal("city") < amount:
		return {"ok": false, "message": "The city does not have %s to give." % LTMoney.fmt(amount)}
	if str(f["status"]) == "revoked":
		return {"ok": false, "message": "%s lost its tax exempt status. The city attorney says public money cannot go to it until it is restored." % f["name"]}
	var got: int = _donate(w, f, "city", amount, -1)
	f["city_grants"] = int(f["city_grants"]) + got
	_log(w, f, "The city gave %s. The board voted to accept it and report how it is spent." % LTMoney.fmt(got))
	w.chronicle_add("The city gave %s to %s." % [LTMoney.fmt(got), f["name"]], "charity", true, [f["founder"]])
	return {"ok": true, "message": "Gave %s to %s." % [LTMoney.fmt(got), f["name"]]}


static func _sim_mayor_grants(w: LTWorld) -> void:
	if LTCalendar.month_index(w.day) != 10:
		return
	for f in list(w):
		if str(f["status"]) != "exempt" or not ["food", "medical", "disaster"].has(str(f["cause"])):
			continue
		if w.ledger.bal("city") < LTMoney.dollars(80000.0) or w.rng.randf() > 0.5:
			continue
		city_grant(w, int(f["id"]), LTMoney.dollars(float(w.rng.randi_range(2, 10) * 500)))


# ---------------------------------------------------------------- money out

static func _spendable(w: LTWorld, f: Dictionary) -> int:
	return maxi(0, w.ledger.bal(acct(f)) - RESERVE)


static func _helped(w: LTWorld, f: Dictionary, c: Dictionary, amount: int, what: String) -> void:
	f["given"] = int(f["given"]) + amount
	if f.has("yr"):
		f["yr"]["program"] = int(f["yr"]["program"]) + amount
		f["served"] = int(f.get("served", 0)) + 1
	if not f["helped"].has(int(c["id"])):
		f["helped"].append(int(c["id"]))
	c["needs"]["money_security"] = minf(100.0, float(c["needs"]["money_security"]) + 6.0)
	w.log_sim(c, "%s %s." % [f["name"], what], amount >= LTMoney.dollars(500.0))
	var founder: Dictionary = w.cit(int(f["founder"]))
	if w.is_present(founder) and int(founder["id"]) != int(c["id"]):
		LTPeople.relate_event(w, c, founder, "acquaintance", 6.0, 4.0)
	f["fatigue"] = maxf(0.0, float(f["fatigue"]) - 0.01)


static func _give(w: LTWorld, f: Dictionary) -> void:
	var oh: int = w.ledger.pay(acct(f), "outside", MONTHLY_OVERHEAD, "charity_costs")
	if f.has("yr"):
		f["yr"]["admin"] = int(f["yr"]["admin"]) + oh
	if played(w, f):
		LTLifeC.fdn_month(w, f)
		return
	match str(f["cause"]):
		"food":
			_give_food(w, f)
		"medical":
			_give_medical(w, f)
		"disaster":
			_give_disaster(w, f)
		"scholarship":
			_give_scholarships(w, f)
		"park":
			_give_park(w, f)
		"schoolhouse":
			_give_schoolhouse(w, f)
		"homeless":
			_give_homeless(w, f, _spendable(w, f))


## Rapid rehousing, the way it is done now: pay a landlord the first month and
## the deposit so a family gets a lease of its own, and pay for shelter nights
## while there is nothing free.
const SHELTER_NIGHT: int = 1800      # a cot and a meal at the church hall, per person
static func rehouse_cost(w: LTWorld, h: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	for l in w.lots:
		if not ["apartment", "house"].has(str(l["use"])) or (str(l["use"]) == "house" and str(l["owner_kind"]) == "sim"):
			continue
		for i in l["units"].size():
			if int(l["units"][i]) == -1:
				var r: int = LTApartments.rent_for(w, l, i)
				if best.is_empty() or r < int(best["rent"]):
					best = {"lot": int(l["id"]), "unit": i, "rent": r, "cost": r * 2 + LTMoney.dollars(150.0)}
	return best


static func rehouse(w: LTWorld, f: Dictionary, h: Dictionary) -> int:
	var spot: Dictionary = rehouse_cost(w, h)
	if spot.is_empty() or _spendable(w, f) < int(spot["cost"]) or int(h["lot"]) >= 0:
		return 0
	var l: Dictionary = w.lot(int(spot["lot"]))
	var paid: int = w.ledger.pay(acct(f), LTCivic.owner_acct(w, l), int(spot["rent"]) * 2, "charity_aid")
	paid += w.ledger.pay(acct(f), "outside", LTMoney.dollars(150.0), "charity_aid")
	LTPeople.move_household_into(w, h, int(spot["lot"]), int(spot["unit"]))
	h["tenure"] = "rent"
	h["rent"] = int(spot["rent"])
	h["rent_late"] = 0
	for m in w.household_members(h):
		m["was_homeless"] = w.day
		m["needs"]["shelter"] = minf(100.0, float(m["needs"]["shelter"]) + 30.0)
	var adults: Array = w.household_adults(h)
	var who: Dictionary = adults[0] if not adults.is_empty() else w.household_members(h)[0]
	_helped(w, f, who, paid, "paid the first month and deposit on a place on %s (%s), so the family has a home again" % [LTGeography.lot_label(w, int(spot["lot"])), LTMoney.fmt(paid)])
	return paid


static func shelter_month(w: LTWorld, f: Dictionary, h: Dictionary) -> int:
	var n: int = 0
	for m in w.household_members(h):
		if w.is_present(m):
			n += 1
	var cost: int = n * 30 * SHELTER_NIGHT
	if _spendable(w, f) < cost:
		return 0
	var paid: int = w.ledger.pay(acct(f), "outside", cost, "charity_aid")
	h["shelter_until"] = w.day + 30
	var adults: Array = w.household_adults(h)
	var who: Dictionary = adults[0] if not adults.is_empty() else w.household_members(h)[0]
	_helped(w, f, who, paid, "paid for a month of beds and meals at the shelter (%s)" % LTMoney.fmt(paid))
	return paid


static func _give_homeless(w: LTWorld, f: Dictionary, budget: int) -> int:
	var spent: int = 0
	var n: int = 0
	for h in homeless_households(w):
		if spent >= budget:
			break
		var got: int = rehouse(w, f, h)
		if got == 0 and w.day >= int(h.get("shelter_until", -1)):
			got = shelter_month(w, f, h)
		spent += got
		n += 1 if got > 0 else 0
	if n > 0:
		_log(w, f, "Helped %d %s with nowhere to live: %s." % [n, "household" if n == 1 else "households", LTMoney.fmt(spent)])
	return spent


static func _give_food(w: LTWorld, f: Dictionary) -> void:
	var store: Array = w.open_businesses("grocery")
	var to: String = w.acct_b(store[0]) if not store.is_empty() else "outside"
	var n: int = 0
	var spent: int = 0
	for h in _food_households(w, 60):
		var members: Array = w.household_members(h)
		# a week of groceries for each person, bought at the store
		var units: float = float(members.size()) * 7.0
		var cost: int = int(units * float(LTEconomy.FOOD_UNIT_PRICE))
		if _spendable(w, f) < cost:
			break
		w.ledger.pay(acct(f), to, cost, "charity_aid")
		h["pantry"] = float(h["pantry"]) + units
		var adults: Array = w.household_adults(h)
		if not adults.is_empty():
			_helped(w, f, adults[0], cost, "bought the family a week of groceries (%s)" % LTMoney.fmt(cost))
		n += 1
		spent += cost
	if n > 0:
		_log(w, f, "Bought groceries for %d %s: %s." % [n, "family" if n == 1 else "families", LTMoney.fmt(spent)])


static func _give_medical(w: LTWorld, f: Dictionary) -> void:
	var debts: Array = _medical_debts(w)
	# the people with the least to fall back on first
	debts.sort_custom(func(a, b): return w.cash(w.cit(int(a["debtor_id"]))) < w.cash(w.cit(int(b["debtor_id"]))))
	var budget: int = int(float(_spendable(w, f)) * 0.6)
	var n: int = 0
	for d in debts:
		if budget < LTMoney.dollars(100.0):
			break
		var c: Dictionary = w.cit(int(d["debtor_id"]))
		var key: String = "med_%d" % int(d["id"])
		if f.has(key) and w.day - int(f[key]) < 365:
			continue
		var amt: int = mini(mini(int(d["balance"]), LTMoney.dollars(2500.0)), budget)
		var paid: int = w.ledger.pay(acct(f), LTFinance.creditor_acct(w, d), amt, "charity_aid")
		if paid <= 0:
			continue
		f[key] = w.day
		budget -= paid
		d["balance"] = int(d["balance"]) - paid
		d["paid_total"] = int(d["paid_total"]) + paid
		LTFinance._dhist(w, d, "%s paid %s on this bill." % [f["name"], LTMoney.fmt(paid)])
		if int(d["balance"]) <= 0:
			d["balance"] = 0
			d["status"] = "paid"
			LTFinance._dhist(w, d, "Paid off.")
		_helped(w, f, c, paid, "paid %s of their medical bill%s" % [LTMoney.fmt(paid), ", clearing it" if str(d["status"]) == "paid" else ""])
		n += 1
	if n > 0:
		_log(w, f, "Paid down medical bills for %d %s." % [n, "neighbor" if n == 1 else "neighbors"])


static func _give_disaster(w: LTWorld, f: Dictionary) -> void:
	var n: int = 0
	for e in _disaster_cases(w, 365):
		var c: Dictionary = w.cit(int(e["cid"]))
		var owed: int = mini(int(e["amount"]) - int(e["helped"]), LTMoney.dollars(10000.0) - int(e["helped"]))
		var amt: int = mini(owed, _spendable(w, f))
		if amt < LTMoney.dollars(100.0):
			continue
		var paid: int = w.ledger.pay(acct(f), w.acct_p(c), amt, "charity_aid")
		e["helped"] = int(e["helped"]) + paid
		_helped(w, f, c, paid, "gave them %s toward repairs the insurance did not cover" % LTMoney.fmt(paid))
		n += 1
	if n > 0:
		_log(w, f, "Helped %d %s pay for repairs." % [n, "family" if n == 1 else "families"])


## Two kinds of help: a graduating senior's first year at the county college, and
## night class tuition for workers stuck in low paying jobs (see LTChoices).
static func _give_scholarships(w: LTWorld, f: Dictionary) -> void:
	if LTCalendar.month_index(w.day) != 4:
		return
	var n: int = 0
	for c in w.citizens:
		if not w.is_present(c) or w.age_years(c) != 18 or str(c["student"]) != "graduated":
			continue
		if not c.get("study", {}).is_empty() or float(c["education"]) < 45.0:
			continue
		if _spendable(w, f) < LTChoices.CLASS_TUITION:
			break
		var h: Dictionary = w.hh(int(c["household"]))
		if w.household_cash(h) > LTMoney.dollars(40000.0):
			continue
		if not award_tuition(w, c, "a graduating senior"):
			continue
		n += 1
	if n > 0:
		w.chronicle_add("%s gave %d %s to this year's graduates." % [f["name"], n, "scholarship" if n == 1 else "scholarships"], "charity", true, [f["founder"]])


## Called by night classes and graduation. True when a scholarship covered it.
static func award_tuition(w: LTWorld, c: Dictionary, who: String) -> bool:
	for f in list(w):
		if not is_active(f) or str(f["cause"]) != "scholarship" or _spendable(w, f) < LTChoices.CLASS_TUITION:
			continue
		w.ledger.pay(acct(f), "outside", LTChoices.CLASS_TUITION, "charity_aid")
		if who == "a graduating senior":
			var skill: String = LTPeople.SKILL_KEYS[0]
			var best: float = -1.0
			for k in LTPeople.SKILL_KEYS:
				var v: float = float(c["skills"][k]) + w.rng.randf_range(0.0, 20.0)
				if v > best:
					best = v
					skill = k
			c["study"] = {"skill": skill, "until": w.day + LTChoices.CLASS_DAYS, "start": w.day}
			_helped(w, f, c, LTChoices.CLASS_TUITION, "gave them a %s scholarship for a year of %s classes at the county college" % [LTMoney.fmt(LTChoices.CLASS_TUITION), skill])
		else:
			_helped(w, f, c, LTChoices.CLASS_TUITION, "paid their %s night class tuition" % LTMoney.fmt(LTChoices.CLASS_TUITION))
		_log(w, f, "Paid tuition for %s, %s." % [w.full_name(c), who])
		return true
	return false


## Friends of the Park raise their share, then hand it over once the city commits
## to building the park. A pledge, as park groups really do it.
static func _give_park(w: LTWorld, f: Dictionary) -> void:
	if LTCivic.has_service(w, "park") and str(f["stage"]) != "pledged":
		f["stage"] = "done"
		return
	for p in w.projects:
		if str(p["ptype"]) != "park" or not ["building", "done"].has(str(p["status"])):
			continue
		var amt: int = mini(int(f["goal"]), w.ledger.bal(acct(f)) - LTMoney.dollars(100.0))
		if amt <= 0:
			return
		var paid: int = w.ledger.pay(acct(f), "city", amt, "charity_aid")
		f["given"] = int(f["given"]) + paid
		f["stage"] = "done"
		_log(w, f, "Handed the city %s toward the park, as pledged." % LTMoney.fmt(paid))
		w.chronicle_add("%s handed the city %s toward the new park." % [f["name"], LTMoney.fmt(paid)], "charity", true, [f["founder"]])
		return
	if str(f["stage"]) == "" and w.ledger.bal(acct(f)) >= int(f["goal"]):
		f["stage"] = "pledged"
		f["stage_day"] = w.day
		_log(w, f, "Reached the %s goal. Told the mayor and council the money is ready the day the city starts building a park." % LTMoney.fmt(int(f["goal"])))
		w.chronicle_add("%s has %s ready for a park and asks the city to build one." % [f["name"], LTMoney.fmt(int(f["goal"]))], "charity", true, [f["founder"]])
	if str(f["stage"]) == "pledged":
		_park_petition(w, f)


## The pledge goes on the mayor's desk: on the open park petition, or a new one.
static func _park_petition(w: LTWorld, f: Dictionary) -> void:
	var open_states: Array = ["gathering", "submitted"]
	for p in w.petitions:
		if str(p["kind"]) != "park":
			continue
		if open_states.has(str(p["status"])):
			for o in p["offers"]:
				if int(o.get("fdn", -1)) == int(f["id"]):
					return
			p["offers"].append({"citizen": int(f["founder"]), "fdn": int(f["id"]), "text": "%s has %s in the bank and will hand it to the city when building starts." % [f["name"], LTMoney.fmt(int(f["goal"]))]})
			return
		if ["approved", "approved_moved", "approved_smaller", "published"].has(str(p["status"])):
			return
		if str(p["status"]) == "denied" and w.day - int(p["response_day"]) < 365:
			return
	var founder: Dictionary = w.cit(int(f["founder"]))
	var a: Dictionary = LTCivic._affected_for(w, "park")
	if not w.is_present(founder) or a.is_empty():
		return
	if not a["affected"].has(founder):
		a["affected"].append(founder)
	LTCivic._start_petition(w, "park", founder, a)
	var np: Dictionary = w.petitions[w.petitions.size() - 1]
	np["offers"].append({"citizen": int(f["founder"]), "fdn": int(f["id"]), "text": "%s has %s in the bank and will hand it to the city when building starts." % [f["name"], LTMoney.fmt(int(f["goal"]))]})
	_log(w, f, "Started a petition asking the city to build the park.")


## The historical society raises the money, then hires a contractor to restore the schoolhouse.
static func _give_schoolhouse(w: LTWorld, f: Dictionary) -> void:
	var m: Dictionary = {}
	for mm in LTTerrain.landmarks(w):
		if str(mm.get("kind", "")) == "schoolhouse" and (not mm.has("restored_day") or str(mm.get("restored_by", "")) == str(f["name"])):
			m = mm
			break
	if m.is_empty():
		f["stage"] = "done"
		return
	if str(f["stage"]) == "" and w.ledger.bal(acct(f)) >= int(f["goal"]):
		var crews: Array = w.open_businesses("construction")
		var who: String = str(crews[0]["name"]) if not crews.is_empty() else "a restoration contractor from the county seat"
		var to: String = w.acct_b(crews[0]) if not crews.is_empty() else "outside"
		var paid: int = w.ledger.pay(acct(f), to, int(f["goal"]), "charity_aid")
		f["given"] = int(f["given"]) + paid
		f["stage"] = "restoring"
		f["stage_day"] = w.day
		_log(w, f, "Hired %s for %s to put on a new roof, level the foundation and rebuild the windows." % [who, LTMoney.fmt(paid)])
		w.chronicle_add("Work began on restoring the old schoolhouse, paid for by %s." % f["name"], "charity", true, [f["founder"]])
	elif str(f["stage"]) == "restoring" and w.day - int(f["stage_day"]) >= 120:
		m["restored_day"] = w.day
		m["restored_by"] = str(f["name"])
		f["stage"] = "done"
		_log(w, f, "The schoolhouse is restored. Open as a museum on summer Sundays.")
		w.chronicle_add("The old schoolhouse reopened as a museum, restored by %s." % f["name"], "charity", true, [f["founder"]])


# ---------------------------------------------------------------- risks

## Rare, but real: a treasurer under money pressure with weak honesty skims the account.
static func _treasurer(w: LTWorld, f: Dictionary) -> void:
	var t: Dictionary = w.cit(int(f["treasurer"]))
	if not w.is_present(t) or (played(w, f) and int(t["id"]) == LTLife.cid(w)):
		return
	if int(f["skim"]) > 0:
		# the other board members read the bank statements
		var watch: float = 0.0
		for bid in f["board"]:
			if int(bid) != int(t["id"]):
				watch += float(w.cit(int(bid))["traits"]["discipline"]) / 100.0
		if w.rng.randf() < 0.06 + watch * 0.06:
			_caught(w, f, t)
		elif w.rng.randf() < 0.3:
			_skim(w, f, t)
		return
	var honest: float = float(t["traits"]["honesty"])
	if honest > 35.0:
		return
	var pressed: bool = float(t["needs"]["money_security"]) < 30.0 or LTFinance.debt_stress(w, t) > 0.4
	if not pressed:
		return
	if w.rng.randf() < 0.012 * (35.0 - honest) / 10.0:
		_skim(w, f, t)


static func _skim(w: LTWorld, f: Dictionary, t: Dictionary) -> void:
	var amt: int = int(float(w.ledger.bal(acct(f))) * w.rng.randf_range(0.05, 0.2))
	if amt < LTMoney.dollars(100.0):
		return
	var got: int = w.ledger.pay(acct(f), w.acct_p(t), amt, "embezzlement")
	f["skim"] = int(f["skim"]) + got


static func _caught(w: LTWorld, f: Dictionary, t: Dictionary) -> void:
	var amt: int = int(f["skim"])
	f["skim_found"] = true
	f["skim"] = 0
	f["scandal_until"] = w.day + 720
	f["board"].erase(int(t["id"]))
	f["banned"] = f.get("banned", []) + [int(t["id"])]
	_log(w, f, "The board found %s missing from the account and reported %s, the treasurer, to the sheriff." % [LTMoney.fmt(amt), w.full_name(t)])
	LTJustice.charge(w, t, "embezzlement", "took %s from %s" % [LTMoney.fmt(amt), f["name"]], -1, amt)
	w.cases[w.cases.size() - 1]["victim_acct"] = acct(f)
	w.chronicle_add("The treasurer of %s was charged with taking %s from the charity." % [f["name"], LTMoney.fmt(amt)], "crime", true, [t["id"]])
	_pick_treasurer(w, f)
	_fill_board(w, f)


## Every year a charity files with the IRS: the 990-N postcard under $50,000 a year,
## the 990-EZ above. Three years missed in a row and the exemption is revoked.
static func _annual_filing(w: LTWorld, f: Dictionary) -> void:
	if int(f["next_filing"]) < 0 or w.day < int(f["next_filing"]):
		return
	f["next_filing"] = w.day + 365
	var form: String = "990-N" if int(f["year_in"]) < LTMoney.dollars(50000.0) else "990-EZ"
	var disc: float = 0.0
	for bid in f["board"]:
		disc += float(w.cit(int(bid))["traits"]["discipline"])
	disc /= float(maxi(1, f["board"].size()))
	var miss: float = clampf((55.0 - disc) / 100.0, 0.03, 0.35)
	var year_in: int = int(f["year_in"])
	f["year_in"] = 0
	if str(f["status"]) == "revoked":
		# the board can apply again; a disciplined board does
		if disc > 50.0 and w.rng.randf() < 0.5 and w.ledger.pay(acct(f), "outside", IRS_FULL_FEE, "charity_fees") == IRS_FULL_FEE:
			f["status"] = "pending"
			f["irs_due"] = w.day + w.rng.randi_range(120, 300)
			f["filings_missed"] = 0
			_log(w, f, "Applied again for tax exempt status (Form 1023, %s)." % LTMoney.fmt(IRS_FULL_FEE))
		return
	if str(f["status"]) != "exempt":
		return
	if played(w, f):
		# the founder files it, or does not
		f["filing_due"] = {"form": form, "year_in": year_in, "by": w.day + 120}
		LTLife.add_card(w, "c_filing", "The yearly IRS filing for %s" % f["name"], "%s came in this year, so %s is due: %s. Three years missed in a row and the IRS takes away the tax exempt status." % [LTMoney.fmt(year_in), "the 990-N postcard, free online" if form == "990-N" else "Form 990-EZ, a few evenings of work", "file it now"], [["file", "File it", "Takes an evening."], ["later", "Not now", "It will still be due."]], {"fid": int(f["id"])})
		return
	if w.rng.randf() < miss:
		f["filings_missed"] = int(f["filings_missed"]) + 1
		_log(w, f, "Missed the yearly IRS %s filing (%d in a row)." % [form, int(f["filings_missed"])])
		if int(f["filings_missed"]) >= 3:
			f["status"] = "revoked"
			_log(w, f, "The IRS revoked the tax exempt status after three years without a filing. Gifts are no longer deductible.")
			w.chronicle_add("%s lost its tax exempt status after missing three years of IRS filings." % f["name"], "charity", true, [f["founder"]])
		return
	f["filings_missed"] = 0
	_log(w, f, "Filed the yearly IRS %s: %s came in this year." % [form, LTMoney.fmt(year_in)])


static func _maybe_close(w: LTWorld, f: Dictionary) -> void:
	var age: int = w.day - int(f["founded_day"])
	var bal: int = w.ledger.bal(acct(f))
	var cause: String = str(f["cause"])
	if (cause == "park" or cause == "schoolhouse") and str(f["stage"]) == "done":
		close(w, f, "the work it was founded for is finished")
	elif cause == "disaster" and age > 540 and _disaster_cases(w, 365).is_empty():
		close(w, f, "every family it could help has been helped")
	elif age > 730 and need_strength(w, cause) <= 0.0 and cause != "scholarship":
		close(w, f, "the need it was founded for is gone")
	elif age > 365 and w.day - int(f["last_gift_day"]) > 365 and bal < LTMoney.dollars(500.0):
		close(w, f, "the gifts stopped coming")


## A charity's money cannot go back to its founders. The board gives what is left to
## another charity: one in town if there is one, else a regional one.
static func close(w: LTWorld, f: Dictionary, why: String) -> void:
	LTNonprofit.wind_down(w, f)
	f["status"] = "closed"
	f["closed_day"] = w.day
	var left: int = w.ledger.bal(acct(f))
	var to_name: String = "the regional food bank"
	var to_acct: String = "outside"
	for o in list(w):
		if int(o["id"]) != int(f["id"]) and is_active(o) and str(o["status"]) != "revoked":
			to_name = str(o["name"])
			to_acct = acct(o)
			break
	if left > 0:
		w.ledger.pay(acct(f), to_acct, left, "charity_gifts")
		if to_acct != "outside":
			var o2: Dictionary = get_f(w, int(to_acct.substr(2)))
			o2["raised"] = int(o2["raised"]) + left
			_log(w, o2, "Received %s when %s closed." % [LTMoney.fmt(left), f["name"]])
	_log(w, f, "The board voted to dissolve: %s.%s" % [why, " The last %s went to %s." % [LTMoney.fmt(left), to_name] if left > 0 else ""])
	w.chronicle_add("%s closed after %s: %s. It raised %s and gave %s to %d %s." % [f["name"], _years(w.day - int(f["founded_day"])), why, LTMoney.fmt(int(f["raised"])), LTMoney.fmt(int(f["given"])), f["helped"].size(), "person" if f["helped"].size() == 1 else "people"], "charity", true, [f["founder"]])
	var founder: Dictionary = w.cit(int(f["founder"]))
	if not founder.is_empty():
		founder["founded"] = {}
		if w.is_present(founder):
			w.log_sim(founder, "%s closed: %s." % [f["name"], why], true)


static func lived_text(f: Dictionary) -> String:
	return {"park": "as a parent of young children with nowhere to play", "schoolhouse": "remembering the town as it was", "scholarship": "knowing what an education would have meant for them"}.get(str(f["cause"]), "after going through it themselves")


static func _years(days: int) -> String:
	if days < 365:
		return "%d months" % maxi(1, days / 30)
	var y: int = days / 365
	return "%d %s" % [y, "year" if y == 1 else "years"]


## The foundations a Sim sits on the board of.
static func boards_of(w: LTWorld, cid: int) -> Array:
	var out: Array = []
	for f in list(w):
		if is_active(f) and f["board"].has(cid):
			out.append(f)
	return out
