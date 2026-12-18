extends RefCounted
## Low-poly Sims: chunky, flat-shaded people built from faceted boxes and prisms,
## dressed for their real job, age and the season. Each Sim is five meshes (body,
## head, two arms, two legs) with the colors baked in, so a crowd stays cheap to
## draw on a phone; Sims who look alike share meshes.

const SKIN: Array = [Color(0.96, 0.8, 0.69), Color(0.87, 0.67, 0.5), Color(0.76, 0.55, 0.38), Color(0.6, 0.42, 0.28), Color(0.45, 0.31, 0.2), Color(0.33, 0.22, 0.15)]
const HAIR: Array = [Color(0.1, 0.08, 0.06), Color(0.3, 0.2, 0.1), Color(0.55, 0.35, 0.15), Color(0.85, 0.7, 0.4), Color(0.6, 0.6, 0.6), Color(0.9, 0.9, 0.88), Color(0.5, 0.15, 0.08)]

static var _cache: Dictionary = {}
static var _mat: StandardMaterial3D


static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.82
	return _mat


# ---------------------------------------------------------------- what a Sim wears

static func _h(seed_v: int, k: int) -> float:
	return fposmod(sin(float(seed_v) * 12.9898 + float(k) * 78.233) * 43758.5453, 1.0)


static func _pick(seed_v: int, k: int, a: Array):
	return a[int(_h(seed_v, k) * float(a.size())) % a.size()]


