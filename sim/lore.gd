class_name LTLore
extends RefCounted
## Histories for the things that were here before the town, and the animals that
## live around it. Every new game writes them fresh (from the town's own seed, so
## two games on the same map tell different stories), and the same game always
## tells the same one, save after save.

const ORIGINS: Array = ["Norway", "Sweden", "Germany", "Bohemia", "Ireland", "Denmark", "Wales", "Ohio", "Iowa", "Ukraine", "the Netherlands", "Finland", "Illinois", "Poland", "Scotland"]
const FIRST_M: Array = ["Ole", "Lars", "August", "Josef", "Patrick", "Henrik", "Gustav", "Wilhelm", "Emil", "Tomas", "Anders", "Johann", "Michael", "Peder", "Karl", "Thomas", "Frank", "Walter"]
const FIRST_F: Array = ["Ingrid", "Anna", "Marta", "Bridget", "Karin", "Hilda", "Elsa", "Rosa", "Maria", "Signe", "Clara", "Agnes", "Mae", "Ruth", "Dagny", "Frieda", "Nora", "Edith"]
const SURNAMES: Array = ["Haugen", "Lindqvist", "Becker", "Novak", "Sullivan", "Jensen", "Pryce", "Hartmann", "Kowalski", "Brekke", "Visser", "Koskinen", "Olson", "Ruud", "Schultz", "Dvorak", "Moe", "Halvorsen", "Strand", "Muller", "Thorson", "Baker", "Kellerman", "Nyberg"]


static func _rng(w: LTWorld, salt: int) -> RandomNumberGenerator:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = ("%d|%d" % [w.seed_value, salt]).hash()
	return r


static func _pick(r: RandomNumberGenerator, a: Array):
	return a[r.randi_range(0, a.size() - 1)]


## About when a sentence happened: the first year in it, or the era it names.
static func _when(text: String) -> int:
	var re: RegEx = RegEx.new()
	re.compile("(18|19|20)\\d\\d")
	var m: RegExMatch = re.search(text)
	if m != null:
		return int(m.get_string())
	for k in [["Grasshoppers", 1880], ["1930s", 1935], ["1980s", 1985], ["coffee can", 1925]]:
		if text.contains(str(k[0])):
			return int(k[1])
	return 1950


static func _person(r: RandomNumberGenerator, female: bool, last: String = "") -> String:
	return "%s %s" % [_pick(r, FIRST_F if female else FIRST_M), last if last != "" else _pick(r, SURNAMES)]


