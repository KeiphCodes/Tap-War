class_name LTLifeC
extends RefCounted
## Living as a Sim, part c: land, a house built your way, a business laid out
## your way, and a charity you run by hand.
##
## Everything goes through the same rules as everyone in town. Land costs what
## the seller asks and a land loan wants 30% down. A house is priced room by room
## (LTHomes) and a construction loan covers at most 80% of land and house
## together. Contractors bid; you pick one. A business building is priced by the
## square foot plus what you add (LTBuildings), and the bank reads the plan the
## same way it reads anyone's. The game says what a home or business needs; more
## than that is your call and your money.

const LAND_DOWN: float = 0.3
const LAND_YEARS: int = 10
const LAND_CLOSING: int = 50000        # title search, deed and recording
const PERMITS: int = 600000            # building permit, survey, water and sewer taps, power hookup
const BUILD_CONTINGENCY: float = 0.1   # the bank holds back 10% for overruns


static func _lf(w: LTWorld) -> Dictionary:
	return LTLife.L(w)


# ================================================================ land

## Empty lots anyone can buy now: the city's, and ones people have listed.
static func land_for_sale(w: LTWorld, c: Dictionary) -> Array:
	var out: Array = []
	for l in w.lots:
		if str(l["use"]) != "empty" or bool(l.get("removed", false)) or not LTGeography.connected(w, int(l["id"])):
			continue
		if ["civic", "park"].has(str(l["zone"])):
			continue
		var price: int = -1
		var seller: String = ""
		if str(l["owner_kind"]) == "city" and not bool(l.get("hold", false)) and not bool(l.get("lease_only", false)):
			price = LTGeography.asking_price(w, int(l["id"]))
			seller = "the city"
		elif l.has("for_sale") and not (str(l["owner_kind"]) == "sim" and int(l["owner_id"]) == int(c["id"])):
			price = int(l["for_sale"])
			seller = "an owner" if str(l["owner_kind"]) != "business" else str(w.biz(int(l["owner_id"])).get("name", "a business"))
			if str(l["owner_kind"]) == "sim":
				seller = w.full_name(w.cit(int(l["owner_id"])))
		if price < 0:
			continue
		out.append({"lot": int(l["id"]), "price": price, "zone": str(l["zone"]), "seller": seller, "label": LTGeography.lot_label(w, int(l["id"])), "sqft": int(LTGeography.lot_area(l) * LTHomes.M2)})
	out.sort_custom(func(a, b): return int(a["price"]) < int(b["price"]))
	return out.slice(0, 40)


## Land the Sim owns: empty lots, and lots with a house of theirs going up.
static func my_land(w: LTWorld, c: Dictionary) -> Array:
	var out: Array = []
	for l in w.lots:
		if str(l["owner_kind"]) == "sim" and int(l["owner_id"]) == int(c["id"]) and not bool(l.get("removed", false)) and ["empty", "site", "reserved"].has(str(l["use"])):
			out.append(l)
	return out


static func land_debt(w: LTWorld, lot_id: int) -> Dictionary:
	for d in w.debts:
		if int(d.get("collateral_lot", -1)) == lot_id and str(d["type"]) == "land_loan" and LTFinance.is_active(d):
			return d
	return {}


## What buying a lot would take, without asking the bank yet.
static func land_terms(w: LTWorld, c: Dictionary, price: int) -> Dictionary:
	var score: int = LTFinance._score(w, c)
	var rate: float = LTFinance.bank_rate(w, "mortgage", maxi(score, 600)) + 0.015
	var down: int = int(float(price) * LAND_DOWN)
	var loan: int = price - down
	return {"down": down, "loan": loan, "rate": rate, "payment": LTFinance.amortized_payment(loan, rate, LAND_YEARS * 12), "closing": LAND_CLOSING}


static func buy_land(w: LTWorld, c: Dictionary, lot_id: int, loan: bool) -> Dictionary:
	if w.age_years(c) < 18:
		return {"ok": false, "message": "You have to be 18 to sign a deed."}
	var spot: Dictionary = {}
	for s in land_for_sale(w, c):
		if int(s["lot"]) == lot_id:
			spot = s
	if spot.is_empty():
		return {"ok": false, "message": "That lot is not for sale."}
	var l: Dictionary = w.lot(lot_id)
	var price: int = int(spot["price"])
	var seller: String = LTCivic.owner_acct(w, l)
	if not loan:
		if w.cash(c) < price + LAND_CLOSING:
			return {"ok": false, "message": "The lot is %s and closing is %s. You have %s." % [LTMoney.fmt(price), LTMoney.fmt(LAND_CLOSING), LTMoney.fmt(w.cash(c))]}
		LTCivic.property_sale(w, w.acct_p(c), seller, price, lot_id)
	else:
		var t: Dictionary = land_terms(w, c, price)
		if w.cash(c) < int(t["down"]) + LAND_CLOSING:
			return {"ok": false, "message": "A land loan wants %d%% down: %s, plus %s closing. You have %s." % [int(LAND_DOWN * 100.0), LTMoney.fmt(int(t["down"])), LTMoney.fmt(LAND_CLOSING), LTMoney.fmt(w.cash(c))]}
		var dec: Dictionary = LTFinance.bank_decision(w, c, "mortgage", int(t["loan"]), LTFinance.monthly_income(w, c))
		if not bool(dec["ok"]) or LTFinance._score(w, c) < 640:
			var why: String = str(dec.get("reason", "")) if not bool(dec["ok"]) else "land loans need a credit score of 640"
			w.log_sim(c, "Asked the bank for a land loan on %s. The answer was no: %s." % [LTGeography.lot_label(w, lot_id), why], true)
			return {"ok": false, "message": "The bank said no to a land loan: %s." % why}
		var paid: int = w.ledger.pay(w.acct_p(c), seller, int(t["down"]), "property_sales")
		var d: Dictionary = LTFinance.new_debt(w, "p", int(c["id"]), "bank", -1, "land_loan", int(t["loan"]), float(t["rate"]), LAND_YEARS * 12, "land", lot_id, [])
		LTLoans.attach(w, d, "Land loan, %d years" % LAND_YEARS, "personal")
		LTFinance.fund_loan(w, d, seller, int(t["loan"]))
		LTCivic.transfer_tax(w, seller, paid + int(t["loan"]), lot_id)
		w.bank["lent_12m"] = int(w.bank["lent_12m"]) + int(t["loan"])
	LTServices.spend(w, w.acct_p(c), "legal", LAND_CLOSING, lot_id, c)
	l["owner_kind"] = "sim"
	l["owner_id"] = int(c["id"])
	l["bought_for"] = price
	l.erase("for_sale")
	w.log_sim(c, "Bought %s (%s zoning) for %s%s." % [LTGeography.lot_label(w, lot_id), l["zone"], LTMoney.fmt(price), " with a land loan" if loan else " in cash"], true)
	w.chronicle_add("%s bought %s." % [w.full_name(c), LTGeography.lot_label(w, lot_id)], "housing", false, [c["id"]])
	return {"ok": true, "message": "You own %s now." % LTGeography.lot_label(w, lot_id)}


static func list_land(w: LTWorld, c: Dictionary, lot_id: int, price: int) -> Dictionary:
	var l: Dictionary = w.lot(lot_id)
	if l.is_empty() or str(l["owner_kind"]) != "sim" or int(l["owner_id"]) != int(c["id"]) or str(l["use"]) != "empty":
		return {"ok": false, "message": "That is not empty land of yours."}
	if price <= 0:
		l.erase("for_sale")
		return {"ok": true, "message": "Took %s off the market." % LTGeography.lot_label(w, lot_id)}
	l["for_sale"] = price
	l["listed_day"] = w.day
	if not l.has("bought_for"):
		l["bought_for"] = int(l["value"])
	return {"ok": true, "message": "Listed %s for %s." % [LTGeography.lot_label(w, lot_id), LTMoney.fmt(price)]}


