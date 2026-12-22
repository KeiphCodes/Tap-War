class_name LTLife
## Life mode: the player lives as one Sim in a town the Sim mayor runs.
##
## The Sim's everyday life runs on its own as every Sim's does: work, meals,
## shopping, sleep, friends, family. The big decisions are the player's:
## - work: apply for a job, keep looking, quit, ask for a raise, extra shifts,
##   night classes, retiring
## - money: a short month (a loan or tough it out), goals to save or get out of debt
## - home: rent somewhere else, buy a house, remodel, sell
## Anything the player does goes through the same rules any Sim faces: the owner
## decides on a job application, the bank decides on a mortgage, the landlord
## checks credit. Nothing is handed out because it is the player.
## When the Sim dies the player goes on as an heir: the spouse, then a grown child.
## The player has no mayor powers unless the Sim wins an election.

const REMODELS: Dictionary = {
	"bedroom": "add a bedroom", "bath": "add a bathroom", "ground_bed": "add a first floor bedroom and bath",
	"office": "add a home office", "workshop": "add a workshop to the garage", "shelter": "put in a storm shelter",
	"finish_basement": "finish the basement", "kitchen": "redo the kitchen", "deck": "build a back deck",
	"ac": "put in central air", "garage": "build a garage", "siding": "put brick on the front",
}

const GOALS: Dictionary = {
	"home": "Own a home",
	"save10": "Save $10,000",
	"save50": "Save $50,000",
	"debt_free": "Pay off every debt but the house",
	"credit700": "A credit score of 700 or better",
	"local_job": "A job in town",
	"raise": "Get a raise",
	"degree": "Finish night classes",
}


static func is_on(w: LTWorld) -> bool:
	return w.mode.has("life") and not bool(w.mode["life"].get("ended", false))


static func L(w: LTWorld) -> Dictionary:
	return w.mode["life"]


static func cid(w: LTWorld) -> int:
	return int(w.mode["life"].get("cid", -1)) if w.mode.has("life") else -1


static func me(w: LTWorld) -> Dictionary:
	return w.cit(cid(w)) if is_on(w) else {}


static func plays(w: LTWorld, c: Dictionary) -> bool:
	return is_on(w) and not c.is_empty() and int(c["id"]) == cid(w)


## The household the player decides for. A child lives under the parents' roof
## and the parents decide about the home until the Sim is grown.
static func in_house(w: LTWorld, h: Dictionary) -> bool:
	if not is_on(w):
		return false
	var c: Dictionary = me(w)
	return not c.is_empty() and int(c["household"]) == int(h["id"]) and w.age_years(c) >= 18


## The household the player's Sim lives in, at any age.
static func lives_in(w: LTWorld, h: Dictionary) -> bool:
	if not is_on(w):
		return false
	var c: Dictionary = me(w)
	return not c.is_empty() and int(c["household"]) == int(h["id"])


# ---------------------------------------------------------------- starting a life

## Good people to offer when the player picks a Sim: a spread of ages and lives.
static func candidates(w: LTWorld, n: int = 10) -> Array:
	var pool: Array = []
	for c in w.citizens:
		if w.is_present(c) and w.age_years(c) >= 18 and not LTJustice.in_jail(w, c) and int(c["id"]) != LTGov.mayor_citizen(w):
			pool.append(c)
	var out: Array = []
	var seen: Dictionary = {}
	var buckets: Array = [
		func(c): return w.age_years(c) < 30 and int(c["spouse"]) < 0,
		func(c): return int(c["spouse"]) >= 0 and _has_kids(w, c),
		func(c): return not c["owns"].is_empty(),
		func(c): return str(c["job"]["kind"]) == "none" and not bool(c["retired"]),
		func(c): return bool(c["retired"]),
		func(c): return str(c["job"]["kind"]) == "outside",
		func(c): return str(w.hh(int(c["household"]))["tenure"]) == "own",
		func(c): return str(w.hh(int(c["household"]))["tenure"]) == "rent",
	]
	for f in buckets:
		for c in pool:
			if seen.has(int(c["id"])) or seen.has("h%d" % int(c["household"])):
				continue
			if f.call(c):
				out.append(c)
				seen[int(c["id"])] = true
				seen["h%d" % int(c["household"])] = true
				break
	for c in pool:
		if out.size() >= n:
			break
		if not seen.has(int(c["id"])) and not seen.has("h%d" % int(c["household"])):
			out.append(c)
			seen[int(c["id"])] = true
			seen["h%d" % int(c["household"])] = true
	return out.slice(0, n)


static func _has_kids(w: LTWorld, c: Dictionary) -> bool:
	for k in c["children"]:
		var kid: Dictionary = w.cit(int(k))
		if w.is_present(kid) and w.age_years(kid) < 18:
			return true
	return false


# ---------------------------------------------------------------- knowing yourself
## A baby's nature is there from the start, but nobody can see it yet. The
## strongest traits show first as a child grows, one more about every two years,
## and every real choice shows something. A grown newcomer knows who they are.
const REVEALS: Dictionary = {
	"ask_out": "sociability", "asked_out": "sociability", "break_up": "kindness", "propose": "risk", "wedding": "greed",
	"kids": "kindness", "divorce": "honesty", "effort": "discipline", "study": "discipline", "college": "ambition",
	"drop_out": "discipline", "ged": "discipline", "activity": "sociability", "teen_job": "ambition", "apply": "ambition",
	"search": "ambition", "quit": "risk", "raise": "ambition", "classes": "intelligence", "extra": "discipline",
	"short": "discipline", "buy": "risk", "sell": "greed", "remodel": "ambition", "biz_start": "risk", "biz_pay": "greed", "biz_draw": "greed",
	"biz_loan": "risk", "biz_trouble": "honesty", "biz_hire": "greed", "run_mayor": "ambition", "run_board": "ambition",
	"knock": "sociability", "ad": "risk", "petition": "sociability", "sign": "kindness", "charity": "kindness",
	"donate": "kindness", "volunteer": "kindness", "help": "kindness", "retire": "risk", "grown": "ambition",
	"buy_land": "risk", "build_home": "ambition", "plan_biz": "risk", "fdn": "kindness", "found_org": "kindness", "c_bids": "discipline", "c_filing": "discipline", "c_org_board": "discipline"}
const TRAIT_WORDS: Dictionary = {"ambition": "ambitious", "risk": "a risk taker", "discipline": "disciplined", "honesty": "honest",
	"sociability": "outgoing", "intelligence": "quick to learn", "greed": "money minded", "kindness": "kind"}


## The traits the player knows about the Sim they are living as. Others' are
## seen from the outside once they are past babyhood.
static func known_traits(w: LTWorld, c: Dictionary) -> Array:
	var age: int = w.age_years(c)
	if age < 3:
		return []
	if not is_on(w) or int(c["id"]) != int(L(w).get("cid", -1)) or bool(L(w).get("seen_all", false)):
		return LTPeople.TRAIT_KEYS.duplicate()
	var order: Array = LTPeople.TRAIT_KEYS.duplicate()
	order.sort_custom(func(a, b): return absf(float(c["traits"][a]) - 50.0) > absf(float(c["traits"][b]) - 50.0))
	var out: Array = order.slice(0, clampi((age - 2) / 2, 0, order.size()))
	for k in order:
		if not out.has(k) and (L(w).get("seen", {}).has(k) or absf(float(c["traits"][k]) - 50.0) >= 25.0):
			out.append(k)
	return out


static func _reveal(w: LTWorld, what: String) -> void:
	if not is_on(w) or not REVEALS.has(what):
		return
	var c: Dictionary = me(w)
	if c.is_empty() or w.age_years(c) < 3:
		return
	var k: String = str(REVEALS[what])
	var before: Array = known_traits(w, c)
	var lf: Dictionary = L(w)
	if not lf.has("seen"):
		lf["seen"] = {}
	lf["seen"][k] = w.day
	if not before.has(k):
		var v: int = int(c["traits"][k])
		w.log_sim(c, "Found out something about yourself: %s %s (%s %d)." % ["you are" if v >= 50 else "you are not very", TRAIT_WORDS[k], k, v], true)


static func start(w: LTWorld, c: Dictionary, child_ok: bool = false) -> Dictionary:
	if not w.is_present(c) or (w.age_years(c) < 18 and not child_ok):
		return {"ok": false, "message": "Pick an adult who lives in town."}
	var lives: Array = []
	if w.mode.has("life"):
		lives = w.mode["life"].get("lives", [])
	w.mode["life"] = {"cid": int(c["id"]), "since": w.day, "cards": [], "next_card": 0, "goals": [], "searching": str(c["job"]["kind"]) == "none" and not bool(c["retired"]),
		"applied": {}, "last_raise_ask": -9999, "last_short_card": -9999, "retire_asked": -9999, "lives": lives, "ended": false, "listing": -1}
	w.mode["life"]["lives"].append({"cid": int(c["id"]), "from": w.day, "to": -1})
	if w.age_years(c) < 18:
		w.mode["life"]["searching"] = false
	else:
		w.mode["life"]["seen_all"] = true
	# the mayor's desk goes with the Sim who holds the office
	if bool(w.player.get("player_took_over", false)) and bool(w.player.get("sim_mayor", false)) and LTGov.mayor_citizen(w) != int(c["id"]) and bool(w.mode.get("autonomous", false)):
		w.player["player_took_over"] = false
	if not w.watch_list.has(int(c["id"])):
		w.watch_list.append(int(c["id"]))
	w.log_sim(c, "You are living this life now.", true)
	return {"ok": true, "message": "You are %s now." % w.full_name(c)}


## Someone new moves to town: one adult with the savings and credit history a
## person of that age usually has, renting whatever is free.
static func newcomer(w: LTWorld, first: String, last: String, sex: String, age: int, opts: Dictionary = {}) -> Dictionary:
	var hid: int = w.households.size()
	var h: Dictionary = {"id": hid, "members": [], "lot": -1, "unit": -1, "tenure": "none", "rent": 0, "rent_late": 0, "mortgage": -1, "pantry": 7.0, "car": true, "moved_in": w.day, "last_grocery": "", "shop_habit": -1, "evicted_day": -1}
	w.households.append(h)
	var c: Dictionary = LTPeople.make_adult(w, hid, last if last != "" else "Carter", sex, clampi(age, 18, 80))
	if first != "":
		c["first_name"] = first
	_shape(w, c, opts)
	LTPeople._seed_finances(w, c)
	_school_debt(w, c, str(opts.get("school", "")))
	var family: String = str(opts.get("family", "single"))
	if family == "couple" or family == "family":
		_bring_family(w, c, h, family == "family", str(opts.get("partner_sex", "")))
	if w.age_years(c) >= 65:
		c["retired"] = true
	elif str(opts.get("work", "job")) == "looking":
		LTPeople.clear_job(w, c)
		c["days_unemployed"] = 0
	else:
		var j: Dictionary = LTPeople.pick_outside_job(w, c)
		LTPeople.set_job(w, c, "outside", -1, str(j["title"]), LTPeople._outside_wage(w, c, j), str(j["skill"]))
	var u: Dictionary = LTApartments.best_unit(w, h)
	if not u.is_empty():
		var l: Dictionary = w.lot(int(u["lot"]))
		LTPeople.move_household_into(w, h, int(u["lot"]), int(u["unit"]))
		h["tenure"] = "rent"
		h["rent"] = LTApartments.rent_for(w, l, int(u["unit"]))
	else:
		c["homeless"] = true
	w.counters["moved_in"] = int(w.counters["moved_in"]) + 1
	w.log_sim(c, "Moved to %s%s." % [w.city["name"], ", renting on %s" % LTGeography.lot_label(w, int(h["lot"])) if int(h["lot"]) >= 0 else " with nowhere to live yet"], true)
	w.chronicle_add("%s moved to town." % w.full_name(c), "move", false, [c["id"]])
	return c


# ---------------------------------------------------------------- decision cards

static func add_card(w: LTWorld, kind: String, title: String, text: String, options: Array, data: Dictionary = {}) -> void:
	var lf: Dictionary = L(w)
	for k in lf["cards"]:
		if str(k["kind"]) == kind:
			return
	var card: Dictionary = {"id": int(lf["next_card"]), "kind": kind, "title": title, "text": text, "options": options, "day": w.day, "data": data}
	lf["next_card"] = int(lf["next_card"]) + 1
	lf["cards"].append(card)
	# a decision in your own life stops Fast and Turbo whatever the stop setting
	lf["stops"] = int(lf.get("stops", 0)) + 1
	w.chronicle_add("Decision for you: %s" % title, "life", false, [cid(w)])


