class_name LTFreeTime
extends RefCounted
## Free time: each morning a Sim of 13 or older picks what to do with the free
## hours today (after work, or in the afternoon on a day off) from its lowest
## needs and its traits. A lonely Sim goes to see a friend, a bored one goes out,
## a worn out one stays in, one who wants to feel useful volunteers, one who
## misses the family stays home with them. The evening gives back what the
## choice gave them, and the 3D view walks them there.
##
## The pick uses a hash of the Sim and the day, not the world's random numbers,
## so it changes no other draw and a replay from the same seed stays the same.

## Below this, nothing is pressing and it is a quiet night at home.
const PRESSING: float = 12.0

## What each choice gives back in the evening; a day off gives more (more hours).
## [need, workday, day off]
const GIVES: Dictionary = {
	"visit": [["social", 8.0, 14.0], ["fun", 2.0, 4.0]],
	"out": [["fun", 8.0, 16.0], ["social", 2.0, 4.0]],
	"rest": [["energy", 8.0, 12.0]],
	"volunteer": [["respect", 5.0, 8.0], ["social", 3.0, 5.0]],
	"family": [["family", 4.0, 6.0], ["social", 2.0, 4.0]],
	"home": [["fun", 2.0, 4.0]],
}

static var _day: int = -99999
static var _places: Dictionary = {}


static func h01(cid: int, day: int, salt: int) -> float:
	var v: float = sin(float(cid) * 12.9898 + float(day) * 78.233 + float(salt) * 37.719) * 43758.5453
	return v - floor(v)


## The places open for free time today, worked out once a day.
static func _today(w: LTWorld) -> Dictionary:
	if _day == w.day and not _places.is_empty() and is_same(_places.get("w"), w):
		return _places
	_day = w.day
	var bars: Array = w.open_businesses("bar")
	var cafes: Array = w.open_businesses("cafe")
	var park: Dictionary = LTCivic.service(w, "park")
	var school: Dictionary = LTCivic.service(w, "school")
	var tt: Dictionary = LTTerrain.t(w)
	var bad_wx: bool = ["Rain", "Storm", "Snow"].has(str(w.weather))
	_places = {"w": w, "bars": bars, "cafes": cafes, "park": park, "school": school,
		"lake": not tt.is_empty() and not tt.get("lakes", []).is_empty(), "bad_wx": bad_wx,
		"weekend": LTCalendar.is_weekend(w.day)}
	return _places


## A Sim is off today if it is the weekend or it has no job to go to.
static func day_off(w: LTWorld, c: Dictionary) -> bool:
	var k: String = str(c["job"]["kind"])
	return LTCalendar.is_weekend(w.day) and k != "owner" or k == "none" or bool(c["retired"])