## A buyer may come along for listed land: about as often as investors and
## builders look, more often when the price is near what the land is worth.
static func _land_buyers(w: LTWorld, c: Dictionary) -> void:
	for l in my_land(w, c):
		if not l.has("for_sale") or str(l["use"]) != "empty":
			continue
		var ratio: float = float(l["for_sale"]) / maxf(1.0, float(l["value"]))
		var chance: float = clampf(0.25 - (ratio - 1.0) * 0.6, 0.0, 0.35) * clampf(float(w.alive_count()) / 200.0, 0.3, 1.5)
		if w.rng.randf() >= chance:
			continue
		var price: int = int(l["for_sale"])
		w.ledger.pay("outside", w.acct_p(c), price, "property_sales")
		LTCivic.transfer_tax(w, w.acct_p(c), price, int(l["id"]))
		var d: Dictionary = land_debt(w, int(l["id"]))
		if not d.is_empty():
			var po: int = w.ledger.pay(w.acct_p(c), LTFinance.creditor_acct(w, d), int(d["balance"]), "loan_payoff")
			d["balance"] = int(d["balance"]) - po
			if int(d["balance"]) <= 0:
				d["balance"] = 0
				d["status"] = "paid"
				LTFinance._dhist(w, d, "Paid off when the land sold.")
		l["owner_kind"] = "outside"
		l["owner_id"] = -1
		w.log_sim(c, "Sold %s for %s." % [LTGeography.lot_label(w, int(l["id"])), LTMoney.fmt(price)], true)


# ================================================================ a house your way

## What the family needs, from who lives in the house.
static func home_needs(w: LTWorld, c: Dictionary) -> Dictionary:
	var h: Dictionary = w.hh(int(c["household"]))
	var adults: int = 0
	var kids: int = 0
	var elder: bool = false
	for m in w.household_members(h):
		if not w.is_present(m):
			continue
		if w.age_years(m) >= 18:
			adults += 1
			if w.age_years(m) >= 75:
				elder = true
		else:
			kids += 1
	adults = maxi(1, adults)
	# a room for each couple, one for each other adult, kids two to a room
	var couple: bool = int(c.get("spouse", -1)) >= 0
	var beds: int = maxi(1, (adults - (1 if couple else 0)) + int(ceil(float(kids) / 2.0)))
	var full: int = maxi(1, int(ceil(float(beds) / 3.0)))
	return {"adults": adults, "kids": kids, "elder": elder, "beds": beds, "full": full, "garage": mini(adults, 2)}


## A plain house that covers the needs and nothing more: the place to start.
static func home_start(w: LTWorld, c: Dictionary) -> Dictionary:
	var n: Dictionary = home_needs(w, c)
	var spec: Dictionary = {"style": "ranch", "stories": 1, "beds": int(n["beds"]), "suite": int(n["adults"]) >= 2, "ground_bed": bool(n["elder"]),
		"kitchen": "standard", "island": false, "pantry": false, "full": int(n["full"]), "three": 0, "half": 0, "suite_bath": false,
		"rooms": ["living", "laundry"], "garage": int(n["garage"]), "garage_kind": "attached", "workshop": false, "basement": true,
		"basement_finished": false, "outside": [], "siding": "vinyl", "roof": "shingle", "heat": "furnace", "fireplace": false,
		"ac": true, "solar": false, "color": int(c["id"]) % 6, "why": []}
	LTHomes._sync(spec)
	return spec


const HOME_ROOMS: Array = ["dining", "family", "office", "mudroom", "laundry", "den", "sunroom"]
const HOME_OUTSIDE: Array = ["porch", "deck", "patio", "fence", "shed", "garden", "greenhouse", "shelter", "pool"]


## Whatever comes in from the screen, made into a house the builders can price.
static func clean_home(s: Dictionary) -> Dictionary:
	var spec: Dictionary = {}
	spec["style"] = str(s.get("style", "ranch")) if LTHomes.STYLES.has(str(s.get("style", ""))) else "ranch"
	spec["beds"] = clampi(int(s.get("beds", 2)), 1, 6)
	spec["stories"] = 2 if str(spec["style"]) == "two_story" or (str(spec["style"]) == "farmhouse" and int(spec["beds"]) >= 4) else 1
	spec["suite"] = bool(s.get("suite", false))
	spec["ground_bed"] = bool(s.get("ground_bed", false))
	spec["kitchen"] = str(s.get("kitchen", "standard")) if ["basic", "standard", "chef"].has(str(s.get("kitchen", ""))) else "standard"
	spec["island"] = bool(s.get("island", false)) and str(spec["kitchen"]) != "basic"
	spec["pantry"] = bool(s.get("pantry", false))
	spec["full"] = clampi(int(s.get("full", 1)), 1, 5)
	spec["three"] = clampi(int(s.get("three", 0)), 0, 3)
	spec["half"] = clampi(int(s.get("half", 0)), 0, 2)
	spec["suite_bath"] = bool(s.get("suite_bath", false)) and bool(spec["suite"])
	var rooms: Array = ["living"]
	for r in s.get("rooms", []):
		if HOME_ROOMS.has(str(r)) and not rooms.has(str(r)):
			rooms.append(str(r))
	spec["rooms"] = rooms
	spec["garage"] = clampi(int(s.get("garage", 1)), 0, 4)
	spec["garage_kind"] = "detached" if str(s.get("garage_kind", "")) == "detached" else "attached"
	spec["workshop"] = bool(s.get("workshop", false)) and int(spec["garage"]) > 0
	spec["basement"] = bool(s.get("basement", false))
	spec["basement_finished"] = bool(s.get("basement_finished", false)) and bool(spec["basement"])
	var out: Array = []
	for o in s.get("outside", []):
		if HOME_OUTSIDE.has(str(o)) and not out.has(str(o)):
			out.append(str(o))
	spec["outside"] = out
	spec["siding"] = str(s.get("siding", "vinyl")) if ["vinyl", "wood", "brick", "stone"].has(str(s.get("siding", ""))) else "vinyl"
	spec["roof"] = "metal" if str(s.get("roof", "")) == "metal" else "shingle"
	spec["heat"] = str(s.get("heat", "furnace")) if ["furnace", "geothermal", "wood_stove"].has(str(s.get("heat", ""))) else "furnace"
	spec["fireplace"] = bool(s.get("fireplace", false))
	spec["ac"] = bool(s.get("ac", true))
	spec["solar"] = bool(s.get("solar", false))
	spec["color"] = clampi(int(s.get("color", 0)), 0, 5)
	spec["why"] = ["laid out room by room by the family"]
	LTHomes._sync(spec)
	return spec


## The guide: what the building code requires, what this family needs, and tips.
## Each line is [text, level, met], level "code", "need" or "tip".
static func home_guide(w: LTWorld, c: Dictionary, spec: Dictionary) -> Array:
	var n: Dictionary = home_needs(w, c)
	var out: Array = []
	out.append(["A kitchen, a full bath and a bedroom (building code)", "code", int(spec["full"]) >= 1 and int(spec["beds"]) >= 1])
	out.append(["%d bedroom%s for %d %s%s" % [int(n["beds"]), "" if int(n["beds"]) == 1 else "s", int(n["adults"]) + int(n["kids"]), "person" if int(n["adults"]) + int(n["kids"]) == 1 else "people", ", kids two to a room" if int(n["kids"]) > 0 else ""], "need", int(spec["beds"]) >= int(n["beds"])])
	var baths: float = float(spec["baths"])
	out.append(["%d full bath%s so mornings work" % [int(n["full"]), "" if int(n["full"]) == 1 else "s"], "need", baths >= float(n["full"])])
	out.append(["A laundry room", "need", spec["rooms"].has("laundry")])
	out.append(["A basement or a storm shelter: tornadoes come every spring on the plains", "need", bool(spec["basement"]) or spec["outside"].has("shelter")])
	if bool(n["elder"]):
		out.append(["A first floor bedroom for the family member over 75", "need", bool(spec["ground_bed"])])
	out.append(["Garage for %d car%s: winters here are long" % [int(n["garage"]), "" if int(n["garage"]) == 1 else "s"], "tip", int(spec["garage"]) >= int(n["garage"])])
	if int(n["kids"]) >= 2:
		out.append(["A family room gives the kids a place of their own", "tip", spec["rooms"].has("family")])
	if int(n["kids"]) > 0:
		out.append(["A fenced yard for small children", "tip", spec["outside"].has("fence")])
	out.append(["Central air: summers reach 100 degrees", "tip", bool(spec["ac"])])
	if str(spec["roof"]) != "metal":
		out.append(["A metal roof stands up to hail (costs more now)", "tip", false])
	return out


