extends SceneTree
## Measures how often things happen in the game and compares each rate with real
## figures for the United States.
##
## The world is held to reality: weather, storms, blizzards, tornadoes, fires,
## workplace accidents, the county economy and the starting population. A rate
## outside its band fails. The Sims are not people and do not think like people,
## so what they choose (marrying, divorcing, stealing, starting and closing
## businesses, filing for bankruptcy) comes from their own traits and needs; those
## rates are listed next to the human figures for reference only.
## Run: godot --headless --script tests/realism.gd   (writes reports/realism_summary.txt)

var rows: Array = []
var ok_all: bool = true


func _row(name: String, value: float, lo: float, hi: float, real: String) -> void:
	var ok: bool = value >= lo and value <= hi
	ok_all = ok_all and ok
	rows.append("[%s] %s: %.2f  (allowed %.2f to %.2f; real: %s)" % ["PASS" if ok else "FAIL", name, value, lo, hi, real])


func _info(name: String, value: float, real: String) -> void:
	rows.append("[INFO] %s: %.2f  (people: %s)" % [name, value, real])


func _init() -> void:
	_weather()
	_county()
	_town()
	var text: String = "NOUSOPOLIS REALISM CHECK\nGenerated %s by tests/realism.gd.\n\n%s\n\nRESULT: %s" % [Time.get_datetime_string_from_system(), "\n".join(rows), "ALL RATES REALISTIC" if ok_all else "SOME RATES OUT OF RANGE"]
	print(text)
	var f: FileAccess = FileAccess.open("res://reports/realism_summary.txt", FileAccess.WRITE)
	if f != null:
		f.store_string(text + "\n")
		f.close()
	quit(0 if ok_all else 1)


func _weather() -> void:
	# weather alone for 1000 years: tornadoes are rare enough that 200 years is too few to judge
	var w: LTWorld = LTWorld.new()
	w.new_town(11, {}, {"start": "founder"})
	var years: int = 1000
	var thunder: int = 0
	var snow: int = 0
	var precip: int = 0
	var severe: int = 0
	var tornado: int = 0
	var bliz: int = 0
	var winter_thunder: int = 0
	for d in years * 365:
		w.day += 1
		LTHazards.roll_weather(w)
		var m: int = LTCalendar.month_index(w.day)
		match w.weather:
			"Storm":
				thunder += 1
				precip += 1
				if m == 0 or m == 1 or m == 11:
					winter_thunder += 1
			"Rain":
				precip += 1
			"Snow":
				snow += 1
				precip += 1
		match LTHazards.event_today(w):
			"severe_storm":
				severe += 1
			"tornado":
				tornado += 1
				severe += 1
			"blizzard":
				bliz += 1
	var y: float = float(years)
	rows.append("Weather, %d simulated years:" % years)
	_row("Thunderstorm days a year", float(thunder) / y, 30.0, 50.0, "about 40 on the northern plains")
	_row("Days with snow a year", float(snow) / y, 25.0, 45.0, "about 34")
	_row("Days with rain, thunder or snow a year", float(precip) / y, 85.0, 120.0, "about 100")
	_row("Thunderstorm days in Dec to Feb a year", float(winter_thunder) / y, 0.0, 0.5, "almost none")
	_row("Severe thunderstorms hitting town a year", float(severe) / y, 1.0, 2.0, "1 to 2")
	_row("Blizzards a year", float(bliz) / y, 1.0, 2.0, "1 to 2 on the northern plains")
	_row("Tornadoes hitting town per century", float(tornado) / y * 100.0, 0.0, 1.0, "well under 1")
	rows.append("")


func _county() -> void:
	# the county economy alone for 100 years: how often a big employer fails
	var w: LTWorld = LTWorld.new()
	w.new_town(12, {}, {})
	var years: int = 100
	for d in years * 365:
		w.day += 1
		LTRegion.daily(w)
	var n: float = float(w.region["employers"].size())
	rows.append("County economy, %d simulated years:" % years)
	# closures are rare (six employers, about one closure a decade), so the count
	# is judged by how likely it is at real rates, as with other rare events
	var fails: int = int(w.counters.get("employer_failures", 0))
	var emp_years: float = n * float(years)
	var f_ok: bool = _poisson_le(fails, 0.005 * emp_years) >= 0.025 and 1.0 - _poisson_le(fails - 1, 0.04 * emp_years) >= 0.025
	ok_all = ok_all and f_ok
	rows.append("[%s] Major county employers that close, per employer per year (%%): %.2f from %d closures in %d employer-years, judged by how likely this count is at real rates  (allowed 0.50 to 4.00; real: about 1 to 3%% of large plants a year)" % ["PASS" if f_ok else "FAIL", float(fails) / emp_years * 100.0, fails, int(emp_years)])
	rows.append("")