static func pick(w: LTWorld, c: Dictionary) -> void:
	var age: int = w.age_years(c)
	if age < 13 or LTJustice.in_jail(w, c):
		c.erase("free")
		return
	var cid: int = int(c["id"])
	var n: Dictionary = c["needs"]
	var t: Dictionary = c["traits"]
	var wt: Dictionary = c["weights"]
	var pl: Dictionary = _today(w)
	var off: bool = day_off(w, c)
	if int(c["sick_days"]) > 0:
		c["free"] = {"day": w.day, "do": "rest", "with": -1, "lot": -1, "place": "", "why": "Sick, staying in to get better."}
		return
	var soc: float = float(t["sociability"])
	var scores: Dictionary = {}
	scores["visit"] = (100.0 - float(n["social"])) * float(wt.get("social", 1.0)) * (0.6 + soc / 125.0)
	scores["out"] = (100.0 - float(n["fun"])) * float(wt.get("fun", 1.0)) * (0.7 + soc / 250.0)
	scores["rest"] = maxf(0.0, 55.0 - float(n["energy"])) * 2.0
	var vplace: Dictionary = _volunteer_place(w, c, pl) if age >= 16 and float(n["respect"]) < 92.0 else {}
	if not vplace.is_empty():
		scores["volunteer"] = (100.0 - float(n["respect"])) * float(wt.get("respect", 1.0)) * (0.3 + float(t["kindness"]) / 110.0)
	var hh: Dictionary = w.hh(int(c["household"]))
	if w.household_members(hh).size() > 1:
		# family need follows how the household is doing; an evening together helps a little
		scores["family"] = (100.0 - float(n["family"])) * float(wt.get("family", 1.0)) * 0.3
	# money worries keep people from spending a night out
	if float(n["money_security"]) < 30.0:
		scores["out"] *= 0.6
	# a little of the Sim's own mood that day
	var k: int = 0
	for key in scores:
		scores[key] = float(scores[key]) + h01(cid, w.day, 40 + k) * 4.0
		k += 1
	var best: String = "home"
	var best_s: float = PRESSING
	for key in ["visit", "out", "rest", "volunteer", "family"]:
		if scores.has(key) and float(scores[key]) > best_s:
			best_s = float(scores[key])
			best = key
	var plan: Dictionary = {"day": w.day, "do": best, "with": -1, "lot": -1, "place": "", "spot": "", "why": ""}
	var when: String = "this afternoon" if off else "after work" if age >= 18 and str(c["job"]["kind"]) != "none" else "after school" if age < 18 and not LTCalendar.is_weekend(w.day) and not LTPeople._summer_break(w.day) else "this evening"
	match best:
		"visit":
			var f: Dictionary = _friend(w, c)
			if f.is_empty():
				# no close friend in town: go where people are
				_go_out(w, c, plan, pl, off, age)
				plan["do"] = "out"
				if str(plan["spot"]) == "home":
					plan["do"] = "home"
					plan["why"] = "%s, with no close friend in town and nowhere to go in this weather; calling family %s." % [_lonely_word(n), "today" if off else "tonight"]
				elif str(plan["spot"]) == "walk":
					plan["why"] = "%s, with no close friend in town; going for a walk to see who is out %s." % [_lonely_word(n), when]
				else:
					plan["why"] = "%s, with no close friend in town; going to %s %s to be around people." % [_lonely_word(n), plan["place"], when]
			else:
				plan["with"] = int(f["id"])
				plan["lot"] = int(w.hh(int(f["household"]))["lot"])
				plan["place"] = w.full_name(f)
				plan["why"] = "%s, going to see %s %s." % [_lonely_word(n), str(f["first_name"]), when]
		"out":
			_go_out(w, c, plan, pl, off, age)
			var mood: String = "Bored" if float(n["fun"]) < 60.0 else "Wants some fun"
			if str(plan["spot"]) == "home":
				plan["do"] = "home"
				plan["why"] = "%s, but the weather is bad and there is nowhere in town to go; a movie at home %s." % [mood, "today" if off else "tonight"]
			elif str(plan["spot"]) == "walk":
				plan["why"] = "%s, going for a walk around town %s." % [mood, when]
			else:
				plan["why"] = "%s, going to %s %s." % [mood, plan["place"], when]
		"rest":
			plan["why"] = "Worn out, staying in to rest %s." % ("today" if off else "tonight")
		"volunteer":
			plan["lot"] = int(vplace["lot"])
			plan["place"] = str(vplace["name"])
			plan["why"] = "Wants to feel useful, helping at %s %s." % [plan["place"], when]
		"family":
			plan["why"] = "Wants time with the family, staying home with them %s." % ("today" if off else "tonight")
		_:
			plan["why"] = "Nothing pressing; a quiet %s at home." % ("day" if off else "night")
	c["free"] = plan


static func _lonely_word(n: Dictionary) -> String:
	var s: float = float(n["social"])
	return "Feeling lonely" if s < 55.0 else "Missing company" if s < 75.0 else "In the mood for company"