## Every cost of building on this lot, and what the bank would do.
static func home_money(w: LTWorld, c: Dictionary, lot_id: int, spec: Dictionary) -> Dictionary:
	var l: Dictionary = w.lot(lot_id)
	var cost: int = LTHomes.home_cost(spec)
	var hold: int = int(float(cost) * BUILD_CONTINGENCY)
	var land: int = int(l.get("value", 0)) if not l.is_empty() else 0
	var ld: Dictionary = land_debt(w, lot_id)
	var owe_land: int = int(ld.get("balance", 0))
	var cash_way: int = cost + hold + PERMITS + owe_land
	# construction to permanent loan: up to 80% of land and house together; the land you own counts as your down payment
	var cap: int = int(float(land + cost) * 0.8)
	var loan: int = mini(cap, cost + hold + owe_land)
	var closing: int = int(float(loan) * 0.02)
	var cash_need: int = maxi(0, cost + hold + owe_land - loan) + PERMITS + closing
	var score: int = LTFinance._score(w, c)
	var rate: float = LTFinance.bank_rate(w, "mortgage", maxi(score, 580))
	var pay: int = LTFinance.amortized_payment(loan, rate, 360)
	var dues: int = LTFinance._existing_dues(w, c) - (LTFinance.min_due(ld) if not ld.is_empty() else 0)
	var income: int = 0
	for a in w.household_adults(w.hh(int(c["household"]))):
		income += LTFinance.monthly_income(w, a)
	var dti: float = float(pay + dues) / maxf(1.0, float(income))
	var why: String = ""
	var need_score: int = 620 + int(float(w.bank["tightness"]) * 60.0)
	if score < need_score:
		why = "credit %d is under the %d a construction loan needs" % [score, need_score]
	elif dti > 0.43:
		why = "payments of %s would be %d%% of income; the bank allows 43%%" % [LTMoney.fmt(pay), int(dti * 100.0)]
	elif w.cash(c) < cash_need:
		why = "you need %s in cash for the part the loan does not cover, permits and closing" % LTMoney.fmt(cash_need)
	return {"cost": cost, "hold": hold, "land": land, "owe_land": owe_land, "permits": PERMITS, "cash_way": cash_way,
		"loan": loan, "closing": closing, "cash_need": cash_need, "rate": rate, "payment": pay, "dti": dti, "loan_ok": why == "", "why": why,
		"cash_ok": w.cash(c) >= cash_way}


static func build_home(w: LTWorld, c: Dictionary, lot_id: int, spec_in: Dictionary, loan: bool) -> Dictionary:
	if w.age_years(c) < 18:
		return {"ok": false, "message": "You have to be 18 to build."}
	var l: Dictionary = w.lot(lot_id)
	if l.is_empty() or str(l["owner_kind"]) != "sim" or int(l["owner_id"]) != int(c["id"]) or str(l["use"]) != "empty":
		return {"ok": false, "message": "Build on empty land you own. Buy a lot first."}
	if not ["residential", "mixed"].has(str(l["zone"])):
		return {"ok": false, "message": "That lot is zoned %s. A house needs residential or mixed zoning; ask the city to rezone it." % l["zone"]}
	for p in w.projects:
		if str(p["status"]) != "done" and str(p["status"]) != "cancelled" and str(p["developer"].get("kind", "")) == "life":
			return {"ok": false, "message": "You are already building. One house at a time."}
	var spec: Dictionary = clean_home(spec_in)
	# the drawing has to fit the lot, inside the setbacks
	var trial: Dictionary = spec.duplicate(true)
	LTHomes.place(w, l, trial, {"traits": c["traits"]})
	var changed: Array = []
	if int(trial["beds"]) < int(spec["beds"]):
		changed.append("fewer bedrooms")
	if trial["rooms"].size() < spec["rooms"].size():
		changed.append("fewer rooms")
	if int(trial["garage"]) < int(spec["garage"]):
		changed.append("a smaller garage")
	if str(trial["style"]) != str(spec["style"]):
		changed.append("two stories")
	if not changed.is_empty():
		return {"ok": false, "message": "That house does not fit %s inside the setbacks. It would take %s. Try two stories, a detached garage, or a bigger lot." % [LTGeography.lot_label(w, lot_id), LTHomes._join(changed)]}
	var broke: String = LTHomes.rule_broken(w, l, trial)
	if broke != "":
		return {"ok": false, "message": "The plan breaks the zoning: %s." % broke}
	spec = trial
	var m: Dictionary = home_money(w, c, lot_id, spec)
	var cost: int = int(m["cost"])
	var d: Dictionary = {}
	if not loan:
		if not bool(m["cash_ok"]):
			return {"ok": false, "message": "Building it with cash takes %s (house, a 10%% hold back for overruns, permits%s). You have %s." % [LTMoney.fmt(int(m["cash_way"])), ", paying off the land" if int(m["owe_land"]) > 0 else "", LTMoney.fmt(w.cash(c))]}
	elif not bool(m["loan_ok"]):
		return {"ok": false, "message": "The bank said no to a construction loan: %s." % m["why"]}
	var r: Dictionary = LTProjects.define_project(w, "house", lot_id, int(float(cost) * 1.25), -1, false,
		{"kind": "life", "id": int(c["id"]), "name": w.full_name(c), "acct": w.acct_p(c), "land": 0}, cost, LTHomes.sqft(spec))
	if not bool(r.get("ok", false)):
		return r
	var pr: Dictionary = w.projects[int(r["project_id"])]
	pr["title"] = "The %s family's house" % c["last_name"]
	pr["home"] = spec
	var escrow: String = "escrow:%d" % int(pr["id"])
	pr["developer"]["acct"] = escrow
	pr["developer"]["refund"] = w.acct_p(c)
	w.ledger.open(escrow)
	w.ledger.pay(w.acct_p(c), "outside", PERMITS, "building_permits")
	if loan:
		d = LTFinance.new_debt(w, "p", int(c["id"]), "bank", -1, "mortgage", int(m["loan"]), float(m["rate"]), 360, "house", lot_id, [])
		LTLoans.attach(w, d, "30-year construction to permanent loan", "mortgage")
		LTFinance._dhist(w, d, "A construction loan on %s that becomes the mortgage when the house is done." % LTGeography.lot_label(w, lot_id))
		LTFinance.fund_loan(w, d, escrow, int(m["loan"]))
		w.ledger.pay(w.acct_p(c), "outside", int(m["closing"]), "closing_costs")
		w.ledger.pay(w.acct_p(c), escrow, maxi(0, cost + int(m["hold"]) + int(m["owe_land"]) - int(m["loan"])), "construction_escrow")
		pr["life_debt"] = int(d["id"])
		w.bank["lent_12m"] = int(w.bank["lent_12m"]) + int(m["loan"])
	else:
		w.ledger.pay(w.acct_p(c), escrow, cost + int(m["hold"]) + int(m["owe_land"]), "construction_escrow")
	# the land loan is paid off out of the new money
	var ld: Dictionary = land_debt(w, lot_id)
	if not ld.is_empty():
		var po: int = w.ledger.pay(escrow, LTFinance.creditor_acct(w, ld), int(ld["balance"]), "loan_payoff")
		ld["balance"] = int(ld["balance"]) - po
		if int(ld["balance"]) <= 0:
			ld["balance"] = 0
			ld["status"] = "paid"
			LTFinance._dhist(w, ld, "Paid off by the construction loan.")
	w.log_sim(c, "Sent the plans for a house on %s out to bid: %s, %s by the builders' price list. %s" % [LTGeography.lot_label(w, lot_id), LTHomes.text(spec), LTMoney.fmt(cost), "A construction loan of %s at %.2f%% becomes a 30-year mortgage when it is done." % [LTMoney.fmt(int(m["loan"])), float(m["rate"]) * 100.0] if loan else "Paid for in cash."], true)
	w.chronicle_add("%s is building a house on %s." % [w.full_name(c), LTGeography.lot_street(w, lot_id)["name"]], "housing", false, [c["id"]])
	return {"ok": true, "message": "Your plans are out to bid. Builders have until %s; you pick the one you want." % LTCalendar.short(int(pr["bid_close_day"]))}


