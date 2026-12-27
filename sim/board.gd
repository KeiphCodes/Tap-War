class_name LTBoard
extends RefCounted

## How a charity's board governs, as US nonprofits do: the founder names the
## first directors, and from then on the board chooses its own members by vote
## at a yearly meeting. Terms are two years and staggered, so the board never
## turns over at once. The board elects a chair and a treasurer (never the
## person who spends the money), sets the director's pay with the director out
## of the room, reviews the director every year and can replace them, and hires
## a successor when the director leaves.

const TERM_DAYS: int = 730
const MAX_SEATS: int = 7


## The person who runs the charity day to day: the founder until the board names
## someone else.
static func director_id(f: Dictionary) -> int:
	return int(f.get("director", f["founder"]))


## Sets up terms and officers for a charity founded before boards governed.
static func ensure(w: LTWorld, f: Dictionary) -> void:
	if f.has("terms"):
		return
	var terms: Dictionary = {}
	var i: int = 0
	for bid in f["board"]:
		# half the first board serves one year, half two, so terms stagger
		terms[str(bid)] = int(f["founded_day"]) + (TERM_DAYS if i % 2 == 0 else TERM_DAYS / 2)
		i += 1
	f["terms"] = terms
	f["last_meeting"] = int(f["founded_day"])
	f["review_strikes"] = 0
	f["noms"] = []
	elect_officers(w, f, false)


## How much a board member trusts someone, 0 to 100: what they know of them, or
## else what the town knows (kindness, care, a record).
static func trust(w: LTWorld, voter: Dictionary, who: Dictionary) -> float:
	if voter.is_empty() or who.is_empty():
		return 30.0
	var r: Dictionary = voter["rel"].get(int(who["id"]), {})
	var t: float = float(r.get("trust", 30.0 + float(who["traits"]["kindness"]) * 0.15 + float(who["traits"]["discipline"]) * 0.1))
	return clampf(t - float(LTJustice.record_count(who)) * 25.0, 0.0, 100.0)


## Members who vote: everyone seated who is in town, less anyone sitting out.
static func voters(w: LTWorld, f: Dictionary, sit_out: Array) -> Array:
	var out: Array = []
	for bid in f["board"]:
		if sit_out.has(int(bid)):
			continue
		var b: Dictionary = w.cit(int(bid))
		if w.is_present(b):
			out.append(b)
	return out


## A vote: each member scores the question in their own way; 50 or more is yes.
## A tie fails, as under Robert's Rules. {yes, no, passed}
static func vote(w: LTWorld, vs: Array, score: Callable) -> Dictionary:
	var yes: int = 0
	var no: int = 0
	for v in vs:
		if float(score.call(v)) + w.rng.randf_range(-8.0, 8.0) >= 50.0:
			yes += 1
		else:
			no += 1
	return {"yes": yes, "no": no, "passed": yes > no}


