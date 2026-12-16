extends RefCounted
## Low-poly nature: faceted trees and animals in the same chunky, flat-shaded
## style as the Sims. Every face gets one normal and one color (with a small
## shade change from face to face), which gives the cut-gem look. Meshes are
## built once and shared; trees are drawn thousands at a time with MultiMesh.

const P = preload("res://town/people_look.gd")

static var _cache: Dictionary = {}


## A fixed small shade change per face, so flat colors still read as facets.
static func _shade(col: Color, k: int) -> Color:
	var j: float = (P._h(k, 7) - 0.5) * 0.12
	return Color(clampf(col.r + j, 0.0, 1.0), clampf(col.g + j, 0.0, 1.0), clampf(col.b + j * 0.7, 0.0, 1.0), col.a)


## A triangle whose face points away from `center`, whatever order the points came in.
static func _out_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, center: Vector3) -> void:
	var n: Vector3 = (c - a).cross(b - a)
	if n.dot((a + b + c) / 3.0 - center) < 0.0:
		P._tri(st, a, c, b, col)
	else:
		P._tri(st, a, b, c, col)


## A cone with `sides` faces: a pine tier.
static func _cone(st: SurfaceTool, base_y: float, r: float, top_y: float, sides: int, col: Color, twist: float, salt: int) -> void:
	var apex: Vector3 = Vector3(0, top_y, 0)
	var mid: Vector3 = Vector3(0, base_y + (top_y - base_y) * 0.3, 0)
	for i in sides:
		var a0: float = TAU * float(i) / float(sides) + twist
		var a1: float = TAU * float(i + 1) / float(sides) + twist
		var p0: Vector3 = Vector3(cos(a0) * r, base_y, sin(a0) * r)
		var p1: Vector3 = Vector3(cos(a1) * r, base_y, sin(a1) * r)
		_out_tri(st, p0, p1, apex, _shade(col, salt + i), mid)
		_out_tri(st, p0, p1, Vector3(0, base_y + 0.35, 0), col.darkened(0.25), Vector3(0, top_y, 0))


## A lumpy faceted ball: a leafy crown, a bush or a rock.
static func _lump(st: SurfaceTool, c: Vector3, r: Vector3, sides: int, rings: int, col: Color, salt: int, rough: float = 0.18) -> void:
	var pts: Array = []
	for k in rings + 1:
		var row: Array = []
		var v: float = PI * float(k) / float(rings)
		for i in sides:
			var u: float = TAU * float(i) / float(sides) + (0.5 * TAU / float(sides) if k % 2 == 1 else 0.0)
			var j: float = 1.0 + (P._h(salt + k * 31 + i, 3) - 0.5) * 2.0 * rough
			if k == 0 or k == rings:
				j = 1.0
			row.append(c + Vector3(sin(v) * cos(u) * r.x * j, cos(v) * r.y * j, sin(v) * sin(u) * r.z * j))
		pts.append(row)
	var f: int = 0
	for k in rings:
		for i in sides:
			var a: Vector3 = pts[k][i]
			var b: Vector3 = pts[k][(i + 1) % sides]
			var d: Vector3 = pts[k + 1][i]
			var e: Vector3 = pts[k + 1][(i + 1) % sides]
			f += 1
			# the top catches the light, the underside sits in shade
			var lift: float = 1.0 - float(k) / float(rings) * 0.3
			var fc: Color = _shade(col * Color(lift, lift, lift, 1.0), salt + f)
			if k > 0:
				_out_tri(st, a, b, d, fc, c)
			if k < rings - 1:
				_out_tri(st, b, e, d, _shade(fc, salt + f * 3), c)