## Weekly, in place of the AI's own weekly decision for this Sim.
static func weekly(w: LTWorld, c: Dictionary) -> void:
	var lf: Dictionary = L(w)
	_ged_check(w, c)
	if w.age_years(c) < 18:
		_childhood(w, c)
		if w.age_years(c) < 16:
			return
	var kind: String = str(c["job"]["kind"])
	if kind == "none" and bool(lf["searching"]) and not bool(c["retired"]):
		LTPeople._job_search(w, c)
		if str(c["job"]["kind"]) != "none":
			lf["searching"] = false
	# a month that runs short before payday
	var h: Dictionary = w.hh(int(c["household"]))
	if w.age_years(c) >= 18 and w.cash(c) < LTPeople.monthly_bills(w, h) / 3 and float(c["needs"]["money_security"]) < 35.0 and w.day - int(lf["last_short_card"]) > 45:
		lf["last_short_card"] = w.day
		var opts: Array = [["tough", "Cut back and get by", "Skip the extras. Mood and fun take a hit, nothing is owed."]]
		if LTFinance.open_card_room(w, c) > 0:
			opts.append(["card", "Put it on the credit card", "Easy now; the card charges about 24% a year on what you carry."])
		opts.append(["loan", "Ask the bank for a small personal loan", "The bank looks at your credit and income. A fixed payment for a year or two."])
		add_card(w, "short", "Money is short this month", "You have %s and the bills for the month run about %s." % [LTMoney.fmt(w.cash(c)), LTMoney.fmt(LTPeople.monthly_bills(w, h))], opts)
	# retiring is the Sim's own call
	if w.age_years(c) >= 62 and not bool(c["retired"]) and w.day - int(lf["retire_asked"]) > 365:
		lf["retire_asked"] = w.day
		var ss: int = social_security(w, c)
		add_card(w, "retire", "Retire?", "You are %d. Social Security would pay about %s a month%s. Savings: %s." % [w.age_years(c), LTMoney.fmt(ss), "" if w.age_years(c) >= 67 else ", less than at full retirement age (67)", LTMoney.fmt(w.cash(c))], [["retire", "Retire", "Leave work for good."], ["keep", "Keep working", "Ask again next year."]])
	_goals(w, c)


## A rough Social Security estimate from today's pay, reduced before 67.
static func social_security(w: LTWorld, c: Dictionary) -> int:
	var monthly: float = float(c["job"]["daily_wage"]) * 21.0
	var base: float = clampf(monthly * 0.42, float(LTMoney.dollars(1100.0)), float(LTMoney.dollars(3200.0)))
	var early: int = maxi(0, 67 - w.age_years(c))
	return int(base * (1.0 - 0.0667 * float(early)))


static func resolve(w: LTWorld, card_id: int, key: String) -> Dictionary:
	var lf: Dictionary = L(w)
	var card: Dictionary = {}
	for k in lf["cards"]:
		if int(k["id"]) == card_id:
			card = k
	if card.is_empty():
		return {"ok": false, "message": "That decision is already made."}
	lf["cards"].erase(card)
	var c: Dictionary = me(w)
	_reveal(w, str(card["kind"]))
	var msg: String = "Done."
	match str(card["kind"]):
		"short":
			match key:
				"tough":
					c["needs"]["fun"] = float(c["needs"]["fun"]) - 10.0
					w.log_sim(c, "Money ran short. Cut back on everything until payday.", false)
					msg = "You cut back until payday."
				"card":
					var need: int = maxi(LTMoney.dollars(100.0), LTPeople.monthly_bills(w, w.hh(int(c["household"]))) / 2 - w.cash(c))
					LTFinance.card_draw(w, c, need, "bills")
					msg = "Put %s on the card." % LTMoney.fmt(need)
				"loan":
					var before: int = LTFinance.debts_of(w, "p", int(c["id"])).size()
					LTFinance.personal_loan(w, c, "money ran short before payday")
					msg = "The bank approved a personal loan." if LTFinance.debts_of(w, "p", int(c["id"])).size() > before else "The bank turned the loan down. See your history for why."
		"retire":
			if key == "retire":
				if str(c["job"]["kind"]) == "owner":
					return {"ok": false, "message": "Sell or close your business first."}
				if str(c["job"]["kind"]) != "none":
					LTEconomy.leave_job(w, c, "retired")
				c["retired"] = true
				lf["searching"] = false
				w.log_sim(c, "Retired at %d. Social Security will pay about %s a month." % [w.age_years(c), LTMoney.fmt(social_security(w, c))], true)
				msg = "You retired."
			else:
				msg = "You keep working."
		"heir":
			var h: Dictionary = w.cit(int(key))
			if not w.is_present(h):
				return {"ok": true, "message": "Done."}
			if w.is_present(h) and int(h["id"]) != cid(w):
				for x in lf["lives"]:
					if int(x["cid"]) == cid(w) and int(x["to"]) < 0:
						x["to"] = w.day
				start(w, h)
			msg = "You go on as %s." % w.full_name(h)
		_:
			return resolve_b(w, c, card, key)
	return {"ok": true, "message": msg}


# ---------------------------------------------------------------- what the player does

## All life actions come through here from the world's action list.
static func act(w: LTWorld, a: Dictionary) -> Dictionary:
	if not is_on(w):
		if ["pick", "newcomer", "baby", "child"].has(str(a.get("do", ""))):
			pass
		else:
			return {"ok": false, "message": "You are not living as a Sim."}
	var c: Dictionary = me(w)
	_reveal(w, str(a.get("what", a.get("do", ""))) if str(a.get("do", "")) == "card" else str(a.get("do", "")))
	match str(a.get("do", "")):
		"pick":
			return start(w, w.cit(int(a["cid"])))
		"newcomer":
			var nc: Dictionary = newcomer(w, str(a.get("first", "")), str(a.get("last", "")), str(a.get("sex", "F")), int(a.get("age", 30)), a.get("opts", {}))
			return start(w, nc)
		"baby":
			return born(w, int(a["mother"]), str(a.get("first", "")), str(a.get("sex", "")))
		"child":
			return grow_into(w, int(a["parent"]), str(a.get("first", "")), str(a.get("sex", "")), int(a.get("age", 0)), a.get("traits", {}))
		"card":
			return resolve(w, int(a["card"]), str(a["key"]))
		"apply":
			return apply_for(w, c, a)
		"search":
			L(w)["searching"] = bool(a.get("on", true))
			return {"ok": true, "message": "You keep looking for work every week, here and out of town." if bool(a.get("on", true)) else "You stopped looking."}
		"quit":
			if str(c["job"]["kind"]) == "none" or str(c["job"]["kind"]) == "owner":
				return {"ok": false, "message": "You have no job to quit."}
			LTEconomy.leave_job(w, c, str(a.get("why", "wanted something else")))
			return {"ok": true, "message": "You quit."}
		"raise":
			return ask_raise(w, c)
		"classes":
			return classes(w, c, str(a.get("skill", "")))
		"extra":
			return extra_work(w, c)
		"rent":
			return rent(w, c, int(a["lot"]), int(a["unit"]))
		"buy":
			var l: Dictionary = w.lot(int(a["lot"]))
			var h: Dictionary = w.hh(int(c["household"]))
			if str(h["tenure"]) == "own":
				return {"ok": false, "message": "Sell your house first."}
			if l.is_empty() or not for_sale_houses(w).has(l):
				return {"ok": false, "message": "That house is not for sale."}
			var r: Dictionary = LTFamily.buy(w, h, c, l, int(a.get("product", -1)))
			if bool(r["ok"]):
				_done_goal(w, c, "home")
			return r
		"remodel":
			return remodel(w, c, str(a["key"]))
		"sell":
			return sell(w, c, int(a.get("price", 0)))
		"unlist":
			var ll: Dictionary = w.lot(int(L(w)["listing"]))
			if not ll.is_empty():
				ll.erase("for_sale")
			L(w)["listing"] = -1
			return {"ok": true, "message": "You took the house off the market."}
		"goal":
			var g: String = str(a["goal"])
			if not GOALS.has(g):
				return {"ok": false, "message": "No such goal."}
			var gl: Array = L(w)["goals"]
			for x in gl:
				if str(x["key"]) == g:
					gl.erase(x)
					return {"ok": true, "message": "Dropped the goal: %s." % GOALS[g]}
			gl.append({"key": g, "set": w.day, "done": -1, "start_wage": int(c["job"]["daily_wage"])})
			return {"ok": true, "message": "New goal: %s." % GOALS[g]}
	return act_b(w, c, a)


## Every job in town that is hiring, and the city's open jobs.
static func openings(w: LTWorld, c: Dictionary) -> Array:
	var out: Array = []
	for b in w.businesses:
		if str(b["status"]) != "open" or b["staff"].size() >= int(b["target_staff"]) or b["owners"].has(int(c["id"])):
			continue
		var cfg: Dictionary = LTEconomy.tcfg(str(b["type"]))
		out.append({"employer_kind": "business", "id": int(b["id"]), "name": b["name"], "title": cfg["title"], "wage": maxi(int(b["wage"]), LTCivic.min_daily_wage(w)), "skill": cfg["skill"]})
	for j in w.city.get("jobs", []):
		if int(j["holder"]) == -1:
			out.append({"employer_kind": "city", "id": int(j["id"]), "name": "the city", "title": j["title"], "wage": int(j["wage"]), "skill": j["skill"]})
	return out


static func apply_for(w: LTWorld, c: Dictionary, a: Dictionary) -> Dictionary:
	var lf: Dictionary = L(w)
	var key: String = "%s:%d" % [str(a["employer_kind"]), int(a["id"])]
	if w.day - int(lf["applied"].get(key, -9999)) < 30:
		return {"ok": false, "message": "You applied there less than a month ago. They have your application."}
	if w.age_years(c) < 16:
		return {"ok": false, "message": "You have to be 16 to take a job."}
	if w.age_years(c) >= 18 and str(c["job"]["kind"]) == "owner":
		return {"ok": false, "message": "You run your own business."}
	var op: Dictionary = {}
	for o in openings(w, c):
		if str(o["employer_kind"]) == str(a["employer_kind"]) and int(o["id"]) == int(a["id"]):
			op = o
	if op.is_empty():
		return {"ok": false, "message": "That job is filled."}
	lf["applied"][key] = w.day
	if not LTEconomy.would_hire(w, op, c):
		var why: String = "they picked someone with more %s experience" % str(op["skill"])
		if LTJustice.record_count(c) > 0:
			why = "they saw the criminal record"
		w.log_sim(c, "Applied to be a %s at %s and did not get it: %s." % [op["title"], op["name"], why], true)
		return {"ok": false, "message": "%s turned you down: %s." % [str(op["name"]).capitalize(), why]}
	LTEconomy.hire(w, c, op, "Hired at %s as a %s. Reason: applied and %s said yes." % [op["name"], op["title"], "the city" if str(op["employer_kind"]) == "city" else "the owner"])
	lf["searching"] = false
	if str(op["employer_kind"]) == "business":
		_done_goal(w, c, "local_job")
	return {"ok": true, "message": "You got the job: %s at %s, %s a day." % [op["title"], op["name"], LTMoney.fmt(int(c["job"]["daily_wage"]))]}


## Asking for a raise. The answer comes from the business's books, how good you
## are next to the job, how long you have been there and the owner's own nature.
static func ask_raise(w: LTWorld, c: Dictionary) -> Dictionary:
	var lf: Dictionary = L(w)
	var job: Dictionary = c["job"]
	if ["none", "owner"].has(str(job["kind"])):
		return {"ok": false, "message": "You have no boss to ask."}
	if str(job["kind"]) == "nonprofit" and job["title"] == "executive director":
		return {"ok": false, "message": "Your board sets your pay, once a year. Ask it on the Charity page."}
	if w.day - int(lf["last_raise_ask"]) < 180:
		return {"ok": false, "message": "You asked less than six months ago. Give it time."}
	var tenure: int = w.day - int(job.get("since", w.day))
	if tenure < 180:
		return {"ok": false, "message": "You have been there %d days. Most bosses will not talk raises before six months." % tenure}
	lf["last_raise_ask"] = w.day
	var skill: float = float(c["skills"].get(str(job["skill"]), 40.0))
	var t: Dictionary = c["traits"]
	var yes: bool = false
	var pct: float = w.rng.randf_range(0.03, 0.07)
	var why: String = ""
	match str(job["kind"]):
		"city":
			why = "city pay follows the council's pay scale, and the next step comes with the budget"
		"business":
			var b: Dictionary = w.biz(int(job["employer"]))
			var owner: Dictionary = w.cit(int(b["owners"][0])) if not b.is_empty() and not b["owners"].is_empty() else {}
			var hist: Array = b.get("month_profit_hist", [])
			var profit: int = int(hist[hist.size() - 1]) if not hist.is_empty() else 0
			var score: float = (skill - 50.0) * 0.6 + float(t["discipline"] - 50) * 0.3 + float(mini(tenure, 1460)) / 60.0
			if not owner.is_empty():
				score += (float(owner["traits"]["kindness"]) - float(owner["traits"]["greed"])) * 0.3
				if owner["rel"].has(int(c["id"])):
					score += (float(owner["rel"][int(c["id"])]["trust"]) - 50.0) * 0.3
			if profit <= 0:
				score -= 40.0
			score += w.rng.randf_range(-10.0, 10.0)
			yes = score > 5.0
			why = "the shop lost money last month" if profit <= 0 else ("your work speaks for itself" if yes else "the owner says your %s needs to come up first" % str(job["skill"]))
			if not owner.is_empty():
				LTPeople.relate_event(w, owner, c, "employee", 0.0 if yes else -3.0, 0.0)
		"outside":
			var p: float = clampf(0.2 + (skill - 50.0) / 150.0 + float(LTRegion.hire_mult(w) - 1.0) * 0.5, 0.05, 0.6)
			yes = w.rng.randf() < p
			why = "your manager went to bat for you" if yes else "the company froze pay this year"
			pct = w.rng.randf_range(0.02, 0.05)
	if not yes:
		w.log_sim(c, "Asked for a raise and was told no: %s." % why, true)
		return {"ok": false, "message": "No raise: %s." % why}
	var old: int = int(job["daily_wage"])
	job["daily_wage"] = old + maxi(100, int(float(old) * pct))
	w.log_sim(c, "Asked for a raise and got one: %s to %s a day. Reason: %s." % [LTMoney.fmt(old), LTMoney.fmt(int(job["daily_wage"])), why], true)
	_done_goal(w, c, "raise")
	return {"ok": true, "message": "Raise: %s a day, up from %s." % [LTMoney.fmt(int(job["daily_wage"])), LTMoney.fmt(old)]}