## Bids are in on the player's own job: they choose, not the game.
static func bids_in(w: LTWorld, p: Dictionary) -> void:
	if not LTLife.is_on(w) or int(p["developer"].get("id", -1)) != LTLife.cid(w):
		return
	var opts: Array = []
	var bids: Array = p["bids"]
	var order: Array = range(bids.size())
	order.sort_custom(func(x, y): return int(bids[x]["price"]) < int(bids[y]["price"]))
	for i in order.slice(0, 4):
		var b: Dictionary = bids[i]
		opts.append([str(i), "%s, %s" % [b["name"], LTMoney.fmt(int(b["price"]))], "Grade %s, about %d days%s." % [b["grade"], int(b["days"]), ", from town" if bool(b["local"]) else ", from out of town"]])
	if opts.is_empty():
		opts.append(["again", "Ask again", "Raise the most you will pay by 15% and put it out to bid again."])
	opts.append(["cancel", "Call it off", "Cancel the job; the money held for it comes back."])
	LTLife.add_card(w, "c_bids", "Bids are in: %s" % p["title"], "%d builder%s bid on your job. The price list put it at %s and %s is held for it. Out of town crews add travel and lodging; a bid over what is held comes out of your cash. You pick who builds it." % [bids.size(), "" if bids.size() == 1 else "s", LTMoney.fmt(int(p.get("base_cost", p.get("raw_cost", 0)))), LTMoney.fmt(w.ledger.bal(str(p["developer"]["acct"])))], opts, {"pid": int(p["id"])})


static func _pick_bid(w: LTWorld, c: Dictionary, p: Dictionary, key: String) -> Dictionary:
	var escrow: String = str(p["developer"]["acct"])
	if key == "cancel":
		LTBuildings._close_escrow(w, p)
		p["status"] = "cancelled"
		var dd: Dictionary = {}
		for d in w.debts:
			if int(d["id"]) == int(p.get("life_debt", -1)):
				dd = d
		if not dd.is_empty() and LTFinance.is_active(dd):
			var po: int = w.ledger.pay(w.acct_p(c), LTFinance.creditor_acct(w, dd), int(dd["balance"]), "loan_payoff")
			dd["balance"] = int(dd["balance"]) - po
			if int(dd["balance"]) <= 0:
				dd["status"] = "paid"
				LTFinance._dhist(w, dd, "Paid back when the job was called off.")
		var l: Dictionary = w.lot(int(p["lot"]))
		l["use"] = "empty"
		l.erase("ref")
		return {"ok": true, "message": "You called off the job. The money held for it came back to you."}
	if key == "again":
		p["ceiling"] = int(float(p["ceiling"]) * 1.15)
		LTProjects._open_bidding(w, p)
		return {"ok": true, "message": "Out to bid again, up to %s." % LTMoney.fmt(int(p["ceiling"]))}
	var i: int = int(key)
	if i < 0 or i >= p["bids"].size():
		return {"ok": false, "message": "No such bid."}
	var bid: Dictionary = p["bids"][i]
	var short: int = int(bid["price"]) - w.ledger.bal(escrow)
	if short > 0:
		if w.cash(c) < short:
			bids_in(w, p)
			return {"ok": false, "message": "That bid is %s more than the money held for the job, and you have %s. Pick another or call it off." % [LTMoney.fmt(short), LTMoney.fmt(w.cash(c))]}
		w.ledger.pay(w.acct_p(c), escrow, short, "construction_escrow")
	LTProjects._start(w, p, bid)
	w.log_sim(c, "Hired %s to build the house for %s." % [bid["name"], LTMoney.fmt(int(bid["price"]))], true)
	return {"ok": true, "message": "%s will build it for %s, about %d days." % [bid["name"], LTMoney.fmt(int(bid["price"])), int(bid["days"])]}


## The house is done: the family moves in, the loan becomes the mortgage.
static func home_done(w: LTWorld, p: Dictionary, l: Dictionary) -> void:
	LTBuildings._close_escrow(w, p)
	var c: Dictionary = w.cit(int(p["developer"]["id"]))
	l["owner_kind"] = "sim"
	l["owner_id"] = int(c.get("id", -1))
	if not w.is_present(c):
		return
	var h: Dictionary = w.hh(int(c["household"]))
	LTPeople.vacate(w, h)
	LTPeople.move_household_into(w, h, int(l["id"]), 0)
	h["tenure"] = "own"
	h["rent"] = 0
	if int(p.get("life_debt", -1)) >= 0:
		h["mortgage"] = int(p["life_debt"])
		for d in w.debts:
			if int(d["id"]) == int(p["life_debt"]):
				LTFinance._dhist(w, d, "The construction loan became the mortgage when the family moved in.")
	for m in w.household_members(h):
		w.log_sim(m, "Moved into the new house on %s." % LTGeography.lot_label(w, int(l["id"])), true)
	LTLife._done_goal(w, c, "home")
	w.chronicle_add("The %s family moved into the house they built on %s." % [c["last_name"], LTGeography.lot_street(w, int(l["id"]))["name"]], "housing", true, h["members"].duplicate())


# ================================================================ a business your way

## Every kind of business, with what it takes.
static func biz_kinds(w: LTWorld, c: Dictionary) -> Array:
	var out: Array = []
	for bt in LTEconomy.all_types():
		if bt == "landlord":
			continue
		if bt == "bank" and not bool(w.city["laws"].get("bank_charter", 0)):
			continue
		var cfg: Dictionary = LTEconomy.tcfg(bt)
		var sk: String = str(cfg["skill"])
		out.append({"type": bt, "label": str(cfg.get("display", bt.capitalize())), "skill": sk, "mine": int(c["skills"][sk]), "min": int(cfg.get("min_skill", 22)),
			"zones": cfg["zones"], "home_ok": LTEconomy.HOME_OK.has(bt), "land": LTEconomy.NEEDS_LAND.has(bt), "rivals": w.open_businesses(bt).size()})
	out.sort_custom(func(a, b): return str(a["label"]) < str(b["label"]))
	return out


## Where it could go: land you own, city land to lease, an empty building, home.
static func biz_sites(w: LTWorld, c: Dictionary, btype: String) -> Array:
	var cfg: Dictionary = LTEconomy.tcfg(btype)
	var zones: Array = cfg.get("zones", [])
	var out: Array = []
	for l in w.lots:
		if bool(l.get("removed", false)) or not zones.has(str(l["zone"])) and not (str(l["zone"]) == "mixed" and zones.has("commercial")):
			continue
		var mine: bool = str(l["owner_kind"]) == "sim" and int(l["owner_id"]) == int(c["id"])
		if str(l["use"]) == "empty" and mine:
			out.append({"lot": int(l["id"]), "site": "own", "label": "%s, your land" % LTGeography.lot_label(w, int(l["id"])), "rent": 0})
		elif str(l["use"]) == "empty" and LTLand.lot_for_sale_to(w, l) and LTGeography.connected(w, int(l["id"])):
			out.append({"lot": int(l["id"]), "site": "city", "label": "%s, leased from the city" % LTGeography.lot_label(w, int(l["id"])), "rent": LTCivic.lot_rent(w, int(l["id"]))})
		elif str(l["use"]) == "closed":
			out.append({"lot": int(l["id"]), "site": "lease", "label": "%s, an empty building to lease" % LTGeography.lot_label(w, int(l["id"])), "rent": LTCivic.lot_rent(w, int(l["id"])) * 3})
	var hl: int = int(w.hh(int(c["household"]))["lot"])
	if LTEconomy.HOME_OK.has(btype) and hl >= 0 and str(w.lot(hl)["use"]) == "house" and LTEconomy._home_free(w, hl):
		out.push_front({"lot": hl, "site": "home", "label": "From home: %s" % LTEconomy.HOME_OK[btype]["what"], "rent": 0})
	return out.slice(0, 30)