## A tree, base at y = 0. Pines are three stacked tiers; leafy trees a few lumps.
static func tree(pine: bool, leaf: Color, bare: bool = false, variant: int = 0) -> ArrayMesh:
	var key: String = "tree|%s|%s|%s|%d" % [pine, leaf.to_html(), bare, variant]
	if _cache.has(key):
		return _cache[key]
	var st: SurfaceTool = P._begin()
	var bark: Color = Color(0.4, 0.27, 0.17)
	if pine:
		P._taper(st, Vector3.ZERO, 0.55, 0.55, 0.4, 0.4, 0.0, 2.6, bark)
		var tiers: Array = [[1.6, 2.5, 5.6], [3.6, 1.95, 7.6], [5.6, 1.35, 9.6]]
		var t: int = 0
		for tier in tiers:
			_cone(st, float(tier[0]), float(tier[1]), float(tier[2]), 7, leaf.darkened(0.06 * float(t)), 0.4 * float(t + variant), 10 * t + variant * 100)
			t += 1
	else:
		P._taper(st, Vector3.ZERO, 0.6, 0.6, 0.42, 0.42, 0.0, 3.4, bark)
		if bare:
			# winter: a few bare limbs
			for i in 4:
				var a: float = TAU * float(i) / 4.0 + 0.6 * float(variant)
				var tip: Vector3 = Vector3(cos(a) * 1.7, 5.4 + 0.4 * float(i % 2), sin(a) * 1.7)
				P._tri(st, Vector3(-0.15, 3.0, 0), Vector3(0.15, 3.0, 0), tip, bark.darkened(0.1))
				P._tri(st, Vector3(0.15, 3.0, 0), Vector3(-0.15, 3.0, 0), tip, bark.darkened(0.2))
		else:
			_lump(st, Vector3(0, 4.6, 0), Vector3(2.5, 2.2, 2.5), 7, 4, leaf, 1000 + variant * 50)
			_lump(st, Vector3(1.0, 5.6, 0.5), Vector3(1.5, 1.3, 1.5), 6, 3, leaf.lightened(0.06), 2000 + variant * 50)
			_lump(st, Vector3(-0.9, 5.2, -0.7), Vector3(1.4, 1.2, 1.4), 6, 3, leaf.darkened(0.05), 3000 + variant * 50)
	var m: ArrayMesh = st.commit()
	m.surface_set_material(0, P.material())
	_cache[key] = m
	return m