## The outfit, from the Sim's job and life: [shirt, pants, shoes, hat, vest, apron, tie, coat].
static func outfit(w: LTWorld, c: Dictionary) -> Dictionary:
	var id: int = int(c["id"])
	var age: int = w.age_years(c)
	var title: String = str(c["job"].get("title", "")).to_lower()
	var kind: String = str(c["job"]["kind"])
	if kind == "owner":
		var b: Dictionary = w.biz(int(c["job"].get("employer", -1)))
		title = str(LTEconomy.tcfg(str(b.get("type", ""))).get("title", "")) if not b.is_empty() else title
		if not b.is_empty():
			title += " " + str(b["type"])
	var o: Dictionary = {
		"shirt": _pick(id, 1, [Color(0.75, 0.2, 0.2), Color(0.2, 0.45, 0.7), Color(0.3, 0.55, 0.3), Color(0.85, 0.75, 0.3), Color(0.55, 0.35, 0.6), Color(0.9, 0.9, 0.88), Color(0.35, 0.35, 0.38)]),
		"pants": _pick(id, 2, [Color(0.18, 0.3, 0.55), Color(0.22, 0.24, 0.3), Color(0.55, 0.48, 0.35), Color(0.3, 0.3, 0.32)]),
		"shoes": _pick(id, 3, [Color(0.25, 0.18, 0.12), Color(0.15, 0.15, 0.17), Color(0.85, 0.85, 0.85)]),
		"hat": "", "hat_color": Color.WHITE, "vest": false, "apron": false, "tie": Color(0, 0, 0, 0), "sleeves": "short", "coat": Color(0, 0, 0, 0),
	}
	var has: Callable = func(words: Array) -> bool:
		for wd in words:
			if title.contains(wd):
				return true
		return false
	if age < 18:
		o["shirt"] = _pick(id, 4, [Color(0.95, 0.45, 0.2), Color(0.25, 0.6, 0.9), Color(0.95, 0.8, 0.2), Color(0.4, 0.75, 0.35), Color(0.85, 0.35, 0.6)])
		o["pants"] = Color(0.2, 0.35, 0.6)
		o["shoes"] = _pick(id, 5, [Color(0.9, 0.9, 0.9), Color(0.85, 0.2, 0.2), Color(0.2, 0.3, 0.7)])
	elif has.call(["construction", "laborer", "carpenter", "builder", "crew", "roofer"]):
		o["hat"] = "hard"
		o["hat_color"] = Color(0.98, 0.78, 0.12)
		o["vest"] = true
		o["shirt"] = Color(0.6, 0.6, 0.62)
		o["pants"] = Color(0.18, 0.32, 0.6)
		o["shoes"] = Color(0.4, 0.26, 0.14)
	elif has.call(["quarry", "mine", "miner", "sawmill", "mill"]):
		o["hat"] = "hard"
		o["hat_color"] = Color(0.92, 0.92, 0.9)
		o["vest"] = true
		o["shirt"] = Color(0.35, 0.4, 0.5)
		o["pants"] = Color(0.18, 0.28, 0.5)
		o["shoes"] = Color(0.35, 0.22, 0.12)
	elif has.call(["nurse", "doctor", "clinic", "medic", "pharmac", "dentist"]):
		o["shirt"] = Color(0.25, 0.62, 0.62) if not title.contains("doctor") else Color(0.92, 0.94, 0.96)
		o["pants"] = Color(0.25, 0.62, 0.62)
		o["shoes"] = Color(0.92, 0.92, 0.92)
	elif has.call(["farm", "rancher", "ranch", "field", "grain"]):
		o["hat"] = "cap"
		o["hat_color"] = _pick(id, 6, [Color(0.7, 0.15, 0.12), Color(0.2, 0.45, 0.25), Color(0.85, 0.7, 0.2)])
		o["shirt"] = _pick(id, 7, [Color(0.72, 0.18, 0.15), Color(0.3, 0.45, 0.65), Color(0.85, 0.8, 0.7)])
		o["pants"] = Color(0.2, 0.32, 0.55)
		o["apron"] = true
		o["shoes"] = Color(0.35, 0.22, 0.12)
	elif has.call(["mechanic", "repair", "truck", "driver", "warehouse", "factory", "worker", "logistics"]):
		o["shirt"] = Color(0.2, 0.27, 0.42)
		o["pants"] = Color(0.2, 0.27, 0.42)
		o["shoes"] = Color(0.2, 0.15, 0.1)
		if title.contains("warehouse"):
			o["vest"] = true
	elif has.call(["cook", "chef", "baker", "bakery", "cafe", "bar"]):
		o["shirt"] = Color(0.94, 0.94, 0.92)
		o["pants"] = Color(0.15, 0.15, 0.17)
		o["apron"] = true
		o["shoes"] = Color(0.12, 0.12, 0.13)
	elif has.call(["teacher", "clerk", "bank", "lawyer", "attorney", "real estate", "agent", "office", "manager", "finance", "officer", "mayor"]):
		o["shirt"] = _pick(id, 8, [Color(0.75, 0.85, 0.95), Color(0.95, 0.95, 0.95), Color(0.85, 0.82, 0.75)])
		o["pants"] = _pick(id, 9, [Color(0.3, 0.3, 0.34), Color(0.5, 0.44, 0.34), Color(0.15, 0.17, 0.25)])
		o["shoes"] = Color(0.15, 0.1, 0.08)
		o["sleeves"] = "long"
		if has.call(["bank", "lawyer", "attorney", "finance", "mayor"]) and str(c["sex"]) != "F":
			o["tie"] = _pick(id, 10, [Color(0.6, 0.12, 0.15), Color(0.15, 0.25, 0.5), Color(0.2, 0.35, 0.25)])
	elif bool(c.get("retired", false)):
		o["shirt"] = _pick(id, 11, [Color(0.55, 0.45, 0.6), Color(0.45, 0.55, 0.65), Color(0.65, 0.55, 0.45)])
		o["pants"] = Color(0.5, 0.46, 0.4)
		o["sleeves"] = "long"
	# winter: a coat, and a knit cap for some who have no hat for work
	if LTCalendar.season(w.day) == "Winter":
		o["coat"] = _pick(id, 12, [Color(0.15, 0.2, 0.35), Color(0.45, 0.12, 0.12), Color(0.25, 0.35, 0.2), Color(0.3, 0.28, 0.26), Color(0.85, 0.75, 0.3)])
		o["sleeves"] = "long"
		if str(o["hat"]) == "" and _h(id, 13) < 0.5:
			o["hat"] = "knit"
			o["hat_color"] = _pick(id, 14, [Color(0.75, 0.15, 0.15), Color(0.2, 0.3, 0.6), Color(0.9, 0.9, 0.88), Color(0.3, 0.55, 0.3)])
	return o


# ---------------------------------------------------------------- building the meshes

