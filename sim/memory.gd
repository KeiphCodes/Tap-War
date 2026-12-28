class_name LTMemory
extends RefCounted
## Memory that changes behavior: what a Sim remembers about the city builds its
## trust (instead of trust drifting back to its mood within months), a Sim will
## not go back to a boss who let it go, and a Sim helps back the people who
## helped it. Every memory fades over about a year (LTWorld.memory_weight).

## The city's deeds a Sim remembers, and what each is worth when fresh.
const CITY: Dictionary = {
	"petition_granted": 12.0,
	"petition_denied": -15.0,
	"ask_ignored": -18.0,
	"promise_broken": -25.0,
	"street_fixed": 8.0,
	"street_bad": -6.0,
}
## How far the city's deeds can move trust's target either way.
const CITY_CAP: float = 40.0
## A boss who let you go, or a friend who helped you, is remembered this long.
const LONG_DAYS: int = 730


## What the Sim's memories of the city add to trust's target.
static func city_feeling(w: LTWorld, c: Dictionary) -> float:
	var t: float = 0.0
	for m in c["memory"]:
		if CITY.has(str(m["kind"])):
			t += float(m["weight"]) * exp(-float(w.day - int(m["day"])) / 365.0)
	return clampf(t, -CITY_CAP, CITY_CAP)


## Trust in the city moves toward this each month.
static func trust_target(w: LTWorld, c: Dictionary) -> float:
	return 25.0 + LTPeople.happiness(c) * 0.25 - LTGov.trust_penalty(w) + LTCivic.safety_level(w) * 0.2 \
		+ (10.0 if LTCivic.has_service(w, "school") else 0.0) + (6.0 if LTCivic.has_service(w, "clinic") else 0.0) \
		+ (4.0 if LTCivic.has_service(w, "city_hall") else 0.0) + city_feeling(w, c)


## Every adult in town remembers a town wide deed of the city.
static func town_remembers(w: LTWorld, kind: String, about: int, line: String) -> void:
	for c in w.citizens:
		if w.is_present(c) and w.age_years(c) >= 18:
			w.remember(c, kind, about, float(CITY[kind]))
			if line != "":
				w.log_sim(c, line, false)


## The households on a street remember what the city did (or did not do) for it.
static func street_remembers(w: LTWorld, street_id: int, kind: String, line: String) -> int:
	var n: int = 0
	for h in w.households:
		var lot: int = int(h["lot"])
		if lot < 0:
			continue
		var st: Dictionary = LTGeography.lot_street(w, lot)
		if st.is_empty() or int(st.get("id", -1)) != street_id:
			continue
		for m in w.household_members(h):
			if w.age_years(m) >= 18:
				w.remember(m, kind, street_id, float(CITY[kind]))
				w.log_sim(m, line, false)
				n += 1
	return n


## Once a month: a street that has fallen apart is noticed by the people on it
## (once, until it is fixed).
static func monthly(w: LTWorld) -> void:
	for st in w.streets:
		if str(st.get("kind", "")) == "highway" or bool(st.get("planned", false)) or st.get("segments", []).is_empty():
			continue
		var cond: float = LTGeography.street_condition(w, int(st["id"]))
		if cond < 30.0 and not bool(st.get("bad_noted", false)):
			st["bad_noted"] = true
			street_remembers(w, int(st["id"]), "street_bad", "%s is falling apart (%d of 100) and the city has not fixed it." % [st["name"], int(cond)])
		elif cond >= 50.0 and bool(st.get("bad_noted", false)):
			st["bad_noted"] = false


## A street repair or rebuild is done.
static func street_fixed(w: LTWorld, street_id: int) -> void:
	if street_id < 0 or street_id >= w.streets.size():
		return
	var st: Dictionary = w.streets[street_id]
	st["bad_noted"] = false
	street_remembers(w, street_id, "street_fixed", "The city fixed %s, where they live." % st["name"])


## Whether this business let the Sim go in the last two years.
static func let_go_by(w: LTWorld, c: Dictionary, biz_id: int) -> bool:
	for m in c["memory"]:
		if str(m["kind"]) == "fired" and int(m["about"]) == biz_id and w.day - int(m["day"]) < LONG_DAYS:
			return true
	return false


## Whether this Sim helped c in the last two years.
static func helped_me(w: LTWorld, c: Dictionary, who: int) -> bool:
	for m in c["memory"]:
		if str(m["kind"]) == "helped" and int(m["about"]) == who and w.day - int(m["day"]) < LONG_DAYS:
			return true
	return false


## Whether c owes anyone help (someone helped it in the last two years).
static func owes_help(w: LTWorld, c: Dictionary) -> bool:
	for m in c["memory"]:
		if str(m["kind"]) == "helped" and w.day - int(m["day"]) < LONG_DAYS:
			return true
	return false