## The board votes on a nominee for a seat. Members vote by their trust in the
## nominee, and a little by trust in whoever nominated them.
static func elect_member(w: LTWorld, f: Dictionary, nominee: Dictionary, by: Dictionary = {}) -> Dictionary:
	ensure(w, f)
	if f["board"].has(int(nominee["id"])):
		return {"ok": false, "passed": false, "message": "%s is on the board already." % nominee["first_name"]}
	if f["board"].size() >= MAX_SEATS:
		return {"ok": false, "passed": false, "message": "Seven is plenty for a small charity."}
	var vs: Array = voters(w, f, [int(nominee["id"])])
	var r: Dictionary = vote(w, vs, func(v: Dictionary) -> float:
		var s: float = trust(w, v, nominee) * 0.8 + 15.0
		if not by.is_empty() and int(by["id"]) != int(v["id"]):
			s += (trust(w, v, by) - 50.0) * 0.2
		if f["donors"].has(str(nominee["id"])):
			s += 8.0
		return s)
	if vs.is_empty():
		r = {"yes": 0, "no": 0, "passed": true}
	if not bool(r["passed"]):
		LTFoundations._log(w, f, "The board voted %d to %d against seating %s." % [int(r["yes"]), int(r["no"]), w.full_name(nominee)])
		return {"ok": false, "passed": false, "yes": r["yes"], "no": r["no"], "message": "The board voted %d to %d against seating %s." % [int(r["yes"]), int(r["no"]), nominee["first_name"]]}
	f["board"].append(int(nominee["id"]))
	f["terms"][str(nominee["id"])] = w.day + TERM_DAYS
	LTFoundations._log(w, f, "The board voted %d to %d to seat %s for a two year term." % [int(r["yes"]), int(r["no"]), w.full_name(nominee)])
	w.log_sim(nominee, "Voted onto the board of %s." % f["name"], true)
	return {"ok": true, "passed": true, "yes": r["yes"], "no": r["no"], "message": "The board voted %d to %d to seat %s." % [int(r["yes"]), int(r["no"]), nominee["first_name"]]}


## The board votes on taking someone off it. Members weigh their trust in the
## member against their trust in whoever asked.
static func vote_remove(w: LTWorld, f: Dictionary, member: Dictionary, by: Dictionary) -> Dictionary:
	ensure(w, f)
	var vs: Array = voters(w, f, [int(member["id"])])
	var r: Dictionary = vote(w, vs, func(v: Dictionary) -> float:
		if int(v["id"]) == int(by["id"]):
			return 100.0
		return 50.0 + (trust(w, v, by) - trust(w, v, member)) * 0.6 - 8.0)
	var msg: String = "The board voted %d to %d %s %s from the board." % [int(r["yes"]), int(r["no"]), "to remove" if bool(r["passed"]) else "against removing", w.full_name(member)]
	LTFoundations._log(w, f, msg)
	if bool(r["passed"]):
		f["board"].erase(int(member["id"]))
		f["terms"].erase(str(member["id"]))
		if int(f["treasurer"]) == int(member["id"]) or int(f.get("chair", -1)) == int(member["id"]):
			elect_officers(w, f, true)
	return {"ok": bool(r["passed"]), "message": msg}


## The board elects a chair and a treasurer. The treasurer is never the director:
## the person spending the money does not keep the books.
static func elect_officers(w: LTWorld, f: Dictionary, log: bool = true) -> void:
	var dir: int = director_id(f)
	var best_chair: int = -1
	var bc: float = -1e9
	var best_t: int = -1
	var bt: float = -1e9
	for bid in f["board"]:
		var b: Dictionary = w.cit(int(bid))
		if not w.is_present(b):
			continue
		var standing: float = 0.0
		for oid in f["board"]:
			if int(oid) != int(bid):
				standing += trust(w, w.cit(int(oid)), b)
		# a chair who is not the director keeps the board independent
		standing -= 40.0 if int(bid) == dir and f["board"].size() > 2 else 0.0
		if standing > bc:
			bc = standing
			best_chair = int(bid)
		if int(bid) == dir and f["board"].size() > 1:
			continue
		var money: float = float(b["skills"].get("finance", 30.0)) + float(b["traits"]["discipline"]) * 0.5 + float(b["traits"]["honesty"]) * 0.2 + w.rng.randf_range(0.0, 8.0)
		if money > bt:
			bt = money
			best_t = int(bid)
	# on a board of three or more, the chair and the treasurer are two people
	if best_t == best_chair and f["board"].size() > 2:
		bt = -1e9
		for bid in f["board"]:
			var b2: Dictionary = w.cit(int(bid))
			if int(bid) == best_chair or int(bid) == dir or not w.is_present(b2):
				continue
			var m2: float = float(b2["skills"].get("finance", 30.0)) + float(b2["traits"]["discipline"]) * 0.5 + float(b2["traits"]["honesty"]) * 0.2
			if m2 > bt:
				bt = m2
				best_t = int(bid)
	var changed: bool = best_chair != int(f.get("chair", -1)) or best_t != int(f["treasurer"])
	f["chair"] = best_chair
	f["treasurer"] = best_t
	if log and changed and best_chair >= 0:
		LTFoundations._log(w, f, "The board elected %s chair and %s treasurer." % [w.full_name(w.cit(best_chair)), w.full_name(w.cit(best_t)) if best_t >= 0 else "no one"])


