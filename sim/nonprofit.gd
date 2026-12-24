class_name LTNonprofit
## A nonprofit organization the player founds and runs as its paid executive
## director: a mission of their own, a board, an office or a warehouse, paid
## staff, programs in town and across the county, and money from donors, events
## and grants. It works like a business with one difference the law cares about:
## nothing is left over for an owner. Whatever comes in goes to the mission, to
## reasonable pay for the people doing the work, and to the bills.
##
## How it works, as with a real regional charity (a food bank, a housing
## program, a free clinic fund):
## - Founding: articles with the State of Northland ($30) and the full IRS Form
##   1023 ($600), since a staffed charity expects more than $50,000 a year.
## - Pay: the board sets the director's salary. The IRS allows "reasonable
##   compensation", what similar charities of similar size pay; more than that
##   is an excess benefit, so the board will not approve it. Small charity
##   directors earn about $45,000 to $75,000.
## - Staff: program coordinators, case managers, drivers, a development
##   director who raises money, a bookkeeper. Payroll taxes and workers comp
##   add about 9% to wages.
## - Space: work from home at first, rent an office, or a warehouse, which a
##   food program needs to take in bulk and rescued food (a food bank turns
##   one dollar into several dollars of groceries).
## - Money in: neighbors, a regional donor list that grows with the work,
##   a year end appeal, events, and grants (state contracts, FEMA's Emergency
##   Food and Shelter Program, HUD's Continuum of Care, private foundations).
## - The public record: the yearly Form 990 shows revenue, what share went to
##   programs, and the director's pay. Donors and grant makers read it.

const STATE_FEE: int = 3000
const IRS_FEE: int = 60000
const PAYROLL_LOAD: float = 0.09      # employer FICA 7.65% plus workers comp
const INSURANCE: int = 25000          # general liability and directors and officers, a month once staffed
const ADMIN_SPLIT: Dictionary = {"program": 0.55, "admin": 0.3, "fund": 0.15}

const SPACES: Dictionary = {
	"home": {"label": "Work from home", "rent": 0, "staff": 2, "text": "Free. Room for you and two staff at most."},
	"office": {"label": "Rent an office", "rent": 75000, "staff": 6, "text": "$750 a month. Room for six staff."},
	"warehouse": {"label": "Rent a warehouse", "rent": 220000, "staff": 20, "text": "$2,200 a month. Dock, cooler and shelving: a food program stretches each dollar about two and a half times."},
}

## Roles a small charity hires for. Pay is a day of 8 hours, in cents.
const ROLES: Dictionary = {
	"program": {"title": "program coordinator", "skill": "management", "wage": 15200, "kind": "program", "text": "Runs the program day to day. Each one lets the charity deliver about $8,000 more a month."},
	"case": {"title": "case manager", "skill": "medicine", "wage": 16000, "kind": "program", "text": "Works with families one by one. Each one lets the charity deliver about $8,000 more a month."},
	"driver": {"title": "driver and warehouse worker", "skill": "logistics", "wage": 13600, "kind": "program", "text": "Moves food and supplies. Each one lets the charity deliver about $5,000 more a month."},
	"development": {"title": "development director", "skill": "finance", "wage": 20000, "kind": "fund", "text": "Raises money: donors, the year end appeal, grant writing. Pays for itself in a year or two, if good."},
	"bookkeeper": {"title": "bookkeeper", "skill": "finance", "wage": 14400, "kind": "admin", "text": "Keeps the books and files on time. Grant makers like a clean audit."},
}
const DELIVERY: Dictionary = {"program": 800000, "case": 800000, "driver": 500000}

## Grants a charity like this can apply for. Amounts are a year.
const GRANTS: Dictionary = {
	"ncf": {"label": "Northland Community Foundation", "causes": [], "min": 200000, "max": 1000000, "months": 1, "chance": 0.35, "needs_staff": 0, "needs_years": 0, "text": "Small grants for local charities. Once a year."},
	"efsp": {"label": "Emergency Food and Shelter Program (FEMA, through the county board)", "causes": ["food", "homeless"], "min": 500000, "max": 2500000, "months": 12, "reimburse": true, "chance": 0.45, "needs_staff": 1, "needs_years": 1, "text": "Federal money for meals, shelter and one month's rent. Needs a year of operating."},
	"state": {"label": "Northland Department of Human Services contract", "causes": ["food", "homeless", "medical"], "min": 3000000, "max": 12000000, "months": 12, "reimburse": true, "chance": 0.3, "needs_staff": 2, "needs_years": 1, "text": "A state contract to serve the county. Needs two staff, clean filings, and most of the money going to programs."},
	"coc": {"label": "HUD Continuum of Care (through the county)", "causes": ["homeless"], "min": 4000000, "max": 15000000, "months": 12, "reimburse": true, "chance": 0.3, "needs_staff": 2, "needs_years": 2, "text": "Federal housing money for rapid rehousing. Needs a case manager and two years of record."},
	"disaster": {"label": "Northland disaster recovery fund", "causes": ["disaster"], "min": 1000000, "max": 5000000, "months": 1, "chance": 0.4, "needs_staff": 0, "needs_years": 0, "text": "State money after a declared storm."},
	"family": {"label": "A family foundation in the state", "causes": [], "min": 1000000, "max": 5000000, "months": 12, "chance": 0.2, "needs_staff": 1, "needs_years": 1, "text": "Competitive. A development director and a good record help a lot."},
}


static func is_org(f: Dictionary) -> bool:
	return bool(f.get("org", false))


static func acct(f: Dictionary) -> String:
	return LTFoundations.acct(f)


# ---------------------------------------------------------------- founding

static func found_org(w: LTWorld, c: Dictionary, cause: String, fname: String, mission: String) -> Dictionary:
	if w.age_years(c) < 18:
		return {"ok": false, "message": "A charity needs an adult to sign its papers."}
	if not LTLifeC.my_fund(w, c).is_empty():
		return {"ok": false, "message": "You already run a charity."}
	if not LTFoundations.CAUSES.has(cause):
		return {"ok": false, "message": "Pick what the work will be."}
	if mission.strip_edges().length() < 8:
		return {"ok": false, "message": "Write the mission in a sentence: what need you see, and what you will do about it."}
	if fname.strip_edges().length() < 3:
		return {"ok": false, "message": "Give it a name."}
	if w.cash(c) < STATE_FEE + IRS_FEE + LTMoney.dollars(200.0):
		return {"ok": false, "message": "The state and IRS filings cost %s and you have %s." % [LTMoney.fmt(STATE_FEE + IRS_FEE), LTMoney.fmt(w.cash(c))]}
	var f: Dictionary = LTFoundations.found(w, c, cause, fname.strip_edges().substr(0, 40))
	# found() charged the volunteer fund's fees; a staffed charity files the full 1023
	var extra: int = IRS_FEE - (LTFoundations.IRS_FULL_FEE if str(f["irs_form"]) == "1023" else LTFoundations.IRS_EZ_FEE)
	if extra > 0:
		w.ledger.pay(w.acct_p(c), "outside", extra, "charity_fees")
	f["irs_form"] = "1023"
	_make_org(w, f, mission)
	w.log_sim(c, "Founded %s as a nonprofit organization. Mission: %s" % [f["name"], f["mission"]], true)
	return {"ok": true, "message": "You founded %s. Next: ask the board to set your pay, find a space, and hire when the money is there." % f["name"]}


## The fields a staffed nonprofit keeps, on a fund new or old.
static func _make_org(w: LTWorld, f: Dictionary, mission: String) -> void:
	f["org"] = true
	f["mission"] = mission.strip_edges().substr(0, 160)
	f["space"] = "home"
	f["staff"] = []           # [{cid, role, wage, since}]
	f["openings"] = []        # [{role, wage, posted}]
	f["ceo_salary"] = 0       # a year, cents, as the board approved it
	f["ceo_pay_day"] = -1
	f["county_budget"] = 0
	f["reputation"] = 0.35
	f["region_donors"] = 0
	f["grants"] = {}          # key -> {applied, due, award, months_left, monthly, last}
	f["yr"] = _new_year()
	f["yr"]["start"] = w.day
	f["last_yr"] = {}
	f["served"] = int(f.get("served", 0))
	f["meals"] = int(f.get("meals", 0))
	_flog(w, f, "Mission: %s" % f["mission"])


static func _new_year() -> Dictionary:
	return {"gifts": 0, "region": 0, "grants": 0, "events": 0, "program": 0, "admin": 0, "fund": 0, "ceo": 0, "wages": 0, "start": 0}


