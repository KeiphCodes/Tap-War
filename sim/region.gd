class_name LTRegion
extends RefCounted
## Tier 3: the county around the town, simulated statistically. Its economy rises
## and falls, its employers hire and fail, its suppliers run short, and its storms
## reach town. Nobody out here is a full Sim, but town Sims feel all of it.

const EMPLOYERS: Array = [
	{"name": "Great Plains Meatpacking", "titles": ["factory worker", "line cook"], "jobs": 900},
	{"name": "Prairie Window Works", "titles": ["factory worker", "construction laborer"], "jobs": 400},
	{"name": "County Medical Center", "titles": ["nursing aide", "office clerk"], "jobs": 600},
	{"name": "Northern Freight Lines", "titles": ["truck driver", "warehouse worker"], "jobs": 350},
	{"name": "Valley Co-op", "titles": ["farm hand", "store clerk", "warehouse worker"], "jobs": 300},
	{"name": "County Seat Offices", "titles": ["office clerk", "store clerk"], "jobs": 500},
]


static func setup(w: LTWorld) -> void:
	var emps: Array = []
	for e in EMPLOYERS:
		var d: Dictionary = e.duplicate(true)
		d["health"] = w.rng.randf_range(0.55, 0.95)
		d["open"] = true
		emps.append(d)
	w.region = {
		"name": "the county", "population": 42000, "index": 1.0, "phase": "steady", "phase_months": 0,
		"unemployment": 0.045, "employers": emps, "shortages": {}, "history": [], "storms": 0,
	}


static func index(w: LTWorld) -> float:
	return float(w.region.get("index", 1.0))


static func layoff_mult(w: LTWorld) -> float:
	return clampf(2.2 - index(w) * 1.2, 0.5, 2.5)


static func hire_mult(w: LTWorld) -> float:
	return clampf(index(w) * 1.3 - 0.3, 0.3, 1.4)


static func employer_for(w: LTWorld, title: String) -> String:
	var options: Array = []
	for e in w.region["employers"]:
		if bool(e["open"]) and e["titles"].has(title):
			options.append(str(e["name"]))
	if options.is_empty():
		return "an employer in the county seat"
	return options[w.rng.randi_range(0, options.size() - 1)]


static func employer_open(w: LTWorld, name: String) -> bool:
	for e in w.region["employers"]:
		if str(e["name"]) == name:
			return bool(e["open"])
	return true


static func shortage(w: LTWorld, btype: String) -> bool:
	return int(w.region["shortages"].get(btype, -1)) >= w.day


static func daily(w: LTWorld) -> void:
	if LTCalendar.is_month_start(w.day):
		_month(w)
	# shortages come more often in winter and in hard times
	if w.rng.randf() < 0.0025 * (1.5 if LTCalendar.season(w.day) == "Winter" else 1.0) * (2.0 - index(w)):
		var kinds: Array = ["grocery", "general_store", "cafe"]
		var k: String = kinds[w.rng.randi_range(0, kinds.size() - 1)]
		if not shortage(w, k):
			var days: int = w.rng.randi_range(8, 20)
			w.region["shortages"][k] = w.day + days
			var what: String = {"grocery": "food", "general_store": "household goods", "cafe": "restaurant supplies"}[k]
			w.chronicle_add("Valley Wholesale is short on %s across the region for about %d days. Local shelves will run thin." % [what, days], "region", true, [])