## The story of a landmark: {title, status, facts: [[label, value]], story: [sentences]}.
static func landmark(w: LTWorld, idx: int) -> Dictionary:
	var marks: Array = LTTerrain.landmarks(w)
	if idx < 0 or idx >= marks.size():
		return {}
	var m: Dictionary = marks[idx]
	var r: RandomNumberGenerator = _rng(w, idx * 7919 + 3)
	var now: int = LTCalendar.year(w.day)
	var fam: String = _pick(r, SURNAMES)
	# a farm keeps the family name it shows on the map
	if str(m["kind"]) == "farmstead" and str(m.get("name", "")).ends_with(" farm"):
		fam = str(m["name"]).trim_suffix(" farm")
	var he: String = _person(r, false, fam)
	var she: String = _person(r, true, fam)
	var from: String = _pick(r, ORIGINS)
	var built: int = r.randi_range(1872, 1915)
	var story: Array = []
	var facts: Array = []
	var status: String = ""
	var title: String = str(m.get("name", m["kind"])).capitalize()
	match str(m["kind"]):
		"farmstead", "ruin":
			var ruin: bool = str(m["kind"]) == "ruin"
			title = ("The old %s place" % fam) if ruin else ("The %s farm" % fam)
			story.append("%s and %s came from %s in %d and filed a homestead claim on this quarter section, living their first winter in a sod house dug into the rise." % [he, she, from, built])
			var events: Array = [
				"The blizzard of %d buried the stock; %s strung a rope from the house to the barn so no one would get lost doing chores." % [built + r.randi_range(3, 12), he.split(" ")[0]],
				"Grasshoppers took the wheat two years running, and the family nearly gave the land back.",
				"They built the frame house in %d with lumber hauled from the railroad, and the sod house became a root cellar." % (built + r.randi_range(8, 20)),
				"In the dry years of the 1930s the topsoil blew to the next county, and the %s boys went to work on a road crew to keep the farm." % fam,
				"Electric lines reached the farm in %d; neighbors came to see the first light bulb turned on." % r.randi_range(1946, 1954),
				"Their son %s came home from the war in %d and never talked about it, but planted the row of cottonwoods on the west side." % [_pick(r, FIRST_M), _pick(r, [1919, 1945, 1946, 1953, 1973])],
				"A barn fire in %d took the hay and two horses; the neighbors raised a new barn in a single weekend." % r.randi_range(1920, 1975),
				"%s kept the best garden in the county and won a ribbon at the fair every year from %d until she was ninety." % [she.split(" ")[0], r.randi_range(1925, 1960)],
				"The farm crisis of the 1980s nearly cost them the land; they sold the cattle and kept the farm.",
				"A tornado in %d lifted the machine shed roof and set it down whole in the pasture." % r.randi_range(1950, 2015),
				"Somewhere on the place, family stories say, %s buried a coffee can of silver dollars nobody has ever found." % he.split(" ")[0],
			]
			for i in r.randi_range(2, 3):
				var e: String = _pick(r, events)
				if not story.has(e):
					story.append(e)
			# tell what happened in the order it happened
			var first: String = story.pop_front()
			story.sort_custom(func(x, y): return _when(x) < _when(y))
			story.push_front(first)
			if ruin:
				var left: int = r.randi_range(1958, 1996)
				story.append("The last of the family moved to the city in %d. The house has stood empty since, its windows gone, the lilacs still blooming by the door every spring." % left)
				status = "Abandoned since %d" % left
				facts = [["Homesteaded", str(built)], ["Abandoned", str(left)], ["Owner", "%s heirs, living out of state" % fam], ["Condition", _pick(r, ["roof caved in", "leaning badly", "walls standing, roof gone", "barn collapsed, house standing"])]]
			else:
				var gen: int = clampi((now - built) / r.randi_range(22, 34), 3, 6)
				var owner: String = _person(r, r.randf() < 0.4, fam)
				story.append("Today %s farms it, the %s generation on this land, with %s." % [owner, ["", "", "", "fourth", "fifth", "sixth", "seventh"][gen], _pick(r, ["corn and soybeans", "wheat and a cow herd", "beef cattle and hay", "dairy cows", "sunflowers and wheat"])])
				status = "Working farm"
				facts = [["Homesteaded", str(built)], ["Family", fam], ["Generations", str(gen)], ["Acres", str(160 * r.randi_range(2, 12))]]
				if m.has("family"):
					facts.append(["Living here", "%d" % int(m["family"])])
				if int(m.get("road", -1)) >= 0:
					var rd: String = str(w.streets[int(m["road"])]["name"])
					story.append("The family lives outside town on %s. They drive in to %s for groceries, hardware and a meal out, and haul the big loads home from the county seat." % [rd, w.city["name"]])
					facts.append(["Road", rd])
		"church":
			var est: int = built + r.randi_range(2, 15)
			var pastor: String = "Pastor %s" % _person(r, r.randf() < 0.35)
			story.append("Settlers from %s built the first church here in %d, meeting in a granary until the walls were up." % [from, est])
			var events2: Array = [
				"The steeple bell came by rail in %d, paid for a little egg money at a time." % (est + r.randi_range(5, 25)),
				"Lightning struck the steeple in %d; the congregation rebuilt it taller." % r.randi_range(1910, 1990),
				"Services were held in %s until %d." % [from.replace("the ", ""), r.randi_range(1918, 1945)],
				"The cemetery holds %d graves, the oldest a child's, dated %d." % [r.randi_range(60, 340), est + r.randi_range(0, 4)],
				"The ladies' aid has served a fall supper every October since %d." % r.randi_range(1920, 1960),
				"In %d the roads drifted shut on Christmas Eve and families walked in across the fields with lanterns." % r.randi_range(1930, 1980),
			]
			for i in 3:
				var e2: String = _pick(r, events2)
				if not story.has(e2):
					story.append(e2)
			var members: int = r.randi_range(18, 140)
			story.append("%s now preaches here twice a month to about %d members." % [pastor, members])
			status = "Active congregation"
			facts = [["Founded", str(est)], ["Members", str(members)], ["Graves", "%d" % r.randi_range(60, 340)], ["Bell cast", str(est + r.randi_range(3, 30))]]
		"schoolhouse":
			var opened: int = built + r.randi_range(4, 18)
			var teacher: String = "Miss %s" % _person(r, true)
			story.append("District families built the one room school in %d. %s taught all eight grades here for %d years, and boarded with the families in turn." % [opened, teacher, r.randi_range(3, 31)])
			story.append(_pick(r, ["The blizzard of %d kept eleven children and their teacher here for two nights, burning the desks for heat." % r.randi_range(1888, 1950), "Pupils walked or rode up to four miles; one boy rode a mule named Captain every day for six years.", "The last class had only four pupils."]))
			status = str(m.get("name", "Closed"))
			facts = [["Opened", str(opened)], ["Pupils at most", str(r.randi_range(14, 42))], ["Grades", "1 through 8"], ["Now", _pick(r, ["used for hay storage", "empty", "a polling place on election day", "kept up by an old student"])]]
			if m.has("restored_day"):
				story.append("%s raised the money to restore it in %d: a new roof, a level foundation and the old windows rebuilt. It is open as a museum on summer Sundays." % [m.get("restored_by", "The historical society"), LTCalendar.year(int(m["restored_day"]))])
				status = "Restored, open as a museum"
				facts[3] = ["Now", "a museum on summer Sundays"]
		"windmill":
			title = "Windmill and stock tank"
			story.append("A %s windmill put up in %d pumps water from about %d feet down for the cattle." % [_pick(r, ["Aermotor", "Dempster", "Baker"]), r.randi_range(1915, 1965), r.randi_range(40, 180)])
			story.append(_pick(r, ["It still turns in any wind over ten miles an hour.", "A broken blade from the 1990s was never replaced; it still pumps.", "Hawks nest on the platform most springs."]))
			status = "Still pumping"
			facts = [["Built", str(r.randi_range(1915, 1965))], ["Well depth", "%d ft" % r.randi_range(40, 180)], ["Tank", "%d gallons" % (r.randi_range(4, 12) * 100)]]
		"cabin":
			var owner2: String = _person(r, r.randf() < 0.5)
			story.append("%s built this cabin by hand in %d from %s, and it has been in the family since." % [_person(r, false), r.randi_range(1935, 1985), _pick(r, ["logs cut on the lake shore", "lumber from a torn down barn", "a kit ordered from a catalog"])])
			story.append("%s comes up %s." % [owner2, _pick(r, ["every summer and opens it the week the ice goes out", "for deer season and the fishing opener", "most weekends from May to October"])])
			status = "Seasonal cabin"
			facts = [["Owner", owner2], ["Built", str(r.randi_range(1935, 1985))], ["Best catch", "%s, %d lb" % [_pick(r, ["walleye", "northern pike", "bass", "perch"]), r.randi_range(2, 22)]]]
		"dock":
			story.append("The state built this public boat ramp in %d after anglers petitioned for years." % r.randi_range(1962, 2005))
			status = "Public access"
			facts = [["Built", str(r.randi_range(1962, 2005))], ["Parking", "%d trailers" % r.randi_range(6, 20)]]
		"elevator":
			var coop: int = r.randi_range(1910, 1948)
			story.append("Farmers pooled their money in %d to build their own elevator rather than sell to the line companies at their price." % coop)
			story.append(_pick(r, ["The concrete bins were added in %d, the tallest thing for twenty miles." % r.randi_range(1950, 1975), "A dust explosion in %d blew out the headhouse windows; no one was hurt." % r.randi_range(1955, 1990), "At harvest the trucks line up past the tracks into the night."]))
			status = "Farmer owned co-op"
			facts = [["Founded", str(coop)], ["Members", str(r.randi_range(80, 420))], ["Storage", "%s bushels" % LTGeography._thousands(r.randi_range(3, 18) * 100000)]]
		"lookout":
			story.append("The fire lookout went up in %d. Someone has watched for smoke from it every dry summer since." % r.randi_range(1924, 1940))
			story.append(_pick(r, ["In %d the lookout spotted the fire that would have burned the whole ridge, in time." % r.randi_range(1950, 2012), "The log book has entries from four generations of lookouts.", "Visitors carve their initials in the railing; the oldest are from 1931."]))
			status = "Staffed in fire season"
			facts = [["Built", str(r.randi_range(1924, 1940))], ["View", "about %d miles" % r.randi_range(30, 70)]]
	return {"title": title, "status": status, "facts": facts, "story": story}