static func _flog(w: LTWorld, f: Dictionary, text: String) -> void:
	LTFoundations._log(w, f, text)


static func _spend(w: LTWorld, f: Dictionary, to: String, amount: int, cat: String, bucket: String) -> int:
	if amount <= 0:
		return 0
	var paid: int = w.ledger.pay(acct(f), to, amount, cat)
	f["yr"][bucket] = int(f["yr"][bucket]) + paid
	f["month_out"] = int(f.get("month_out", 0)) + paid
	if bucket == "program":
		f["prog_month"] = int(f.get("prog_month", 0)) + paid
	return paid


## Money that came in this year, and the last twelve months, for the board's pay rule.
static func revenue_12m(f: Dictionary) -> int:
	var y: Dictionary = f["yr"]
	var now: int = int(y["gifts"]) + int(y["region"]) + int(y["grants"]) + int(y["events"])
	var ly: Dictionary = f.get("last_yr", {})
	if ly.is_empty():
		return now
	var last: int = int(ly["gifts"]) + int(ly["region"]) + int(ly["grants"]) + int(ly["events"])
	return maxi(now, last)


static func expenses(y: Dictionary) -> int:
	return int(y["program"]) + int(y["admin"]) + int(y["fund"])


## Share of spending that went to the mission itself. Donors look for 65% or more.
static func program_ratio(y: Dictionary) -> float:
	var e: int = expenses(y)
	return 1.0 if e <= 0 else float(y["program"]) / float(e)


# ---------------------------------------------------------------- the director's pay

## What the board will approve: what similar charities of this size pay. Higher
## is an excess benefit under IRS rules, and the board's members are on the hook.
static func pay_ceiling(w: LTWorld, f: Dictionary) -> int:
	var rev: int = revenue_12m(f)
	var cap: int = LTMoney.dollars(32000.0) + int(float(rev) * 0.15)
	cap = mini(cap, LTMoney.dollars(165000.0))
	# a young charity with little coming in cannot promise much
	cap = mini(cap, maxi(LTMoney.dollars(32000.0), int(float(rev) * 0.6)))
	return cap


static func set_my_pay(w: LTWorld, c: Dictionary, f: Dictionary, salary: int) -> Dictionary:
	salary = clampi(salary, 0, LTMoney.dollars(250000.0))
	var cap: int = pay_ceiling(w, f)
	if salary > cap:
		_flog(w, f, "The board turned down a director's salary of %s. Similar charities this size pay up to about %s." % [LTMoney.fmt(salary), LTMoney.fmt(cap)])
		return {"ok": false, "message": "The board said no. With %s coming in a year, similar charities pay their director up to about %s; more would be an excess benefit the IRS can tax and the board members answer for." % [LTMoney.fmt(revenue_12m(f)), LTMoney.fmt(cap)]}
	if salary > int(f["ceo_salary"]) and int(f["ceo_salary"]) > 0 and w.day - int(f["ceo_pay_day"]) < 330:
		return {"ok": false, "message": "The board reviews pay once a year. Ask again after %s." % LTCalendar.short(int(f["ceo_pay_day"]) + 330)}
	var month_bill: int = int(float(salary) / 12.0 * (1.0 + PAYROLL_LOAD)) + _staff_month(f)
	if salary > 0 and w.ledger.bal(acct(f)) < month_bill * 2:
		return {"ok": false, "message": "The board wants two months of payroll in the bank before it adds a salary: about %s. The charity has %s." % [LTMoney.fmt(month_bill * 2), LTMoney.fmt(w.ledger.bal(acct(f)))]}
	# the director leaves the room; the others vote, with what similar charities pay in front of them
	if salary > 0:
		var v: Dictionary = LTBoard.vote_pay(w, f, c, salary)
		if not bool(v["passed"]):
			return {"ok": false, "message": "The board voted %d to %d against a salary of %s. %s" % [int(v["yes"]), int(v["no"]), LTMoney.fmt(salary), v["why"]]}
	f["ceo_salary"] = salary
	f["ceo_pay_day"] = w.day
	if salary <= 0:
		_flog(w, f, "%s serves as director without pay." % w.full_name(c))
		if str(c["job"]["kind"]) == "nonprofit" and int(c["job"]["employer"]) == int(f["id"]):
			LTPeople.clear_job(w, c)
		return {"ok": true, "message": "You will run it as a volunteer."}
	_flog(w, f, "The board set the executive director's salary at %s a year." % LTMoney.fmt(salary))
	if str(c["job"]["kind"]) == "nonprofit" and int(c["job"]["employer"]) == int(f["id"]):
		c["job"]["daily_wage"] = salary / 260
		return {"ok": true, "message": "The board approved %s a year." % LTMoney.fmt(salary)}
	return {"ok": true, "message": "The board approved %s a year. Take the job full time to start drawing it." % LTMoney.fmt(salary)}


static func take_job(w: LTWorld, c: Dictionary, f: Dictionary) -> Dictionary:
	if int(f["ceo_salary"]) <= 0:
		return {"ok": false, "message": "The board has not set a salary yet."}
	if str(c["job"]["kind"]) == "nonprofit" and int(c["job"]["employer"]) == int(f["id"]):
		return {"ok": false, "message": "You already work there full time."}
	if not c["owns"].is_empty() or str(c["job"]["kind"]) == "owner":
		return {"ok": false, "message": "Running a business and a charity full time is two jobs. Sell or close the business first, or run the charity unpaid."}
	if str(c["job"]["kind"]) != "none":
		LTEconomy.leave_job(w, c, "to run %s full time" % f["name"])
	LTPeople.set_job(w, c, "nonprofit", int(f["id"]), "executive director", int(f["ceo_salary"]) / 260, "management")
	f["director"] = int(c["id"])
	if int(f["treasurer"]) == int(c["id"]):
		LTBoard.elect_officers(w, f, true)
	c["retired"] = false
	_flog(w, f, "%s became the full time executive director." % w.full_name(c))
	w.log_sim(c, "Became the full time executive director of %s at %s a year." % [f["name"], LTMoney.fmt(int(f["ceo_salary"]))], true)
	return {"ok": true, "message": "You are the executive director of %s now, at %s a year." % [f["name"], LTMoney.fmt(int(f["ceo_salary"]))]}


# ---------------------------------------------------------------- staff

static func _staff_month(f: Dictionary) -> int:
	var t: int = 0
	for s in f.get("staff", []):
		t += int(float(int(s["wage"])) * 21.7 * (1.0 + PAYROLL_LOAD))
	return t


static func staff_room(f: Dictionary) -> int:
	return int(SPACES[str(f["space"])]["staff"])


static func post_job(w: LTWorld, f: Dictionary, role: String, wage: int) -> Dictionary:
	if not ROLES.has(role):
		return {"ok": false, "message": "Pick a role."}
	if f["staff"].size() + f["openings"].size() >= staff_room(f):
		return {"ok": false, "message": "%s has room for %d staff. Rent a bigger space first." % [SPACES[str(f["space"])]["label"], staff_room(f)]}
	var minw: int = LTCivic.min_daily_wage(w)
	wage = maxi(wage, minw)
	if wage > int(ROLES[role]["wage"]) * 2:
		return {"ok": false, "message": "That is twice what the job pays around here. The board would not approve it."}
	f["openings"].append({"role": role, "wage": wage, "posted": w.day})
	_flog(w, f, "Posted an opening for a %s at $%.2f an hour." % [ROLES[role]["title"], float(wage) / 800.0])
	return {"ok": true, "message": "Posted: %s at $%.2f an hour. It runs in the paper's Help Wanted; pick from who applies." % [ROLES[role]["title"], float(wage) / 800.0]}


## Who would apply for an opening: adults in town with the skill, out of work or paid less.
static func applicants(w: LTWorld, f: Dictionary, idx: int) -> Array:
	var out: Array = []
	if idx < 0 or idx >= f["openings"].size():
		return out
	var op: Dictionary = f["openings"][idx]
	var role: Dictionary = ROLES[str(op["role"])]
	for c in w.citizens:
		if not w.is_present(c) or w.age_years(c) < 18 or bool(c["retired"]) or LTLife.plays(w, c) or LTJustice.in_jail(w, c):
			continue
		var kind: String = str(c["job"]["kind"])
		if kind == "owner" or kind == "nonprofit":
			continue
		if kind != "none" and int(c["job"]["daily_wage"]) >= int(op["wage"]):
			continue
		var sk: float = float(c["skills"].get(str(role["skill"]), 0.0))
		out.append({"cid": int(c["id"]), "skill": sk, "now": kind, "score": sk + (12.0 if kind == "none" else 0.0) - float(LTJustice.record_count(c)) * 15.0})
	out.sort_custom(func(a, b): return float(a["score"]) > float(b["score"]))
	return out.slice(0, 6)