## Who could be asked to serve: the player's nominees first, then the biggest
## donors, then kind, steady people in town with a clean record.
static func _candidates(w: LTWorld, f: Dictionary) -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for k in f.get("noms", []):
		var o: Dictionary = w.cit(int(k))
		if w.is_present(o) and not f["board"].has(int(k)):
			out.append(o)
			seen[int(k)] = true
	var cands: Array = []
	for k in f["donors"]:
		var o2: Dictionary = w.cit(int(k))
		if w.is_present(o2) and not seen.has(int(k)) and not f["board"].has(int(k)) and w.age_years(o2) >= 21 and LTJustice.record_count(o2) == 0 and not f.get("banned", []).has(int(k)):
			cands.append([float(f["donors"][k]) / 100.0 + float(o2["traits"]["kindness"]), o2])
	if cands.size() < 4:
		for o3 in w.citizens:
			if w.is_present(o3) and not seen.has(int(o3["id"])) and not f["board"].has(int(o3["id"])) and w.age_years(o3) >= 25 and float(o3["traits"]["kindness"]) > 60.0 and LTJustice.record_count(o3) == 0 and not f.get("banned", []).has(int(o3["id"])) and not LTLife.plays(w, o3):
				cands.append([float(o3["traits"]["kindness"]) + float(o3["traits"]["sociability"]) * 0.3 + w.rng.randf_range(0.0, 20.0) - 50.0, o3])
	cands.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	for c in cands.slice(0, 6):
		out.append(c[1])
	return out


## Whether someone asked to serve says yes.
static func accepts(w: LTWorld, o: Dictionary, asker: Dictionary) -> bool:
	if LTLife.plays(w, o):
		return false
	var t: float = trust(w, o, asker) if not asker.is_empty() else 30.0
	var yes: float = 0.2 + float(o["traits"]["kindness"]) / 200.0 + t / 250.0 - (0.2 if float(o["needs"]["money_security"]) < 30.0 else 0.0)
	return w.rng.randf() < yes


## Fill one empty seat: someone is asked, says yes, and the board votes.
static func fill_seat(w: LTWorld, f: Dictionary) -> bool:
	var chair: Dictionary = w.cit(int(f.get("chair", f["founder"])))
	for o in _candidates(w, f).slice(0, 3):
		if not accepts(w, o, chair):
			continue
		if bool(elect_member(w, f, o, chair)["passed"]):
			f["noms"].erase(int(o["id"]))
			return true
	return false


## A seat that opens between meetings is filled by a vote when someone is found.
static func interim(w: LTWorld, f: Dictionary) -> void:
	ensure(w, f)
	if f["board"].size() < 3 and w.rng.randf() < 0.5:
		fill_seat(w, f)
	if not f["board"].has(int(f["treasurer"])) or not f["board"].has(int(f.get("chair", -1))) or int(f["treasurer"]) == director_id(f):
		elect_officers(w, f, true)