static func classes(w: LTWorld, c: Dictionary, skill: String) -> Dictionary:
	if not c.get("study", {}).is_empty():
		return {"ok": false, "message": "You are already taking classes."}
	if not LTPeople.SKILL_KEYS.has(skill):
		return {"ok": false, "message": "Pick a subject."}
	var paid: String = ""
	if w.cash(c) >= LTChoices.CLASS_TUITION + LTMoney.dollars(300.0):
		w.ledger.pay(w.acct_p(c), "outside", LTChoices.CLASS_TUITION, "tuition")
		paid = "savings"
	elif LTFoundations.award_tuition(w, c, "a worker in a low paying job"):
		paid = "a local scholarship"
	elif bool(c["credit"]["has_file"]) and int(c["credit"]["score"]) >= 560:
		LTFinance.new_debt(w, "p", int(c["id"]), "college", -1, "student_loan", LTChoices.CLASS_TUITION, 0.055, 60, "", -1, [])
		paid = "a student loan"
	else:
		return {"ok": false, "message": "You cannot pay the %s tuition, and the student lender wants a credit score of 560." % LTMoney.fmt(LTChoices.CLASS_TUITION)}
	c["study"] = {"skill": skill, "until": w.day + LTChoices.CLASS_DAYS, "start": w.day}
	w.log_sim(c, "Signed up for night classes in %s at the county college, paid with %s." % [skill, paid], true)
	return {"ok": true, "message": "You start %s classes, paid with %s. They run %d days." % [skill, paid, LTChoices.CLASS_DAYS]}


static func extra_work(w: LTWorld, c: Dictionary) -> Dictionary:
	if not c.get("side_job", {}).is_empty():
		c["side_job"]["until"] = w.day
		return {"ok": true, "message": "You will stop the extra shifts."}
	if ["none", "owner"].has(str(c["job"]["kind"])) or bool(c["retired"]):
		return {"ok": false, "message": "Extra shifts need a job to start with."}
	if float(c["needs"]["energy"]) < 30.0:
		return {"ok": false, "message": "You are too worn out to take on more."}
	var what: Array = ["weekend shifts at the grain elevator", "driving deliveries at night", "helping on a farm at harvest", "cleaning offices in the county seat", "extra shifts at work"]
	var job: String = what[w.rng.randi_range(0, what.size() - 1)]
	var monthly: int = int(float(c["job"]["daily_wage"]) * 0.3 * 21.0)
	c["side_job"] = {"until": w.day + 120, "monthly": monthly, "what": job}
	w.log_sim(c, "Took on %s for about %s a month." % [job, LTMoney.fmt(monthly)], true)
	return {"ok": true, "message": "Extra work: %s, about %s a month, for four months. Less rest and family time." % [job, LTMoney.fmt(monthly)]}


# ---------------------------------------------------------------- home

static func rentals(w: LTWorld, c: Dictionary) -> Array:
	var out: Array = []
	var h: Dictionary = w.hh(int(c["household"]))
	for l in w.lots:
		var use: String = str(l["use"])
		if not ["apartment", "house", "business"].has(use):
			continue
		if use == "house" and str(l["owner_kind"]) == "sim":
			continue
		if int(l["id"]) == int(h["lot"]):
			continue
		var units: Array = l["units"]
		for i in units.size():
			if int(units[i]) == -1:
				out.append({"lot": int(l["id"]), "unit": i, "rent": LTApartments.rent_for(w, l, i), "what": "a house" if use == "house" else ("an apartment over a shop" if use == "business" else "an apartment")})
	out.sort_custom(func(a, b): return int(a["rent"]) < int(b["rent"]))
	return out


static func rent(w: LTWorld, c: Dictionary, lot_id: int, unit: int) -> Dictionary:
	var h: Dictionary = w.hh(int(c["household"]))
	if str(h["tenure"]) == "own":
		return {"ok": false, "message": "You own your home. Sell it first."}
	var spot: Dictionary = {}
	for r in rentals(w, c):
		if int(r["lot"]) == lot_id and int(r["unit"]) == unit:
			spot = r
	if spot.is_empty():
		return {"ok": false, "message": "That place is taken."}
	if not LTFinance.rental_approved(w, h):
		return {"ok": false, "message": "The landlord ran your credit and said no. Most want a score of 560."}
	# first month and a deposit of one month
	if w.household_cash(h) < int(spot["rent"]) * 2:
		return {"ok": false, "message": "The landlord wants first month and a deposit up front: %s." % LTMoney.fmt(int(spot["rent"]) * 2)}
	var l: Dictionary = w.lot(lot_id)
	w.household_pay(h, LTCivic.owner_acct(w, l), int(spot["rent"]), "rent")
	LTPeople.vacate(w, h)
	LTPeople.move_household_into(w, h, lot_id, unit)
	h["tenure"] = "rent"
	h["rent"] = int(spot["rent"])
	for m in w.household_members(h):
		w.log_sim(m, "Moved to %s on %s, %s a month." % [spot["what"], LTGeography.lot_label(w, lot_id), LTMoney.fmt(int(spot["rent"]))], true)
	return {"ok": true, "message": "You moved to %s on %s." % [spot["what"], LTGeography.lot_label(w, lot_id)]}


static func for_sale_houses(w: LTWorld) -> Array:
	var out: Array = []
	for l in w.lots:
		if str(l["use"]) == "house" and int(l["units"][0]) == -1 and (str(l["owner_kind"]) == "outside" or l.has("for_sale")):
			out.append(l)
	out.sort_custom(func(a, b): return int(a.get("for_sale", a["value"])) < int(b.get("for_sale", b["value"])))
	return out


## What the bank would offer on a house, without applying: the loan products and the down payment.
static func preview_mortgage(w: LTWorld, c: Dictionary, l: Dictionary) -> Dictionary:
	var h: Dictionary = w.hh(int(c["household"]))
	var price: int = int(l.get("for_sale", l["value"]))
	var offer: Dictionary = LTFinance.mortgage_offer(w, h, c, price)
	if not bool(offer["ok"]):
		return offer
	offer["products"] = LTLoans.mortgage_offers(w, offer, int(offer["income"]), float(offer["max_dti"]), int(offer["dues"]))
	offer["price"] = price
	return offer


static func remodel(w: LTWorld, c: Dictionary, key: String) -> Dictionary:
	var h: Dictionary = w.hh(int(c["household"]))
	if str(h["tenure"]) != "own":
		return {"ok": false, "message": "Only an owner can remodel."}
	var l: Dictionary = w.lot(int(h["lot"]))
	if str(l["use"]) != "house" or not l.has("home"):
		return {"ok": false, "message": "There is no house plan to change."}
	if LTHomes._busy(w, int(l["id"])):
		return {"ok": false, "message": "A remodel is already under way."}
	var spec: Dictionary = LTHomes.upgrade(l["home"])
	var r: Array = LTHomes.apply_want(spec, key)
	var cost: int = int(r[1])
	var funding: String = "cash"
	if w.household_cash(h) - cost < LTPeople.monthly_bills(w, h) * 2:
		var owed: int = 0
		if int(h["mortgage"]) >= 0:
			var d: Dictionary = w.debt(int(h["mortgage"]))
			if LTFinance.is_active(d):
				owed = int(d["balance"])
		if int(float(l["value"]) * 0.85) - owed < cost:
			return {"ok": false, "message": "It would cost %s. You do not have the cash, and the house does not have enough equity for a home equity loan." % LTMoney.fmt(cost)}
		funding = "loan"
	if not REMODELS.has(key):
		return {"ok": false, "message": "Pick a change."}
	var want: Dictionary = {"key": key, "label": REMODELS[key], "why": "you decided to"}
	var broken: String = LTHomes.rule_broken(w, l, r[0])
	if broken != "":
		return {"ok": false, "message": "The city's rules do not allow it: %s." % broken}
	LTHomes.start_remodel(w, h, l, c, want, r[0], cost, funding)
	return {"ok": true, "message": "The job to %s goes out to builders: about %s, paid with %s." % [want["label"], LTMoney.fmt(cost), "cash" if funding == "cash" else "a home equity loan"]}


## Listing the house. An outside buyer (often an investor who rents it out) comes
## sooner when the price is near what the house is worth.
static func sell(w: LTWorld, c: Dictionary, price: int) -> Dictionary:
	var h: Dictionary = w.hh(int(c["household"]))
	if str(h["tenure"]) != "own":
		return {"ok": false, "message": "You do not own your home."}
	var l: Dictionary = w.lot(int(h["lot"]))
	if price <= 0:
		price = int(l["value"])
	l["for_sale"] = price
	L(w)["listing"] = int(l["id"])
	w.log_sim(c, "Listed the house on %s for %s." % [LTGeography.lot_label(w, int(l["id"])), LTMoney.fmt(price)], true)
	return {"ok": true, "message": "Listed for %s. A buyer usually comes in one to three months at a fair price." % LTMoney.fmt(price)}


static func _sale_check(w: LTWorld, c: Dictionary) -> void:
	var lf: Dictionary = L(w)
	if int(lf["listing"]) < 0:
		return
	var l: Dictionary = w.lot(int(lf["listing"]))
	var h: Dictionary = w.hh(int(c["household"]))
	if l.is_empty() or not l.has("for_sale") or int(h["lot"]) != int(l["id"]):
		lf["listing"] = -1
		return
	var price: int = int(l["for_sale"])
	var ratio: float = float(l["value"]) / float(maxi(1, price))
	if w.rng.randf() >= clampf(0.35 * pow(ratio, 6.0), 0.0, 0.6):
		return
	# closing: the buyer pays, the agent takes 5%, the mortgage is paid off
	w.ledger.pay("outside", w.acct_p(c), price, "house_sales")
	LTServices.spend(w, w.acct_p(c), "real_estate", int(float(price) * 0.05), int(l["id"]), c)
	var owed_left: int = 0
	if int(h["mortgage"]) >= 0:
		var d: Dictionary = w.debt(int(h["mortgage"]))
		if LTFinance.is_active(d):
			var paid: int = w.ledger.pay(w.acct_p(c), LTFinance.creditor_acct(w, d), int(d["balance"]), "debt_payments")
			d["balance"] = int(d["balance"]) - paid
			d["paid_total"] = int(d["paid_total"]) + paid
			owed_left = int(d["balance"])
			if owed_left <= 0:
				d["balance"] = 0
				d["status"] = "paid"
				LTFinance._dhist(w, d, "Paid off when the house sold.")
	for dd in w.debts:
		if str(dd["secured_by"]) == "house" and int(dd["collateral_lot"]) == int(l["id"]) and LTFinance.is_active(dd) and int(dd["debtor_id"]) == int(c["id"]):
			var p2: int = w.ledger.pay(w.acct_p(c), LTFinance.creditor_acct(w, dd), int(dd["balance"]), "debt_payments")
			dd["balance"] = int(dd["balance"]) - p2
			if int(dd["balance"]) <= 0:
				dd["balance"] = 0
				dd["status"] = "paid"
				LTFinance._dhist(w, dd, "Paid off when the house sold.")
	LTCivic.transfer_tax(w, w.acct_p(c), price, int(l["id"]))
	l.erase("for_sale")
	l["owner_kind"] = "outside"
	l["owner_id"] = -1
	h["mortgage"] = -1
	lf["listing"] = -1
	w.log_sim(c, "Sold the house on %s for %s." % [LTGeography.lot_label(w, int(l["id"])), LTMoney.fmt(price)], true)
	# the new owner rents it back until the family finds a place
	h["tenure"] = "rent"
	h["rent"] = LTApartments.rent_for(w, l, 0)
	add_card(w, "sold", "Your house sold", "It sold for %s. The buyer, an investor, will rent it back to you for %s a month until you move. See Home on the My Life tab for places to rent or buy." % [LTMoney.fmt(price), LTMoney.fmt(int(h["rent"]))], [["ok", "OK", ""]])