## A wild animal, facing +z, feet at y = 0.
static func animal(kind: String) -> ArrayMesh:
	var key: String = "animal|" + kind
	if _cache.has(key):
		return _cache[key]
	var st: SurfaceTool = P._begin()
	match kind:
		"deer":
			var c: Color = Color(0.6, 0.42, 0.25)
			_legs(st, 0.15, 0.46, 0.08, 0.76, c.darkened(0.25))
			_lump(st, Vector3(0, 1.0, 0), Vector3(0.3, 0.34, 0.72), 6, 3, c, 11, 0.06)
			_lump(st, Vector3(0, 0.95, -0.05), Vector3(0.22, 0.2, 0.5), 6, 3, Color(0.92, 0.88, 0.8), 12, 0.05)
			P._taper(st, Vector3(0, 0, 0.62), 0.24, 0.24, 0.16, 0.18, 1.1, 1.55, c, 0.18)
			_lump(st, Vector3(0, 1.62, 0.86), Vector3(0.14, 0.15, 0.24), 6, 3, c, 13, 0.05)
			P._tri(st, Vector3(-0.08, 1.72, 0.78), Vector3(-0.28, 1.86, 0.72), Vector3(-0.12, 1.78, 0.74), c.darkened(0.1))
			P._tri(st, Vector3(0.08, 1.72, 0.78), Vector3(0.12, 1.78, 0.74), Vector3(0.28, 1.86, 0.72), c.darkened(0.1))
			P._taper(st, Vector3(0, 0, -0.72), 0.12, 0.08, 0.04, 0.06, 1.02, 1.22, Color(0.95, 0.95, 0.92))
		"elk":
			var c2: Color = Color(0.52, 0.38, 0.24)
			_legs(st, 0.24, 0.68, 0.13, 1.05, c2.darkened(0.3))
			_lump(st, Vector3(0, 1.4, 0), Vector3(0.42, 0.48, 1.0), 6, 3, c2, 21, 0.06)
			P._taper(st, Vector3(0, 0, 0.85), 0.42, 0.4, 0.26, 0.26, 1.5, 2.15, c2.darkened(0.3), 0.25)
			_lump(st, Vector3(0, 2.2, 1.2), Vector3(0.2, 0.22, 0.36), 6, 3, c2.darkened(0.15), 22, 0.05)
			var ant: Color = Color(0.82, 0.76, 0.6)
			for sx in [-1.0, 1.0]:
				P._taper(st, Vector3(0.12 * sx, 0, 1.08), 0.07, 0.07, 0.05, 0.05, 2.3, 2.9, ant)
				P._taper(st, Vector3(0.28 * sx, 0, 1.0), 0.05, 0.05, 0.04, 0.04, 2.7, 3.15, ant)
				P._taper(st, Vector3(0.2 * sx, 0, 1.25), 0.05, 0.05, 0.04, 0.04, 2.55, 2.85, ant)
			_lump(st, Vector3(0, 1.32, -0.95), Vector3(0.3, 0.3, 0.18), 6, 2, Color(0.85, 0.75, 0.55), 23, 0.05)
		"goat":
			var c3: Color = Color(0.94, 0.94, 0.9)
			_legs(st, 0.14, 0.32, 0.1, 0.55, Color(0.25, 0.24, 0.22))
			_lump(st, Vector3(0, 0.78, 0), Vector3(0.28, 0.3, 0.52), 6, 3, c3, 31, 0.1)
			_lump(st, Vector3(0, 1.08, 0.5), Vector3(0.13, 0.16, 0.22), 6, 3, c3, 32, 0.05)
			for sx2 in [-1.0, 1.0]:
				P._taper(st, Vector3(0.06 * sx2, 0, 0.42), 0.05, 0.06, 0.02, 0.03, 1.2, 1.45, Color(0.2, 0.2, 0.2), -0.12)
			P._taper(st, Vector3(0, 0, 0.62), 0.06, 0.06, 0.02, 0.02, 0.8, 0.95, c3)
		"duck":
			var c4: Color = Color(0.5, 0.4, 0.3)
			_lump(st, Vector3(0, 0.2, 0), Vector3(0.17, 0.13, 0.27), 6, 3, c4, 41, 0.05)
			_lump(st, Vector3(0, 0.4, 0.18), Vector3(0.08, 0.09, 0.09), 6, 3, Color(0.1, 0.45, 0.22), 42, 0.03)
			P._taper(st, Vector3(0, 0, 0.29), 0.06, 0.05, 0.05, 0.03, 0.36, 0.4, Color(0.95, 0.7, 0.15))
			P._taper(st, Vector3(0, 0, 0.05), 0.2, 0.02, 0.2, 0.02, 0.3, 0.32, Color(0.92, 0.92, 0.9))
		"pheasant":
			var c5: Color = Color(0.7, 0.34, 0.12)
			_legs(st, 0.05, 0.0, 0.03, 0.25, Color(0.55, 0.45, 0.3))
			_lump(st, Vector3(0, 0.36, 0), Vector3(0.14, 0.13, 0.26), 6, 3, c5, 51, 0.05)
			_lump(st, Vector3(0, 0.56, 0.2), Vector3(0.07, 0.09, 0.08), 6, 3, Color(0.15, 0.42, 0.28), 52, 0.03)
			P._taper(st, Vector3(0, 0, 0.22), 0.06, 0.03, 0.07, 0.03, 0.5, 0.53, Color(0.85, 0.85, 0.85))
			P._taper(st, Vector3(0, 0, 0.28), 0.05, 0.05, 0.05, 0.05, 0.6, 0.66, Color(0.8, 0.15, 0.12))
			P._taper(st, Vector3(0, 0, -0.55), 0.03, 0.06, 0.1, 0.05, 0.35, 0.43, Color(0.55, 0.4, 0.2), 0.0)
		_:
			_lump(st, Vector3(0, 0.5, 0), Vector3(0.4, 0.4, 0.6), 6, 3, Color(0.5, 0.4, 0.3), 61)
	var m: ArrayMesh = st.commit()
	m.surface_set_material(0, P.material())
	_cache[key] = m
	return m


## Four legs at (±x, ±z) from the ground up to `top`.
static func _legs(st: SurfaceTool, x: float, z: float, r: float, top: float, col: Color) -> void:
	for sx in [-1.0, 1.0]:
		for sz in ([-1.0, 1.0] if z > 0.0 else [0.0]):
			P._taper(st, Vector3(x * sx, 0, z * sz), r * 0.75, r * 0.75, r * 1.1, r * 1.3, 0.0, top, col)