static func hire(w: LTWorld, c: Dictionary, f: Dictionary, idx: int, cid: int) -> Dictionary:
	if idx < 0 or idx >= f["openings"].size():
		return {"ok": false, "message": "That opening is gone."}
	var op: Dictionary = f["openings"][idx]
	var s: Dictionary = w.cit(cid)
	var ok_app: bool = false
	for ap in applicants(w, f, idx):
		if int(ap["cid"]) == cid:
			ok_app = true
	if not ok_app:
		return {"ok": false, "message": "They are not looking for this job now."}
	var role: Dictionary = ROLES[str(op["role"])]
	var yes: float = 0.92
	if str(s["job"]["kind"]) != "none":
		var gain: float = float(int(op["wage"]) - int(s["job"]["daily_wage"])) / float(maxi(1, int(s["job"]["daily_wage"])))
		yes = clampf(0.35 + gain * 3.0 + float(s["traits"]["kindness"]) / 300.0, 0.1, 0.9)
	if w.rng.randf() >= yes:
		w.log_sim(c, "Offered %s the %s job at %s. They said no." % [w.full_name(s), role["title"], f["name"]], false)
		return {"ok": false, "message": "%s said no: they will stay where they are for now." % s["first_name"]}
	if str(s["job"]["kind"]) != "none":
		LTEconomy.leave_job(w, s, "took a job at %s" % f["name"])
	LTPeople.set_job(w, s, "nonprofit", int(f["id"]), str(role["title"]), int(op["wage"]), str(role["skill"]))
	f["staff"].append({"cid": cid, "role": str(op["role"]), "wage": int(op["wage"]), "since": w.day})
	f["openings"].remove_at(idx)
	_flog(w, f, "Hired %s as %s." % [w.full_name(s), role["title"]])
	w.log_sim(s, "Hired by %s as %s at $%.2f an hour." % [f["name"], role["title"], float(int(op["wage"])) / 800.0], true)
	LTPeople.relate_event(w, s, c, "employer", 8.0, 6.0)
	return {"ok": true, "message": "%s starts Monday as %s." % [s["first_name"], role["title"]]}


static func lay_off(w: LTWorld, f: Dictionary, cid: int, why: String) -> Dictionary:
	for i in f["staff"].size():
		if int(f["staff"][i]["cid"]) == cid:
			var s: Dictionary = w.cit(cid)
			f["staff"].remove_at(i)
			if str(s["job"]["kind"]) == "nonprofit" and int(s["job"]["employer"]) == int(f["id"]):
				LTPeople.clear_job(w, s)
			w.counters["layoffs"] = int(w.counters["layoffs"]) + 1
			w.log_sim(s, "Laid off from %s. Reason given: %s." % [f["name"], why], true)
			_flog(w, f, "Laid off %s. Reason: %s." % [w.full_name(s), why])
			var me: Dictionary = w.cit(LTBoard.director_id(f))
			if not me.is_empty():
				LTPeople.relate_event(w, s, me, "employer", -15.0, -10.0)
			return {"ok": true, "message": "%s is laid off." % s["first_name"]}
	return {"ok": false, "message": "They do not work there."}


## Called when a staff member quits or leaves town on their own.
static func staff_left(w: LTWorld, c: Dictionary) -> void:
	var f: Dictionary = LTFoundations.get_f(w, int(c["job"]["employer"]))
	if f.is_empty() or not is_org(f):
		return
	for i in f["staff"].size():
		if int(f["staff"][i]["cid"]) == int(c["id"]):
			f["staff"].remove_at(i)
			_flog(w, f, "%s left the staff." % w.full_name(c))
			return


# ---------------------------------------------------------------- weekly payroll

static func payday(w: LTWorld) -> void:
	for f in LTFoundations.list(w):
		if not is_org(f) or not LTFoundations.is_active(f):
			continue
		var fid: int = int(f["id"])
		for s in f["staff"].duplicate():
			var p: Dictionary = w.cit(int(s["cid"]))
			if not w.is_present(p) or str(p["job"]["kind"]) != "nonprofit" or int(p["job"]["employer"]) != fid:
				f["staff"].erase(s)
				continue
			_pay(w, f, p, int(s["wage"]) * 5, str(ROLES[str(s["role"])]["kind"]))
		var me: Dictionary = w.cit(LTBoard.director_id(f))
		if w.is_present(me) and str(me["job"]["kind"]) == "nonprofit" and int(me["job"]["employer"]) == fid:
			var week: int = int(f["ceo_salary"]) / 52
			var got: int = 0
			for k in ADMIN_SPLIT:
				got += _pay(w, f, me, int(float(week) * float(ADMIN_SPLIT[k])), str(k))
			f["yr"]["ceo"] = int(f["yr"]["ceo"]) + got


static func _pay(w: LTWorld, f: Dictionary, p: Dictionary, due: int, bucket: String) -> int:
	var load: int = int(float(due) * PAYROLL_LOAD)
	var paid: int = _spend(w, f, w.acct_p(p), due, "charity_wages", bucket)
	_spend(w, f, "outside", mini(load, w.ledger.bal(acct(f))), "payroll_tax", bucket)
	f["yr"]["wages"] = int(f["yr"]["wages"]) + paid
	w.ledger.pay(w.acct_p(p), "city", int(float(paid) * LTCivic.income_tax_rate(w)), "income_tax")
	if paid < due:
		w.log_sim(p, "Paycheck from %s came up short: %s of %s." % [f["name"], LTMoney.fmt(paid), LTMoney.fmt(due)], true)
		f["short_pay"] = int(f.get("short_pay", 0)) + 1
		if not LTLife.plays(w, p) and (float(p["traits"]["discipline"]) < 70.0 or int(f["short_pay"]) > 2):
			LTEconomy.leave_job(w, p, "the paychecks stopped coming in full")
	return paid


# ---------------------------------------------------------------- the monthly round

static func monthly(w: LTWorld, f: Dictionary) -> void:
	var played: bool = LTFoundations.played(w, f) and LTBoard.director_id(f) == LTLife.cid(w)
	LTBoard.succession(w, f)
	if not played:
		sim_run(w, f)
	# rent and insurance
	var rent: int = int(SPACES[str(f["space"])]["rent"])
	if rent > 0:
		var to_prog: int = int(float(rent) * (0.7 if str(f["space"]) == "warehouse" else 0.4))
		_spend(w, f, "outside", to_prog, "charity_rent", "program")
		_spend(w, f, "outside", rent - to_prog, "charity_rent", "admin")
	if not f["staff"].is_empty() or int(f["ceo_salary"]) > 0:
		_spend(w, f, "outside", INSURANCE, "charity_costs", "admin")
	_benefits(w, f)
	_region_giving(w, f)
	_volunteer_upkeep(w, f)
	if str(f["cause"]) == "food":
		_food_ops(w, f)
	else:
		_county_program(w, f)
	# government grants pay back what was spent on the program this month
	_grant_payments(w, f)
	_staff_upkeep(w, f, played)
	_board_meeting(w, f, played)
	f["prog_month"] = 0
	f["last_month_out"] = int(f.get("month_out", 0))
	f["month_out"] = 0
	# openings nobody filled go stale
	for op in f["openings"].duplicate():
		if w.day - int(op["posted"]) > 120:
			f["openings"].erase(op)
	# a charity whose director is gone: the board keeps what it can afford
	if not played and not f["staff"].is_empty() and w.ledger.bal(acct(f)) < _staff_month(f):
		var last: Dictionary = f["staff"][-1]
		lay_off(w, f, int(last["cid"]), "the money ran short")
	# reputation: the work done, the share to programs, the filings
	var y: Dictionary = f["yr"]
	var rep: float = float(f["reputation"])
	var target: float = 0.3 + clampf(float(f["served"]) / 400.0, 0.0, 0.3) + (0.2 if program_ratio(y) >= 0.75 else (0.0 if program_ratio(y) >= 0.6 else -0.2)) + (0.1 if int(f["filings_missed"]) == 0 else -0.2)
	if w.day < int(f["scandal_until"]):
		target -= 0.4
	f["reputation"] = clampf(rep + (target - rep) * 0.15, 0.05, 1.0)
	if LTCalendar.month_index(w.day) == 0 and w.day - int(y.get("start", 0)) > 300:
		_year_end(w, f)


