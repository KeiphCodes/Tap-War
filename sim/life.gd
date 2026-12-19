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


## The household the player decides for.
static func in_house(w: LTWorld, h: Dictionary) -> bool:
	if not is_on(w):
		return false
	var c: Dictionary = me(w)
	return not c.is_empty() and int(c["household"]) == int(h["id"])


# ---------------------------------------------------------------- starting a life

## Good people to offer when the player picks a Sim: a spread of ages and lives.
static func candidates(w: LTWorld, n: int = 10) -> Array:
	var pool: Array = []
	for c in w.citizens:
		if w.is_present(c) and w.age_years(c) >= 18 and not LTJustice.in_jail(w, c):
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


static func start(w: LTWorld, c: Dictionary) -> Dictionary:
	if not w.is_present(c) or w.age_years(c) < 18:
		return {"ok": false, "message": "Pick an adult who lives in town."}
	var lives: Array = []
	if w.mode.has("life"):
		lives = w.mode["life"].get("lives", [])
	w.mode["life"] = {"cid": int(c["id"]), "since": w.day, "cards": [], "next_card": 0, "goals": [], "searching": str(c["job"]["kind"]) == "none" and not bool(c["retired"]),
		"applied": {}, "last_raise_ask": -9999, "last_short_card": -9999, "retire_asked": -9999, "lives": lives, "ended": false, "listing": -1}
	w.mode["life"]["lives"].append({"cid": int(c["id"]), "from": w.day, "to": -1})
	if not w.watch_list.has(int(c["id"])):
		w.watch_list.append(int(c["id"]))
	w.log_sim(c, "You are living this life now.", true)
	return {"ok": true, "message": "You are %s now." % w.full_name(c)}


## Someone new moves to town: one adult with the savings and credit history a
## person of that age usually has, renting whatever is free.
static func newcomer(w: LTWorld, first: String, last: String, sex: String, age: int) -> Dictionary:
	var hid: int = w.households.size()
	var h: Dictionary = {"id": hid, "members": [], "lot": -1, "unit": -1, "tenure": "none", "rent": 0, "rent_late": 0, "mortgage": -1, "pantry": 7.0, "car": true, "moved_in": w.day, "last_grocery": "", "shop_habit": -1, "evicted_day": -1}
	w.households.append(h)
	var c: Dictionary = LTPeople.make_adult(w, hid, last if last != "" else "Carter", sex, clampi(age, 18, 80))
	if first != "":
		c["first_name"] = first
	LTPeople._seed_finances(w, c)
	if w.age_years(c) >= 65:
		c["retired"] = true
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

static func add_card(w: LTWorld, kind: String, title: String, text: String, options: Array) -> void:
	var lf: Dictionary = L(w)
	for k in lf["cards"]:
		if str(k["kind"]) == kind:
			return
	var card: Dictionary = {"id": int(lf["next_card"]), "kind": kind, "title": title, "text": text, "options": options, "day": w.day}
	lf["next_card"] = int(lf["next_card"]) + 1
	lf["cards"].append(card)
	w.chronicle_add("Decision for you: %s" % title, "life", false, [cid(w)])


## Weekly, in place of the AI's own weekly decision for this Sim.
static func weekly(w: LTWorld, c: Dictionary) -> void:
	var lf: Dictionary = L(w)
	var kind: String = str(c["job"]["kind"])
	if kind == "none" and bool(lf["searching"]) and not bool(c["retired"]):
		LTPeople._job_search(w, c)
		if str(c["job"]["kind"]) != "none":
			lf["searching"] = false
	# a month that runs short before payday
	var h: Dictionary = w.hh(int(c["household"]))
	if w.cash(c) < LTPeople.monthly_bills(w, h) / 3 and float(c["needs"]["money_security"]) < 35.0 and w.day - int(lf["last_short_card"]) > 45:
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
			if w.is_present(h) and int(h["id"]) != cid(w):
				for x in lf["lives"]:
					if int(x["cid"]) == cid(w) and int(x["to"]) < 0:
						x["to"] = w.day
				start(w, h)
			msg = "You go on as %s." % w.full_name(h)
	return {"ok": true, "message": msg}


# ---------------------------------------------------------------- what the player does

## All life actions come through here from the world's action list.
static func act(w: LTWorld, a: Dictionary) -> Dictionary:
	if not is_on(w):
		if str(a.get("do", "")) == "pick" or str(a.get("do", "")) == "newcomer":
			pass
		else:
			return {"ok": false, "message": "You are not living as a Sim."}
	var c: Dictionary = me(w)
	match str(a.get("do", "")):
		"pick":
			return start(w, w.cit(int(a["cid"])))
		"newcomer":
			var nc: Dictionary = newcomer(w, str(a.get("first", "")), str(a.get("last", "")), str(a.get("sex", "F")), int(a.get("age", 30)))
			return start(w, nc)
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
	return {"ok": false, "message": "Unknown life action."}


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
			return [["business", "city", "owner"].has(str(c["job"]["kind"])), str(c["job"]["kind"])]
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