## The closest friend or relative in town who lives somewhere else.
static func _friend(w: LTWorld, c: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_s: float = 30.0
	var my_h: int = int(c["household"])
	var me_age: int = w.age_years(c)
	for kk in c["rel"]:
		var r: Dictionary = c["rel"][kk]
		if str(r.get("kind", "")) == "spouse":
			continue
		var o: Dictionary = w.cit(int(kk))
		if o.is_empty() or not w.is_present(o) or int(o["household"]) == my_h or LTJustice.in_jail(w, o):
			continue
		var oa: int = w.age_years(o)
		if oa < 13 or (me_age >= 18) != (oa >= 18) and not ["parent", "child", "sibling"].has(str(r.get("kind", ""))):
			continue
		if int(w.hh(int(o["household"]))["lot"]) < 0:
			continue
		var s: float = float(r.get("affection", 0.0)) + h01(int(c["id"]) + int(kk), w.day, 51) * 10.0
		if s > best_s:
			best_s = s
			best = o
	return best


static func _go_out(w: LTWorld, c: Dictionary, plan: Dictionary, pl: Dictionary, off: bool, age: int) -> void:
	var cid: int = int(c["id"])
	var hobby: String = LTChoices.hobby_of(c)
	# a day off in good weather: the Sim's own hobby outdoors
	if off and not bool(pl["bad_wx"]) and age >= 10:
		if hobby == "fishing" and bool(pl["lake"]):
			plan["spot"] = "fishing"
			plan["place"] = "the lake"
			return
		if hobby == "hiking" and LTTerrain.has(w, "mountain"):
			plan["spot"] = "hiking"
			plan["place"] = "the mountain trail"
			return
		if hobby == "hunting" and LTChoices.hunting_open(w) and LTTerrain.has(w, "forest"):
			plan["spot"] = "hunting"
			plan["place"] = "the forest edge"
			return
	var bars: Array = pl["bars"]
	var cafes: Array = pl["cafes"]
	var sociable: bool = float(c["traits"]["sociability"]) >= 50.0
	var b: Dictionary = {}
	if age >= 21 and not bars.is_empty() and (sociable or cafes.is_empty()) and not off:
		b = bars[cid % bars.size()]
	elif not cafes.is_empty() and (bool(pl["bad_wx"]) or pl["park"].is_empty() or h01(cid, w.day, 61) < 0.5):
		b = cafes[cid % cafes.size()]
	elif age >= 21 and not bars.is_empty() and bool(pl["bad_wx"]):
		b = bars[cid % bars.size()]
	if not b.is_empty():
		plan["lot"] = int(b["lot"])
		plan["place"] = str(b["name"])
		plan["spot"] = "biz"
		return
	if not pl["park"].is_empty() and not bool(pl["bad_wx"]):
		plan["lot"] = int(pl["park"]["lot"])
		plan["place"] = str(w.lot(int(pl["park"]["lot"])).get("name", "the park"))
		plan["spot"] = "park"
		return
	plan["spot"] = "home" if bool(pl["bad_wx"]) else "walk"
	plan["place"] = "" if bool(pl["bad_wx"]) else "a walk around town"


static func _volunteer_place(w: LTWorld, c: Dictionary, pl: Dictionary) -> Dictionary:
	var vo: int = int(c.get("volunteer_org", -1))
	if vo >= 0:
		for f in LTFoundations.list(w):
			if int(f["id"]) == vo and str(f.get("status", "")) != "closed":
				var d: Dictionary = w.cit(int(f["founder"]))
				var lot: int = int(w.hh(int(d["household"]))["lot"]) if not d.is_empty() and w.is_present(d) else -1
				if lot >= 0:
					return {"lot": lot, "name": str(f["name"])}
	if not pl["school"].is_empty() and int(pl["school"].get("lot", -1)) >= 0:
		return {"lot": int(pl["school"]["lot"]), "name": "the school"}
	# an older neighbor who could use a hand
	for kk in c["rel"]:
		var r: Dictionary = c["rel"][kk]
		if str(r.get("kind", "")) != "neighbor":
			continue
		var o: Dictionary = w.cit(int(kk))
		if not o.is_empty() and w.is_present(o) and w.age_years(o) >= 65 and int(w.hh(int(o["household"]))["lot"]) >= 0:
			return {"lot": int(w.hh(int(o["household"]))["lot"]), "name": "%s's place" % w.full_name(o)}
	return {}


## The evening: what today's choice gave back.
static func apply(w: LTWorld, c: Dictionary) -> void:
	var fr: Dictionary = c.get("free", {})
	if fr.is_empty() or int(fr.get("day", -1)) != w.day:
		return
	var off: bool = day_off(w, c)
	var n: Dictionary = c["needs"]
	for g in GIVES.get(str(fr["do"]), []):
		n[g[0]] = float(n[g[0]]) + (float(g[2]) if off else float(g[1]))
	if str(fr["do"]) == "visit" and int(fr["with"]) >= 0:
		var o: Dictionary = w.cit(int(fr["with"]))
		if not o.is_empty() and w.is_present(o):
			o["needs"]["social"] = float(o["needs"]["social"]) + 5.0
			if c["rel"].has(int(o["id"])):
				var r: Dictionary = c["rel"][int(o["id"])]
				r["affection"] = minf(100.0, float(r.get("affection", 0.0)) + 0.5)
			if o["rel"].has(int(c["id"])):
				var r2: Dictionary = o["rel"][int(c["id"])]
				r2["affection"] = minf(100.0, float(r2.get("affection", 0.0)) + 0.5)


## The line for the Sim's card.
static func line(w: LTWorld, c: Dictionary) -> String:
	var fr: Dictionary = c.get("free", {})
	if fr.is_empty() or int(fr.get("day", -1)) != w.day:
		return ""
	return str(fr["why"])