# ---------------------------------------------------------------- goals

static func goal_progress(w: LTWorld, c: Dictionary, g: Dictionary) -> Array:
	var k: String = str(g["key"])
	match k:
		"home":
			return [str(w.hh(int(c["household"]))["tenure"]) == "own", "own" if str(w.hh(int(c["household"]))["tenure"]) == "own" else "renting"]
		"save10", "save50":
			var target: int = LTMoney.dollars(10000.0 if k == "save10" else 50000.0)
			return [w.cash(c) >= target, "%s of %s" % [LTMoney.fmt(w.cash(c)), LTMoney.fmt(target)]]
		"debt_free":
			var owed: int = 0
			for d in LTFinance.debts_of(w, "p", int(c["id"])):
				if str(d["type"]) != "mortgage":
					owed += int(d["balance"])
			return [owed == 0, "%s still owed" % LTMoney.fmt(owed)]
		"credit700":
			var s: int = int(c["credit"]["score"]) if bool(c["credit"]["has_file"]) else 0
			return [s >= 700, "score %s" % (str(s) if s > 0 else "none yet")]
		"local_job":
			return [["business", "city", "owner", "nonprofit"].has(str(c["job"]["kind"])), str(c["job"]["kind"])]
		"raise":
			return [int(c["job"]["daily_wage"]) > int(g.get("start_wage", 0)) and int(g.get("start_wage", 0)) > 0, "%s a day" % LTMoney.fmt(int(c["job"]["daily_wage"]))]
		"degree":
			return [int(g["done"]) >= 0, "in class" if not c.get("study", {}).is_empty() else "not enrolled"]
	return [false, ""]


static func _goals(w: LTWorld, c: Dictionary) -> void:
	for g in L(w)["goals"]:
		if int(g["done"]) >= 0 or str(g["key"]) == "degree":
			continue
		if bool(goal_progress(w, c, g)[0]):
			_finish_goal(w, c, g)


static func _done_goal(w: LTWorld, c: Dictionary, key: String) -> void:
	if not is_on(w):
		return
	for g in L(w)["goals"]:
		if str(g["key"]) == key and int(g["done"]) < 0:
			_finish_goal(w, c, g)


static func _finish_goal(w: LTWorld, c: Dictionary, g: Dictionary) -> void:
	g["done"] = w.day
	c["needs"]["respect"] = minf(100.0, float(c["needs"]["respect"]) + 12.0)
	c["needs"]["fun"] = minf(100.0, float(c["needs"]["fun"]) + 8.0)
	w.log_sim(c, "Reached a goal: %s." % GOALS[str(g["key"])], true)
	w.chronicle_add("Goal reached: %s." % GOALS[str(g["key"])], "life", false, [c["id"]])


## Night classes finished: called by LTChoices.
static func finished_classes(w: LTWorld, c: Dictionary) -> void:
	if plays(w, c):
		_done_goal(w, c, "degree")


# ---------------------------------------------------------------- the end of a life

## Monthly upkeep: the house sale.
static func monthly(w: LTWorld) -> void:
	if not is_on(w):
		return
	var c: Dictionary = me(w)
	if w.is_present(c):
		_sale_check(w, c)
		_life_month(w, c)
		LTLifeC.monthly(w, c)


## When the Sim dies or leaves, the player goes on as family: the spouse first,
## then grown children in town, then anyone grown in the household.
static func on_gone(w: LTWorld, c: Dictionary, why: String) -> void:
	if not plays(w, c):
		return
	var lf: Dictionary = L(w)
	for x in lf["lives"]:
		if int(x["cid"]) == int(c["id"]) and int(x["to"]) < 0:
			x["to"] = w.day
	var heirs: Array = []
	var sp: Dictionary = w.cit(int(c.get("spouse", -1)))
	for k in c["rel"]:
		if str(c["rel"][k]["kind"]) == "spouse":
			sp = w.cit(int(k))
	if w.is_present(sp):
		heirs.append(sp)
	for k in c["children"]:
		var kid: Dictionary = w.cit(int(k))
		if w.is_present(kid) and w.age_years(kid) >= 18 and not heirs.has(kid):
			heirs.append(kid)
	for m in w.household_adults(w.hh(int(c["household"]))):
		if w.is_present(m) and not heirs.has(m) and int(m["id"]) != int(c["id"]):
			heirs.append(m)
	lf["cards"].clear()
	if heirs.is_empty():
		lf["ended"] = true
		lf["end_why"] = why
		w.chronicle_add("Your life as %s has ended: %s. There is no family left in town to go on as." % [w.full_name(c), why], "life", true, [c["id"]])
		return
	var opts: Array = []
	for hh in heirs.slice(0, 4):
		opts.append([str(hh["id"]), "Go on as %s" % w.full_name(hh), "%d, %s" % [w.age_years(hh), LTPeople.life_stage(w, hh).to_lower()]])
	# until the player picks, the first heir is played
	start(w, heirs[0])
	add_card(w, "heir", "%s %s" % [w.full_name(c), why], "Your life goes on through your family. Who do you go on as?", opts)


# ================================================================ part b: a whole life

## Ways a newcomer can be: a few traits pushed one way. Everything else rolls as
## it does for anyone, so no two newcomers are the same.
const PRESETS: Dictionary = {
	"average": {"label": "A bit of everything", "t": {}},
	"steady": {"label": "Steady and careful", "t": {"discipline": 76, "honesty": 72, "risk": 28}},
	"go_getter": {"label": "Go getter", "t": {"ambition": 82, "risk": 66, "discipline": 62}},
	"people": {"label": "People person", "t": {"sociability": 85, "kindness": 72}},
	"brain": {"label": "Book smart", "t": {"intelligence": 84, "discipline": 64, "sociability": 38}},
	"free": {"label": "Free spirit", "t": {"risk": 78, "discipline": 32, "sociability": 66}},
}

const SCHOOLING: Dictionary = {
	"dropout": {"label": "Left high school", "edu": 32.0},
	"high_school": {"label": "High school diploma", "edu": 52.0},
	"trade": {"label": "Trade school certificate", "edu": 58.0},
	"some_college": {"label": "Some college", "edu": 64.0},
	"degree": {"label": "Four year degree", "edu": 80.0},
}

const ACTIVITIES: Dictionary = {
	"team": "a school sports team",
	"band": "the school band",
	"4h": "4-H",
	"none": "nothing after school",
}

## County college: an associate degree in two years, about $4,600 a year in tuition.
const COLLEGE_TERM: int = 230000
const COLLEGE_DAYS: int = 640
const GED_FEE: int = 15000
const GED_DAYS: int = 90
const DIVORCE_FEE: int = 200000
const COURTHOUSE_FEE: int = 15000
const WEDDING_COST: int = 900000
const CAMPAIGN_AD: int = 60000
const DATE_MONTHLY: int = 8000


# ---------------------------------------------------------------- a newcomer of the player's making

static func _shape(w: LTWorld, c: Dictionary, opts: Dictionary) -> void:
	var t: Dictionary = c["traits"]
	var pre: Dictionary = PRESETS.get(str(opts.get("preset", "average")), PRESETS["average"])
	for k in pre["t"]:
		t[k] = clampi(int(pre["t"][k]) + w.rng.randi_range(-6, 6), 2, 98)
	var own: Dictionary = opts.get("traits", {})
	for k in own:
		if LTPeople.TRAIT_KEYS.has(str(k)):
			t[str(k)] = clampi(int(own[k]), 2, 98)
	var sch: String = str(opts.get("school", ""))
	if SCHOOLING.has(sch):
		var before: float = float(c["education"])
		c["education"] = clampf(float(SCHOOLING[sch]["edu"]) + w.rng.randf_range(-4.0, 4.0) + float(int(t["intelligence"]) - 50) * 0.1, 10.0, 95.0)
		for k in LTPeople.SKILL_KEYS:
			c["skills"][k] = clampf(float(c["skills"][k]) + (float(c["education"]) - before) * 0.12, 0.0, 95.0)
		c["student"] = "dropout" if sch == "dropout" else "graduated"
	var focus: String = str(opts.get("focus", ""))
	if LTPeople.SKILL_KEYS.has(focus):
		var add: float = 22.0 + (12.0 if sch == "trade" else 0.0) + minf(15.0, float(w.age_years(c) - 18) * 0.6)
		c["skills"][focus] = clampf(float(c["skills"][focus]) + add, 0.0, 92.0)


## A degree usually comes with a loan still being paid off.
static func _school_debt(w: LTWorld, c: Dictionary, sch: String) -> void:
	var age: int = w.age_years(c)
	var owed: float = 0.0
	if sch == "degree" and age < 45 and w.rng.randf() < 0.6:
		owed = 29000.0 * clampf(1.0 - float(age - 22) / 20.0, 0.1, 1.0)
	elif sch == "some_college" and age < 40 and w.rng.randf() < 0.45:
		owed = 9000.0 * clampf(1.0 - float(age - 20) / 15.0, 0.1, 1.0)
	if owed >= 500.0:
		LTFinance.new_debt(w, "p", int(c["id"]), "college", -1, "student_loan", LTMoney.dollars(owed), 0.055, 120, "", -1, [])
		LTFinance.refresh_score(w, c)


## A spouse, and children if asked, who move in with the newcomer.
static func _bring_family(w: LTWorld, c: Dictionary, h: Dictionary, kids: bool, partner_sex: String) -> void:
	var age: int = w.age_years(c)
	var ps: String = partner_sex if partner_sex == "F" or partner_sex == "M" else ("M" if str(c["sex"]) == "F" else "F")
	var sp: Dictionary = LTPeople.make_adult(w, int(h["id"]), str(c["last_name"]), ps, clampi(age + w.rng.randi_range(-4, 4), 18, 85))
	LTPeople._seed_finances(w, sp)
	c["spouse"] = int(sp["id"])
	sp["spouse"] = int(c["id"])
	LTPeople._relate(c, sp, "spouse", 78.0, 85.0)
	LTPeople._relate(sp, c, "spouse", 78.0, 85.0)
	if not kids:
		return
	var young: int = mini(age, w.age_years(sp))
	if young < 21:
		return
	var mom: Dictionary = c if str(c["sex"]) == "F" else sp
	var dad: Dictionary = sp if mom == c else c
	var n: int = 1 if young < 26 else w.rng.randi_range(1, 3)
	for i in n:
		var kage: int = clampi(w.rng.randi_range(0, mini(17, young - 20)), 0, 17)
		var kid: Dictionary = LTPeople.make_child(w, int(h["id"]), str(c["last_name"]), kage, mom, dad)
		LTPeople._seed_finances(w, kid)


# ---------------------------------------------------------------- born in town

## Families a baby could be born into: a mother in town of an age to have one,
## with a home.
static func baby_families(w: LTWorld, n: int = 10) -> Array:
	var out: Array = []
	for m in w.citizens:
		if out.size() >= n:
			break
		if not w.is_present(m) or str(m["sex"]) != "F" or w.age_years(m) < 19 or w.age_years(m) > 42:
			continue
		var h: Dictionary = w.hh(int(m["household"]))
		if int(h["lot"]) < 0 or LTJustice.in_jail(w, m) or not m.get("pregnant", {}).is_empty():
			continue
		out.append(m)
	return out


static func born(w: LTWorld, mother_id: int, first: String, sex: String) -> Dictionary:
	var m: Dictionary = w.cit(mother_id)
	if not baby_families(w, 100000).has(m):
		return {"ok": false, "message": "Pick a mother in town who has a home."}
	var sp: Dictionary = w.cit(int(m["spouse"]))
	if not w.is_present(sp):
		sp = {}
	var baby: Dictionary = LTPeople.give_birth(w, m, sp, sex, first.strip_edges())
	m["needs"]["family"] = minf(100.0, float(m["needs"]["family"]) + 20.0)
	var r: Dictionary = start(w, baby, true)
	r["message"] = "You were born: %s, to %s." % [w.full_name(baby), w.full_name(m) + (" and " + w.full_name(sp) if not sp.is_empty() else "")]
	return r


# ---------------------------------------------------------------- growing up