## Donors across the county: they find the charity through the work it does and
## the person who asks them. A development director grows the list.
static func _region_giving(w: LTWorld, f: Dictionary) -> void:
	var dev: float = 0.0
	for s in f["staff"]:
		if str(s["role"]) == "development":
			var p: Dictionary = w.cit(int(s["cid"]))
			dev += 0.5 + float(p["skills"].get("finance", 30.0)) / 100.0
	var me: Dictionary = w.cit(LTBoard.director_id(f))
	var ask: float = 0.4 + float(me.get("traits", {}).get("sociability", 50)) / 200.0 if w.is_present(me) else 0.2
	var month: int = LTCalendar.month_index(w.day)
	var season: float = 2.5 if month == 11 else (1.4 if month == 10 else 1.0)
	# churches, civic clubs and families across the county (about 12,000 people)
	# find a charity through its work and the people who ask for it; some drop off
	var grow: float = (ask * 6.0 + dev * 30.0 + float(f["served"]) / 12.0) * (0.4 + float(f["reputation"]))
	f["region_donors"] = mini(1500, int(float(f["region_donors"]) * 0.985) + int(round(grow)))
	var donors: int = int(f["region_donors"])
	# a typical donor gives $120 to $250 a year, a third of it at year end
	var amt: int = int(float(donors) * w.rng.randf_range(0.7, 1.1) * LTMoney.dollars(13.0) * season * (0.5 + float(f["reputation"])) * (0.6 if str(f["status"]) != "exempt" else 1.0))
	if amt <= 0:
		return
	var got: int = _take(w, f, amt, "region")
	if got > 0:
		_flog(w, f, "Gifts from donors around the county: %s from a list of %d." % [LTMoney.fmt(got), donors])


static func _grant_payments(w: LTWorld, f: Dictionary) -> void:
	for k in f["grants"]:
		var g: Dictionary = f["grants"][k]
		if int(g.get("due", -1)) >= 0 and w.day >= int(g["due"]):
			_decide_grant(w, f, str(k), g)
		if int(g.get("months_left", 0)) > 0:
			g["months_left"] = int(g["months_left"]) - 1
			if bool(GRANTS[str(k)].get("reimburse", false)):
				# cost reimbursement: the agency pays back program costs already spent, up to the award
				var claim: int = mini(int(g.get("left", 0)), int(f.get("prog_month", 0)))
				var got: int = _take(w, f, claim, "grants")
				g["left"] = int(g.get("left", 0)) - got
				f["prog_month"] = int(f.get("prog_month", 0)) - got
				if got > 0:
					_flog(w, f, "Claimed %s from %s for program costs spent this month." % [LTMoney.fmt(got), GRANTS[str(k)]["label"]])
				if int(g["months_left"]) == 0 and int(g["left"]) > 0:
					_flog(w, f, "The %s grant year ended with %s unspent; it went back to the agency." % [GRANTS[str(k)]["label"], LTMoney.fmt(int(g["left"]))])
					g["left"] = 0
			else:
				_take(w, f, int(g["monthly"]), "grants")


static func _decide_grant(w: LTWorld, f: Dictionary, key: String, g: Dictionary) -> void:
	g["due"] = -1
	var gr: Dictionary = GRANTS[key]
	var chance: float = float(gr["chance"])
	var staff: int = f["staff"].size()
	var dev: bool = false
	for s in f["staff"]:
		if str(s["role"]) == "development":
			dev = true
	chance += 0.15 if dev else 0.0
	chance += (float(f["reputation"]) - 0.5) * 0.5
	chance += 0.1 if program_ratio(f.get("last_yr", {}) if not f.get("last_yr", {}).is_empty() else f["yr"]) >= 0.75 else -0.1
	chance -= 0.3 if int(f["filings_missed"]) > 0 else 0.0
	if w.day < int(f["scandal_until"]):
		chance = 0.0
	if key == "coc":
		var cm: bool = false
		for s2 in f["staff"]:
			if str(s2["role"]) == "case":
				cm = true
		if not cm:
			chance = 0.0
	var me: Dictionary = w.cit(LTBoard.director_id(f))
	if w.rng.randf() >= clampf(chance, 0.0, 0.85) or staff < int(gr["needs_staff"]):
		_flog(w, f, "%s turned down this year's application." % gr["label"])
		if w.is_present(me):
			w.log_sim(me, "%s did not get the grant from %s this year." % [f["name"], gr["label"]], true)
		return
	var lo: int = int(gr["min"])
	var hi: int = int(gr["max"])
	var amt: int = lo + int(float(hi - lo) * clampf(w.rng.randf_range(0.0, 0.6) + float(f["reputation"]) * 0.4, 0.0, 1.0))
	amt = int(round(float(amt) / 50000.0)) * 50000
	g["award"] = amt
	g["months_left"] = int(gr["months"])
	g["monthly"] = amt / int(gr["months"])
	g["left"] = amt
	_flog(w, f, "Awarded %s from %s%s." % [LTMoney.fmt(amt), gr["label"], ", paid back each month against program costs already spent (cost reimbursement), for a year" if bool(gr.get("reimburse", false)) else (", paid monthly over a year" if int(gr["months"]) > 1 else "")])
	if w.is_present(me):
		w.log_sim(me, "%s won a %s grant from %s." % [f["name"], LTMoney.fmt(amt), gr["label"]], true)
	w.chronicle_add("%s won a %s grant from %s." % [f["name"], LTMoney.fmt(amt), gr["label"]], "charity", true, [])


## The county program: the charity's work beyond the town line, as much as the
## budget allows and the staff can deliver.
static func delivery_cap(w: LTWorld, f: Dictionary) -> int:
	var cap: int = 0
	var me: Dictionary = w.cit(LTBoard.director_id(f))
	if w.is_present(me) and str(me["job"]["kind"]) == "nonprofit" and int(me["job"]["employer"]) == int(f["id"]):
		cap += 300000
	else:
		cap += 50000
	for s in f["staff"]:
		cap += int(float(int(DELIVERY.get(str(s["role"]), 0))) * skill_factor(w, s))
	cap += volunteers(w, f).size() * 40000
	return cap


## How good a staff member is at the job: 0.6 for a beginner to 1.6 for a master.
static func skill_factor(w: LTWorld, s: Dictionary) -> float:
	var p: Dictionary = w.cit(int(s["cid"]))
	if p.is_empty():
		return 0.6
	return 0.6 + float(p["skills"].get(str(ROLES[str(s["role"])]["skill"]), 0.0)) / 100.0


## What one family's help costs in a month, by the kind of work.
static func cost_per_family(f: Dictionary) -> int:
	var base: int = {"food": 22000, "medical": 60000, "disaster": 150000, "scholarship": 180000, "homeless": 120000, "park": 0, "schoolhouse": 0}.get(str(f["cause"]), 50000)
	if str(f["cause"]) == "food" and str(f["space"]) == "warehouse":
		base = int(float(base) / 2.5)
	return base


static func _county_program(w: LTWorld, f: Dictionary) -> void:
	var per: int = cost_per_family(f)
	if per <= 0:
		return
	var budget: int = mini(int(f["county_budget"]), delivery_cap(w, f))
	budget = mini(budget, maxi(0, w.ledger.bal(acct(f)) - _staff_month(f)))
	if budget < per:
		return
	var spent: int = _spend(w, f, "outside", budget, "charity_aid", "program")
	var fam: int = spent / per
	f["served"] = int(f["served"]) + fam
	f["given"] = int(f["given"]) + spent
	if str(f["cause"]) == "food":
		f["meals"] = int(f["meals"]) + fam * 90
	_flog(w, f, "County program: %s reached about %d %s." % [LTMoney.fmt(spent), fam, "family" if fam == 1 else "families"])


# ---------------------------------------------------------------- operations

const BENEFITS: int = 65000           # employer share of a health plan, a staff member a month
const VOLUNTEER_HOUR: float = 34.79   # what a volunteer hour is worth (Independent Sector)
const LB_PER_MEAL: float = 1.2        # Feeding America's conversion
const VISIT_LBS: float = 35.0         # one pantry visit
const ROLE_LBS: Dictionary = {"program": 12000.0, "driver": 10000.0, "case": 4000.0}
const FOOD_PRICE: Dictionary = {"warehouse": 0.65, "office": 1.8, "home": 1.8}   # dollars a pound


static func volunteers(w: LTWorld, f: Dictionary) -> Array:
	var out: Array = []
	for c in w.citizens:
		if int(c.get("volunteer_org", -1)) == int(f["id"]) and w.is_present(c):
			out.append(c)
	return out