## Once a year: terms that end come up for a vote, empty seats are filled, the
## officers are elected, and the board reviews the director.
static func annual_meeting(w: LTWorld, f: Dictionary) -> void:
	ensure(w, f)
	if w.day - int(f["last_meeting"]) < 365:
		return
	f["last_meeting"] = w.day
	var notes: Array = []
	for bid in f["board"].duplicate():
		if w.day < int(f["terms"].get(str(bid), 0)):
			continue
		var b: Dictionary = w.cit(int(bid))
		if b.is_empty():
			continue
		var played_me: bool = LTLife.is_on(w) and int(bid) == LTLife.cid(w)
		if not played_me and int(bid) != int(f["founder"]) and w.rng.randf() < 0.2:
			f["board"].erase(int(bid))
			f["terms"].erase(str(bid))
			notes.append("%s stepped down at the end of their term" % w.full_name(b))
			continue
		var r: Dictionary = vote(w, voters(w, f, [int(bid)]), func(v: Dictionary) -> float: return trust(w, v, b) * 0.8 + (25.0 if int(bid) == int(f["founder"]) else 15.0))
		if bool(r["passed"]) or voters(w, f, [int(bid)]).is_empty():
			f["terms"][str(bid)] = w.day + TERM_DAYS
			notes.append("%s was voted to a new term, %d to %d" % [w.full_name(b), int(r["yes"]), int(r["no"])])
		else:
			f["board"].erase(int(bid))
			f["terms"].erase(str(bid))
			notes.append("%s was not voted back, %d to %d" % [w.full_name(b), int(r["yes"]), int(r["no"])])
			if played_me:
				LTLife.add_card(w, "c_info_vote", "Voted off the board of %s" % f["name"], "At the yearly meeting the other members voted %d to %d not to give you another term." % [int(r["no"]), int(r["yes"])], [["ok", "OK", ""]], {})
	var want: int = 5 if f.get("staff", []).size() >= 3 else 3
	var tries: int = 0
	while f["board"].size() < want and tries < 3:
		tries += 1
		fill_seat(w, f)
	elect_officers(w, f, true)
	review_director(w, f)
	if not notes.is_empty():
		LTFoundations._log(w, f, "Yearly board meeting: %s." % "; ".join(notes))


## The board reviews the director: the work done, the share of money that went to
## the mission, the filings, the bank. Two bad years and it votes on replacing them.
static func review_director(w: LTWorld, f: Dictionary) -> void:
	if not LTNonprofit.is_org(f):
		return
	var d: Dictionary = w.cit(director_id(f))
	if not w.is_present(d):
		return
	var y: Dictionary = f["last_yr"] if not f.get("last_yr", {}).is_empty() else f["yr"]
	var bad: float = 0.0
	var why: Array = []
	if LTNonprofit.program_ratio(y) < 0.6:
		bad += 1.0
		why.append("only %d%% of spending reached the mission" % int(LTNonprofit.program_ratio(y) * 100.0))
	if int(f["filings_missed"]) > 0:
		bad += 1.0
		why.append("an IRS filing was missed")
	if w.day < int(f["scandal_until"]):
		bad += 1.5
		why.append("the charity was in the news for the wrong reasons")
	if float(f["reputation"]) < 0.3:
		bad += 0.5
		why.append("donors have cooled")
	if w.ledger.bal(LTFoundations.acct(f)) < int(f.get("last_month_out", 0)):
		bad += 0.5
		why.append("less than a month of costs in the bank")
	if bad < 1.0:
		f["review_strikes"] = 0
		LTFoundations._log(w, f, "The board reviewed %s's year as director and kept them on." % w.full_name(d))
		return
	f["review_strikes"] = int(f["review_strikes"]) + 1
	LTFoundations._log(w, f, "The board reviewed %s's year as director and raised concerns: %s." % [w.full_name(d), ", ".join(why)])
	if LTLife.is_on(w) and int(d["id"]) == LTLife.cid(w) and int(f["review_strikes"]) == 1:
		LTLife.add_card(w, "c_info_review", "The board is worried about %s" % f["name"], "At the yearly review the board raised concerns: %s. Another year like this and they will vote on replacing you as director." % ", ".join(why), [["ok", "OK", ""]], {})
	if int(f["review_strikes"]) < 2:
		return
	var r: Dictionary = vote(w, voters(w, f, [int(d["id"])]), func(v: Dictionary) -> float: return 40.0 + bad * 15.0 - (trust(w, v, d) - 50.0) * 0.5)
	if not bool(r["passed"]):
		LTFoundations._log(w, f, "The board voted %d to %d to keep %s as director for one more year." % [int(r["yes"]), int(r["no"]), w.full_name(d)])
		return
	replace_director(w, f, "the board voted %d to %d to replace them: %s" % [int(r["yes"]), int(r["no"]), ", ".join(why)])