## A faceted box tapered from bottom to top: bottom [w, d], top [w, d], from y0 to y1.
static func _taper(st: SurfaceTool, c: Vector3, bw: float, bd: float, tw: float, td: float, y0: float, y1: float, col: Color, front_lean: float = 0.0) -> void:
	var b: Array = [Vector3(-bw, y0, -bd), Vector3(bw, y0, -bd), Vector3(bw, y0, bd), Vector3(-bw, y0, bd)]
	var t: Array = [Vector3(-tw, y1, -td + front_lean), Vector3(tw, y1, -td + front_lean), Vector3(tw, y1, td + front_lean), Vector3(-tw, y1, td + front_lean)]
	for i in 4:
		b[i] = (b[i] as Vector3) * Vector3(0.5, 1, 0.5) + c
		t[i] = (t[i] as Vector3) * Vector3(0.5, 1, 0.5) + c
	_quad(st, b[0], b[1], t[1], t[0], col)
	_quad(st, b[1], b[2], t[2], t[1], col)
	_quad(st, b[2], b[3], t[3], t[2], col)
	_quad(st, b[3], b[0], t[0], t[3], col)
	_quad(st, t[0], t[1], t[2], t[3], col)
	_quad(st, b[3], b[2], b[1], b[0], col)


## A box with its four upright edges cut off: an eight sided block, like a low-poly head.
static func _bevel(st: SurfaceTool, c: Vector3, w: float, d: float, y0: float, y1: float, cut: float, col: Color, top_scale: float = 1.0) -> void:
	var ring: Array = []
	var hw: float = w * 0.5
	var hd: float = d * 0.5
	for p in [Vector2(-hw + cut, -hd), Vector2(hw - cut, -hd), Vector2(hw, -hd + cut), Vector2(hw, hd - cut), Vector2(hw - cut, hd), Vector2(-hw + cut, hd), Vector2(-hw, hd - cut), Vector2(-hw, -hd + cut)]:
		ring.append(p)
	var n: int = ring.size()
	for i in n:
		var a: Vector2 = ring[i]
		var b2: Vector2 = ring[(i + 1) % n]
		_quad(st, c + Vector3(a.x, y0, a.y), c + Vector3(b2.x, y0, b2.y), c + Vector3(b2.x * top_scale, y1, b2.y * top_scale), c + Vector3(a.x * top_scale, y1, a.y * top_scale), col)
	for i in range(1, n - 1):
		var a2: Vector2 = ring[0]
		var b3: Vector2 = ring[i]
		var c3: Vector2 = ring[i + 1]
		_tri(st, c + Vector3(a2.x * top_scale, y1, a2.y * top_scale), c + Vector3(b3.x * top_scale, y1, b3.y * top_scale), c + Vector3(c3.x * top_scale, y1, c3.y * top_scale), col)
		_tri(st, c + Vector3(c3.x, y0, c3.y), c + Vector3(b3.x, y0, b3.y), c + Vector3(a2.x, y0, a2.y), col)


## A low-poly dome: the crown of a hard hat or a knit cap.
static func _dome(st: SurfaceTool, c: Vector3, r: float, h: float, sides: int, col: Color) -> void:
	var rings: Array = [[1.0, 0.0], [0.82, 0.55], [0.45, 0.9]]
	for k in rings.size() - 1:
		var r0: float = float(rings[k][0]) * r
		var r1: float = float(rings[k + 1][0]) * r
		var y0: float = float(rings[k][1]) * h
		var y1: float = float(rings[k + 1][1]) * h
		for i in sides:
			var a0: float = TAU * float(i) / float(sides)
			var a1: float = TAU * float(i + 1) / float(sides)
			_quad(st, c + Vector3(cos(a0) * r0, y0, sin(a0) * r0), c + Vector3(cos(a1) * r0, y0, sin(a1) * r0), c + Vector3(cos(a1) * r1, y1, sin(a1) * r1), c + Vector3(cos(a0) * r1, y1, sin(a0) * r1), col)
	var rt: float = float(rings[2][0]) * r
	for i in sides:
		var a2: float = TAU * float(i) / float(sides)
		var a3: float = TAU * float(i + 1) / float(sides)
		_tri(st, c + Vector3(0, h, 0), c + Vector3(cos(a2) * rt, float(rings[2][1]) * h, sin(a2) * rt), c + Vector3(cos(a3) * rt, float(rings[2][1]) * h, sin(a3) * rt), col)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(st, a, b, c, col)
	_tri(st, a, c, d, col)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	# one normal for the whole face: the flat, faceted look
	var n: Vector3 = (c - a).cross(b - a).normalized()
	for v in [a, b, c]:
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(v)