## Ask people to give a few hours a month. Those who already volunteer at the
## church pantry or for shut-ins say yes most often.
static func recruit(w: LTWorld, c: Dictionary, f: Dictionary) -> Dictionary:
	if w.day - int(f.get("recruit_day", -999)) < 60:
		return {"ok": false, "message": "You put out the call %d days ago. Try again after %s." % [w.day - int(f["recruit_day"]), LTCalendar.short(int(f["recruit_day"]) + 60)]}
	f["recruit_day"] = w.day
	var asked: Array = []
	for k in c["rel"]:
		asked.append(w.cit(int(k)))
	for o in w.citizens:
		if asked.size() >= 30:
			break
		if w.is_present(o) and not asked.has(o) and float(o["traits"]["kindness"]) > 55.0:
			asked.append(o)
	var yes: int = 0
	for o in asked:
		if o.is_empty() or not w.is_present(o) or w.age_years(o) < 16 or int(o.get("volunteer_org", -1)) >= 0 or int(o["id"]) == int(c["id"]) or LTJustice.in_jail(w, o):
			continue
		var p: float = (float(o["traits"]["kindness"]) + float(o["traits"]["sociability"])) / 400.0 - 0.1
		if ["pantry", "seniors"].has(str(o.get("volunteer", ""))):
			p += 0.25
		if c["rel"].has(int(o["id"])):
			p += float(c["rel"][int(o["id"])]["trust"]) / 300.0
		if str(o["job"]["kind"]) == "owner":
			p -= 0.15
		if w.rng.randf() < clampf(p, 0.02, 0.8):
			o["volunteer_org"] = int(f["id"])
			yes += 1
			w.log_sim(o, "Started volunteering a few hours a month at %s." % f["name"], false)
	_flog(w, f, "Put out a call for volunteers: %d signed up." % yes)
	return {"ok": yes > 0, "message": ("%d signed up to volunteer. Each gives about 8 hours a month." % yes) if yes > 0 else "Nobody signed up this time."}


static func _volunteer_upkeep(w: LTWorld, f: Dictionary) -> void:
	var left: int = 0
	for v in volunteers(w, f):
		# about half of new volunteers stop within a year
		var p: float = 0.05 + (0.04 if str(v["job"]["kind"]) == "owner" else 0.0) - float(v["traits"]["kindness"]) / 4000.0
		if w.rng.randf() < p:
			v["volunteer_org"] = -1
			left += 1
		else:
			v["needs"]["social"] = minf(100.0, float(v["needs"]["social"]) + 4.0)
	if left > 0:
		_flog(w, f, "%d %s stopped coming." % [left, "volunteer" if left == 1 else "volunteers"])


static func _benefits(w: LTWorld, f: Dictionary) -> void:
	if not bool(f.get("benefits", false)):
		return
	for s in f["staff"]:
		_spend(w, f, "outside", BENEFITS, "charity_benefits", str(ROLES[str(s["role"])]["kind"]))


## Nonprofit staff turn over about one in five a year; low pay and no health plan
## make it worse. People get better at the job the longer they stay.
static func _staff_upkeep(w: LTWorld, f: Dictionary, played: bool) -> void:
	for s in f["staff"].duplicate():
		var p: Dictionary = w.cit(int(s["cid"]))
		if p.is_empty():
			continue
		var sk: String = str(ROLES[str(s["role"])]["skill"])
		p["skills"][sk] = minf(100.0, float(p["skills"].get(sk, 0.0)) + 0.4)
		var quit: float = 0.012 + (0.015 if int(s["wage"]) < int(ROLES[str(s["role"])]["wage"]) else 0.0) + (-0.004 if bool(f.get("benefits", false)) else 0.01)
		if w.rng.randf() < quit:
			LTEconomy.leave_job(w, p, "took a job that paid more" if not bool(f.get("benefits", false)) else "moved on to something new")


## The pantry side of a food program: food in, food out, in pounds.
static func _food_ops(w: LTWorld, f: Dictionary) -> void:
	if not f.has("food_ops"):
		f["food_ops"] = {"lbs": 0.0, "tefap": false, "tefap_due": -1, "out_total": 0.0, "last": {}}
	var fo: Dictionary = f["food_ops"]
	var m: Dictionary = {"bought": 0.0, "rescued": 0.0, "tefap": 0.0, "spoiled": 0.0, "out": 0.0, "town_families": 0, "county_households": 0}
	var space: String = str(f["space"])
	# 1. bought with the food budget: wholesale through the food bank network with a dock, retail without
	var budget: int = mini(int(f["county_budget"]), maxi(0, w.ledger.bal(acct(f)) - _staff_month(f)))
	if budget > 0:
		var spent: int = _spend(w, f, "outside", budget, "charity_aid", "program")
		f["given"] = int(f["given"]) + spent
		m["bought"] = float(spent) / 100.0 / float(FOOD_PRICE[space])
	# 2. rescued: stores give food near its date to a charity with a truck and a cooler
	var drivers: float = 0.0
	for s in f["staff"]:
		if str(s["role"]) == "driver":
			drivers += skill_factor(w, s)
	if drivers > 0.0 and space == "warehouse":
		m["rescued"] = float(w.open_businesses("grocery").size()) * w.rng.randf_range(900.0, 1500.0) + drivers * w.rng.randf_range(1800.0, 3000.0)
	# 3. USDA commodities for a partner agency
	if int(fo.get("tefap_due", -1)) >= 0 and w.day >= int(fo["tefap_due"]):
		fo["tefap_due"] = -1
		fo["tefap"] = true
		_flog(w, f, "The state approved %s as a TEFAP partner agency: USDA food every month." % f["name"])
	if bool(fo["tefap"]) and space == "warehouse":
		m["tefap"] = w.rng.randf_range(3000.0, 6000.0)
		# the state pays a storage and handling allowance per pound
		_take(w, f, int(float(m["tefap"]) * 8.0), "grants")
	fo["lbs"] = float(fo["lbs"]) + float(m["bought"]) + float(m["rescued"]) + float(m["tefap"])
	# what the people can move in a month
	var cap: float = 0.0
	var me: Dictionary = w.cit(LTBoard.director_id(f))
	cap += 5000.0 if w.is_present(me) and str(me["job"]["kind"]) == "nonprofit" and int(me["job"]["employer"]) == int(f["id"]) else 1500.0
	for s2 in f["staff"]:
		cap += float(ROLE_LBS.get(str(s2["role"]), 0.0)) * skill_factor(w, s2)
	cap += float(volunteers(w, f).size()) * 900.0
	# some spoils on the shelf, much less with a cooler
	m["spoiled"] = float(fo["lbs"]) * (0.03 if space == "warehouse" else 0.08)
	fo["lbs"] = float(fo["lbs"]) - float(m["spoiled"])
	var out: float = minf(float(fo["lbs"]), cap)
	var left: float = out
	# town families who ran short come first
	for h in LTFoundations._food_households(w, 60):
		var mem: Array = w.household_members(h)
		var lbs: float = float(mem.size()) * 7.0 * 3.0
		if left < lbs:
			break
		left -= lbs
		h["pantry"] = float(h["pantry"]) + float(mem.size()) * 7.0
		m["town_families"] = int(m["town_families"]) + 1
		var ad: Array = w.household_adults(h)
		if not ad.is_empty():
			if not f["helped"].has(int(ad[0]["id"])):
				f["helped"].append(int(ad[0]["id"]))
			ad[0]["needs"]["money_security"] = minf(100.0, float(ad[0]["needs"]["money_security"]) + 4.0)
			w.log_sim(ad[0], "Picked up a week of groceries for the family at the %s pantry." % f["name"], false)
	# the rest goes out through partner pantries and mobile pantry days in the county
	m["county_households"] = int(left / VISIT_LBS / 2.0)
	m["out"] = out
	fo["lbs"] = float(fo["lbs"]) - out
	fo["out_total"] = float(fo["out_total"]) + out
	f["meals"] = int(f["meals"]) + int(out / LB_PER_MEAL)
	f["served"] = int(f["served"]) + int(m["town_families"]) + int(m["county_households"])
	fo["last"] = m
	if out > 0.0:
		_flog(w, f, "Food: %s lb in (%s bought, %s rescued, %s USDA), %s lb out to %d town families and about %d households in the county, %s lb spoiled. %s lb on the shelves." % [_n(float(m["bought"]) + float(m["rescued"]) + float(m["tefap"])), _n(m["bought"]), _n(m["rescued"]), _n(m["tefap"]), _n(out), int(m["town_families"]), int(m["county_households"]), _n(m["spoiled"]), _n(fo["lbs"])])