func _town() -> void:
	# rare events (foreclosures, evictions, burglaries) come a few at a time in one
	# town, so the rates pool several towns on different seeds, each settled for a
	# year and then measured for three
	var seeds: Array = [77, 177, 277]
	var years_each: int = 3
	var ages: Array = [0, 0, 0]
	var pop: float = 0.0
	var adults: float = 0.0
	var workers: float = 0.0
	var homes: float = 0.0
	var renters: float = 0.0
	var bizn: float = 0.0
	var samples: int = 0
	var c: Dictionary = {}
	var fires_exp: float = 0.0
	var w: LTWorld
	for sd in seeds:
		w = LTWorld.new()
		w.new_town(int(sd), {"town_blocks_x": 9, "town_blocks_y": 8, "target_households": 330, "target_population": 1000, "house_lots": 200, "apartment_lots": 22, "apartment_units": 6, "city_start_cash": LTMoney.dollars(1500000.0)})
		for cz in w.citizens:
			if w.is_present(cz):
				var ag: int = w.age_years(cz)
				ages[0 if ag < 10 else (2 if ag >= 60 else 1)] += 1
		# a year to settle first: the test town starts with almost no businesses, so the
		# first year is a founding boom that no real town is in
		for d in 365:
			w.tick_day()
		var base_counters: Dictionary = w.counters.duplicate()
		for d in years_each * 365:
			w.tick_day()
			if d % 30 == 0:
				samples += 1
				for cc in w.citizens:
					if not w.is_present(cc):
						continue
					pop += 1.0
					if w.age_years(cc) >= 18:
						adults += 1.0
					if str(cc["job"]["kind"]) != "none":
						workers += 1.0
				for h in w.households:
					if int(h["lot"]) >= 0 and w.household_members(h).size() > 0:
						homes += 1.0
						if str(h["tenure"]) == "rent":
							renters += 1.0
				bizn += float(w.open_businesses().size())
		for k in w.counters:
			c[k] = int(c.get(k, 0)) + int(w.counters[k]) - int(base_counters.get(k, 0))
		fires_exp += LTHazards.expected_fires_per_year(w)
	fires_exp /= float(seeds.size())
	var tot: float = float(ages[0] + ages[1] + ages[2]) / float(seeds.size())
	ages = [ages[0] / seeds.size(), ages[1] / seeds.size(), ages[2] / seeds.size()]
	var s: float = float(samples)
	pop /= s
	adults /= s
	workers /= s
	homes /= s
	renters /= s
	bizn /= s
	var years: int = years_each * seeds.size()
	var y: float = float(years)
	var per: Callable = func(key: String, base: float, scale: float) -> float: return float(c.get(key, 0)) / base / y * scale
	# a rate from a few dozen events swings by chance from run to run; it passes
	# when its 95% range (Poisson, from the count of events) overlaps the real range
	var rate: Callable = func(name: String, key: String, base: float, scale: float, lo: float, hi: float, real: String) -> void:
		var n: float = float(c.get(key, 0))
		var k: float = scale / base / y
		var low: float = maxf(0.0, n - 1.96 * sqrt(n)) * k
		var high: float = (n + 1.96 * sqrt(n) + 1.92) * k
		var est: float = n * k
		# the range only covers chance; the rate itself must still be near real
		# life (within half the low end and twice the high end), and a rate from
		# fewer than 5 events, which says little, must land inside the range
		var ok: bool = high >= lo and low <= hi and est >= lo * 0.5 and est <= hi * 2.0
		if n < 5.0:
			# with so few events, ask the direct question: could a town at the real
			# rates have shown this count? It fails when even the low end of real
			# life would give this few less than 2.5% of the time, or the high end
			# this many
			var lam_lo: float = lo / k
			var lam_hi: float = hi / k
			ok = _poisson_le(int(n), lam_lo) >= 0.025 and 1.0 - _poisson_le(int(n) - 1, lam_hi) >= 0.025
		ok_all = ok_all and ok
		rows.append("[%s] %s: %.2f, 95%% range %.2f to %.2f from %d events%s  (allowed %.2f to %.2f; real: %s)" % ["PASS" if ok else "FAIL", name, est, low, high, int(n), ", too few for a range, so judged by how likely this count is at real rates" if n < 5.0 else "", lo, hi, real])
	rows.append("%d towns of about %d people each (%d adults, %d workers, %d homes, %d renting, %d businesses), %d simulated town-years in all (seeds %s, 3 years each after a year to settle):" % [seeds.size(), int(pop), int(adults), int(workers), int(homes), int(renters), int(bizn), years, ", ".join(seeds.map(func(x): return str(x)))])
	rows.append("Starting population: %d people." % int(tot))
	_row("Share of people under 10 (%)", float(ages[0]) / tot * 100.0, 9.0, 16.0, "about 12 in the US")
	_row("Share of people 60 and over (%)", float(ages[2]) / tot * 100.0, 17.0, 32.0, "about 24 in the US, more in rural towns")
	rate.call("Births per 1,000 people a year", "births", pop, 1000.0, 7.0, 15.0, "about 11 in the US")
	rate.call("Deaths per 1,000 people a year", "deaths", pop, 1000.0, 6.0, 14.0, "about 9 in the US, 11 to 13 in older rural counties")
	rate.call("Marriages per 1,000 people a year", "marriages", pop, 1000.0, 2.5, 9.0, "6.1")
	rate.call("Divorces per 1,000 people a year", "divorces", pop, 1000.0, 0.6, 4.5, "2.4")
	rate.call("Property crimes per 1,000 people a year", "thefts", pop, 1000.0, 6.0, 22.0, "about 19 in the US, 10 to 15 in small towns")
	rate.call("Burglaries per 1,000 people a year", "burglaries", pop, 1000.0, 0.8, 5.0, "about 3")
	rate.call("Assaults with injury per 1,000 people a year", "assaults", pop, 1000.0, 0.8, 5.0, "about 2 to 4")
	rate.call("Work injuries per 100 workers a year", "injuries", workers, 100.0, 1.0, 5.0, "2.7 (BLS)")
	rate.call("New depression cases per 100 adults a year", "depression", adults, 100.0, 1.0, 6.0, "about 3")
	rate.call("Bankruptcies per 1,000 adults a year", "bankruptcies", adults, 1000.0, 0.0, 3.0, "about 1 in the US")
	rate.call("Foreclosures per 1,000 homes a year", "foreclosures", homes, 1000.0, 0.5, 4.5, "about 2 to 3")
	rate.call("Eviction filings per 100 renting households a year", "eviction_filings", maxf(renters, 1.0), 100.0, 0.3, 7.0, "about 3 to 4 nationally, 1 to 2 in many rural counties")
	rate.call("Evictions carried out per 100 renting households a year", "evictions", maxf(renters, 1.0), 100.0, 0.0, 4.0, "about 1 to 2 of those filings end in a move out order")
	# fires are rare (a few a year here), so the check uses the model's expected rate
	# for this town; the count that happened in these three years is shown beside it
	_row("Building fires per 1,000 homes a year (expected)", fires_exp / homes * 1000.0, 0.5, 6.0, "about 2.5 home fires plus some businesses")
	_info("Building fires per 1,000 homes a year (these town-years)", per.call("fires", homes, 1000.0), "about 2.5, plus some businesses")
	rate.call("Layoffs per 100 workers a year", "layoffs", workers, 100.0, 6.0, 20.0, "about 13 (all layoffs and discharges, JOLTS)")
	rate.call("Sims taking extra work, per 1,000 adults a year", "side_jobs", adults, 1000.0, 25.0, 110.0, "about 50 to 80 take a second job")
	rate.call("Sims starting night classes, per 1,000 adults a year", "night_classes", adults, 1000.0, 10.0, 50.0, "about 20 to 40 adult learners")
	rate.call("Sims joining a volunteer group, per 1,000 adults a year", "volunteers_joined", adults, 1000.0, 20.0, 150.0, "about a quarter of adults volunteer")
	rate.call("Sims helping family or friends with money, per 1,000 adults a year", "helped_someone", adults, 1000.0, 10.0, 300.0, "common: about a third of adults help someone over a year")
	rate.call("Sims who start caring for an aging parent, per 1,000 adults a year", "caregivers", adults, 1000.0, 6.0, 28.0, "about 10 to 20")
	if bizn > 0.0:
		rate.call("Business closures per 100 businesses a year", "businesses_closed", bizn, 100.0, 4.0, 20.0, "about 8 to 10 for settled firms; about 20 in a business's first year, and this town's are mostly new")


## P(X <= n) for a Poisson count with mean lam.
func _poisson_le(n: int, lam: float) -> float:
	if n < 0:
		return 0.0
	var term: float = exp(-lam)
	var total: float = term
	for i in range(1, n + 1):
		term *= lam / float(i)
		total += term
	return total
