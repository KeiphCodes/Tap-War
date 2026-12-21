class_name LTLifeD
extends RefCounted
## Living as a Sim, part d: trouble at home stops the clock and asks what to do.
##
## Whatever the stop setting, when something happens to the player's own
## household (rent paid short, an eviction notice, the power cut off, a trip to
## the food pantry, a debt gone to collections, a job lost or found) the game
## stops and offers two or three real choices. Everything else in town can wait.

## Story lines that mean trouble or news at home, and the card each one raises.
const TRIGGERS: Array = [
	["month(s) behind", "d_rent"],
	["Got an eviction notice", "d_evict"],
	["Evicted by", "d_evicted"],
	["Could not pay the full utility bill", "d_util"],
	["shut off the utilities", "d_util"],
	["food pantry", "d_pantry"],
	["Missed the ", "d_debt"],
	["Laid off from", "d_job_lost"],
	["Lost the job", "d_job_lost"],
	["Hired at ", "d_job_new"],
	["Found work outside town", "d_job_new"],
	["Took a job in", "d_job_new"],
]

const OUT_OF_TOWN_LOOK: int = 14   # days between offers from the next town over


static func on_log(w: LTWorld, c: Dictionary, text: String) -> void:
	var me: Dictionary = LTLife.me(w)
	if me.is_empty() or w.age_years(me) < 18 or not w.is_present(me):
		return
	if int(c.get("household", -2)) != int(me["household"]):
		return
	for t in TRIGGERS:
		if text.contains(str(t[0])):
			_raise(w, me, c, str(t[1]), text)
			return


static func _unemployed(c: Dictionary) -> bool:
	return str(c["job"]["kind"]) == "none" and not bool(c["retired"])


static func _who(w: LTWorld, me: Dictionary, c: Dictionary) -> String:
	return "You" if int(c["id"]) == int(me["id"]) else str(c["first_name"])


static func _raise(w: LTWorld, me: Dictionary, c: Dictionary, kind: String, text: String) -> void:
	var h: Dictionary = w.hh(int(me["household"]))
	var short: int = maxi(0, LTPeople.monthly_bills(w, h) - w.cash(me))
	var opts: Array = []
	var title: String = ""
	var body: String = "%s: %s" % [_who(w, me, c), text]
	var helpers: Array = family_helpers(w, me, maxi(short, LTMoney.dollars(300.0)))
	var help_opt: Array = ["family", "Ask family or a friend for help", "%s might cover it." % helpers[0]["first_name"] if not helpers.is_empty() else "Nobody close has much to spare, but you can ask."]
	var cheaper: Dictionary = cheaper_place(w, me)
	match kind:
		"d_rent", "d_evict":
			var owed: int = int(h["rent"]) * maxi(1, int(h["rent_late"]))
			title = "You are behind on rent" if kind == "d_rent" else "Eviction notice"
			body += " You owe about %s; cash on hand %s." % [LTMoney.fmt(owed), LTMoney.fmt(w.cash(me))]
			if w.cash(me) >= owed:
				opts.append(["pay_rent", "Pay what you owe now", "%s to the landlord. Clears the late months." % LTMoney.fmt(owed)])
			opts.append(help_opt)
			if not cheaper.is_empty():
				opts.append(["cheaper", "Move somewhere cheaper", "%s on %s at %s a month." % [str(cheaper["what"]).capitalize(), LTGeography.lot_label(w, int(cheaper["lot"])), LTMoney.fmt(int(cheaper["rent"]))]])
			if _unemployed(me):
				opts.append(["outside", "Take work in the next town", "A job with a commute: gas and time, but a paycheck."])
			else:
				opts.append(["loan", "Ask the bank for a small loan", "The bank looks at your credit and income."])
		"d_evicted":
			title = "You lost your home"
			opts.append(help_opt)
			if not cheaper.is_empty():
				opts.append(["cheaper", "Rent the cheapest place open", "%s at %s a month; first month and deposit up front." % [str(cheaper["what"]).capitalize(), LTMoney.fmt(int(cheaper["rent"]))]])
			opts.append(["ok", "Get by for now", "Shelter beds, a car or a couch."])
		"d_util":
			var util: int = LTPeople.utilities(w, h) + (LTMoney.dollars(75.0) if bool(h.get("shutoff", false)) else 0)
			title = "The power is shut off" if bool(h.get("shutoff", false)) else "The utility bill is past due"
			if w.cash(me) >= util:
				opts.append(["pay_util", "Pay the bill now", "%s%s." % [LTMoney.fmt(util), " with the reconnection fee" if bool(h.get("shutoff", false)) else ""]])
			opts.append(help_opt)
			opts.append(["ok", "Wait until payday", "Two short months and the power company cuts it off."])
		"d_pantry":
			title = "A trip to the food pantry"
			opts.append(["ok", "Take the help and get through the week", "No shame in it; the church runs it for this."])
			opts.append(help_opt)
			if _unemployed(me):
				opts.append(["outside", "Take work in the next town", "A job with a commute."])
		"d_debt":
			title = "A payment was missed"
			var bad: Dictionary = worst_debt(w, me)
			if not bad.is_empty() and w.cash(me) >= LTFinance.min_due(bad):
				opts.append(["pay_debt", "Catch up on it now", "Pay %s to %s." % [LTMoney.fmt(LTFinance.min_due(bad)), LTFinance.creditor_name(w, bad)]])
			opts.append(help_opt)
			opts.append(["ok", "Let it ride for now", "Late fees and credit damage pile up; at four missed it goes to collections."])
		"d_job_lost":
			title = "%s lost a job" % ("You" if int(c["id"]) == int(me["id"]) else c["first_name"])
			if int(c["id"]) == int(me["id"]):
				opts.append(["search", "Start looking right away", "Apply in town every week until something comes up."])
				opts.append(["outside", "Take work in the next town", "A job with a commute, starting now."])
				opts.append(["rest", "Take a few weeks off", "Unemployment pays while you look."])
			else:
				opts.append(["ok", "Tighten the budget", "One paycheck until they find work."])
				opts.append(help_opt)
		"d_job_new":
			title = "%s got a job" % ("You" if int(c["id"]) == int(me["id"]) else c["first_name"])
			body = "%s: %s Pay: %s a day." % [_who(w, me, c), text, LTMoney.fmt(int(c["job"]["daily_wage"]))]
			opts.append(["ok", "Take it", "Start Monday."])
			if int(c["id"]) == int(me["id"]):
				opts.append(["decline", "Turn it down", "Keep looking for something better."])
	if opts.is_empty():
		return
	LTLife.add_card(w, kind, title, body, opts.slice(0, 3), {"cid": int(c["id"])})