static func _n(x: float) -> String:
	var s: String = str(int(round(x)))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


## Every three months the board meets: the money, the work, and what to do.
static func _board_meeting(w: LTWorld, f: Dictionary, played: bool) -> void:
	var month: int = LTCalendar.month_index(w.day)
	if not [0, 3, 6, 9].has(month):
		return
	var bal: int = w.ledger.bal(acct(f))
	var burn: int = maxi(1, int(f.get("month_out", 0)) + _staff_month(f))
	var months: float = float(bal) / float(burn)
	var y: Dictionary = f["yr"]
	var line: String = "Board met: %s in the bank, about %.1f months of spending. This year %d%% to programs, %d volunteers, %d staff." % [LTMoney.fmt(bal), months, int(program_ratio(y) * 100.0), volunteers(w, f).size(), f["staff"].size()]
	if month == 9:
		line += " The board adopted next year's budget."
	_flog(w, f, line)
	if played and months < 1.5 and (not f["staff"].is_empty() or int(f["county_budget"]) > 0):
		LTLife.add_card(w, "c_org_board", "The board is worried about cash at %s" % f["name"], "There is %s in the bank, about %.1f months of spending. The treasurer wants a plan before a payroll is missed." % [LTMoney.fmt(bal), months], [["cut", "Cut the program budget in half", "The work shrinks for now."], ["layoff", "Lay off the newest hire", "Hard on them, and on the work."], ["hold", "Hold steady and raise more", "Make the rounds; risky if it does not come in."]], {"fid": int(f["id"])})


static func resolve_board(w: LTWorld, c: Dictionary, f: Dictionary, key: String) -> Dictionary:
	match key:
		"cut":
			f["county_budget"] = int(f["county_budget"]) / 2
			_flog(w, f, "The board cut the program budget to %s a month." % LTMoney.fmt(int(f["county_budget"])))
			return {"ok": true, "message": "Program budget cut to %s a month." % LTMoney.fmt(int(f["county_budget"]))}
		"layoff":
			if f["staff"].is_empty():
				return {"ok": false, "message": "There is no one on staff."}
			return lay_off(w, f, int(f["staff"][-1]["cid"]), "the board cut costs")
	_flog(w, f, "The board held steady and asked the director to raise more.")
	return {"ok": true, "message": "The board will hold steady, and watch."}


## The year closes: the 990 goes in, and its numbers are public.
static func _year_end(w: LTWorld, f: Dictionary) -> void:
	var y: Dictionary = f["yr"]
	var rev: int = int(y["gifts"]) + int(y["region"]) + int(y["grants"]) + int(y["events"])
	var ratio: float = program_ratio(y)
	# the 990-N postcard up to $50,000 a year, the 990-EZ under $200,000, then the full 990
	var form: String = "990-N" if rev <= LTMoney.dollars(50000.0) else ("990-EZ" if rev < LTMoney.dollars(200000.0) else "Form 990")
	_flog(w, f, "Year closed: %s came in, %s spent, %d%% on programs. The %s is due in May." % [LTMoney.fmt(rev), LTMoney.fmt(expenses(y)), int(ratio * 100.0), form])
	if rev > LTMoney.dollars(500000.0):
		_spend(w, f, "outside", LTMoney.dollars(9000.0), "charity_costs", "admin")
		_flog(w, f, "Paid %s for the yearly independent audit the state requires above $500,000." % LTMoney.fmt(LTMoney.dollars(9000.0)))
	if int(f["ceo_salary"]) > 0 and rev > 0:
		w.chronicle_add("%s's yearly report: %s raised, %d%% spent on programs, director's pay %s." % [f["name"], LTMoney.fmt(rev), int(ratio * 100.0), LTMoney.fmt(int(y["ceo"]))], "charity", false, [])
	f["last_yr"] = y.duplicate()
	f["yr"] = _new_year()
	f["yr"]["start"] = w.day


# ---------------------------------------------------------------- the player's actions

static func act(w: LTWorld, c: Dictionary, f: Dictionary, a: Dictionary) -> Dictionary:
	if not is_org(f):
		return {"ok": false, "message": "This is an all volunteer fund. Start a nonprofit organization to hire staff."}
	match str(a.get("what", "")):
		"org_pay":
			return set_my_pay(w, c, f, int(a.get("amount", 0)))
		"org_take_job":
			return take_job(w, c, f)
		"org_space":
			var sp: String = str(a.get("space", ""))
			if not SPACES.has(sp):
				return {"ok": false, "message": "Pick a space."}
			if f["staff"].size() > int(SPACES[sp]["staff"]):
				return {"ok": false, "message": "%d staff will not fit." % f["staff"].size()}
			var first: int = int(SPACES[sp]["rent"])
			if first > 0 and w.ledger.bal(acct(f)) < first * 2:
				return {"ok": false, "message": "The landlord wants first month and a deposit: %s." % LTMoney.fmt(first * 2)}
			if first > 0:
				_spend(w, f, "outside", first, "charity_rent", "admin")
			f["space"] = sp
			_flog(w, f, "Moved: %s." % str(SPACES[sp]["label"]).to_lower())
			return {"ok": true, "message": "%s. %s" % [SPACES[sp]["label"], SPACES[sp]["text"]]}
		"org_post":
			return post_job(w, f, str(a.get("role", "")), int(a.get("wage", 0)))
		"org_unpost":
			var i: int = int(a.get("idx", -1))
			if i >= 0 and i < f["openings"].size():
				f["openings"].remove_at(i)
			return {"ok": true, "message": "Opening taken down."}
		"org_hire":
			return hire(w, c, f, int(a.get("idx", -1)), int(a.get("cid", -1)))
		"org_lay_off":
			return lay_off(w, f, int(a.get("cid", -1)), "the budget")
		"org_county":
			f["county_budget"] = clampi(int(a.get("amount", 0)), 0, LTMoney.dollars(200000.0))
			return {"ok": true, "message": "County program budget: %s a month. Staff can deliver up to %s a month." % [LTMoney.fmt(int(f["county_budget"])), LTMoney.fmt(delivery_cap(w, f))]}
		"org_grant":
			var key: String = str(a.get("grant", ""))
			if not GRANTS.has(key):
				return {"ok": false, "message": "Pick a grant."}
			var gr: Dictionary = GRANTS[key]
			if not (gr["causes"] as Array).is_empty() and not (gr["causes"] as Array).has(str(f["cause"])):
				return {"ok": false, "message": "%s does not fund this kind of work." % gr["label"]}
			if str(f["status"]) != "exempt":
				return {"ok": false, "message": "Grant makers wait for the IRS letter."}
			var years: float = float(w.day - int(f["founded_day"])) / 365.0
			if years < float(gr["needs_years"]):
				return {"ok": false, "message": "%s wants %d year%s of record first." % [gr["label"], int(gr["needs_years"]), "" if int(gr["needs_years"]) == 1 else "s"]}
			var g: Dictionary = f["grants"].get(key, {})
			if w.day - int(g.get("applied", -999)) < 365:
				return {"ok": false, "message": "One application a year. Next after %s." % LTCalendar.short(int(g["applied"]) + 365)}
			if int(g.get("months_left", 0)) > 1:
				return {"ok": false, "message": "This grant is still paying out."}
			f["grants"][key] = {"applied": w.day, "due": w.day + w.rng.randi_range(45, 90), "months_left": 0, "monthly": 0, "award": 0}
			_flog(w, f, "Applied to %s." % gr["label"])
			return {"ok": true, "message": "Application sent to %s. The answer comes in two or three months." % gr["label"]}
		"org_ask":
			return ask_major_gifts(w, c, f)
		"org_recruit":
			return recruit(w, c, f)
		"org_benefits":
			f["benefits"] = not bool(f.get("benefits", false))
			_flog(w, f, "The board %s a health plan for staff." % ("added" if bool(f["benefits"]) else "dropped"))
			return {"ok": true, "message": "Staff health plan %s: %s a person a month. Fewer people leave with one." % ["on" if bool(f["benefits"]) else "off", LTMoney.fmt(BENEFITS)]}
		"org_tefap":
			if str(f["cause"]) != "food":
				return {"ok": false, "message": "TEFAP is for food programs."}
			if str(f["space"]) != "warehouse" or f["staff"].is_empty() or str(f["status"]) != "exempt":
				return {"ok": false, "message": "The state wants a 501(c)(3) with a warehouse, a cooler and paid staff before it signs a partner agency."}
			if not f.has("food_ops"):
				f["food_ops"] = {"lbs": 0.0, "tefap": false, "tefap_due": -1, "out_total": 0.0, "last": {}}
			if bool(f["food_ops"]["tefap"]) or int(f["food_ops"]["tefap_due"]) >= 0:
				return {"ok": false, "message": "Already applied."}
			f["food_ops"]["tefap_due"] = w.day + 75
			_flog(w, f, "Applied to the state to be a TEFAP partner agency.")
			return {"ok": true, "message": "Application in. The state inspects the warehouse and answers in about two and a half months."}
		"org_appeal":
			var m: int = LTCalendar.month_index(w.day)
			if m != 10 and m != 11:
				return {"ok": false, "message": "The year end appeal goes out in November or December, when people give."}
			if int(f.get("appeal_year", -1)) == LTCalendar.year(w.day):
				return {"ok": false, "message": "The appeal went out this year already."}
			var letters: int = w.households.size() + int(f["region_donors"])
			var cost: int = letters * 120
			if w.ledger.bal(acct(f)) < cost:
				return {"ok": false, "message": "Printing and postage for %d letters costs %s." % [letters, LTMoney.fmt(cost)]}
			f["appeal_year"] = LTCalendar.year(w.day)
			_spend(w, f, "outside", cost, "charity_costs", "fund")
			var pull: float = 0.6 + float(c["traits"]["sociability"]) / 200.0 + float(c["skills"].get("finance", 30.0)) / 300.0
			var gifts: int = int(float(letters) * w.rng.randf_range(0.05, 0.09) * float(f["reputation"]) * pull)
			var got: int = _take(w, f, gifts * LTMoney.dollars(w.rng.randf_range(55.0, 95.0)), "events")
			f["region_donors"] = int(f["region_donors"]) + gifts / 3
			_flog(w, f, "Mailed the year end appeal to %d homes: %d gifts, %s, after %s in postage." % [letters, gifts, LTMoney.fmt(got), LTMoney.fmt(cost)])
			return {"ok": true, "message": "%d gifts came back: %s after %s in printing and postage." % [gifts, LTMoney.fmt(got), LTMoney.fmt(cost)]}
	return {"ok": false, "message": "Unknown action."}