## The director leaves the job (the board's vote, or they are gone), and the board
## looks for someone new.
static func replace_director(w: LTWorld, f: Dictionary, why: String) -> void:
	var d: Dictionary = w.cit(director_id(f))
	if w.is_present(d) and str(d["job"]["kind"]) == "nonprofit" and int(d["job"]["employer"]) == int(f["id"]):
		LTPeople.clear_job(w, d)
		w.log_sim(d, "No longer executive director of %s: %s." % [f["name"], why], true)
	LTFoundations._log(w, f, "%s is no longer director: %s." % [w.full_name(d) if not d.is_empty() else "The director", why])
	w.chronicle_add("%s is looking for a new executive director: %s." % [f["name"], why], "charity", true, [])
	f["director"] = -1
	f["review_strikes"] = 0


## When there is no director (the founder left, died or was replaced), the board
## hires one: it looks at people in town with the skill, offers what similar
## charities pay, and votes. Until then the chair runs it unpaid.
static func succession(w: LTWorld, f: Dictionary) -> void:
	ensure(w, f)
	var did: int = director_id(f)
	var d: Dictionary = w.cit(did) if did >= 0 else {}
	# a hired director who took another job (or opened a business) has left the
	# post, even if they still live in town: the board has to notice and hire
	if did >= 0 and w.is_present(d) and LTNonprofit.is_org(f) and not bool(f.get("director_unpaid", false)) and not LTLife.plays(w, d) and did != int(f["founder"]):
		if not (str(d["job"]["kind"]) == "nonprofit" and int(d["job"]["employer"]) == int(f["id"])):
			replace_director(w, f, "%s left the job" % w.full_name(d))
			did = -1
			d = {}
	if did >= 0 and w.is_present(d) and not LTJustice.in_jail(w, d):
		return
	if did >= 0 and did == int(f["founder"]):
		replace_director(w, f, "%s left" % (w.full_name(d) if not d.is_empty() else "the founder"))
	if not LTNonprofit.is_org(f):
		f["director"] = int(f.get("chair", -1)) if f["board"].has(int(f.get("chair", -1))) else (int(f["board"][0]) if not f["board"].is_empty() else -1)
		return
	var salary: int = maxi(int(f["ceo_salary"]), int(float(LTNonprofit.pay_ceiling(w, f)) * 0.8) / 100000 * 100000)
	var bill: int = int(float(salary) / 12.0 * (1.0 + LTNonprofit.PAYROLL_LOAD))
	if w.ledger.bal(LTFoundations.acct(f)) < bill * 3 or salary < LTMoney.dollars(30000.0):
		# no money for a paid director yet: the chair holds it together
		var ch: int = int(f.get("chair", -1))
		f["director"] = -1
		if f["board"].has(ch) and w.rng.randf() < 0.1:
			f["director"] = ch
			f["director_unpaid"] = true
			LTFoundations._log(w, f, "%s, the board chair, will run the charity unpaid until it can hire." % w.full_name(w.cit(ch)))
			elect_officers(w, f, true)
		return
	var best: Dictionary = {}
	var bs: float = -1e9
	for o in w.citizens:
		if not w.is_present(o) or w.age_years(o) < 25 or bool(o["retired"]) or LTLife.plays(w, o) or LTJustice.record_count(o) > 0:
			continue
		var kind: String = str(o["job"]["kind"])
		if kind == "owner" or kind == "nonprofit" or not o["owns"].is_empty():
			continue
		if kind != "none" and int(o["job"]["daily_wage"]) * 260 >= salary:
			continue
		var sc: float = float(o["skills"].get("management", 20.0)) + float(o["skills"].get("finance", 20.0)) * 0.4 + float(o["traits"]["kindness"]) * 0.2 + w.rng.randf_range(0.0, 10.0)
		if sc > bs:
			bs = sc
			best = o
	if best.is_empty() or bs < 40.0:
		return
	var r: Dictionary = vote(w, voters(w, f, []), func(v: Dictionary) -> float: return 30.0 + bs * 0.4 + (trust(w, v, best) - 30.0) * 0.3)
	if not bool(r["passed"]):
		LTFoundations._log(w, f, "The board interviewed %s for director and voted %d to %d against." % [w.full_name(best), int(r["yes"]), int(r["no"])])
		return
	if str(best["job"]["kind"]) != "none":
		LTEconomy.leave_job(w, best, "to run %s" % f["name"])
	f["ceo_salary"] = salary
	f["ceo_pay_day"] = w.day
	f["director"] = int(best["id"])
	f["director_unpaid"] = false
	LTPeople.set_job(w, best, "nonprofit", int(f["id"]), "executive director", salary / 260, "management")
	elect_officers(w, f, true)
	LTFoundations._log(w, f, "The board voted %d to %d to hire %s as executive director at %s a year." % [int(r["yes"]), int(r["no"]), w.full_name(best), LTMoney.fmt(salary)])
	w.log_sim(best, "Hired by the board of %s as executive director at %s a year." % [f["name"], LTMoney.fmt(salary)], true)
	w.chronicle_add("%s hired %s as its new executive director." % [f["name"], w.full_name(best)], "charity", true, [int(best["id"])])