## Family and friends who could lend or give: kind, close, and with money to spare.
static func family_helpers(w: LTWorld, c: Dictionary, need: int) -> Array:
	var out: Array = []
	for k in c["rel"]:
		var o: Dictionary = w.cit(int(k))
		if o.is_empty() or not w.is_present(o) or w.age_years(o) < 18 or int(o["household"]) == int(c["household"]):
			continue
		var rel: Dictionary = c["rel"][k]
		var close: bool = ["parent", "child", "sibling", "spouse"].has(str(rel.get("kind", ""))) or float(rel.get("trust", 0.0)) > 55.0
		if close and w.cash(o) > need * 2:
			out.append(o)
	out.sort_custom(func(a, b): return w.cash(a) > w.cash(b))
	return out


static func cheaper_place(w: LTWorld, c: Dictionary) -> Dictionary:
	var h: Dictionary = w.hh(int(c["household"]))
	if str(h["tenure"]) == "own":
		return {}
	var now: int = int(h["rent"]) if int(h["lot"]) >= 0 else 999999999
	for r in LTLife.rentals(w, c):
		if int(r["rent"]) < now:
			return r
	return {}


static func worst_debt(w: LTWorld, c: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	for d in LTFinance.debts_of(w, "p", int(c["id"])):
		if LTFinance.is_active(d) and int(d["missed"]) > int(best.get("missed", 0)):
			best = d
	return best


## Work in the next town: a real offer the player can take, with the commute.
static func outside_offer(w: LTWorld, c: Dictionary) -> Dictionary:
	var j: Dictionary = LTPeople.pick_outside_job(w, c)
	var wage: int = LTPeople._outside_wage(w, c, j)
	var commute: int = LTMoney.dollars(14.0)   # gas and wear for about 40 miles a day
	return {"title": str(j["title"]), "skill": str(j["skill"]), "wage": wage, "commute": commute, "net": wage - commute}


static func take_outside(w: LTWorld, c: Dictionary, offer: Dictionary = {}) -> Dictionary:
	if not _unemployed(c) and str(c["job"]["kind"]) != "none":
		LTEconomy.leave_job(w, c, "took a job in the next town")
	if offer.is_empty():
		offer = outside_offer(w, c)
	if not bool(w.hh(int(c["household"]))["car"]) and not LTCivic.bus_available(w):
		return {"ok": false, "message": "The next town is 40 miles away and you have no car and no bus. Buy a used car first."}
	LTPeople.set_job(w, c, "outside", -1, str(offer["title"]), int(offer["wage"]), str(offer["skill"]))
	LTLife.L(w)["searching"] = false
	w.log_sim(c, "Took a job in the next town as a %s at %s a day, about %s a day of it gone to the commute." % [offer["title"], LTMoney.fmt(int(offer["wage"])), LTMoney.fmt(int(offer["commute"]))], true)
	return {"ok": true, "message": "You start as a %s in the next town: %s a day before the drive." % [offer["title"], LTMoney.fmt(int(offer["wage"]))]}


static func _ask_family(w: LTWorld, me: Dictionary, need: int) -> Dictionary:
	for o in family_helpers(w, me, need):
		var rel: Dictionary = me["rel"].get(int(o["id"]), {})
		var p: float = 0.3 + float(o["traits"]["kindness"]) / 200.0 + float(rel.get("trust", 30.0)) / 250.0 - float(o["traits"]["greed"]) / 400.0
		if w.rng.randf() < p:
			var amt: int = mini(need, w.cash(o) / 3)
			var gift: bool = float(o["traits"]["kindness"]) > 60.0
			w.ledger.pay(w.acct_p(o), w.acct_p(me), amt, "family_help")
			if not gift:
				LTFinance.new_debt(w, "p", int(me["id"]), "person", int(o["id"]), "family_loan", amt, 0.0, 24, "", -1, [])
			LTPeople.relate_event(w, o, me, str(rel.get("kind", "friend")), 4.0, 6.0)
			w.log_sim(me, "%s %s %s to get through." % [w.full_name(o), "gave" if gift else "lent", LTMoney.fmt(amt)], true)
			w.log_sim(o, "%s %s %s to get through a hard month." % ["Gave" if gift else "Lent", w.full_name(me), LTMoney.fmt(amt)], true)
			return {"ok": true, "message": "%s %s you %s%s." % [o["first_name"], "gave" if gift else "lent", LTMoney.fmt(amt), "" if gift else ", to pay back over two years"]}
		w.log_sim(me, "Asked %s for help with the bills. They said they could not." % w.full_name(o), false)
	me["needs"]["respect"] = float(me["needs"]["respect"]) - 4.0
	return {"ok": false, "message": "Nobody you asked could help this time."}


static func resolve_d(w: LTWorld, me: Dictionary, card: Dictionary, key: String) -> Dictionary:
	var h: Dictionary = w.hh(int(me["household"]))
	var c: Dictionary = w.cit(int(card.get("data", {}).get("cid", me["id"])))
	match key:
		"ok":
			return {"ok": true, "message": "Done."}
		"family":
			return _ask_family(w, me, maxi(LTMoney.dollars(300.0), LTPeople.monthly_bills(w, h) - w.cash(me)))
		"pay_rent":
			var owed: int = int(h["rent"]) * maxi(1, int(h["rent_late"]))
			var l: Dictionary = w.lot(int(h["lot"]))
			var to_acct: String = "outside"
			if not l.is_empty() and str(l["owner_kind"]) == "business":
				to_acct = w.acct_b(w.biz(int(l["owner_id"])))
			var paid: int = w.household_pay(h, to_acct, owed, "rent")
			if paid >= owed:
				h["rent_late"] = 0
				h.erase("evict_notice")
				w.log_sim(me, "Paid the %s owed in back rent. The landlord is satisfied." % LTMoney.fmt(paid), true)
				return {"ok": true, "message": "Paid %s. You are caught up." % LTMoney.fmt(paid)}
			return {"ok": false, "message": "Paid %s of %s." % [LTMoney.fmt(paid), LTMoney.fmt(owed)]}
		"pay_util":
			var util: int = LTPeople.utilities(w, h) + (LTMoney.dollars(75.0) if bool(h.get("shutoff", false)) else 0)
			var pu: int = w.household_pay(h, "outside", util, "utilities")
			if pu >= util:
				h["util_late"] = 0
				if bool(h.get("shutoff", false)):
					h["shutoff"] = false
					w.log_sim(me, "Paid the past due utility bill and the reconnection fee. The lights are back on.", true)
				return {"ok": true, "message": "Paid. The account is current."}
			return {"ok": false, "message": "Could only pay %s." % LTMoney.fmt(pu)}
		"pay_debt":
			var d: Dictionary = worst_debt(w, me)
			if d.is_empty():
				return {"ok": true, "message": "Nothing is behind."}
			var due: int = LTFinance.min_due(d)
			var pd: int = w.ledger.pay(w.acct_p(me), LTFinance.creditor_acct(w, d), due, "loan_payment")
			d["balance"] = maxi(0, int(d["balance"]) - pd)
			if pd >= due:
				d["missed"] = maxi(0, int(d["missed"]) - 1)
				LTFinance._dhist(w, d, "Caught up a missed payment of %s." % LTMoney.fmt(pd))
			return {"ok": true, "message": "Paid %s to %s." % [LTMoney.fmt(pd), LTFinance.creditor_name(w, d)]}
		"cheaper":
			var r: Dictionary = cheaper_place(w, me)
			if r.is_empty():
				return {"ok": false, "message": "Nothing cheaper is open."}
			return LTLife.rent(w, me, int(r["lot"]), int(r["unit"]))
		"loan":
			var before: int = LTFinance.debts_of(w, "p", int(me["id"])).size()
			LTFinance.personal_loan(w, me, "behind on the bills")
			if LTFinance.debts_of(w, "p", int(me["id"])).size() > before:
				return {"ok": true, "message": "The bank lent you the money."}
			return {"ok": false, "message": "The bank said no."}
		"search":
			LTLife.L(w)["searching"] = true
			LTPeople._job_search(w, me)
			if str(me["job"]["kind"]) != "none":
				return {"ok": true, "message": "You found work: %s." % me["job"]["title"]}
			return {"ok": true, "message": "You are looking. Each week you apply where there are openings."}
		"rest":
			LTLife.L(w)["searching"] = false
			me["needs"]["fun"] = minf(100.0, float(me["needs"]["fun"]) + 10.0)
			return {"ok": true, "message": "You take a few weeks. Turn job hunting on from the Work page."}
		"outside":
			return take_outside(w, me)
		"decline":
			LTEconomy.leave_job(w, me, "turned the offer down to keep looking")
			LTLife.L(w)["searching"] = true
			return {"ok": true, "message": "You turned it down and keep looking."}
	return {"ok": true, "message": "Done."}


## Openings in the next towns, refreshed every two weeks: three real offers with
## the drive figured in. The employer still decides when you apply.
static func outside_offers(w: LTWorld, c: Dictionary) -> Array:
	var lf: Dictionary = LTLife.L(w)
	if w.day - int(lf.get("out_day", -999)) >= OUT_OF_TOWN_LOOK or lf.get("out_offers", []).is_empty():
		var offers: Array = []
		var seen: Array = []
		for i in 6:
			var o: Dictionary = outside_offer(w, c)
			if seen.has(str(o["title"])):
				continue
			seen.append(str(o["title"]))
			offers.append(o)
			if offers.size() >= 3:
				break
		lf["out_offers"] = offers
		lf["out_day"] = w.day
	return lf["out_offers"]


static func act_d(w: LTWorld, c: Dictionary, a: Dictionary) -> Dictionary:
	match str(a.get("do", "")):
		"take_outside":
			var offers: Array = outside_offers(w, c)
			var i: int = int(a.get("idx", -1))
			if i < 0 or i >= offers.size():
				return {"ok": false, "message": "That opening has been filled."}
			var o: Dictionary = offers[i]
			# the employer looks at schooling, the record and the credit report
			var p: float = 0.55 + float(c["education"]) * 0.003 + float(c["skills"].get(str(o["skill"]), 0)) * 0.004 - float(c["credit"]["collections"]) * 0.08 - (0.2 if LTJustice.record_count(c) > 0 else 0.0)
			offers.remove_at(i)
			if w.rng.randf() >= clampf(p, 0.1, 0.95):
				w.log_sim(c, "Applied to be a %s in the next town. They hired someone else." % o["title"], false)
				return {"ok": false, "message": "They hired someone else. Other openings come up every couple of weeks."}
			return take_outside(w, c, o)
	return {"ok": false, "message": "Unknown life action."}