static func _begin() -> SurfaceTool:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


## The five meshes for a look: {body, head, arm, leg}. Built once per look and shared.
static func meshes(look: Dictionary) -> Dictionary:
	var key: String = str(look)
	if _cache.has(key):
		return _cache[key]
	var skin: Color = look["skin"]
	var o: Dictionary = look["outfit"]
	var shirt: Color = o["shirt"]
	var coat: Color = o["coat"]
	var top: Color = coat if coat.a > 0.0 else shirt
	var pants: Color = o["pants"]
	var bw: float = float(look["build"])
	var female: bool = bool(look["female"])
	# body: hips, torso, neck; a vest, an apron, a tie on top
	var st: SurfaceTool = _begin()
	_bevel(st, Vector3.ZERO, 0.36 * bw, 0.22, 0.84, 0.99, 0.05, pants, 1.0)
	var sw: float = (0.40 if female else 0.46) * bw
	var thick: float = 0.04 if coat.a > 0.0 else 0.0
	# a faceted torso, narrow at the waist and broad at the shoulders
	_bevel(st, Vector3.ZERO, (0.34 + thick) * bw, 0.21 + thick, 0.98, 1.36, 0.06, top, (sw + thick) / ((0.34 + thick) * bw))
	_bevel(st, Vector3.ZERO, (sw + thick), 0.26 + thick, 1.36, 1.45, 0.08, top, 0.72)
	_bevel(st, Vector3.ZERO, 0.11, 0.11, 1.43, 1.53, 0.03, skin, 0.95)
	if bool(o["vest"]):
		# a safety vest goes over whatever they wear, coat included
		var orange: Color = Color(0.95, 0.45, 0.08)
		var yel: Color = Color(0.92, 0.9, 0.35)
		var vz: float = 0.128 + thick * 0.5
		_bevel(st, Vector3.ZERO, (0.37 + thick) * bw, 0.235 + thick, 1.0, 1.38, 0.06, orange, (sw + thick + 0.02) / ((0.37 + thick) * bw))
		for x in [-0.09, 0.09]:
			_taper(st, Vector3(x * bw, 0, vz), 0.045, 0.012, 0.045, 0.012, 1.02, 1.42, yel)
			_taper(st, Vector3(x * bw, 0, -vz), 0.045, 0.012, 0.045, 0.012, 1.02, 1.42, yel)
		_taper(st, Vector3(0, 0, vz), (0.4 + thick) * bw, 0.012, (0.4 + thick) * bw, 0.012, 1.08, 1.13, yel)
	if bool(o["apron"]):
		var ap: Color = Color(0.92, 0.92, 0.9) if pants != Color(0.2, 0.32, 0.55) else Color(0.25, 0.38, 0.62)
		_taper(st, Vector3(0, 0, 0.115), 0.3 * bw, 0.015, 0.26 * bw, 0.015, 0.7, 1.3, ap)
	var tie: Color = o["tie"]
	if tie.a > 0.0 and coat.a <= 0.0:
		_taper(st, Vector3(0, 0, 0.128), 0.05, 0.012, 0.035, 0.012, 1.08, 1.42, tie)
	var body: ArrayMesh = st.commit()
	# head: a beveled block with a face, hair and maybe a hat
	st = _begin()
	_bevel(st, Vector3(0, 0, 0), 0.26, 0.27, 1.52, 1.82, 0.06, skin, 0.9)
	var dark: Color = Color(0.1, 0.08, 0.07)
	for x in [-0.055, 0.055]:
		_taper(st, Vector3(x, 0, 0.126), 0.035, 0.01, 0.035, 0.01, 1.665, 1.695, Color(0.97, 0.97, 0.95))
		_taper(st, Vector3(x, 0, 0.13), 0.02, 0.01, 0.02, 0.01, 1.668, 1.692, dark)
		_taper(st, Vector3(x, 0, 0.126), 0.05, 0.012, 0.05, 0.012, 1.71, 1.725, look["hair"])
	_taper(st, Vector3(0, 0, 0.13), 0.04, 0.04, 0.03, 0.02, 1.6, 1.66, skin.darkened(0.08))
	_taper(st, Vector3(0, 0, 0.126), 0.06, 0.01, 0.06, 0.01, 1.575, 1.585, skin.darkened(0.35))
	var hair: Color = look["hair"]
	var style: int = int(look["style"])
	if bool(look["beard"]):
		var bc: Color = hair.lerp(Color(0.6, 0.6, 0.6), 0.3)
		_bevel(st, Vector3(0, 0, 0.04), 0.25, 0.2, 1.52, 1.575, 0.05, bc, 1.0)
		_taper(st, Vector3(0, 0, 0.137), 0.11, 0.012, 0.13, 0.012, 1.575, 1.6, bc)
	match str(o["hat"]):
		"hard":
			var hc: Color = o["hat_color"]
			_taper(st, Vector3(0, 0, 0.02), 0.32, 0.34, 0.32, 0.34, 1.78, 1.8, hc)
			_dome(st, Vector3(0, 1.8, 0), 0.15, 0.13, 8, hc)
		"cap":
			var cc: Color = o["hat_color"]
			_dome(st, Vector3(0, 1.77, 0), 0.135, 0.09, 8, cc)
			_taper(st, Vector3(0, 0, 0.17), 0.2, 0.1, 0.2, 0.1, 1.77, 1.79, cc)
		"knit":
			_dome(st, Vector3(0, 1.75, 0), 0.14, 0.14, 8, o["hat_color"])
		_:
			if style != 3:
				# hair: a cap over the top and back, longer for some
				_taper(st, Vector3(0, 0, -0.01), 0.26, 0.27, 0.22, 0.23, 1.74, 1.84, hair)
				if style == 1 or style == 2:
					_taper(st, Vector3(0, 0, -0.1), 0.26, 0.07, 0.25, 0.08, (1.48 if style == 1 else 1.58), 1.78, hair)
	if str(o["hat"]) != "" and style != 3:
		_taper(st, Vector3(0, 0, -0.1), 0.25, 0.06, 0.25, 0.06, 1.64, 1.76, hair)
	var head: ArrayMesh = st.commit()
	# an arm hangs from the shoulder: sleeve, forearm, hand
	st = _begin()
	var sleeve: Color = top
	var long: bool = str(o["sleeves"]) == "long"
	_bevel(st, Vector3.ZERO, 0.105, 0.115, -0.32, 0.02, 0.03, sleeve, 1.08)
	_bevel(st, Vector3.ZERO, 0.085, 0.095, -0.58, -0.32, 0.025, sleeve if long else skin, 1.15)
	_bevel(st, Vector3(0, 0, 0.01), 0.085, 0.1, -0.7, -0.58, 0.025, skin, 0.95)
	var arm: ArrayMesh = st.commit()
	# a leg from the hip: trouser leg, cuff and boot
	st = _begin()
	_bevel(st, Vector3.ZERO, 0.14, 0.16, -0.76, 0.0, 0.04, pants, 1.12)
	_bevel(st, Vector3.ZERO, 0.15, 0.17, -0.8, -0.74, 0.04, pants.darkened(0.12), 1.0)
	_bevel(st, Vector3(0, 0, 0.04), 0.15, 0.26, -0.9, -0.8, 0.04, o["shoes"], 0.9)
	var leg: ArrayMesh = st.commit()
	var out: Dictionary = {"body": body, "head": head, "arm": arm, "leg": leg}
	if _cache.size() > 400:
		_cache.clear()
	_cache[key] = out
	return out