static func _childhood(w: LTWorld, c: Dictionary) -> void:
	var lf: Dictionary = L(w)
	var age: int = w.age_years(c)
	var yr: int = LTCalendar.year(w.day)
	var st: String = str(c["student"])
	# each school year starts in August with how hard to study
	if age >= 6 and st != "dropout" and st != "graduated" and LTCalendar.month_index(w.day) == 7 and int(lf.get("study_year", -1)) != yr:
		lf["study_year"] = yr
		add_card(w, "study", "A new school year", "You start %s. Your education is %d. How hard will you study this year?" % [_grade(age), int(c["education"])],
			[["hard", "Study hard", "About a quarter more learned. Less fun, more tired."], ["balanced", "Keep a balance", "Do the work and still have a life."], ["coast", "Coast", "Learn less and have more fun."]])
	# at 12 and each fall after, something after school
	if age >= 12 and st != "dropout" and LTCalendar.month_index(w.day) == 8 and int(lf.get("activity_year", -1)) != yr:
		lf["activity_year"] = yr
		var opts: Array = [["team", "Join a sports team", "Friends, fun and fitness. Practice most days."], ["band", "Join the band", "Friends and a skill that lasts."]]
		opts.append(["4h", "Join 4-H", "Raise an animal or a garden; learn farming."])
		opts.append(["none", "Nothing after school", "More time at home."])
		add_card(w, "activity", "After school", "Now: %s. What do you want to do after school this year?" % ACTIVITIES.get(str(c.get("activity", "none")), "nothing after school"), opts)
	# at 16, a first job
	if age >= 16 and str(c["job"]["kind"]) == "none" and not bool(lf.get("teen_job_asked", false)):
		lf["teen_job_asked"] = true
		add_card(w, "teen_job", "Old enough to work", "At 16 you can take a part time job in town. Look on the Work page for openings, or keep your time for school.", [["look", "Look for work", "Check the openings each week."], ["later", "Not now", "School comes first."]])


static func _grade(age: int) -> String:
	if age <= 5:
		return "kindergarten"
	var g: int = age - 5
	if g >= 13:
		return "your last year of high school"
	var suf: String = "th"
	if g == 1:
		suf = "st"
	elif g == 2:
		suf = "nd"
	elif g == 3:
		suf = "rd"
	return "%d%s grade" % [g, suf]


## Called on the 18th birthday.
static func grown(w: LTWorld, c: Dictionary) -> void:
	if not plays(w, c):
		return
	c.erase("study_effort")
	c.erase("activity")
	var got: String = "graduated from high school" if str(c["student"]) == "graduated" else "did not finish high school"
	add_card(w, "grown", "You are 18", "You %s with an education of %d. What next?" % [got, int(c["education"])],
		[["work", "Look for work", "Full time, here or out of town."], ["college", "County college", "Two years for an associate degree, about %s a year. Loans if needed." % LTMoney.fmt(COLLEGE_TERM * 2)], ["home", "Take some time", "Stay at home for now."]])


static func start_college(w: LTWorld, c: Dictionary, skill: String) -> Dictionary:
	if not c.get("college", {}).is_empty():
		return {"ok": false, "message": "You are already in college."}
	if str(c["student"]) != "graduated":
		return {"ok": false, "message": "College takes a high school diploma or a GED."}
	if not LTPeople.SKILL_KEYS.has(skill):
		skill = "management"
	var how: String = _pay_term(w, c)
	c["college"] = {"skill": skill, "start": w.day, "until": w.day + COLLEGE_DAYS, "paid_terms": 1}
	w.log_sim(c, "Started at the county college, studying for an associate degree in %s. First year paid with %s." % [skill, how], true)
	return {"ok": true, "message": "You start county college in %s, paid with %s." % [skill, how]}


## A year of tuition: savings, then family, then a scholarship, then a federal
## student loan (no credit check, as with real federal loans).
static func _pay_term(w: LTWorld, c: Dictionary) -> String:
	if w.cash(c) >= COLLEGE_TERM * 2 + LTMoney.dollars(500.0):
		w.ledger.pay(w.acct_p(c), "outside", COLLEGE_TERM * 2, "tuition")
		return "savings"
	for pid in [int(c["mother"]), int(c["father"])]:
		var p: Dictionary = w.cit(pid)
		if w.is_present(p) and w.cash(p) >= COLLEGE_TERM * 2 + LTMoney.dollars(5000.0) and float(p["traits"]["kindness"]) > 35.0:
			w.ledger.pay(w.acct_p(p), "outside", COLLEGE_TERM * 2, "tuition")
			w.log_sim(p, "Paid a year of county college for %s." % c["first_name"], false)
			return "help from %s" % ("your mother" if str(p["sex"]) == "F" else "your father")
	if LTFoundations.award_tuition(w, c, "a student starting college"):
		return "a local scholarship"
	LTFinance.new_debt(w, "p", int(c["id"]), "college", -1, "student_loan", COLLEGE_TERM * 2, 0.055, 120, "", -1, [])
	return "a federal student loan"


static func _college_month(w: LTWorld, c: Dictionary) -> void:
	var col: Dictionary = c.get("college", {})
	if col.is_empty():
		return
	c["needs"]["energy"] = float(c["needs"]["energy"]) - 4.0
	c["needs"]["social"] = float(c["needs"]["social"]) + 3.0
	if w.day - int(col["start"]) >= 365 and int(col["paid_terms"]) < 2:
		col["paid_terms"] = 2
		var how: String = _pay_term(w, c)
		w.log_sim(c, "Paid the second year of college with %s." % how, false)
	if w.day >= int(col["until"]):
		c.erase("college")
		c["education"] = minf(100.0, float(c["education"]) + 14.0)
		var sk: String = str(col["skill"])
		c["skills"][sk] = clampf(float(c["skills"][sk]) + 20.0, 0.0, 95.0)
		c["needs"]["respect"] = minf(100.0, float(c["needs"]["respect"]) + 15.0)
		w.log_sim(c, "Graduated from the county college with an associate degree in %s." % sk, true)
		w.chronicle_add("%s finished an associate degree at the county college." % w.full_name(c), "life", false, [c["id"]])
		_done_goal(w, c, "degree")


static func drop_out(w: LTWorld, c: Dictionary) -> Dictionary:
	if w.age_years(c) < 16:
		return {"ok": false, "message": "The law says school until 16."}
	if not ["town school", "outside school"].has(str(c["student"])):
		return {"ok": false, "message": "You are not in school."}
	c["student"] = "dropout"
	c.erase("study_effort")
	w.log_sim(c, "Dropped out of high school at %d." % w.age_years(c), true)
	w.chronicle_add("%s dropped out of school at %d." % [w.full_name(c), w.age_years(c)], "family", false, [c["id"]])
	return {"ok": true, "message": "You left school. A GED is always there later."}


static func ged(w: LTWorld, c: Dictionary) -> Dictionary:
	if str(c["student"]) != "dropout":
		return {"ok": false, "message": "You already have a diploma."}
	if w.age_years(c) < 16:
		return {"ok": false, "message": "The GED is for 16 and up."}
	if not c.get("ged", {}).is_empty():
		return {"ok": false, "message": "You are already studying for it."}
	if w.cash(c) < GED_FEE:
		return {"ok": false, "message": "The four tests cost %s and you have %s." % [LTMoney.fmt(GED_FEE), LTMoney.fmt(w.cash(c))]}
	w.ledger.pay(w.acct_p(c), "outside", GED_FEE, "tuition")
	c["ged"] = {"until": w.day + GED_DAYS}
	w.log_sim(c, "Signed up for GED classes at the library and paid %s for the tests." % LTMoney.fmt(GED_FEE), true)
	return {"ok": true, "message": "GED classes start. About three months to the tests."}


static func _ged_check(w: LTWorld, c: Dictionary) -> void:
	var g: Dictionary = c.get("ged", {})
	if g.is_empty() or w.day < int(g["until"]):
		return
	c.erase("ged")
	# most who study pass; a few retake a section
	var p: float = 0.65 + float(int(c["traits"]["intelligence"]) - 50) / 150.0 + float(c["education"]) / 400.0
	if w.rng.randf() < p:
		c["student"] = "graduated"
		c["education"] = minf(100.0, maxf(float(c["education"]), 48.0) + 6.0)
		c["needs"]["respect"] = minf(100.0, float(c["needs"]["respect"]) + 12.0)
		w.log_sim(c, "Passed the GED. Now holds a high school equivalency diploma.", true)
		add_card(w, "ged_done", "You passed the GED", "Employers and the county college see it the same as a diploma.", [["ok", "Good", ""]])
	else:
		c["ged"] = {"until": w.day + 30}
		w.log_sim(c, "Missed passing one section of the GED. Retaking it next month.", true)


# ---------------------------------------------------------------- monthly

static func _life_month(w: LTWorld, c: Dictionary) -> void:
	var n: Dictionary = c["needs"]
	match str(c.get("activity", "")):
		"team":
			n["fun"] = float(n["fun"]) + 8.0
			n["social"] = float(n["social"]) + 8.0
			n["health"] = minf(100.0, float(n["health"]) + 2.0)
			n["energy"] = float(n["energy"]) - 4.0
		"band":
			n["fun"] = float(n["fun"]) + 6.0
			n["social"] = float(n["social"]) + 6.0
			c["traits"]["discipline"] = clampi(int(c["traits"]["discipline"]) + (1 if w.rng.randf() < 0.15 else 0), 0, 100)
		"4h":
			n["fun"] = float(n["fun"]) + 5.0
			n["social"] = float(n["social"]) + 4.0
			c["skills"]["farming"] = clampf(float(c["skills"]["farming"]) + 1.2, 0.0, 90.0)
	_college_month(w, c)
	_dating_month(w, c)
	_campaign_month(w, c)


# ---------------------------------------------------------------- love and family

## Whether the AI should leave this Sim out of its own matchmaking.
static func taken(w: LTWorld, c: Dictionary) -> bool:
	if not is_on(w):
		return false
	return int(c["id"]) == cid(w) or int(c["id"]) == int(L(w).get("dating", -1))


static func dating_pool(w: LTWorld, c: Dictionary, n: int = 8) -> Array:
	var age: int = w.age_years(c)
	var out: Array = []
	if age < 18 or int(c["spouse"]) >= 0:
		return out
	for o in w.citizens:
		if not w.is_present(o) or int(o["id"]) == int(c["id"]) or int(o["spouse"]) >= 0 or w.age_years(o) < 18:
			continue
		if int(o["household"]) == int(c["household"]) or absi(w.age_years(o) - age) > 10 or LTJustice.in_jail(w, o):
			continue
		if c["rel"].has(int(o["id"])) and ["parent", "child", "sibling", "ex-spouse"].has(str(c["rel"][int(o["id"])]["kind"])):
			continue
		if int(o["mother"]) >= 0 and (int(o["mother"]) == int(c["mother"]) or int(o["father"]) == int(c["father"]) and int(o["father"]) >= 0):
			continue
		var aff: float = float(c["rel"][int(o["id"])]["affection"]) if c["rel"].has(int(o["id"])) else 0.0
		out.append([aff + float(o["traits"]["sociability"]) * 0.1, o])
	out.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	var res: Array = []
	for x in out.slice(0, n):
		res.append(x[1])
	return res


static func ask_out(w: LTWorld, c: Dictionary, oid: int) -> Dictionary:
	var lf: Dictionary = L(w)
	var o: Dictionary = w.cit(oid)
	if int(lf.get("dating", -1)) >= 0:
		return {"ok": false, "message": "You are seeing someone already."}
	if not dating_pool(w, c, 100000).has(o):
		return {"ok": false, "message": "%s is not someone you can ask out." % w.full_name(o) if not o.is_empty() else "No one by that name."}
	var asked: Dictionary = lf.get("asked", {})
	if w.day - int(asked.get(str(oid), -9999)) < 60:
		return {"ok": false, "message": "%s said no not long ago." % o["first_name"]}
	asked[str(oid)] = w.day
	lf["asked"] = asked
	var their: float = float(o["rel"][int(c["id"])]["affection"]) if o["rel"].has(int(c["id"])) else 35.0
	var p: float = 0.12 + their / 160.0 + float(int(c["traits"]["sociability"]) - 50) / 300.0 + float(int(o["traits"]["sociability"]) - 50) / 400.0
	if bool(c["homeless"]):
		p -= 0.15
	if w.rng.randf() >= clampf(p, 0.05, 0.85):
		LTPeople.relate_event(w, c, o, "acquaintance", 0.0, -3.0)
		w.log_sim(c, "Asked %s out. %s said no." % [w.full_name(o), "She" if str(o["sex"]) == "F" else "He"], false)
		return {"ok": false, "message": "%s said no, kindly." % o["first_name"]}
	lf["dating"] = oid
	lf["dating_since"] = w.day
	LTPeople.relate_event(w, c, o, "friend", 6.0, 12.0)
	LTPeople.relate_event(w, o, c, "friend", 6.0, 12.0)
	w.log_sim(c, "Started seeing %s." % w.full_name(o), true)
	w.log_sim(o, "Started seeing %s." % w.full_name(c), true)
	return {"ok": true, "message": "%s said yes. You are seeing each other." % o["first_name"]}


static func break_up(w: LTWorld, c: Dictionary, by_them: bool) -> void:
	var lf: Dictionary = L(w)
	var o: Dictionary = w.cit(int(lf.get("dating", -1)))
	lf["dating"] = -1
	if o.is_empty():
		return
	LTPeople.relate_event(w, c, o, "acquaintance", -10.0, -20.0)
	LTPeople.relate_event(w, o, c, "acquaintance", -10.0, -20.0)
	c["needs"]["social"] = float(c["needs"]["social"]) - 10.0
	w.log_sim(c, "%s %s." % ["Got dumped by" if by_them else "Broke up with", w.full_name(o)], true)
	w.log_sim(o, "%s %s." % ["Broke up with" if by_them else "Got dumped by", w.full_name(c)], true)