## What the building has to have, and what is typical.
static func biz_guide(w: LTWorld, btype: String, d: Dictionary) -> Array:
	var cs: Dictionary = LTEconomy.startup_costs(w, btype, false)
	var out: Array = []
	for f in LTBuildings.REQUIRED.get(btype, []):
		var fl: String = str(LTBuildings.FEATURE_LABEL[f])
		out.append(["%s%s (required by code for this business)" % [fl.substr(0, 1).to_upper(), fl.substr(1)], "code", d.get("features", []).has(f)])
	out.append(["About %s sq ft is usual for a town this size" % LTGeography._thousands(int(cs["sqft"])), "need", absf(float(int(d.get("sqft", 0)) - int(cs["sqft"]))) <= float(cs["sqft"]) * 0.35])
	if ["grocery", "general_store", "cafe", "bar", "pharmacy", "clinic", "outfitter", "bakery", "repair_shop", "bank", "hotel"].has(btype):
		var want: int = clampi(int(float(d.get("sqft", cs["sqft"])) / 300.0), 4, 40)
		out.append(["About %d parking spaces for customers" % want, "need", int(d.get("parking", 0)) >= want])
	if ["grocery", "general_store", "warehouse", "factory", "mill", "sawmill"].has(btype):
		out.append(["A loading dock so trucks can unload in any weather", "tip", d.get("features", []).has("dock")])
	if ["pharmacy", "bank", "cafe"].has(btype):
		out.append(["A drive-through brings more customers in winter", "tip", d.get("features", []).has("drive_thru")])
	return out


static func biz_start_draft(w: LTWorld, c: Dictionary, btype: String) -> Dictionary:
	var cs: Dictionary = LTEconomy.startup_costs(w, btype, false)
	var shed: bool = bool(LTEconomy.COSTS.get(btype, {}).get("shed", false))
	return {"type": btype, "lot": -1, "site": "", "sqft": int(cs["sqft"]), "features": LTBuildings.REQUIRED.get(btype, []).duplicate(),
		"parking": 4, "style": "metal" if shed else "storefront", "mix": 0.0}


static func _bplan(w: LTWorld, d: Dictionary) -> Dictionary:
	var btype: String = str(d["type"])
	var feats: Array = []
	for f in d.get("features", []):
		if LTBuildings.FEATURE_PRICE.has(str(f)) and str(f) != "parking" and not feats.has(str(f)):
			feats.append(str(f))
	for f in LTBuildings.REQUIRED.get(btype, []):
		if not feats.has(f):
			feats.append(f)
	var style: String = str(d.get("style", "storefront"))
	if not ["storefront", "brick", "metal"].has(style):
		style = "storefront"
	if style == "brick" and not feats.has("brick_front"):
		feats.append("brick_front")
	var plan: Dictionary = {"type": btype, "sqft": clampi(int(d.get("sqft", 1500)), 300, 40000), "stories": 2 if feats.has("apartments") else 1, "features": feats,
		"why": ["laid out by the owner"], "color": 2, "style": style, "parking": clampi(int(d.get("parking", 4)), 0, 80), "v": 2, "mix": clampf(float(d.get("mix", 0.0)), -0.25, 0.25)}
	plan["rooms"] = LTBuildings.rooms_for(plan)
	return plan


## The plan as the bank would read it: costs, the money, what to expect a month.
static func biz_preview(w: LTWorld, c: Dictionary, d: Dictionary) -> Dictionary:
	var btype: String = str(d.get("type", ""))
	if LTEconomy.tcfg(btype).is_empty():
		return {"ok": false, "message": "Pick a kind of business."}
	var site: Dictionary = {}
	for s in biz_sites(w, c, btype):
		if int(s["lot"]) == int(d.get("lot", -2)) and str(s["site"]) == str(d.get("site", "")):
			site = s
	if site.is_empty():
		return {"ok": false, "message": "Pick a place for it."}
	var bplan: Dictionary = _bplan(w, d)
	var build: bool = str(site["site"]) == "own" or str(site["site"]) == "city"
	var extras: int = LTBuildings.extras_cost(bplan) if build else 0
	var force: Dictionary = {"lot": int(site["lot"]), "existing": str(site["site"]) == "lease", "home": str(site["site"]) == "home",
		"sqft": int(bplan["sqft"]) if build else 0, "extras": extras, "any_skill": true, "no_noise": true}
	var plan: Dictionary = LTEconomy._evaluate(w, c, btype, force)
	if plan.is_empty():
		return {"ok": false, "message": "That will not work there."}
	plan["reason"] = "laid out the business themselves"
	if build:
		plan["bplan"] = bplan
	plan["player"] = true
	plan["site"] = str(site["site"])
	return {"ok": true, "plan": plan, "bplan": bplan, "build": build, "cost_text": LTEconomy.costs_text(plan["costs"])}


static func start_mine(w: LTWorld, c: Dictionary, d: Dictionary) -> Dictionary:
	if w.age_years(c) < 18:
		return {"ok": false, "message": "You have to be 18 to sign a lease or a loan."}
	if not LTLife.my_business(w, c).is_empty():
		return {"ok": false, "message": "You run a business already."}
	var pv: Dictionary = biz_preview(w, c, d)
	if not bool(pv["ok"]):
		return pv
	var plan: Dictionary = pv["plan"]
	var before: int = c["owns"].size()
	var own_land: bool = str(plan["site"]) == "own"
	LTEconomy.found_business(w, c, plan)
	if c["owns"].size() <= before:
		var last: String = str(c["history"][-1]["text"]) if not c["history"].is_empty() else "It fell through."
		return {"ok": false, "message": last}
	var b: Dictionary = w.biz(int(c["owns"][-1]))
	_lf(w)["searching"] = false
	if own_land:
		# the owner puts the land into the business
		var l: Dictionary = w.lot(int(plan["lot"]))
		l["owner_kind"] = "business"
		l["owner_id"] = int(b["id"])
		w.log_biz(b, "%s put the land on %s into the business." % [w.full_name(c), LTGeography.lot_label(w, int(plan["lot"]))])
	return {"ok": true, "message": "You started %s." % b.get("name", "your business")}


# ================================================================ your charity, by hand

static func my_fund(w: LTWorld, c: Dictionary) -> Dictionary:
	if c.get("founded", {}).is_empty():
		return {}
	var f: Dictionary = LTFoundations.get_f(w, int(c["founded"]["fid"]))
	return f if not f.is_empty() and LTFoundations.is_active(f) else {}


const EVENTS: Dictionary = {
	"pancake": {"label": "Pancake supper", "ticket": 10.0, "cost": 3.0, "share": [0.08, 0.2], "fixed": 60.0, "text": "Ten dollars a plate at the fire hall, which lends the room for free. The classic."},
	"run": {"label": "5K fun run", "ticket": 25.0, "cost": 9.0, "share": [0.03, 0.09], "fixed": 400.0, "text": "Shirts, timing and a permit. Best May to September."},
	"auction": {"label": "Benefit auction", "ticket": 0.0, "cost": 0.0, "share": [0.05, 0.12], "fixed": 600.0, "text": "Businesses give items, neighbors bid. Raises the most, takes the most asking."},
	"raffle": {"label": "Raffle", "ticket": 5.0, "cost": 0.0, "share": [0.1, 0.3], "fixed": 300.0, "text": "Tickets sold for a month for a quilt or a side of beef."},
}