## Everything that decides how a Sim looks, so alike Sims share meshes.
static func look_of(w: LTWorld, c: Dictionary, highlight: bool) -> Dictionary:
	var looks: Dictionary = c["looks"]
	var age: int = w.age_years(c)
	var hair: Color = HAIR[int(looks.get("hair", 0)) % HAIR.size()]
	if age >= 60:
		hair = Color(0.82, 0.82, 0.82)
	var o: Dictionary = outfit(w, c)
	if highlight:
		o["shirt"] = (o["shirt"] as Color).lerp(Color(1.0, 0.85, 0.2), 0.5)
	if age >= 18 and w.cash(c) < 10000:
		o["shirt"] = (o["shirt"] as Color).lerp(Color(0.45, 0.42, 0.4), 0.4)
	var female: bool = str(c["sex"]) == "F"
	var id: int = int(c["id"])
	return {
		"skin": SKIN[int(looks.get("skin", 0)) % SKIN.size()], "hair": hair, "female": female,
		"build": snappedf(float(looks.get("build", 1.0)) * (0.92 if female else 1.0), 0.05),
		"style": (1 if _h(id, 20) < 0.6 else 2) if female else (3 if age > 45 and _h(id, 21) < 0.3 else 0),
		"beard": not female and age >= 20 and _h(id, 22) < 0.35, "outfit": o,
	}