static func _dating_month(w: LTWorld, c: Dictionary) -> void:
	var lf: Dictionary = L(w)
	var oid: int = int(lf.get("dating", -1))
	if oid >= 0:
		var o: Dictionary = w.cit(oid)
		if not w.is_present(o) or int(o["spouse"]) >= 0 or int(c["spouse"]) >= 0:
			lf["dating"] = -1
			return
		w.ledger.pay(w.acct_p(c), "outside", DATE_MONTHLY, "fun")
		c["needs"]["fun"] = float(c["needs"]["fun"]) + 6.0
		c["needs"]["social"] = float(c["needs"]["social"]) + 8.0
		# kindness on both sides and how each life is going move it up or down
		var drift: float = w.rng.randf_range(-7.0, 7.0) + float(int(c["traits"]["kindness"]) + int(o["traits"]["kindness"]) - 100) / 40.0 + (LTPeople.happiness(c) - 50.0) / 25.0
		LTPeople.relate_event(w, o, c, str(o["rel"][int(c["id"])]["kind"]) if o["rel"].has(int(c["id"])) else "friend", drift * 0.5, drift)
		LTPeople.relate_event(w, c, o, str(c["rel"][oid]["kind"]) if c["rel"].has(oid) else "friend", drift * 0.4, drift * 0.8)
		var theirs: float = float(o["rel"][int(c["id"])]["affection"]) if o["rel"].has(int(c["id"])) else 0.0
		if theirs < 30.0 and w.rng.randf() < 0.5:
			break_up(w, c, true)
			add_card(w, "dumped", "%s ended it" % o["first_name"], "%s said it was not working anymore." % o["first_name"], [["ok", "That hurts", ""]])
		return
	# someone who likes the Sim may ask them out
	if int(c["spouse"]) >= 0 or w.age_years(c) < 18 or w.rng.randf() > 0.06 + float(int(c["traits"]["sociability"])) / 1500.0:
		return
	for o in dating_pool(w, c, 6):
		if o["rel"].has(int(c["id"])) and float(o["rel"][int(c["id"])]["affection"]) >= 55.0:
			add_card(w, "asked_out", "%s asked you out" % o["first_name"], "%s, %d, %s, wants to take you to dinner." % [w.full_name(o), w.age_years(o), _job_line(o)], [["yes", "Say yes", "Start seeing each other."], ["no", "Say no", ""]], {"who": int(o["id"])})
			return


static func _job_line(o: Dictionary) -> String:
	var t: String = str(o["job"]["title"])
	if bool(o["retired"]):
		return "retired"
	return "works as a %s" % t if t != "" else "between jobs"


static func propose(w: LTWorld, c: Dictionary) -> Dictionary:
	var lf: Dictionary = L(w)
	var o: Dictionary = w.cit(int(lf.get("dating", -1)))
	if o.is_empty():
		return {"ok": false, "message": "You are not seeing anyone."}
	if w.day - int(lf.get("dating_since", w.day)) < 120:
		return {"ok": false, "message": "It has only been a few weeks. Give it time."}
	if w.day - int(lf.get("proposed", -9999)) < 90:
		return {"ok": false, "message": "%s asked for time to think it over." % o["first_name"]}
	lf["proposed"] = w.day
	var theirs: float = float(o["rel"][int(c["id"])]["affection"]) if o["rel"].has(int(c["id"])) else 0.0
	var p: float = clampf((theirs - 50.0) / 35.0, 0.0, 0.95)
	if w.rng.randf() >= p:
		LTPeople.relate_event(w, o, c, "friend", 0.0, -4.0)
		w.log_sim(c, "Proposed to %s, who said not yet." % w.full_name(o), true)
		return {"ok": false, "message": "%s said not yet." % o["first_name"]}
	w.log_sim(c, "Proposed to %s, who said yes." % w.full_name(o), true)
	add_card(w, "wedding", "%s said yes" % o["first_name"], "How do you want to get married?",
		[["courthouse", "The courthouse", "License and a judge: about %s." % LTMoney.fmt(COURTHOUSE_FEE)], ["wedding", "A church wedding and a party", "About %s for everything." % LTMoney.fmt(WEDDING_COST)]], {"who": int(o["id"])})
	return {"ok": true, "message": "%s said yes!" % o["first_name"]}


static func _wed(w: LTWorld, c: Dictionary, o: Dictionary, big: bool) -> Dictionary:
	if not w.is_present(o) or int(o["spouse"]) >= 0 or int(c["spouse"]) >= 0:
		return {"ok": false, "message": "That is no longer possible."}
	var cost: int = WEDDING_COST if big else COURTHOUSE_FEE
	var have: int = w.cash(c) + w.cash(o)
	if have < cost:
		return {"ok": false, "message": "Between you, you have %s. That is not enough for %s." % [LTMoney.fmt(have), LTMoney.fmt(cost)]}
	var mine: int = mini(w.cash(c), cost / 2)
	w.ledger.pay(w.acct_p(c), "outside", mine, "wedding")
	w.ledger.pay(w.acct_p(o), "outside", cost - mine, "wedding")
	L(w)["dating"] = -1
	LTPeople._marry(w, c, o)
	if big:
		c["needs"]["fun"] = minf(100.0, float(c["needs"]["fun"]) + 20.0)
		c["needs"]["social"] = minf(100.0, float(c["needs"]["social"]) + 20.0)
	c["needs"]["family"] = minf(100.0, float(c["needs"]["family"]) + 20.0)
	return {"ok": true, "message": "You married %s." % w.full_name(o)}


## The couple's plan for children when the player is one of them.
static func kids_plan(w: LTWorld, m: Dictionary, sp: Dictionary) -> String:
	if not is_on(w):
		return ""
	if int(m["id"]) != cid(w) and int(sp.get("id", -1)) != cid(w):
		return ""
	return str(L(w).get("kids", ""))


static func divorce(w: LTWorld, c: Dictionary) -> Dictionary:
	var sp: Dictionary = w.cit(int(c["spouse"]))
	if sp.is_empty() or int(c["spouse"]) < 0:
		return {"ok": false, "message": "You are not married."}
	var fee: int = mini(DIVORCE_FEE, w.cash(c))
	w.ledger.pay(w.acct_p(c), "outside", fee, "legal")
	if fee < DIVORCE_FEE:
		LTFinance.card_draw(w, c, DIVORCE_FEE - fee, "legal")
	L(w)["kids"] = ""
	w.log_sim(c, "Filed for divorce from %s. The lawyer and court cost about %s." % [w.full_name(sp), LTMoney.fmt(DIVORCE_FEE)], true)
	LTFamily.divorce(w, c, sp)
	return {"ok": true, "message": "The divorce went through."}


# ---------------------------------------------------------------- business

## What it would take to start each kind of business today, looked at once
## (a real look takes time, so the answers are kept until the player looks again).
static func look_at_business(w: LTWorld, c: Dictionary) -> Dictionary:
	if w.age_years(c) < 18:
		return {"ok": false, "message": "You have to be 18 to sign a lease or a loan."}
	if not c["owns"].is_empty() or str(c["job"]["kind"]) == "owner":
		return {"ok": false, "message": "You run a business already."}
	var plans: Array = []
	for bt in LTEconomy.all_types():
		if bt == "landlord":
			continue
		var plan: Dictionary = LTEconomy._evaluate(w, c, bt)
		if plan.is_empty() or int(plan["est_monthly"]) <= 0:
			# a good fit makes money; anything else is still possible from Plan my own business
			continue
		plan["reason"] = LTEconomy.plan_reason(w, c, plan)
		var fails: int = LTEconomy.recent_failures(w, bt)
		if fails > 0:
			plan["doubt"] = "%d %s closed here in the last three years" % [fails, "of them" if fails > 1 else "like it"]
		plans.append(plan)
	plans.sort_custom(func(a, b): return int(a["est_monthly"]) > int(b["est_monthly"]))
	L(w)["plans"] = plans.slice(0, 8)
	L(w)["plans_day"] = w.day
	if plans.is_empty():
		return {"ok": false, "message": "Nothing you know well enough looks like it would make money here right now. Night classes can change that, or lay one out yourself with Plan my own business."}
	return {"ok": true, "message": "You looked at %d kinds of business you could run." % mini(8, plans.size())}


static func start_business(w: LTWorld, c: Dictionary, idx: int) -> Dictionary:
	var plans: Array = L(w).get("plans", [])
	if idx < 0 or idx >= plans.size() or w.day - int(L(w).get("plans_day", -999)) > 30:
		return {"ok": false, "message": "Look at your options again first."}
	var plan: Dictionary = plans[idx]
	var before: int = c["owns"].size()
	LTEconomy.found_business(w, c, plan)
	L(w)["plans"] = []
	if c["owns"].size() > before:
		L(w)["searching"] = false
		var b: Dictionary = w.biz(int(c["owns"][-1]))
		return {"ok": true, "message": "You started %s." % b.get("name", "your business")}
	var last: String = str(c["history"][-1]["text"]) if not c["history"].is_empty() else "It fell through."
	return {"ok": false, "message": last}


static func my_business(w: LTWorld, c: Dictionary) -> Dictionary:
	for bid in c["owns"]:
		var b: Dictionary = w.biz(int(bid))
		if not b.is_empty() and ["open", "building"].has(str(b["status"])):
			return b
	return {}


static func set_pay(w: LTWorld, c: Dictionary, up: bool) -> Dictionary:
	var b: Dictionary = my_business(w, c)
	if b.is_empty() or str(b["status"]) != "open":
		return {"ok": false, "message": "You have no open business."}
	var floor_w: int = LTCivic.min_daily_wage(w)
	var nw: int = int(float(b["wage"]) * (1.05 if up else 0.95))
	if not up and nw < floor_w:
		return {"ok": false, "message": "Pay is already at the minimum wage."}
	b["wage"] = maxi(nw, floor_w)
	for sid in b["staff"]:
		var s: Dictionary = w.cit(int(sid))
		if not s.is_empty():
			s["job"]["daily_wage"] = int(b["wage"])
			LTPeople.relate_event(w, s, c, "coworker", 3.0 if up else -6.0, 4.0 if up else -8.0)
			s["needs"]["money_security"] = float(s["needs"]["money_security"]) + (4.0 if up else -6.0)
	w.log_biz(b, "%s %s pay to %s a day." % [c["first_name"], "raised" if up else "cut", LTMoney.fmt(int(b["wage"]))])
	return {"ok": true, "message": "Pay is now %s a day. Your staff noticed." % LTMoney.fmt(int(b["wage"]))}


## The monthly decision a played owner faces, in place of the AI's.
static func owner_month(w: LTWorld, b: Dictionary, profit: int) -> void:
	var losses: int = int(b["loss_months"])
	var cash: int = w.biz_cash(b)
	var waiting: int = int(b.get("stockout_days", 0))
	b["stockout_days"] = 0
	if profit < 0:
		var opts: Array = [["keep", "Keep going", "Ride it out."]]
		if b["staff"].size() > 0:
			opts.append(["layoff", "Lay someone off", "Lower costs; it hurts them and the others notice."])
		opts.append(["loan", "Ask the bank for $5,000", "Working capital, three years."])
		opts.append(["close", "Close for good", "Sell the stock, pay the debts in order."])
		add_card(w, "biz_trouble", "%s is losing money" % b["name"], "%d losing months in a row. Last month: %s. In the account: %s." % [losses, LTMoney.fmt(profit), LTMoney.fmt(cash)], opts, {"biz": int(b["id"])})
	elif profit > LTMoney.dollars(2500.0) and b["staff"].size() >= int(b["target_staff"]) and waiting > 4 and str(b["type"]) != "landlord" and int(b["target_staff"]) > 0:
		add_card(w, "biz_hire", "%s is busy" % b["name"], "Last month made %s and customers were waiting. Hire one more person?" % LTMoney.fmt(profit), [["hire", "Hire one more", "Customers wait less."], ["no", "Not yet", ""]], {"biz": int(b["id"])})