## The founder sits down with people who could give a real gift: friends, the
## well off in town, business owners, and a few names from around the county.
## How every charity gets its start. Once a season; ask too often and people tire.
static func ask_major_gifts(w: LTWorld, c: Dictionary, f: Dictionary) -> Dictionary:
	if w.day - int(f.get("asked_day", -999)) < 90:
		return {"ok": false, "message": "You made the rounds %d days ago. Give people a season; try after %s." % [w.day - int(f["asked_day"]), LTCalendar.short(int(f["asked_day"]) + 90)]}
	f["asked_day"] = w.day
	var people: Array = []
	for k in c["rel"]:
		people.append(int(k))
	var rich: Array = []
	for o in w.citizens:
		if w.is_present(o) and w.age_years(o) >= 25 and not people.has(int(o["id"])) and int(o["id"]) != int(c["id"]):
			rich.append(o)
	rich.sort_custom(func(a, b): return w.cash(a) > w.cash(b))
	for o in rich.slice(0, 8):
		people.append(int(o["id"]))
	var yes: int = 0
	var total: int = 0
	var asked: int = 0
	var pull: float = 0.5 + float(c["traits"]["sociability"]) / 200.0 + float(c["skills"].get("finance", 30.0)) / 400.0
	for pid in people:
		var o: Dictionary = w.cit(int(pid))
		if not w.is_present(o) or w.age_years(o) < 21 or asked >= 14:
			continue
		asked += 1
		var cash: int = w.cash(o)
		if cash < LTMoney.dollars(2000.0):
			continue
		var trust: float = float(c["rel"].get(int(pid), {}).get("trust", 25.0))
		var p: float = (0.1 + float(o["traits"]["kindness"]) / 250.0 + trust / 300.0) * pull * (0.5 + float(f["reputation"]))
		if w.rng.randf() >= p:
			continue
		var amt: int = clampi(int(float(cash) * w.rng.randf_range(0.004, 0.025) * (0.6 + float(o["traits"]["kindness"]) / 100.0)), LTMoney.dollars(100.0), LTMoney.dollars(10000.0))
		amt = int(round(float(amt) / 2500.0)) * 2500
		var got: int = LTFoundations._donate(w, f, w.acct_p(o), amt, int(pid))
		if got > 0:
			yes += 1
			total += got
			w.log_sim(o, "Gave %s to %s when %s asked." % [LTMoney.fmt(got), f["name"], c["first_name"]], got >= LTMoney.dollars(1000.0))
	# names from around the county: a church, a farm family, a retired doctor
	var county: int = int(round(float(w.rng.randi_range(1, 4)) * pull * (0.5 + float(f["reputation"]))))
	for i in county:
		var amt2: int = LTMoney.dollars(float(w.rng.randi_range(2, 20)) * 250.0)
		total += _take(w, f, amt2, "region")
		yes += 1
	f["region_donors"] = int(f["region_donors"]) + county
	_flog(w, f, "%s asked %d people for gifts in person: %d said yes, %s in all." % [c["first_name"], asked + county, yes, LTMoney.fmt(total)])
	w.log_sim(c, "Made the rounds asking for gifts for %s: %d said yes, %s." % [f["name"], yes, LTMoney.fmt(total)], true)
	c["needs"]["social"] = minf(100.0, float(c["needs"]["social"]) + 10.0)
	return {"ok": yes > 0, "message": "%d of %d said yes: %s in all." % [yes, asked + county, LTMoney.fmt(total)] if yes > 0 else "Nobody said yes this time. A track record and a better known name help."}


## Money in from beyond the town: the county donor list, grants, the appeal.
## Gifts from neighbors and events come through LTFoundations._donate, which
## counts them as "gifts".
static func _take(w: LTWorld, f: Dictionary, amount: int, kind: String) -> int:
	if amount <= 0:
		return 0
	var got: int = w.ledger.pay("outside", acct(f), amount, "charity_gifts" if kind != "grants" else "charity_grants")
	f["raised"] = int(f["raised"]) + got
	f["year_in"] = int(f["year_in"]) + got
	f["last_gift_day"] = w.day
	f["yr"][kind] = int(f["yr"][kind]) + got
	return got


## When the charity closes, everyone on staff is let go.
static func wind_down(w: LTWorld, f: Dictionary) -> void:
	if not is_org(f):
		return
	for s in f["staff"].duplicate():
		lay_off(w, f, int(s["cid"]), "the charity closed")
	var me: Dictionary = w.cit(LTBoard.director_id(f))
	if not me.is_empty() and str(me["job"]["kind"]) == "nonprofit" and int(me["job"]["employer"]) == int(f["id"]):
		LTPeople.clear_job(w, me)
	f["openings"] = []
	for v in volunteers(w, f):
		v["volunteer_org"] = -1


## For the paper's Help Wanted.
static func openings_text(w: LTWorld) -> Array:
	var out: Array = []
	for f in LTFoundations.list(w):
		if not is_org(f) or not LTFoundations.is_active(f):
			continue
		for op in f["openings"]:
			var r: Dictionary = ROLES[str(op["role"])]
			out.append("%s, a nonprofit, is hiring a %s. $%.2f an hour. Ask for the director." % [f["name"], r["title"], float(int(op["wage"])) / 800.0])
	return out


# ---------------------------------------------------------------- Sims who run their own

const SIM_MISSION: Dictionary = {
	"food": "Make sure no family in and around %s goes without food: a pantry, food rescue and partner pantries across the county.",
	"medical": "Help families around %s pay medical bills and get the care they would otherwise skip.",
	"disaster": "Help families around %s rebuild after storms, fires and floods.",
	"scholarship": "Send young people from %s to college and trade school, and see them through.",
	"park": "Build and care for parks, trails and playgrounds in %s.",
	"schoolhouse": "Save the history of %s and share it with the next generation.",
	"homeless": "Get people around %s off the street and into homes that last.",
}
const SIM_NAME: Dictionary = {
	"food": "%s Area Food Bank", "medical": "%s Health Access", "disaster": "%s Recovery Network",
	"scholarship": "%s Scholars", "park": "%s Parks Alliance", "schoolhouse": "%s Heritage Center", "homeless": "Open Door %s",
}