# ---------------------------------------------------------------- animals

const SPECIES: Dictionary = {
	"deer": {"name": "White-tailed deer", "male": "buck", "female": "doe", "life": [1, 12], "lb": [[110, 300], [90, 200]]},
	"elk": {"name": "Elk", "male": "bull", "female": "cow", "life": [1, 18], "lb": [[600, 1000], [450, 600]]},
	"goat": {"name": "Mountain goat", "male": "billy", "female": "nanny", "life": [1, 15], "lb": [[180, 300], [100, 170]]},
	"duck": {"name": "Mallard", "male": "drake", "female": "hen", "life": [1, 9], "lb": [[2, 3], [2, 3]]},
	"pheasant": {"name": "Ring-necked pheasant", "male": "rooster", "female": "hen", "life": [1, 4], "lb": [[2, 3], [1, 2]]},
}


## An animal's record, from its place in the herd and the town's seed; health
## follows the season and the weather.
static func animal(w: LTWorld, kind: String, idx: int, hour: float) -> Dictionary:
	var sp: Dictionary = SPECIES.get(kind, {})
	if sp.is_empty():
		return {}
	var r: RandomNumberGenerator = _rng(w, 100000 + idx * 131)
	var male: bool = r.randf() < 0.5
	var age: int = r.randi_range(int(sp["life"][0]), int(sp["life"][1]) / 2 + 1)
	var lb: Array = sp["lb"][0 if male else 1]
	var weight: int = r.randi_range(int(lb[0]), int(lb[1]))
	var base: float = r.randf_range(70.0, 98.0) - float(age) * 1.5
	var season: String = LTCalendar.season(w.day)
	if season == "Winter":
		base -= 14.0 if w.weather == "Snow" else 8.0
	elif season == "Spring":
		base -= 3.0
	var health: int = clampi(int(base), 15, 100)
	var cond: String = "thriving" if health >= 85 else ("healthy" if health >= 70 else ("thin" if health >= 50 else "struggling"))
	var doing: String
	if hour < 5.5 or hour > 21.0:
		doing = "bedded down for the night" if kind != "duck" else "resting on the water"
	elif hour < 8.5 or hour > 18.0:
		doing = {"deer": "feeding at the field edge", "elk": "grazing the meadow", "goat": "picking along the rocks", "duck": "dabbling in the shallows", "pheasant": "feeding in the stubble"}.get(kind, "feeding")
	else:
		doing = {"deer": "resting in the shade of the trees", "elk": "chewing cud in the timber", "goat": "sunning on a ledge", "duck": "preening on the shore", "pheasant": "hiding in the tall grass"}.get(kind, "resting")
	var marks: Array = ["a notch in the left ear", "a white blaze on the chest", "an old scar on the flank", "a limp it does not seem to mind", "unusually dark coloring", "a crooked antler point", "no marks to speak of"]
	var notes: Dictionary = {
		"deer": "Deer browse the forest edge and raid gardens in hard winters.",
		"elk": "Elk bugle in September; you can hear them across the valley.",
		"goat": "Mountain goats climb rock that no predator can follow.",
		"duck": "Mallards stay until the lake freezes, then fly south together.",
		"pheasant": "Pheasants roost in tall grass and cattails and run before they fly.",
	}
	return {
		"title": "%s (%s)" % [sp["name"], sp["male"] if male else sp["female"]],
		"facts": [["Sex", "male" if male else "female"], ["Age", "%d year%s" % [age, "" if age == 1 else "s"]], ["Weight", "about %d lb" % weight],
			["Health", "%d%%, %s" % [health, cond]], ["Doing now", doing], ["Markings", _pick(r, marks)]],
		"note": str(notes.get(kind, "")),
		"health": health,
	}