static func _biz_loan(w: LTWorld, c: Dictionary, b: Dictionary) -> String:
	if w.day - int(c["credit"].get("last_biz_loan_day", -999)) < 120:
		return "The bank lent to you less than four months ago."
	c["credit"]["last_biz_loan_day"] = w.day
	var amt: int = LTMoney.dollars(5000.0)
	var dec: Dictionary = LTFinance.bank_decision(w, c, "business_loan", amt, maxi(1, LTFinance.monthly_income(w, c) + LTMoney.dollars(1500.0)))
	if not bool(dec["ok"]):
		w.log_sim(c, "Asked for a loan to keep %s afloat and was refused: %s." % [b["name"], dec["reason"]], true)
		return "The bank said no: %s." % dec["reason"]
	var d: Dictionary = LTFinance.new_debt(w, "b", int(b["id"]), "bank", -1, "business_loan", amt, float(dec["rate"]), 36, "", -1, [])
	if str(b["legal_form"]) == "llc":
		d["guarantor"] = int(c["id"])
		w.debt_index_dirty = true
	LTFinance.fund_loan(w, d, w.acct_b(b), amt)
	w.bank["lent_12m"] = int(w.bank["lent_12m"]) + amt
	w.counters["loans_made"] = int(w.counters["loans_made"]) + 1
	w.log_biz(b, "Took a %s working capital loan." % LTMoney.fmt(amt))
	return "The bank lent %s at %.1f%%." % [LTMoney.fmt(amt), float(dec["rate"]) * 100.0]


static func _lay_off_one(w: LTWorld, b: Dictionary) -> String:
	var worst: Dictionary = {}
	var worst_s: float = 1e9
	for sid in b["staff"]:
		var s: Dictionary = w.cit(int(sid))
		var sc: float = LTEconomy.applicant_score(w, b, s)
		if sc < worst_s:
			worst_s = sc
			worst = s
	if worst.is_empty():
		return "No one to lay off."
	LTEconomy.lay_off(w, b, worst, "the business lost money %d months running" % int(b["loss_months"]))
	b["target_staff"] = maxi(0, int(b["target_staff"]) - 1)
	return "You let %s go." % w.full_name(worst)


# ---------------------------------------------------------------- running for office

static func can_file_mayor(w: LTWorld, c: Dictionary) -> String:
	if not bool(w.city.get("elections", false)) or not bool(w.city.get("mayor_in_office", true)):
		return "The town has no mayoral elections."
	if w.age_years(c) < 25:
		return "You have to be 25 to run for mayor."
	if LTGov.mayor_citizen(w) == int(c["id"]):
		return "You are the mayor."
	if LTJustice.in_jail(w, c):
		return "Not from jail."
	var eday: int = int(w.city.get("next_election_day", -1))
	if eday >= 0 and w.day > eday - 60 and w.day <= eday:
		return "The ballot for %s is set. You can file for the one after." % LTCalendar.short(eday)
	return ""


static func campaign_boost(w: LTWorld, cand: int) -> float:
	if not is_on(w) or cand != cid(w):
		return 0.0
	return float(L(w).get("campaign", 0.0))


static func knock_doors(w: LTWorld, c: Dictionary) -> Dictionary:
	var lf: Dictionary = L(w)
	if w.day - int(lf.get("knocked", -999)) < 7:
		return {"ok": false, "message": "You already walked the neighborhoods this week."}
	if float(c["needs"]["energy"]) < 25.0:
		return {"ok": false, "message": "Too tired to walk door to door."}
	lf["knocked"] = w.day
	var met: Array = []
	var pool: Array = []
	for o in w.citizens:
		if w.is_present(o) and w.age_years(o) >= 18 and int(o["household"]) != int(c["household"]):
			pool.append(o)
	for i in mini(10, pool.size()):
		var o: Dictionary = pool[w.rng.randi_range(0, pool.size() - 1)]
		if met.has(o):
			continue
		met.append(o)
		var liked: float = 3.0 + float(int(c["traits"]["sociability"]) - 50) / 12.0 + w.rng.randf_range(-3.0, 4.0)
		LTPeople.relate_event(w, o, c, "acquaintance", liked * 0.6, liked)
	c["needs"]["energy"] = float(c["needs"]["energy"]) - 15.0
	c["needs"]["social"] = float(c["needs"]["social"]) + 8.0
	lf["campaign"] = minf(6.0, float(lf.get("campaign", 0.0)) + 0.5)
	return {"ok": true, "message": "You knocked on %d doors and talked to everyone who answered." % met.size()}


static func campaign_ad(w: LTWorld, c: Dictionary) -> Dictionary:
	var lf: Dictionary = L(w)
	if bool(lf.get("ad_bought", false)):
		return {"ok": false, "message": "Your yard signs and newspaper ad are already out."}
	if w.cash(c) < CAMPAIGN_AD:
		return {"ok": false, "message": "Signs and an ad cost %s." % LTMoney.fmt(CAMPAIGN_AD)}
	w.ledger.pay(w.acct_p(c), "outside", CAMPAIGN_AD, "campaign")
	lf["ad_bought"] = true
	lf["campaign"] = float(lf.get("campaign", 0.0)) + 4.0
	w.log_sim(c, "Paid %s for yard signs and a newspaper ad." % LTMoney.fmt(CAMPAIGN_AD), false)
	return {"ok": true, "message": "Yard signs are up and the ad runs this week."}


## After an election day the campaign is over.
static func _campaign_month(w: LTWorld, c: Dictionary) -> void:
	var lf: Dictionary = L(w)
	var eday: int = int(w.city.get("next_election_day", -1))
	if int(lf.get("on_ballot", -1)) >= 0 and (eday < 0 or eday - w.day > 90):
		lf["on_ballot"] = -1
		lf["campaign"] = 0.0
		lf["ad_bought"] = false


static func is_mayor(w: LTWorld) -> bool:
	return is_on(w) and LTGov.mayor_citizen(w) == cid(w) and bool(w.player.get("player_took_over", false))


# ---------------------------------------------------------------- petitions, charity, volunteering

## Kinds the player could start a petition for now.
static func petition_kinds(w: LTWorld) -> Array:
	var out: Array = []
	for kind in LTCivic.PETITION_KINDS:
		var open: bool = false
		for p in w.petitions:
			if str(p["kind"]) == kind and ["gathering", "submitted", "approved", "approved_moved", "approved_smaller", "published"].has(str(p["status"])):
				open = true
		if open or kind == "road":
			continue
		if not LTCivic._affected_for(w, kind).is_empty():
			out.append(kind)
	return out


static func start_petition(w: LTWorld, c: Dictionary, kind: String) -> Dictionary:
	if w.age_years(c) < 18:
		return {"ok": false, "message": "Petitions need a grown up's name at the top."}
	if not petition_kinds(w).has(kind):
		return {"ok": false, "message": "That petition is already going, or nobody here needs it."}
	var a: Dictionary = LTCivic._affected_for(w, kind)
	if not a["affected"].has(c):
		a["affected"].append(c)
	LTCivic._start_petition(w, kind, c, a)
	return {"ok": true, "message": "You started a petition: \"%s\"." % LTCivic.PETITION_KINDS[kind]["title"]}


static func sign_petition(w: LTWorld, c: Dictionary, pid: int) -> Dictionary:
	if pid < 0 or pid >= w.petitions.size():
		return {"ok": false, "message": "No such petition."}
	var p: Dictionary = w.petitions[pid]
	if str(p["status"]) != "gathering":
		return {"ok": false, "message": "That petition is no longer gathering names."}
	if w.age_years(c) < 18:
		return {"ok": false, "message": "You have to be 18 to sign."}
	if p["signers"].has(int(c["id"])):
		return {"ok": false, "message": "You already signed."}
	p["signers"].append(int(c["id"]))
	w.log_sim(c, "Signed the petition \"%s\"." % p["title"], false)
	return {"ok": true, "message": "You signed. %d names so far, %d needed." % [p["signers"].size(), int(p["threshold"])]}


static func charity_causes(w: LTWorld) -> Array:
	var out: Array = []
	for cause in LTFoundations.CAUSES:
		var taken_c: bool = false
		for f in LTFoundations.list(w):
			if str(f["cause"]) == cause and LTFoundations.is_active(f):
				taken_c = true
		if not taken_c and LTFoundations.need_strength(w, cause) > 0.0:
			out.append(cause)
	return out


static func start_charity(w: LTWorld, c: Dictionary, cause: String, fname: String = "") -> Dictionary:
	if w.age_years(c) < 18:
		return {"ok": false, "message": "A charity needs an adult to sign its papers."}
	if not c.get("founded", {}).is_empty() and LTFoundations.is_active(LTFoundations.get_f(w, int(c["founded"]["fid"]))):
		return {"ok": false, "message": "You already run a charity."}
	if not LTFoundations.CAUSES.has(cause):
		return {"ok": false, "message": "Pick a cause."}
	for of in LTFoundations.list(w):
		if str(of["cause"]) == cause and LTFoundations.is_active(of):
			return {"ok": false, "message": "%s already does that. Give to it, or pick another cause." % of["name"]}
	var big: bool = int(LTFoundations.CAUSES[cause]["goal"]) >= LTMoney.dollars(50000.0)
	var fees: int = LTFoundations.STATE_FILING_FEE + (LTFoundations.IRS_FULL_FEE if big else LTFoundations.IRS_EZ_FEE)
	if w.cash(c) < fees + LTMoney.dollars(200.0):
		return {"ok": false, "message": "The state and IRS filings cost %s and you have %s." % [LTMoney.fmt(fees), LTMoney.fmt(w.cash(c))]}
	LTFoundations.found(w, c, cause, fname.strip_edges().substr(0, 40))
	var f: Dictionary = LTFoundations.list(w)[-1]
	return {"ok": true, "message": "You started %s and filed the papers." % f["name"]}


static func donate(w: LTWorld, c: Dictionary, fid: int, amount: int) -> Dictionary:
	var f: Dictionary = LTFoundations.get_f(w, fid)
	if f.is_empty() or not LTFoundations.is_active(f):
		return {"ok": false, "message": "That charity is not taking gifts."}
	if w.cash(c) < amount:
		return {"ok": false, "message": "You have %s." % LTMoney.fmt(w.cash(c))}
	var got: int = LTFoundations._donate(w, f, w.acct_p(c), amount, int(c["id"]))
	c["needs"]["respect"] = minf(100.0, float(c["needs"]["respect"]) + 2.0)
	w.log_sim(c, "Gave %s to %s." % [LTMoney.fmt(got), f["name"]], false)
	return {"ok": true, "message": "You gave %s to %s." % [LTMoney.fmt(got), f["name"]]}


static func volunteer(w: LTWorld, c: Dictionary, kind: String) -> Dictionary:
	var cur: String = str(c.get("volunteer", ""))
	if kind == "" or kind == "stop":
		if cur == "":
			return {"ok": false, "message": "You do not volunteer anywhere."}
		c["volunteer"] = ""
		w.log_sim(c, "Stepped back from %s." % LTChoices.VOLUNTEER_KINDS[cur], false)
		return {"ok": true, "message": "You stepped back."}
	if not LTChoices.VOLUNTEER_KINDS.has(kind):
		return {"ok": false, "message": "No such place to help."}
	if w.age_years(c) < (18 if kind == "fire" else 14):
		return {"ok": false, "message": "You are too young for that one."}
	if kind == "fire" and w.age_years(c) > 62:
		return {"ok": false, "message": "The fire crew takes people up to 62."}
	c["volunteer"] = kind
	w.counters["volunteers_joined"] = int(w.counters.get("volunteers_joined", 0)) + 1
	w.log_sim(c, "Joined %s." % LTChoices.VOLUNTEER_KINDS[kind], true)
	return {"ok": true, "message": "You joined %s." % LTChoices.VOLUNTEER_KINDS[kind]}


static func help_card(w: LTWorld, c: Dictionary, o: Dictionary, amount: int, kind: String) -> void:
	var who: String = "your %s %s" % [kind.replace("_", " "), o["first_name"]] if ["spouse", "child", "parent", "sibling"].has(kind) else w.full_name(o)
	add_card(w, "help", "%s is short this month" % o["first_name"], "%s cannot cover the bills this month. You could help with about %s." % [who.capitalize() if who.begins_with("your") else who, LTMoney.fmt(amount)],
		[["give", "Give it", "No strings."], ["lend", "Lend it", "Paid back over two years."], ["no", "Not this time", ""]], {"who": int(o["id"]), "amount": amount, "kind": kind})


# ---------------------------------------------------------------- the new cards and actions