## Who in town the fund could help right now: [{key, text, amount}].
static func fdn_cases(w: LTWorld, f: Dictionary) -> Array:
	var out: Array = []
	match str(f["cause"]):
		"food":
			for h in LTFoundations._food_households(w, 60):
				var members: Array = w.household_members(h)
				var amt: int = int(float(members.size()) * 7.0 * float(LTEconomy.FOOD_UNIT_PRICE))
				var ad: Array = w.household_adults(h)
				out.append({"key": "food:%d" % int(h["id"]), "text": "The %s household, %d people, ran short of food" % [str(ad[0]["last_name"]) if not ad.is_empty() else "", members.size()], "amount": amt, "what": "a week of groceries"})
		"medical":
			for d in LTFoundations._medical_debts(w):
				var p: Dictionary = w.cit(int(d["debtor_id"]))
				out.append({"key": "med:%d" % int(d["id"]), "text": "%s owes %s in medical bills" % [w.full_name(p), LTMoney.fmt(int(d["balance"]))], "amount": mini(int(d["balance"]), LTMoney.dollars(2500.0)), "what": "toward the bill"})
		"disaster":
			var cases: Array = LTFoundations._disaster_cases(w, 365)
			for i in cases.size():
				var e: Dictionary = cases[i]
				out.append({"key": "dis:%d:%d" % [int(e["cid"]), int(e["day"])], "text": "%s has %s of storm damage insurance did not cover" % [w.full_name(w.cit(int(e["cid"]))), LTMoney.fmt(int(e["amount"]) - int(e["helped"]))], "amount": mini(int(e["amount"]) - int(e["helped"]), LTMoney.dollars(10000.0)), "what": "toward repairs"})
		"scholarship":
			for c in w.citizens:
				if w.is_present(c) and ((w.age_years(c) == 17 and str(c["student"]) != "none") or (w.age_years(c) >= 20 and str(c["job"]["kind"]) != "none" and int(c["job"]["daily_wage"]) < LTMoney.dollars(130.0) and c.get("study", {}).is_empty())):
					out.append({"key": "sch:%d" % int(c["id"]), "text": "%s, %d, %s" % [w.full_name(c), w.age_years(c), "a high school senior" if w.age_years(c) == 17 else "a %s who wants night classes" % c["job"]["title"]], "amount": LTChoices.CLASS_TUITION, "what": "a year of classes"})
		"park", "schoolhouse":
			out.append({"key": "goal", "text": "The %s: %s raised of %s" % ["park" if str(f["cause"]) == "park" else "schoolhouse", LTMoney.fmt(int(f["raised"])), LTMoney.fmt(int(f["goal"]))], "amount": 0, "what": "the next step toward the goal"})
		"homeless":
			for h in LTFoundations.homeless_households(w):
				var ad2: Array = w.household_adults(h)
				var spot: Dictionary = LTFoundations.rehouse_cost(w, h)
				var nm: String = ("the %s household" % ad2[0]["last_name"]) if not ad2.is_empty() else "a household"
				if not spot.is_empty():
					out.append({"key": "house:%d" % int(h["id"]), "text": "%s has nowhere to live; a place on %s is free at %s a month" % [nm.capitalize(), LTGeography.lot_label(w, int(spot["lot"])), LTMoney.fmt(int(spot["rent"]))], "amount": int(spot["cost"]), "what": "first month and deposit"})
				if w.day >= int(h.get("shelter_until", -1)):
					out.append({"key": "shelter:%d" % int(h["id"]), "text": "%s needs a bed tonight" % nm.capitalize(), "amount": w.household_members(h).size() * 30 * LTFoundations.SHELTER_NIGHT, "what": "a month at the shelter"})
	return out.slice(0, 20)


static func _fdn_give(w: LTWorld, f: Dictionary, key: String, amount: int) -> int:
	var parts: PackedStringArray = key.split(":")
	var fa: String = LTFoundations.acct(f)
	var spend: int = LTFoundations._spendable(w, f)
	match str(parts[0]):
		"food":
			var h: Dictionary = w.hh(int(parts[1]))
			var amt: int = mini(amount, spend)
			var store: Array = w.open_businesses("grocery")
			var paid: int = w.ledger.pay(fa, w.acct_b(store[0]) if not store.is_empty() else "outside", amt, "charity_aid")
			# a food program with a warehouse buys in bulk and takes in rescued food
			var stretch: float = 2.5 if LTNonprofit.is_org(f) and str(f.get("space", "")) == "warehouse" else 1.0
			h["pantry"] = float(h["pantry"]) + float(paid) / float(LTEconomy.FOOD_UNIT_PRICE) * stretch
			var ad: Array = w.household_adults(h)
			if not ad.is_empty():
				LTFoundations._helped(w, f, ad[0], paid, "bought the family groceries (%s)" % LTMoney.fmt(paid))
			return paid
		"med":
			for d in w.debts:
				if int(d["id"]) == int(parts[1]) and LTFinance.is_active(d):
					var amt2: int = mini(mini(amount, int(d["balance"])), spend)
					var paid2: int = w.ledger.pay(fa, LTFinance.creditor_acct(w, d), amt2, "charity_aid")
					d["balance"] = int(d["balance"]) - paid2
					d["paid_total"] = int(d["paid_total"]) + paid2
					LTFinance._dhist(w, d, "%s paid %s on this bill." % [f["name"], LTMoney.fmt(paid2)])
					if int(d["balance"]) <= 0:
						d["balance"] = 0
						d["status"] = "paid"
					LTFoundations._helped(w, f, w.cit(int(d["debtor_id"])), paid2, "paid %s of their medical bill" % LTMoney.fmt(paid2))
					return paid2
		"dis":
			for e in LTFoundations._disaster_cases(w, 365):
				if int(e["cid"]) == int(parts[1]) and int(e["day"]) == int(parts[2]):
					var p: Dictionary = w.cit(int(e["cid"]))
					var paid3: int = w.ledger.pay(fa, w.acct_p(p), mini(amount, spend), "charity_aid")
					e["helped"] = int(e["helped"]) + paid3
					LTFoundations._helped(w, f, p, paid3, "gave them %s toward repairs" % LTMoney.fmt(paid3))
					return paid3
		"sch":
			var s: Dictionary = w.cit(int(parts[1]))
			if spend >= LTChoices.CLASS_TUITION and LTFoundations.award_tuition(w, s, "a graduating senior" if w.age_years(s) <= 18 else "a worker"):
				return LTChoices.CLASS_TUITION
		"goal":
			var before: int = int(f["given"])
			if str(f["cause"]) == "park":
				LTFoundations._give_park(w, f)
			else:
				LTFoundations._give_schoolhouse(w, f)
			return maxi(1, int(f["given"]) - before)
		"house":
			return LTFoundations.rehouse(w, f, w.hh(int(parts[1])))
		"shelter":
			return LTFoundations.shelter_month(w, f, w.hh(int(parts[1])))
	return 0


## Each month for a fund the player runs: the giving policy, the grant answer,
## and a nudge when the board is short.
static func fdn_month(w: LTWorld, f: Dictionary) -> void:
	var budget: int = mini(int(f.get("policy", 0)), LTFoundations._spendable(w, f))
	if budget > 0:
		var spent: int = 0
		for cs in fdn_cases(w, f):
			if spent >= budget:
				break
			var amt: int = mini(int(cs["amount"]), budget - spent)
			if amt <= 0 and str(cs["key"]) != "goal":
				continue
			spent += _fdn_give(w, f, str(cs["key"]), amt)
		if spent > 0:
			LTFoundations._log(w, f, "Gave %s this month under the board's giving policy." % LTMoney.fmt(spent))
	if int(f.get("grant_due", -1)) >= 0 and w.day >= int(f["grant_due"]):
		f["grant_due"] = -1
		var me: Dictionary = w.cit(int(f["founder"]))
		var chance: float = 0.25 + (0.1 if int(f["given"]) > LTMoney.dollars(2000.0) else 0.0) + (0.1 if int(f["filings_missed"]) == 0 else -0.2) + float(me.get("traits", {}).get("intelligence", 50)) / 500.0 + float(me.get("skills", {}).get("finance", 0)) / 400.0
		if w.day < int(f["scandal_until"]):
			chance = 0.0
		var big: bool = str(f["cause"]) == "schoolhouse" or str(f["cause"]) == "park"
		if w.rng.randf() < chance:
			var amt2: int = LTMoney.dollars(float(w.rng.randi_range(4, 20) * 500)) if not big else LTMoney.dollars(float(w.rng.randi_range(5, 25) * 1000))
			LTFoundations._donate(w, f, "outside", amt2, -1)
			LTFoundations._log(w, f, "Won a %s grant from %s." % [LTMoney.fmt(amt2), LTFoundations.STATE_GRANT_MAKER])
			w.log_sim(me, "%s won a %s grant from %s." % [f["name"], LTMoney.fmt(amt2), LTFoundations.STATE_GRANT_MAKER], true)
		else:
			LTFoundations._log(w, f, "%s turned down this year's grant application." % LTFoundations.STATE_GRANT_MAKER)
			w.log_sim(me, "%s did not get the %s grant this year." % [f["name"], LTFoundations.STATE_GRANT_MAKER], true)
	if f["board"].size() < 3 and w.day - int(f.get("board_nag", -999)) > 90:
		f["board_nag"] = w.day
		LTFoundations._log(w, f, "The state wants three directors; the board has %d. Invite someone you trust." % f["board"].size())