## Whether a Sim who is starting a charity makes it a staffed nonprofit rather
## than an all volunteer fund: it takes savings, drive, and a need that is big.
static func sim_wants_org(w: LTWorld, c: Dictionary, cause: String) -> bool:
	if w.cash(c) < LTMoney.dollars(40000.0) or LTLife.plays(w, c):
		return false
	var t: Dictionary = c["traits"]
	var drive: float = float(t["ambition"]) * 0.4 + float(t["discipline"]) * 0.4 + float(t["kindness"]) * 0.2
	var p: float = clampf((drive - 45.0) / 40.0, 0.0, 0.8)
	if ["food", "homeless", "medical"].has(cause):
		p += 0.15
	return w.rng.randf() < p


## A Sim founds a nonprofit organization, files the papers, and puts in a
## share of their savings to carry it until donors and grants come.
static func sim_found(w: LTWorld, c: Dictionary, cause: String) -> Dictionary:
	var town: String = str(w.city["name"])
	var r: Dictionary = found_org(w, c, cause, str(SIM_NAME.get(cause, "%s Community Fund")) % town, str(SIM_MISSION.get(cause, "Serve the people of %s.")) % town)
	if not bool(r["ok"]):
		return {}
	var f: Dictionary = LTLifeC.my_fund(w, c)
	if f.is_empty():
		return {}
	var seed: int = mini(int(float(w.cash(c)) * w.rng.randf_range(0.12, 0.25)), LTMoney.dollars(60000.0))
	LTFoundations._donate(w, f, w.acct_p(c), seed, int(c["id"]))
	_flog(w, f, "%s put in %s of their own to get it started." % [w.full_name(c), LTMoney.fmt(seed)])
	w.chronicle_add("%s started %s, a nonprofit organization. Its mission: %s" % [w.full_name(c), f["name"], f["mission"]], "charity", true, [int(c["id"])])
	return f


## A volunteer fund that has its IRS letter and has raised real money may grow
## into a staffed nonprofit, as many do, when its founder has the drive for it.
static func maybe_grow_up(w: LTWorld, f: Dictionary) -> void:
	if is_org(f) or str(f["status"]) != "exempt" or LTFoundations.played(w, f):
		return
	# a fund saving toward a park or a building it pledged has no program to staff
	if ["park", "schoolhouse"].has(str(f["cause"])):
		return
	var me: Dictionary = w.cit(int(f["founder"]))
	if me.is_empty() or not w.is_present(me) or w.age_years(me) > 70:
		return
	if int(f["raised"]) < LTMoney.dollars(30000.0) or w.ledger.bal(acct(f)) < LTMoney.dollars(15000.0):
		return
	var t: Dictionary = me["traits"]
	var drive: float = float(t["ambition"]) * 0.4 + float(t["discipline"]) * 0.4 + float(t["kindness"]) * 0.2
	if drive < 50.0 or w.rng.randf() >= 0.06:
		return
	_make_org(w, f, str(SIM_MISSION.get(str(f["cause"]), "Serve the people of %s.")) % str(w.city["name"]))
	f["yr"]["start"] = w.day
	_flog(w, f, "The board voted to become a staffed nonprofit organization.")
	w.chronicle_add("%s, started by volunteers, is becoming a nonprofit organization with paid staff. Its mission: %s" % [f["name"], f["mission"]], "charity", true, [int(me["id"])])
	w.log_sim(me, "Led %s from a volunteer fund to a nonprofit organization." % f["name"], true)


## What a Sim director does each month: the same choices the player makes on
## the Charity page, decided the way a careful founder would.
static func sim_run(w: LTWorld, f: Dictionary) -> void:
	var me: Dictionary = w.cit(LTBoard.director_id(f))
	if me.is_empty() or not w.is_present(me) or LTJustice.in_jail(w, me):
		return
	var bal: int = w.ledger.bal(acct(f))
	var rent: int = int(SPACES[str(f["space"])]["rent"])
	var fixed: int = _staff_month(f) + int(float(int(f["ceo_salary"])) / 12.0 * (1.0 + PAYROLL_LOAD)) + rent + (INSURANCE if not f["staff"].is_empty() else 0)
	var burn: int = fixed + int(f["county_budget"])
	# money first: ask in person each season, recruit help, and apply for what fits
	ask_major_gifts(w, me, f)
	if volunteers(w, f).size() < 4 + f["staff"].size() * 2:
		recruit(w, me, f)
	if str(f["status"]) == "exempt":
		for k in GRANTS:
			if f["staff"].size() >= int(GRANTS[k]["needs_staff"]):
				act(w, me, f, {"what": "org_grant", "grant": k})
		if str(f["cause"]) == "food" and str(f["space"]) == "warehouse" and not f["staff"].is_empty():
			act(w, me, f, {"what": "org_tefap"})
	# the director's own pay: only once money comes in, and within what the board allows
	var rev: int = revenue_12m(f)
	if int(f["ceo_salary"]) <= 0 and rev >= LTMoney.dollars(60000.0):
		var want: int = int(float(pay_ceiling(w, f)) * 0.85) / 100000 * 100000
		if want >= LTMoney.dollars(30000.0) and bool(set_my_pay(w, me, f, want)["ok"]):
			var my_year: int = int(me["job"]["daily_wage"]) * 260 if str(me["job"]["kind"]) != "none" else 0
			if str(me["job"]["kind"]) != "owner" and me["owns"].is_empty() and my_year < want:
				take_job(w, me, f)
	elif int(f["ceo_salary"]) > 0 and w.day - int(f["ceo_pay_day"]) >= 365 and bal > burn * 4:
		var raise: int = mini(int(float(int(f["ceo_salary"])) * 1.03), pay_ceiling(w, f))
		if raise > int(f["ceo_salary"]):
			set_my_pay(w, me, f, raise)
	# hire one person at a time, when four months of the bigger payroll are in the bank
	var want_role: String = "" if ["park", "schoolhouse"].has(str(f["cause"])) else _sim_next_role(f)
	var have_opening: bool = not f["openings"].is_empty()
	if want_role != "" and not have_opening:
		var add: int = int(float(int(ROLES[want_role]["wage"])) * 21.7 * (1.0 + PAYROLL_LOAD))
		if bal >= (fixed + add) * 4:
			if f["staff"].size() + 1 > staff_room(f):
				var bigger: String = "warehouse" if str(f["cause"]) == "food" or str(f["space"]) == "office" else "office"
				if bal >= (fixed + add + int(SPACES[bigger]["rent"])) * 4:
					act(w, me, f, {"what": "org_space", "space": bigger})
			if f["staff"].size() + 1 <= staff_room(f):
				post_job(w, f, want_role, int(ROLES[want_role]["wage"]))
	# a food bank with drivers moves to a warehouse when it can carry the rent
	if str(f["cause"]) == "food" and str(f["space"]) != "warehouse" and not f["staff"].is_empty() and bal >= (fixed + int(SPACES["warehouse"]["rent"])) * 6:
		act(w, me, f, {"what": "org_space", "space": "warehouse"})
	# pick from who applied after a couple of weeks
	for i in range(f["openings"].size() - 1, -1, -1):
		if w.day - int(f["openings"][i]["posted"]) < 14:
			continue
		var apps: Array = applicants(w, f, i)
		if not apps.is_empty():
			hire(w, me, f, i, int(apps[0]["cid"]))
	if f["staff"].size() >= 3 and not bool(f.get("benefits", false)) and bal > burn * 5:
		act(w, me, f, {"what": "org_benefits"})
	# the program: spend what can be carried for six months past the fixed costs
	var spare: int = maxi(0, bal - fixed * 3) / 6
	var cap: int = delivery_cap(w, f) if str(f["cause"]) != "food" else LTMoney.dollars(3000.0) + f["staff"].size() * LTMoney.dollars(2500.0)
	f["county_budget"] = mini(spare, cap) / 10000 * 10000
	if bal < fixed * 2 and int(f["county_budget"]) > 0:
		f["county_budget"] = int(f["county_budget"]) / 2


## The next hire a small charity makes: someone to do the work, then someone
## to raise money, then the books, then more hands for the work.
static func _sim_next_role(f: Dictionary) -> String:
	var have: Dictionary = {}
	for s in f["staff"]:
		have[str(s["role"])] = int(have.get(str(s["role"]), 0)) + 1
	var work: String = {"food": "driver", "homeless": "case", "medical": "case"}.get(str(f["cause"]), "program")
	if f["staff"].size() >= 8:
		return ""
	if int(have.get(work, 0)) == 0:
		return work
	if int(have.get("development", 0)) == 0:
		return "development"
	if int(have.get("bookkeeper", 0)) == 0 and f["staff"].size() >= 3:
		return "bookkeeper"
	if str(f["cause"]) == "food" and int(have.get("program", 0)) == 0:
		return "program"
	return work