## Puts a Sim together: Body (the rig, scaled to their height) holding the torso,
## head, arms and legs on pivots so they can walk.
static func build(rig: Node3D, look: Dictionary, height: float, child: bool) -> void:
	for ch in rig.get_children():
		ch.queue_free()
	var m: Dictionary = meshes(look)
	var s: float = height / 1.75
	rig.scale = Vector3.ONE * s
	var torso: MeshInstance3D = MeshInstance3D.new()
	torso.mesh = m["body"]
	torso.material_override = material()
	rig.add_child(torso)
	var head: MeshInstance3D = MeshInstance3D.new()
	head.name = "HeadMesh"
	head.mesh = m["head"]
	head.material_override = material()
	if child:
		# children's heads are big for their bodies
		head.scale = Vector3.ONE * 1.25
		head.position = Vector3(0, -1.52 * 0.25, 0)
	rig.add_child(head)
	var bw: float = float(look["build"])
	for side in [-1.0, 1.0]:
		var arm: MeshInstance3D = MeshInstance3D.new()
		arm.name = "ArmL" if side < 0 else "ArmR"
		arm.mesh = m["arm"]
		arm.material_override = material()
		arm.position = Vector3(side * (0.27 * bw if not bool(look["female"]) else 0.24 * bw), 1.4, 0)
		arm.rotation.z = side * 0.06
		rig.add_child(arm)
		var leg: MeshInstance3D = MeshInstance3D.new()
		leg.name = "LegL" if side < 0 else "LegR"
		leg.mesh = m["leg"]
		leg.material_override = material()
		leg.position = Vector3(side * 0.095 * bw, 0.88, 0)
		rig.add_child(leg)


## Walking swings arms and legs; sitting folds the legs; standing is still. An
## act moves the hands at work or play: "hammer" (one arm swinging down), "dig"
## (both arms working a shovel or hoe), "carry" (a load held in front), "push"
## (a mower or a wheelbarrow), "play" (arms up and about). "_still" holds the pose.
static func pose(rig: Node3D, moving: bool, sit: bool, t: float, act: String = "") -> void:
	var sw: float = sin(t * 7.0) * 0.55 if moving else 0.0
	var la: Node3D = rig.get_node_or_null("LegL")
	if la == null:
		return
	var lr: Node3D = rig.get_node("LegR")
	var al: Node3D = rig.get_node("ArmL")
	var ar: Node3D = rig.get_node("ArmR")
	rig.rotation.x = 0.0
	if sit:
		la.rotation.x = -1.45
		lr.rotation.x = -1.45
		al.rotation.x = -0.5
		ar.rotation.x = -0.5
		return
	la.rotation.x = sw
	lr.rotation.x = -sw
	al.rotation.x = -sw * 0.8
	ar.rotation.x = sw * 0.8
	var still: bool = act.ends_with("_still")
	var a: String = act.trim_suffix("_still")
	var k: float = 0.0 if still else t
	match a:
		"hammer":
			# a short hard swing from shoulder height, the other hand holding the work
			var hit: float = absf(sin(k * 4.5))
			ar.rotation.x = -2.2 + hit * 1.3
			al.rotation.x = -0.9
			rig.rotation.x = 0.12
		"dig":
			var dg: float = sin(k * 2.6)
			al.rotation.x = -0.9 + dg * 0.45
			ar.rotation.x = -0.7 + dg * 0.45
			rig.rotation.x = 0.25 + maxf(0.0, dg) * 0.15
		"carry":
			al.rotation.x = -1.2
			ar.rotation.x = -1.2
		"push":
			al.rotation.x = -1.0
			ar.rotation.x = -1.0
			rig.rotation.x = 0.1
		"play":
			var pw: float = sin(k * 9.0)
			al.rotation.x = -2.4 + pw * 0.6
			ar.rotation.x = -2.4 - pw * 0.6