static func fdn_act(w: LTWorld, c: Dictionary, a: Dictionary) -> Dictionary:
	var f: Dictionary = my_fund(w, c)
	var what: String = str(a.get("what", ""))
	if f.is_empty():
		return {"ok": false, "message": "You do not run a charity."}
	if what.begins_with("org_"):
		return LTNonprofit.act(w, c, f, a)
	match what:
		"invite":
			var o: Dictionary = w.cit(int(a.get("cid", -1)))
			if not w.is_present(o) or w.age_years(o) < 21:
				return {"ok": false, "message": "A director has to be an adult of 21 or more in town."}
			if f["board"].has(int(o["id"])):
				return {"ok": false, "message": "%s is on the board already." % o["first_name"]}
			if f["board"].size() >= 7:
				return {"ok": false, "message": "Seven is plenty for a small charity."}
			if LTJustice.record_count(o) > 0 or f.get("banned", []).has(int(o["id"])):
				return {"ok": false, "message": "%s has a record; the state and the bank would object." % o["first_name"]}
			var trust: float = float(o["rel"].get(int(c["id"]), {}).get("trust", 30.0))
			var yes: float = 0.15 + float(o["traits"]["kindness"]) / 200.0 + trust / 250.0 - (0.2 if float(o["needs"]["money_security"]) < 30.0 else 0.0)
			if w.rng.randf() >= yes:
				w.log_sim(c, "Asked %s to join the board of %s. They said no." % [w.full_name(o), f["name"]], false)
				return {"ok": false, "message": "%s said no: %s." % [o["first_name"], "too much on their plate" if float(o["traits"]["kindness"]) > 50.0 else "not their kind of thing"]}
			# you nominate; the board votes
			var ev: Dictionary = LTBoard.elect_member(w, f, o, c)
			if not bool(ev["passed"]):
				return {"ok": false, "message": "%s was willing, but %s" % [o["first_name"], str(ev["message"]).substr(0, 1).to_lower() + str(ev["message"]).substr(1)]}
			LTPeople.relate_event(w, o, c, "friend", 4.0, 4.0)
			return {"ok": true, "message": "%s said yes, and %s" % [o["first_name"], str(ev["message"]).substr(0, 1).to_lower() + str(ev["message"]).substr(1)]}
		"remove":
			var rid: int = int(a.get("cid", -1))
			if rid == int(c["id"]) or not f["board"].has(rid):
				return {"ok": false, "message": "Pick a director other than yourself."}
			var o2: Dictionary = w.cit(rid)
			# the board votes; a member others trust may keep the seat
			var rv: Dictionary = LTBoard.vote_remove(w, f, o2, c)
			LTPeople.relate_event(w, o2, c, "acquaintance", -6.0, -6.0)
			return {"ok": bool(rv["ok"]), "message": str(rv["message"])}
		"treasurer":
			var tid: int = int(a.get("cid", -1))
			if not f["board"].has(tid):
				return {"ok": false, "message": "The treasurer has to be on the board."}
			if tid == LTBoard.director_id(f) and f["board"].size() > 1:
				return {"ok": false, "message": "The director spends the money, so someone else keeps the books. The board will not make the director treasurer."}
			f["treasurer"] = tid
			LTFoundations._log(w, f, "%s now keeps the books." % w.full_name(w.cit(tid)))
			return {"ok": true, "message": "%s keeps the books now. The board can read the statements; an honest treasurer matters." % w.cit(tid)["first_name"]}
		"event":
			var kind: String = str(a.get("event", ""))
			if not EVENTS.has(kind):
				return {"ok": false, "message": "Pick a kind of fundraiser."}
			if w.day - int(f.get("last_event", -999)) < 45:
				return {"ok": false, "message": "The last one was %d days ago. People need a breather; wait until %s." % [w.day - int(f["last_event"]), LTCalendar.short(int(f["last_event"]) + 45)]}
			var ev: Dictionary = EVENTS[kind]
			if kind == "run" and not [4, 5, 6, 7, 8].has(LTCalendar.month_index(w.day)):
				return {"ok": false, "message": "Too cold for a 5K. Hold it May to September."}
			var fixed: int = LTMoney.dollars(float(ev["fixed"]))
			if LTFoundations._spendable(w, f) + LTFoundations.RESERVE < fixed and w.cash(c) < fixed:
				return {"ok": false, "message": "Putting it on costs about %s up front." % LTMoney.fmt(fixed)}
			return _hold_event(w, c, f, kind)
		"ask_biz":
			var b: Dictionary = w.biz(int(a.get("bid", -1)))
			if b.is_empty() or str(b["status"]) != "open":
				return {"ok": false, "message": "That business is not open."}
			if w.day - int(f["biz_gifts"].get(str(b["id"]), -9999)) < 365:
				return {"ok": false, "message": "%s gave this year already." % b["name"]}
			f["biz_gifts"][str(b["id"])] = w.day
			var o3: Dictionary = w.cit(int(b["owners"][0])) if not b["owners"].is_empty() else {}
			var kind_t: float = float(o3.get("traits", {}).get("kindness", 50))
			var trust2: float = float(o3.get("rel", {}).get(int(c["id"]), {}).get("trust", 30.0)) if not o3.is_empty() else 30.0
			var profit: int = int(b.get("month_revenue", 0)) - int(b.get("month_costs", 0))
			var p: float = 0.2 + kind_t / 200.0 + trust2 / 300.0 + (0.15 if str(f["status"]) == "exempt" else -0.15) - (0.3 if profit <= 0 else 0.0)
			p *= LTFoundations.goodwill(w, f)
			if w.rng.randf() >= p or w.ledger.bal(w.acct_b(b)) < LTMoney.dollars(1500.0):
				return {"ok": false, "message": "%s said not this year%s." % [b["name"], ": business is slow" if profit <= 0 else ""]}
			var amt: int = LTMoney.dollars(float(w.rng.randi_range(2, 12) * 50) * (1.0 + kind_t / 100.0))
			var got: int = LTFoundations._donate(w, f, w.acct_b(b), amt, -1)
			LTFoundations._log(w, f, "%s gave %s when %s asked." % [b["name"], LTMoney.fmt(got), c["first_name"]])
			return {"ok": true, "message": "%s gave %s." % [b["name"], LTMoney.fmt(got)]}
		"grant":
			if str(f["status"]) != "exempt":
				return {"ok": false, "message": "%s gives only to charities with the IRS letter." % LTFoundations.STATE_GRANT_MAKER}
			if w.day - int(f.get("grant_applied", -999)) < 365:
				return {"ok": false, "message": "One application a year. You can apply again after %s." % LTCalendar.short(int(f["grant_applied"]) + 365)}
			f["grant_applied"] = w.day
			f["grant_due"] = w.day + 60
			LTFoundations._log(w, f, "Applied for a grant from %s." % LTFoundations.STATE_GRANT_MAKER)
			return {"ok": true, "message": "Application sent. The answer comes in about two months."}
		"city":
			var amt3: int = clampi(int(a.get("amount", 0)), LTMoney.dollars(500.0), LTMoney.dollars(50000.0))
			if LTLife.is_mayor(w):
				return {"ok": false, "message": "You are the mayor: give city money from the Mayor's desk, and expect people to ask about it."}
			if w.day - int(f.get("city_asked", -999)) < 180:
				return {"ok": false, "message": "You asked the city %d days ago." % (w.day - int(f["city_asked"]))}
			f["city_asked"] = w.day
			var mc: Dictionary = w.cit(LTGov.mayor_citizen(w))
			var mt: Dictionary = mc.get("traits", w.player.get("traits", {}))
			var lean: float = (float(mt.get("kindness", 50)) - float(mt.get("greed", 50)) * 0.5) / 100.0 + 0.2
			if w.ledger.bal("city") < amt3 * 5 or w.rng.randf() >= clampf(lean, 0.05, 0.8):
				LTFoundations._log(w, f, "Asked the city for %s. The mayor said no." % LTMoney.fmt(amt3))
				return {"ok": false, "message": "The mayor said no: %s." % ("the budget is tight" if w.ledger.bal("city") < amt3 * 5 else "the city does not fund private charities")}
			var r: Dictionary = w.apply_action({"kind": "grant_foundation", "fid": int(f["id"]), "amount": amt3})
			return r
		"give":
			var key: String = str(a.get("key", ""))
			var amount: int = int(a.get("amount", 0))
			var ok_case: bool = false
			for cs in fdn_cases(w, f):
				if str(cs["key"]) == key:
					ok_case = true
					if amount <= 0:
						amount = int(cs["amount"])
			if not ok_case:
				return {"ok": false, "message": "That need has passed."}
			if LTFoundations._spendable(w, f) <= 0:
				return {"ok": false, "message": "The fund has %s, and %s is kept back for the bills." % [LTMoney.fmt(w.ledger.bal(LTFoundations.acct(f))), LTMoney.fmt(LTFoundations.RESERVE)]}
			var got2: int = _fdn_give(w, f, key, amount)
			if got2 <= 0:
				return {"ok": false, "message": "The fund does not have enough for that after the reserve."}
			return {"ok": true, "message": "%s gave %s." % [f["name"], LTMoney.fmt(got2)]}
		"policy":
			f["policy"] = clampi(int(a.get("amount", 0)), 0, LTMoney.dollars(20000.0))
			return {"ok": true, "message": "Giving policy: %s." % ("up to %s a month to the people who need it most" % LTMoney.fmt(int(f["policy"])) if int(f["policy"]) > 0 else "every gift approved by hand")}
		"close":
			LTFoundations.close(w, f, "the founder and the board decided to dissolve it")
			return {"ok": true, "message": "You closed %s. What was left went to another charity, as the law requires." % f["name"]}
	return {"ok": false, "message": "Unknown charity action."}