static func resolve_b(w: LTWorld, c: Dictionary, card: Dictionary, key: String) -> Dictionary:
	var d: Dictionary = card.get("data", {})
	if str(card["kind"]).begins_with("c_"):
		return LTLifeC.resolve_c(w, c, card, key)
	if str(card["kind"]).begins_with("d_"):
		return LTLifeD.resolve_d(w, c, card, key)
	match str(card["kind"]):
		"study":
			c["study_effort"] = key
			return {"ok": true, "message": {"hard": "You will study hard this year.", "balanced": "You keep a balance.", "coast": "You will take it easy."}.get(key, "Done.")}
		"activity":
			c["activity"] = key if key != "none" else ""
			if key != "none":
				w.log_sim(c, "Joined %s." % ACTIVITIES[key], false)
			return {"ok": true, "message": "This year: %s." % ACTIVITIES.get(key, "nothing after school")}
		"teen_job":
			L(w)["searching"] = key == "look"
			return {"ok": true, "message": "You look for a part time job each week." if key == "look" else "School comes first."}
		"grown":
			match key:
				"work":
					L(w)["searching"] = true
					return {"ok": true, "message": "You start looking for full time work each week."}
				"college":
					return start_college(w, c, str(c["job"].get("skill", "")) if str(c["job"].get("skill", "")) != "" else _best_skill(c))
			return {"ok": true, "message": "You take some time."}
		"asked_out":
			var o: Dictionary = w.cit(int(d.get("who", -1)))
			if key == "yes" and w.is_present(o) and int(L(w).get("dating", -1)) < 0 and int(o["spouse"]) < 0:
				L(w)["dating"] = int(o["id"])
				L(w)["dating_since"] = w.day
				LTPeople.relate_event(w, c, o, "friend", 6.0, 12.0)
				LTPeople.relate_event(w, o, c, "friend", 6.0, 12.0)
				w.log_sim(c, "Started seeing %s." % w.full_name(o), true)
				return {"ok": true, "message": "You are seeing %s." % o["first_name"]}
			if not o.is_empty():
				LTPeople.relate_event(w, o, c, "acquaintance", 0.0, -8.0)
			return {"ok": true, "message": "You said no."}
		"wedding":
			return _wed(w, c, w.cit(int(d.get("who", -1))), key == "wedding")
		"biz_trouble":
			var b: Dictionary = w.biz(int(d.get("biz", -1)))
			if b.is_empty() or str(b["status"]) != "open":
				return {"ok": true, "message": "Done."}
			match key:
				"layoff":
					return {"ok": true, "message": _lay_off_one(w, b)}
				"loan":
					return {"ok": true, "message": _biz_loan(w, c, b)}
				"close":
					LTEconomy.close_business(w, b, "%s decided to close after %d losing months" % [c["first_name"], int(b["loss_months"])])
					w.log_sim(c, "Closed %s." % b["name"], true)
					return {"ok": true, "message": "You closed %s." % b["name"]}
			return {"ok": true, "message": "You keep going."}
		"biz_hire":
			var b2: Dictionary = w.biz(int(d.get("biz", -1)))
			if key == "hire" and not b2.is_empty():
				b2["target_staff"] = int(b2["target_staff"]) + 1
				w.log_biz(b2, "%s decided to hire one more person." % c["first_name"])
				return {"ok": true, "message": "You put up a help wanted sign."}
			return {"ok": true, "message": "Not yet."}
		"help":
			var o2: Dictionary = w.cit(int(d.get("who", -1)))
			var amt: int = mini(int(d.get("amount", 0)), w.cash(c))
			if key == "no" or not w.is_present(o2) or amt <= 0:
				return {"ok": true, "message": "You stayed out of it."}
			var gift: bool = key == "give"
			w.ledger.pay(w.acct_p(c), w.acct_p(o2), amt, "family_help" if gift else "family_loans")
			if not gift:
				LTFinance.new_debt(w, "p", int(o2["id"]), "person", int(c["id"]), "family_loan", amt, 0.0, 24, "", -1, [])
			LTPeople.relate_event(w, o2, c, str(d.get("kind", "friend")), 12.0, 10.0)
			w.remember(o2, "helped", int(c["id"]), 25.0)
			w.log_sim(c, "%s %s %s to get through the month." % ["Gave" if gift else "Lent", w.full_name(o2), LTMoney.fmt(amt)], true)
			w.log_sim(o2, "%s %s from %s to get through the month." % ["Got" if gift else "Borrowed", LTMoney.fmt(amt), w.full_name(c)], true)
			return {"ok": true, "message": "You %s %s %s." % ["gave" if gift else "lent", o2["first_name"], LTMoney.fmt(amt)]}
	return {"ok": true, "message": "Done."}


static func _best_skill(c: Dictionary) -> String:
	var best: String = "management"
	var bv: float = -1.0
	for k in LTPeople.SKILL_KEYS:
		if float(c["skills"][k]) > bv:
			bv = float(c["skills"][k])
			best = k
	return best


static func act_b(w: LTWorld, c: Dictionary, a: Dictionary) -> Dictionary:
	match str(a.get("do", "")):
		"college":
			return start_college(w, c, str(a.get("skill", "")))
		"drop_out":
			return drop_out(w, c)
		"ged":
			return ged(w, c)
		"activity":
			var k: String = str(a.get("key", "none"))
			if w.age_years(c) < 12 or w.age_years(c) >= 18:
				return {"ok": false, "message": "After school activities are for 12 to 17."}
			c["activity"] = k if k != "none" and ACTIVITIES.has(k) else ""
			return {"ok": true, "message": "Now: %s." % ACTIVITIES.get(k, "nothing after school")}
		"effort":
			c["study_effort"] = str(a.get("key", "balanced"))
			return {"ok": true, "message": "Study effort: %s." % c["study_effort"]}
		"ask_out":
			return ask_out(w, c, int(a["who"]))
		"break_up":
			if int(L(w).get("dating", -1)) < 0:
				return {"ok": false, "message": "You are not seeing anyone."}
			break_up(w, c, false)
			return {"ok": true, "message": "You ended it."}
		"propose":
			return propose(w, c)
		"kids":
			var plan: String = str(a.get("plan", ""))
			if int(c["spouse"]) < 0:
				return {"ok": false, "message": "That is a decision for a married couple here."}
			L(w)["kids"] = plan
			return {"ok": true, "message": {"trying": "You are trying for a baby.", "not now": "No more children for now."}.get(plan, "You will see what happens.")}
		"divorce":
			return divorce(w, c)
		"biz_look":
			return look_at_business(w, c)
		"biz_start":
			return start_business(w, c, int(a.get("idx", -1)))
		"biz_pay":
			return set_pay(w, c, bool(a.get("up", true)))
		"biz_draw":
			var bd: Dictionary = my_business(w, c)
			if bd.is_empty() or str(bd["status"]) != "open":
				return {"ok": false, "message": "You have no open business."}
			var amt: int = int(a.get("amount", -1))
			if amt < 0:
				bd.erase("owner_pay")
				return {"ok": true, "message": "You take what is left over each week, as most owners do."}
			bd["owner_pay"] = amt
			w.log_biz(bd, "%s set their own pay at %s a month." % [w.full_name(c), LTMoney.fmt(amt)])
			return {"ok": true, "message": "You pay yourself %s a month, paid weekly while the account can cover it." % LTMoney.fmt(amt)}
		"biz_close":
			var b: Dictionary = my_business(w, c)
			if b.is_empty():
				return {"ok": false, "message": "You have no business."}
			if str(b["status"]) != "open":
				return {"ok": false, "message": "It is still being built."}
			LTEconomy.close_business(w, b, "%s decided to close it" % c["first_name"])
			w.log_sim(c, "Closed %s." % b["name"], true)
			return {"ok": true, "message": "You closed %s." % b["name"]}
		"biz_sell":
			var b3: Dictionary = my_business(w, c)
			if b3.is_empty() or str(b3["status"]) != "open":
				return {"ok": false, "message": "You have no open business to sell."}
			if LTEconomy.sell_business(w, b3, c, "wanted to move on"):
				return {"ok": true, "message": "You sold %s." % b3["name"]}
			return {"ok": false, "message": "No buyer: a business sells on three months of profit, and someone has to want it and afford it."}
		"biz_loan":
			var b4: Dictionary = my_business(w, c)
			if b4.is_empty() or str(b4["status"]) != "open":
				return {"ok": false, "message": "You have no open business."}
			return {"ok": true, "message": _biz_loan(w, c, b4)}
		"run_mayor":
			var why: String = can_file_mayor(w, c)
			if why != "":
				return {"ok": false, "message": why}
			L(w)["run_mayor"] = true
			w.log_sim(c, "Filed to run for mayor.", true)
			return {"ok": true, "message": "You filed. The race starts 60 days before the election, on %s." % LTCalendar.short(int(w.city["next_election_day"]) - 60)}
		"run_board":
			var gv: Dictionary = LTGov.g(w)
			if not bool(w.city.get("elections", false)) or int(gv.get("board_next", -1)) < w.day:
				return {"ok": false, "message": "No town board election is scheduled."}
			if w.age_years(c) < 21:
				return {"ok": false, "message": "You have to be 21 to serve on the board."}
			L(w)["run_board"] = true
			w.log_sim(c, "Filed to run for the town board.", true)
			return {"ok": true, "message": "You are on the ballot for the town board on %s." % LTCalendar.short(int(gv["board_next"]))}
		"knock":
			return knock_doors(w, c)
		"ad":
			return campaign_ad(w, c)
		"petition":
			return start_petition(w, c, str(a.get("what", "")))
		"sign":
			return sign_petition(w, c, int(a.get("id", -1)))
		"charity":
			return start_charity(w, c, str(a.get("cause", "")), str(a.get("name", "")))
		"donate":
			return donate(w, c, int(a.get("fid", -1)), int(a.get("amount", 0)))
		"volunteer":
			return volunteer(w, c, str(a.get("what", "")))
	return LTLifeC.act_c(w, c, a)


# ---------------------------------------------------------------- a life of the player's making

## Stat points a young child's player spends: the town's average is 50 a trait.
const TRAIT_POINTS: int = 400
const TRAIT_MIN: int = 10
const TRAIT_MAX: int = 90

const TRAIT_LABELS: Dictionary = {
	"ambition": "Ambition", "risk": "Taste for risk", "discipline": "Discipline", "honesty": "Honesty",
	"sociability": "Sociability", "intelligence": "Intelligence", "greed": "Greed", "kindness": "Kindness",
}


## A spread of stat points is fair when it spends no more than the allotment
## and keeps every trait in range.
static func points_ok(traits: Dictionary) -> String:
	var total: int = 0
	for k in LTPeople.TRAIT_KEYS:
		if not traits.has(k):
			return "Every trait needs a value."
		var v: int = int(traits[k])
		if v < TRAIT_MIN or v > TRAIT_MAX:
			return "Each trait goes from %d to %d." % [TRAIT_MIN, TRAIT_MAX]
		total += v
	if total > TRAIT_POINTS:
		return "That spends %d points; you have %d." % [total, TRAIT_POINTS]
	return ""


## Families a child of this age could belong to: a home in town and a parent
## who was 18 to 44 when the child was born.
static func child_families(w: LTWorld, age: int, n: int = 8) -> Array:
	if age <= 0:
		return baby_families(w, n)
	var out: Array = []
	var seen: Dictionary = {}
	for p in w.citizens:
		if out.size() >= n:
			break
		if not w.is_present(p) or LTJustice.in_jail(w, p) or seen.has(int(p["household"])):
			continue
		var at_birth: int = w.age_years(p) - age
		if at_birth < 18 or at_birth > 44:
			continue
		var h: Dictionary = w.hh(int(p["household"]))
		if int(h["lot"]) < 0 or not w.is_present(p) or w.household_adults(h).size() > 3:
			continue
		seen[int(p["household"])] = true
		out.append(p)
	return out


## The player's own child Sim: born now, or a child of the chosen age who has
## grown up with this family.
static func grow_into(w: LTWorld, parent_id: int, first: String, sex: String, age: int, traits: Dictionary) -> Dictionary:
	age = clampi(age, 0, 17)
	if not traits.is_empty():
		var why: String = points_ok(traits)
		if why != "":
			return {"ok": false, "message": why}
		if age >= 10:
			return {"ok": false, "message": "By 10 a child's nature is set; it rolls from the family."}
	var p: Dictionary = w.cit(parent_id)
	if not child_families(w, age, 100000).has(p):
		return {"ok": false, "message": "Pick a family in town with a parent of the right age."}
	var kid: Dictionary = {}
	if age == 0:
		var r: Dictionary = born(w, parent_id, first, sex)
		if not bool(r["ok"]):
			return r
		kid = me(w)
	else:
		var sp: Dictionary = w.cit(int(p["spouse"]))
		if not w.is_present(sp) or int(sp["household"]) != int(p["household"]):
			sp = {}
		var mom: Dictionary = p if str(p["sex"]) == "F" or sp.is_empty() else sp
		var dad: Dictionary = sp if mom == p else p
		var last: String = str(dad["last_name"]) if not dad.is_empty() else str(mom["last_name"])
		kid = LTPeople.make_child(w, int(p["household"]), last, age, mom, dad)
		if sex == "F" or sex == "M":
			kid["sex"] = sex
		if first.strip_edges() != "":
			kid["first_name"] = first.strip_edges()
		LTPeople._seed_finances(w, kid)
		if LTCivic.has_service(w, "school") and str(kid["student"]) == "outside school":
			kid["student"] = "town school"
		kid["moved_in"] = 0
		w.log_sim(kid, "Grew up in %s with %s." % [w.city["name"], w.full_name(mom) + (" and " + w.full_name(dad) if not dad.is_empty() and dad != mom else "")], true)
		start(w, kid, true)
	if not traits.is_empty():
		for k in LTPeople.TRAIT_KEYS:
			kid["traits"][k] = int(traits[k])
		# you chose them, so you know them
		L(w)["seen_all"] = true
	return {"ok": true, "message": "You are %s, %d, in %s." % [w.full_name(kid), age, w.city["name"]]}