static func _month(w: LTWorld) -> void:
	var r: Dictionary = w.region
	r["phase_months"] = int(r["phase_months"]) + 1
	# the gold price wanders, as it does, between about half and double
	r["gold_price"] = clampf(float(r.get("gold_price", 1.0)) * exp(w.rng.randfn(0.0, 0.05)), 0.5, 2.0)
	var idx: float = float(r["index"])
	var phase: String = str(r["phase"])
	# a slow business cycle: years of steady growth, now and then a downturn
	if int(r["phase_months"]) > 6:
		var roll: float = w.rng.randf()
		match phase:
			"steady", "growth":
				if roll < 0.04:
					phase = "slowdown"
				elif roll < 0.12:
					phase = "growth"
				else:
					phase = "steady"
			"slowdown":
				phase = "recession" if roll < 0.45 else "steady"
			"recession":
				if roll < 0.3:
					phase = "recovery"
			"recovery":
				if roll < 0.35:
					phase = "growth"
		if phase != str(r["phase"]):
			r["phase_months"] = 0
			w.chronicle_add(_phase_text(phase), "region", phase == "recession", [])
	var drift: float = {"steady": 0.0, "growth": 0.012, "slowdown": -0.012, "recession": -0.025, "recovery": 0.018}[phase]
	idx = clampf(idx + drift + w.rng.randf_range(-0.01, 0.01) + (1.0 - idx) * 0.03, 0.6, 1.3)
	r["index"] = idx
	r["phase"] = phase
	r["unemployment"] = clampf(0.045 + (1.0 - idx) * 0.12, 0.025, 0.14)
	r["history"].append({"day": w.day, "index": idx, "phase": phase})
	if r["history"].size() > 240:
		r["history"].remove_at(0)
	# employers rise and fall with the region; a weak one in a bad year can close
	for e in r["employers"]:
		if not bool(e["open"]):
			if idx > 1.05 and w.rng.randf() < 0.05:
				e["open"] = true
				e["health"] = 0.6
				w.chronicle_add("%s reopened in the county seat and is hiring." % e["name"], "region", true, [])
			continue
		# a company's health follows the region but is pulled back toward its own
		# normal: most firms ride out a bad year by cutting hours and staff
		var hv: float = float(e["health"])
		e["health"] = clampf(hv + (idx - 1.0) * 0.08 + (0.6 - hv) * 0.05 + w.rng.randf_range(-0.04, 0.04), 0.0, 1.0)
		# a big county employer closing is rare, about 1 to 3% of them a year;
		# two in the same year is a bad year indeed, so the next waits
		# besides failing in a bad year, a plant now and then closes for its own
		# reasons (a buyout, an owner retiring, work moved away): about 1% a year
		var fails: bool = (float(e["health"]) < 0.15 and w.rng.randf() < 0.35) or w.rng.randf() < 0.0008
		if fails and w.day - int(r.get("last_failure_day", -9999)) > 365:
			r["last_failure_day"] = w.day
			_employer_fails(w, e, "the company failed in a bad year" if float(e["health"]) < 0.15 else ["the owners sold to a company that moved the work away", "the owner retired and nobody bought the business", "the parent company closed the plant to cut costs"][w.rng.randi_range(0, 2)])


static func _phase_text(phase: String) -> String:
	match phase:
		"growth":
			return "The county economy is growing. Outside employers are hiring."
		"slowdown":
			return "The county economy is slowing down. Fewer outside jobs are opening."
		"recession":
			return "The county is in a recession. Outside employers are laying people off."
		"recovery":
			return "The county economy is starting to recover."
	return "The county economy has settled."


static func _employer_fails(w: LTWorld, e: Dictionary, why: String = "the company failed in a bad year") -> void:
	w.counters["employer_failures"] = int(w.counters.get("employer_failures", 0)) + 1
	e["open"] = false
	var hit: Array = []
	for c in w.citizens:
		if w.is_present(c) and str(c["job"]["kind"]) == "outside" and str(c["job"].get("employer_name", "")) == str(e["name"]):
			hit.append(c["id"])
			w.log_sim(c, "Lost the job as a %s when %s shut down. Reason: %s." % [c["job"]["title"], e["name"], why], true)
			w.remember(c, "fired", -1, -30.0)
			LTPeople.clear_job(w, c)
			w.counters["layoffs"] = int(w.counters["layoffs"]) + 1
	w.chronicle_add("%s shut down in the county seat. %d people from town lost their jobs." % [e["name"], hit.size()], "region", true, hit)