static func _hold_event(w: LTWorld, c: Dictionary, f: Dictionary, kind: String) -> Dictionary:
	var ev: Dictionary = EVENTS[kind]
	f["last_event"] = w.day
	var adults: int = 0
	for o in w.citizens:
		if w.is_present(o) and w.age_years(o) >= 14:
			adults += 1
	var good: float = LTFoundations.goodwill(w, f)
	var pull: float = 0.7 + float(c["traits"]["sociability"]) / 150.0 + float(c["rel"].size()) / 200.0
	var share: Array = ev["share"]
	var came: int = int(float(adults) * w.rng.randf_range(float(share[0]), float(share[1])) * good * pull)
	var fixed: int = LTMoney.dollars(float(ev["fixed"]))
	var gross: int = LTMoney.dollars(float(came) * (float(ev["ticket"]) + w.rng.randf_range(2.0, 8.0)))
	if kind == "auction":
		var items: int = mini(30, w.open_businesses().size() + int(float(came) / 6.0))
		gross = 0
		for i in items:
			gross += LTMoney.dollars(w.rng.randf_range(40.0, 350.0) * clampf(float(came) / 40.0, 0.4, 1.5))
	var spent: int = fixed + LTMoney.dollars(float(came) * float(ev["cost"]))
	LTFoundations._donate(w, f, "outside", gross, -1)
	var store: Array = w.open_businesses("grocery")
	w.ledger.pay(LTFoundations.acct(f), w.acct_b(store[0]) if not store.is_empty() and kind == "pancake" else "outside", spent, "charity_costs")
	f["raised"] = int(f["raised"]) - spent
	f["year_in"] = int(f["year_in"]) - spent
	if f.has("yr"):
		f["yr"]["fund"] = int(f["yr"]["fund"]) + spent
	f["fatigue"] = minf(0.6, float(f["fatigue"]) + 0.04)
	var net: int = gross - spent
	LTFoundations._log(w, f, "Held a %s: %d people came, %s raised after %s in costs." % [str(ev["label"]).to_lower(), came, LTMoney.fmt(net), LTMoney.fmt(spent)])
	w.log_sim(c, "Put on a %s for %s: %d came and it raised %s after costs." % [str(ev["label"]).to_lower(), f["name"], came, LTMoney.fmt(net)], true)
	c["needs"]["social"] = minf(100.0, float(c["needs"]["social"]) + 15.0)
	c["needs"]["respect"] = minf(100.0, float(c["needs"]["respect"]) + (6.0 if net > 0 else -3.0))
	w.chronicle_add("%d people came out for the %s %s and raised %s." % [came, f["name"], str(ev["label"]).to_lower(), LTMoney.fmt(net)], "charity", true, [c["id"]])
	return {"ok": true, "message": "%d came. %s." % [came, ("Raised %s after costs" % LTMoney.fmt(net)) if net > 0 else ("It only covered its costs" if net == 0 else "Lost %s after costs" % LTMoney.fmt(-net))]}


# ================================================================ hooks

static func act_c(w: LTWorld, c: Dictionary, a: Dictionary) -> Dictionary:
	match str(a.get("do", "")):
		"buy_land":
			return buy_land(w, c, int(a.get("lot", -1)), bool(a.get("loan", false)))
		"lot_line":
			return LTLand.player_act(w, c, a)
		"list_land":
			return list_land(w, c, int(a.get("lot", -1)), int(a.get("price", 0)))
		"build_home":
			return build_home(w, c, int(a.get("lot", -1)), a.get("spec", {}), bool(a.get("loan", false)))
		"build_apts":
			return LTApartments.player_build(w, c, int(a.get("lot", -1)), int(a.get("homes", 4)))
		"plan_biz":
			return start_mine(w, c, a.get("plan", {}))
		"fdn":
			return fdn_act(w, c, a)
		"found_org":
			return LTNonprofit.found_org(w, c, str(a.get("cause", "")), str(a.get("name", "")), str(a.get("mission", "")))
	return LTLifeD.act_d(w, c, a)


static func resolve_c(w: LTWorld, c: Dictionary, card: Dictionary, key: String) -> Dictionary:
	var d: Dictionary = card.get("data", {})
	match str(card["kind"]):
		"c_bids":
			var p: Dictionary = w.projects[int(d["pid"])] if int(d.get("pid", -1)) >= 0 and int(d["pid"]) < w.projects.size() else {}
			if p.is_empty() or str(p["status"]) != "review":
				return {"ok": false, "message": "That job has moved on."}
			return _pick_bid(w, c, p, key)
		"c_org_board":
			var of: Dictionary = LTFoundations.get_f(w, int(d.get("fid", -1)))
			if of.is_empty() or not LTFoundations.is_active(of):
				return {"ok": true, "message": "Done."}
			return LTNonprofit.resolve_board(w, c, of, key)
		"c_builder_suit":
			var bp: Dictionary = w.projects[int(d["pid"])]
			var bh: Dictionary = w.hh(int(d["hh"]))
			var bl: Dictionary = w.lot(int(bp["lot"]))
			if key == "sue":
				LTHomes.file_suit(w, bp, bh, int(d["fix"]), str(d["what"]))
				return {"ok": true, "message": "Your lawyer filed the suit against %s. Cases like this take months." % bp["winner_name"]}
			if key == "pay":
				LTHomes.pay_or_live(w, bp, bh, int(d["fix"]), str(d["what"]), bl, LTGeography.lot_label(w, int(bl["id"])), "your family", str(bp["winner_name"]))
				return {"ok": true, "message": "Done."}
			return {"ok": true, "message": "You live with it for now."}
		"c_filing":
			var f: Dictionary = LTFoundations.get_f(w, int(d.get("fid", -1)))
			if f.is_empty() or not f.has("filing_due"):
				return {"ok": true, "message": "Done."}
			var fd: Dictionary = f["filing_due"]
			if key == "file":
				f.erase("filing_due")
				f["filings_missed"] = 0
				LTFoundations._log(w, f, "Filed the yearly IRS %s: %s came in this year." % [fd["form"], LTMoney.fmt(int(fd["year_in"]))])
				return {"ok": true, "message": "Filed."}
			return {"ok": true, "message": "It is still due by %s." % LTCalendar.short(int(fd["by"]))}
	return {"ok": true, "message": "Done."}


## Monthly for the player: buyers for listed land, and a filing left too long.
static func monthly(w: LTWorld, c: Dictionary) -> void:
	_land_buyers(w, c)
	var f: Dictionary = my_fund(w, c)
	if not f.is_empty() and f.has("filing_due") and w.day > int(f["filing_due"]["by"]):
		f.erase("filing_due")
		f["filings_missed"] = int(f["filings_missed"]) + 1
		LTFoundations._log(w, f, "Missed the yearly IRS filing (%d in a row)." % int(f["filings_missed"]))
		w.log_sim(c, "%s missed its yearly IRS filing (%d in a row). Three and the IRS takes away the tax exempt status." % [f["name"], int(f["filings_missed"])], true)
		if int(f["filings_missed"]) >= 3:
			f["status"] = "revoked"
			LTFoundations._log(w, f, "The IRS revoked the tax exempt status after three years without a filing.")
			w.chronicle_add("%s lost its tax exempt status after missing three years of IRS filings." % f["name"], "charity", true, [c["id"]])