## The board votes on the director's pay. The director is out of the room; the
## others have what similar charities pay in front of them, and the bank balance.
static func vote_pay(w: LTWorld, f: Dictionary, d: Dictionary, salary: int) -> Dictionary:
	ensure(w, f)
	var cap: int = LTNonprofit.pay_ceiling(w, f)
	var old: int = int(f["ceo_salary"])
	var raise: float = 0.0 if old <= 0 else float(salary - old) / float(old)
	var burn: int = maxi(1, int(f.get("last_month_out", 0)) + int(float(salary) / 12.0))
	var months: float = float(w.ledger.bal(LTFoundations.acct(f))) / float(burn)
	var vs: Array = voters(w, f, [int(d["id"])])
	var why: Array = ["Similar charities this size pay about %s." % LTMoney.fmt(cap)]
	if raise > 0.06:
		why.append("A %d%% raise is more than the board gives in a year." % int(raise * 100.0))
	if months < 4.0:
		why.append("The bank holds about %.1f months of costs." % months)
	var r: Dictionary = vote(w, vs, func(v: Dictionary) -> float:
		var s: float = 70.0
		s -= maxf(0.0, float(salary) / float(maxi(1, cap)) - 0.8) * 120.0
		s -= maxf(0.0, raise - 0.04) * 250.0
		s += 8.0 if months > 6.0 else (-18.0 if months < 3.0 else 0.0)
		s += (trust(w, v, d) - 50.0) * 0.2
		s -= (float(v["traits"]["discipline"]) - 50.0) * 0.1
		return s)
	if vs.is_empty():
		r = {"yes": 0, "no": 0, "passed": true}
		why = ["No other member was there to vote; the state wants at least three."]
	LTFoundations._log(w, f, "With %s out of the room, the board voted %d to %d %s a salary of %s. Comparable pay: about %s." % [w.full_name(d), int(r["yes"]), int(r["no"]), "for" if bool(r["passed"]) else "against", LTMoney.fmt(salary), LTMoney.fmt(cap)])
	r["why"] = " ".join(why)
	return r
