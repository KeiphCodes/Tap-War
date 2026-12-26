extends CanvasLayer
## The title screen: the game's name over a live view of the town with the camera
## slowly circling it, and the things a player does before playing: continue,
## start a new game, load a save, change settings, learn how to play.

const NAVY: Color = LTPal.BAR
const PANEL: Color = LTPal.BAR_2
const LINE: Color = LTPal.BAR_LINE
const TEXT: Color = LTPal.BAR_TEXT
const TEXT_2: Color = LTPal.BAR_SUB
const ACCENT: Color = LTPal.SEL
const GOLD: Color = LTPal.TOWN

var main: Node
var root: Control
var side: PanelContainer
var body: VBoxContainer
var fade: ColorRect
var is_open: bool = false
var _cam: Dictionary = {}
var _t: float = 0.0
var _wash_grad: Gradient


func setup(p_main: Node) -> void:
	main = p_main
	layer = 20
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	# the title sits on a dark wash: the same keys, with light words around them
	var th0: Theme = main.hud.root.theme.duplicate()
	th0.set_color("font_color", "Label", TEXT)
	th0.set_color("default_color", "RichTextLabel", TEXT)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		th0.set_color(k, "CheckBox", TEXT)
	var trk: StyleBoxFlat = LTPal.box(Color(LTPal.BAR_2, 0.6), 8, Color(0, 0, 0, 0), 0)
	trk.content_margin_left = 6
	trk.content_margin_right = 6
	var grb: StyleBoxFlat = LTPal.box(LTPal.BAR_LINE, 8, Color(0, 0, 0, 0), 0)
	grb.content_margin_left = 6
	grb.content_margin_right = 6
	th0.set_stylebox("scroll", "VScrollBar", trk)
	th0.set_stylebox("grabber", "VScrollBar", grb)
	root.theme = th0
	add_child(root)
	# a dark wash over the town so the words read, heavier on the menu's side
	var wash: TextureRect = TextureRect.new()
	wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gt: GradientTexture2D = GradientTexture2D.new()
	var gr: Gradient = Gradient.new()
	gr.set_color(0, Color(NAVY, 0.94))
	gr.set_color(1, Color(NAVY, 0.05))
	gr.add_point(0.45, Color(NAVY, 0.7))
	gt.gradient = gr
	_wash_grad = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	wash.texture = gt
	wash.stretch_mode = TextureRect.STRETCH_SCALE
	root.add_child(wash)
	side = PanelContainer.new()
	side.anchor_top = 0.0
	side.anchor_bottom = 1.0
	var sb: StyleBoxEmpty = StyleBoxEmpty.new()
	side.add_theme_stylebox_override("panel", sb)
	root.add_child(side)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(scroll)
	var margin: MarginContainer = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for k in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(k, 40)
	scroll.add_child(margin)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(body)
	# the footer
	var foot: Label = Label.new()
	foot.text = "Living Town  ·  early access  ·  made with Godot"
	foot.add_theme_color_override("font_color", TEXT_2)
	foot.add_theme_constant_override("outline_size", 6)
	foot.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.85))
	foot.add_theme_font_size_override("font_size", 13)
	foot.anchor_left = 1.0
	foot.anchor_right = 1.0
	foot.anchor_top = 1.0
	foot.anchor_bottom = 1.0
	foot.offset_left = -420
	foot.offset_right = -20
	foot.offset_top = -34
	foot.offset_bottom = -12
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(foot)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)
	get_viewport().size_changed.connect(_layout)
	_layout()
	visible = false


func _layout() -> void:
	var vis: Vector2 = get_viewport().get_visible_rect().size
	# a phone held upright: make the menu big and give it the whole width
	var k: float = clampf(vis.x / 720.0, 1.0, 3.0) if vis.y > vis.x * 1.2 else 1.0
	scale = Vector2(k, k)
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	root.position = Vector2.ZERO
	root.size = vis / k
	var vw: float = vis.x / k
	var w: float = vw if k > 1.0 else clampf(vw * 0.42, minf(vw, 360.0), 620.0)
	side.offset_left = 0
	side.offset_right = w
	body.custom_minimum_size = Vector2(w - 80.0, 0)
	# upright phones: the town shows through evenly so every line reads
	if _wash_grad != null:
		_wash_grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		_wash_grad.colors = PackedColorArray([Color(NAVY, 0.94), Color(NAVY, 0.78 if k > 1.0 else 0.7), Color(NAVY, 0.68 if k > 1.0 else 0.05)])


# ---------------------------------------------------------------- open and close

func open(first: bool) -> void:
	is_open = true
	visible = true
	main.set_speed(0)
	main.hud.root.visible = false
	var v: Node3D = main.view
	_cam = {"target": v.g_target, "yaw": v.g_yaw, "pitch": v.g_pitch, "dist": v.g_dist}
	v.g_target = _town_center()
	v.g_dist = 230.0
	v.g_pitch = -0.42
	_page_main()
	fade.color.a = 1.0 if first else 0.6
	var tw: Tween = create_tween()
	tw.tween_property(fade, "color:a", 0.0, 1.2 if first else 0.4)


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	main.hud.root.visible = true
	if not _cam.is_empty():
		var v: Node3D = main.view
		v.g_target = _cam["target"]
		v.g_yaw = float(_cam["yaw"])
		v.g_pitch = float(_cam["pitch"])
		v.g_dist = float(_cam["dist"])
	_cam = {}


## Leave the title for the town, with a short fade.
func _enter(cb: Callable) -> void:
	var tw: Tween = create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.35)
	tw.tween_callback(func():
		cb.call()
		fade.color.a = 0.0)


func _town_center() -> Vector3:
	var w: LTWorld = main.world
	var n: int = 0
	var c: Vector2 = Vector2.ZERO
	for l in w.lots:
		if not bool(l.get("removed", false)) and str(l["use"]) != "empty":
			c += Vector2((float(l["x0"]) + float(l["x1"])) * 0.5, (float(l["z0"]) + float(l["z1"])) * 0.5)
			n += 1
	if n == 0:
		return Vector3(800.0, 0.0, LTTerrain.road_z())
	c /= float(n)
	return Vector3(c.x, 0.0, c.y)


func _process(delta: float) -> void:
	if not is_open:
		return
	if _hist != null:
		_hist_step()
	_t += delta
	# a slow drone's circle around the town
	main.view.g_yaw += delta * 0.045


# ---------------------------------------------------------------- pieces

func _clear() -> void:
	for c in body.get_children():
		c.queue_free()


func _label(text: String, size: int, color: Color = TEXT) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _rich(bb: String) -> RichTextLabel:
	var r: RichTextLabel = RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = bb
	r.add_theme_font_size_override("normal_font_size", 16)
	r.add_theme_font_size_override("bold_font_size", 16)
	r.add_theme_color_override("default_color", TEXT)
	return r


func _box(color: Color, border: Color, radius: int = 12) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(14)
	return s


## A big menu button: a title, and a line under it.
func _menu_btn(text: String, sub: String, cb: Callable, primary: bool = false) -> Button:
	var b: Button = Button.new()
	b.text = text if sub == "" else "%s\n%s" % [text, sub]
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 64 if sub != "" else 54)
	b.add_theme_font_size_override("font_size", 22 if sub == "" else 20)
	b.focus_mode = Control.FOCUS_NONE
	b.icon = LTPal.icon(LTPal.icon_for(text))
	b.add_theme_constant_override("icon_max_width", 22)
	b.add_theme_constant_override("h_separation", 12)
	LTPal.style_key(b, 12, 18, 9)
	if primary:
		LTPal.primary(b)
	b.pressed.connect(cb)
	return b


func _back() -> Button:
	return _menu_btn("Back", "", _page_main)


func _heading(text: String) -> void:
	body.add_child(LTPal.heading(_label(text, 40, TEXT), 40, TEXT))


# ---------------------------------------------------------------- pages

func _page_main() -> void:
	_clear()
	var spacer: Control = Control.new()
	spacer.custom_minimum_size = Vector2(0, 30)
	body.add_child(spacer)
	var t: Label = LTPal.heading(_label("Living Town", 76, GOLD), 76, GOLD)

	body.add_child(t)
	body.add_child(_label("Found a town, run it, or live in one. Every Sim has a life, and a reason for everything they do.", 18, TEXT_2))
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0, 18)
	body.add_child(gap)
	var auto: Dictionary = main.slot_info(main.AUTOSAVE_PATH)
	if not main.demo and main.world != null:
		body.add_child(_menu_btn("Continue", "%s, %s, %d people" % [main.world.city["name"], LTCalendar.short(main.world.day), main.world.residents()], func(): _enter(func(): close()), true))
	elif not auto.is_empty():
		body.add_child(_menu_btn("Continue", "%s, %s" % [auto.get("town", "your town"), auto.get("date", "")], func(): _enter(func(): main.load_game(0)), true))
	body.add_child(_menu_btn("New game", "Found a town, or watch a Sim found one", func(): _page_new(), main.demo and auto.is_empty()))
	body.add_child(_menu_btn("Live a life", "Be one person in a town that is already going", func(): _page_life()))
	body.add_child(_menu_btn("Load game", "", _page_load))
	body.add_child(_menu_btn("Settings", "", _page_settings))
	body.add_child(_menu_btn("How to play", "", _page_help))
	body.add_child(_menu_btn("Credits", "", _page_credits))
	if not (OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web")):
		body.add_child(_menu_btn("Quit", "", func():
			if not main.demo:
				main.autosave()
			get_tree().quit()))


# ---------------------------------------------------------------- the deed

# the deed and oath in the bright look: a white card, a blue rule across the
# top, dark text, and blue "ink" for what you write in
const PAPER: Color = Color("ffffff")
const PAPER_EDGE: Color = Color("e1e7f0")
const INK: Color = Color("1b2433")
const INK_2: Color = Color("556274")
const STAMP: Color = Color("c62828")
const PEN: Color = Color("1765cc")
const COUNTIES: Array = ["Prairie", "Meadow", "Buffalo", "Spirit Lake", "Wolf Creek", "Antelope", "Cedar", "Sand Hill", "Big Stone", "Pheasant"]

var deed_layer: Control
var _deed: Dictionary = {}


## A new game starts with paperwork, as owning land really does: the warranty
## deed for the prairie (or an oath of office, or a deed to a Sim who runs the town).
func _page_new() -> void:
	if _deed.is_empty():
		_deed = {"start": 0, "runner": 0, "elected": false, "lottery": 1, "calendar": true, "name": "", "pronouns": 0, "age": 38, "home": "Riverton", "town": "New Hope", "seed": randi() % 999999 + 1, "mayor_seed": randi() % 999999 + 1, "doc": randi() % 90000 + 10000}
	side.visible = false
	if deed_layer != null:
		deed_layer.queue_free()
	deed_layer = Control.new()
	deed_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(deed_layer)
	root.move_child(fade, root.get_child_count() - 1)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.1, 0.16, 0.26, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	deed_layer.add_child(dim)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	deed_layer.add_child(scroll)
	var center: CenterContainer = CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var pad: MarginContainer = MarginContainer.new()
	for k in ["margin_top", "margin_bottom"]:
		pad.add_theme_constant_override(k, 28)
	center.add_child(pad)
	var cols: HBoxContainer = HBoxContainer.new()
	cols.add_theme_constant_override("separation", 22)
	pad.add_child(cols)
	var right: VBoxContainer = VBoxContainer.new()
	right.add_theme_constant_override("separation", 14)
	cols.add_child(right)
	var paper: PanelContainer = PanelContainer.new()
	var ps: StyleBoxFlat = StyleBoxFlat.new()
	ps.bg_color = PAPER
	ps.border_color = PAPER_EDGE
	ps.set_border_width_all(1)
	ps.border_width_top = 6
	ps.set_corner_radius_all(18)
	ps.shadow_color = Color(0.1, 0.2, 0.35, 0.22)
	ps.shadow_size = 22
	ps.content_margin_left = 48
	ps.content_margin_right = 48
	ps.content_margin_top = 30
	ps.content_margin_bottom = 34
	paper.add_theme_stylebox_override("panel", ps)
	paper.custom_minimum_size = Vector2(920, 0)
	var th: Theme = Theme.new()
	th.default_font = LTPal.font("body")
	paper.theme = th
	right.add_child(paper)
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	paper.add_child(v)
	_deed_body(v)
	right.add_child(_deed_buttons())


var _serif_font: Font


## A printed form's typeface: whatever serif the device has.
func _serif() -> Font:
	if _serif_font == null:
		var sf: SystemFont = SystemFont.new()
		sf.font_names = PackedStringArray(["Times New Roman", "Liberation Serif", "Noto Serif", "DejaVu Serif", "Georgia", "serif"])
		_serif_font = sf
	return _serif_font


## Handwriting: the same face, slanted and heavier.
func _hand() -> Font:
	var fv: FontVariation = FontVariation.new()
	fv.base_font = LTPal.font("bold")
	fv.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(0.32, 1.0), Vector2.ZERO)
	fv.variation_embolden = 0.4
	return fv


func _ink(text: String, size: int = 18, color: Color = INK, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## A blank on the paper: a line to write on.
func _blank(text: String, width: float, on_change: Callable, placeholder: String = "") -> LineEdit:
	var e: LineEdit = LineEdit.new()
	e.text = text
	e.placeholder_text = placeholder
	e.custom_minimum_size = Vector2(width, 36)
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(1, 1, 1, 0.0)
	st.border_color = INK_2
	st.border_width_bottom = 2
	st.content_margin_left = 4
	st.content_margin_right = 4
	e.add_theme_stylebox_override("normal", st)
	var fo: StyleBoxFlat = st.duplicate()
	fo.bg_color = Color(1, 1, 1, 0.35)
	fo.border_color = INK
	e.add_theme_stylebox_override("focus", fo)
	e.add_theme_color_override("font_color", PEN)
	e.add_theme_color_override("font_placeholder_color", Color(INK_2, 0.6))
	e.add_theme_color_override("caret_color", INK)
	e.add_theme_font_size_override("font_size", 19)
	e.text_changed.connect(on_change)
	return e


func _paper_check(cb: CheckBox) -> void:
	var none: StyleBoxEmpty = StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		cb.add_theme_stylebox_override(k, none)
	for k in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		cb.add_theme_color_override(k, INK)
	cb.add_theme_color_override("checkbox_checked_color", PEN)
	cb.add_theme_color_override("checkbox_unchecked_color", INK_2)


## A small button on the paper, outlined in ink.
func _paper_btn(text: String, cb: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	LTPal.style_key(b, 10, 12, 6)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, INK)
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(cb)
	return b


## The age written on a blank, with small arrows.
func _age_box() -> SpinBox:
	var ag: SpinBox = SpinBox.new()
	ag.min_value = 18
	ag.max_value = 99
	ag.value = int(_deed["age"])
	ag.custom_minimum_size = Vector2(90, 36)
	var le: LineEdit = ag.get_line_edit()
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = Color(1, 1, 1, 0.0)
	st.border_color = INK_2
	st.border_width_bottom = 2
	le.add_theme_stylebox_override("normal", st)
	le.add_theme_stylebox_override("focus", st)
	le.add_theme_color_override("font_color", PEN)
	le.add_theme_font_size_override("font_size", 19)
	ag.value_changed.connect(func(x): _deed["age"] = int(x))
	return ag


## Choices on the paper: boxes to check, only one marked.
func _checks(items: Array, sel: int, on_pick: Callable) -> HBoxContainer:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 22)
	var group: ButtonGroup = ButtonGroup.new()
	for i in items.size():
		var cb: CheckBox = CheckBox.new()
		cb.text = str(items[i])
		cb.button_group = group
		_paper_check(cb)
		cb.button_pressed = i == sel
		cb.add_theme_color_override("font_color", INK)
		cb.add_theme_color_override("font_pressed_color", INK)
		cb.add_theme_color_override("font_hover_color", PEN)
		cb.add_theme_font_size_override("font_size", 17)
		var ii: int = i
		cb.toggled.connect(func(on):
			if on:
				on_pick.call(ii))
		hb.add_child(cb)
	return hb


func _row(parent: Control, parts: Array) -> HBoxContainer:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	for p in parts:
		if p is Label:
			(p as Label).autowrap_mode = TextServer.AUTOWRAP_OFF
		(p as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(p)
	parent.add_child(hb)
	return hb


## What the surveyor found on this parcel: the kind of country and what is on it.
func _survey(seed_v: int) -> String:
	var wt: LTWorld = LTWorld.new()
	wt.config["map_seed"] = seed_v
	LTTerrain.setup(wt, seed_v, Rect2(500, 420, 600, 360))
	var bits: Array = []
	if LTTerrain.has(wt, "mountain"):
		bits.append("mountains")
	if LTTerrain.has(wt, "forest"):
		bits.append("timber")
	var lakes: int = LTTerrain.t(wt)["lakes"].size()
	if lakes > 0:
		bits.append("%d lake%s" % [lakes, "" if lakes == 1 else "s"])
	bits.append("a railroad" if LTTerrain.has(wt, "rail") else "no railroad")
	return "%s, with %s" % [LTTerrain.kind_name(wt), LTHomes._join(bits)]


var _sig: Label
var _stamp_box: PanelContainer
var _stamp: Label
var _filed: Label
var _go: Button
var _back_btn: Button


func _day_text() -> String:
	var dt: Dictionary = Time.get_date_dict_from_system()
	var n: int = int(dt["day"])
	var suf: String = "th"
	if n % 100 < 11 or n % 100 > 13:
		suf = {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")
	return "%d%s day of %s, %d" % [n, suf, ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"][int(dt["month"]) - 1], int(dt["year"])]


## The land as a surveyor writes it, from the parcel number (the map seed).
func _legal(seed_v: int, county: String) -> String:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v
	var q: Array = [["Northeast", "NE"], ["Northwest", "NW"], ["Southeast", "SE"], ["Southwest", "SW"]][rng.randi_range(0, 3)]
	return "The %s Quarter (%s 1/4) of Section %d, Township %d North, Range %d West of the Sixth Principal Meridian, %s, State of Northland, containing 160 acres, more or less, lying along County Road 12." % [q[0], q[1], rng.randi_range(1, 36), rng.randi_range(95, 125), rng.randi_range(47, 79), county]


func _grantors(seed_v: int) -> Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_v * 31 + 7
	var last: String = LTPeople.LAST_NAMES[rng.randi_range(0, LTPeople.LAST_NAMES.size() - 1)]
	var he: String = LTPeople.MALE_FIRST[rng.randi_range(0, LTPeople.MALE_FIRST.size() - 1)]
	var she: String = LTPeople.FEMALE_FIRST[rng.randi_range(0, LTPeople.FEMALE_FIRST.size() - 1)]
	var mid: String = "ABCDEFGHJKLMNPRSTW"
	return ["%s %s. %s" % [he, mid[rng.randi_range(0, mid.length() - 1)], last], "%s %s. %s" % [she, mid[rng.randi_range(0, mid.length() - 1)], last]]


func _deed_body(v: VBoxContainer) -> void:
	var d: Dictionary = _deed
	var county: String = "%s County" % COUNTIES[int(d["seed"]) % COUNTIES.size()]
	var sim: bool = int(d["runner"]) == 1
	var classic: bool = int(d["start"]) == 1 and not sim
	var redo: Callable = func(): _page_new()
	var who: Dictionary = LTMayorAI.make_persona(int(d["mayor_seed"]))
	# the recording box, top right, the way every recorded deed has one
	var top: HBoxContainer = HBoxContainer.new()
	v.add_child(top)
	var prep: VBoxContainer = VBoxContainer.new()
	prep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(prep)
	prep.add_child(_ink("Prepared by and return to:", 13, INK_2))
	prep.add_child(_ink("%s Abstract & Title Co." % county.replace(" County", ""), 14))
	prep.add_child(_ink("Courthouse Square, %s" % county, 13, INK_2))
	var rec: PanelContainer = PanelContainer.new()
	var rs: StyleBoxFlat = StyleBoxFlat.new()
	rs.bg_color = Color(0, 0, 0, 0)
	rs.border_color = INK
	rs.set_border_width_all(1)
	rs.set_content_margin_all(8)
	rec.add_theme_stylebox_override("panel", rs)
	rec.custom_minimum_size = Vector2(330, 0)
	top.add_child(rec)
	var rv: VBoxContainer = VBoxContainer.new()
	rec.add_child(rv)
	rv.add_child(_ink("STATE OF NORTHLAND  ) ss.\nCOUNTY OF %s  )" % county.replace(" County", "").to_upper(), 12))
	_filed = _ink("Filed for record this ____ day of __________, 20___, at ____ o'clock __.M., and recorded in Book ____ of Deeds, page ____.", 12)
	rv.add_child(_filed)
	var rov: HBoxContainer = HBoxContainer.new()
	rv.add_child(rov)
	var rl: Label = _ink("Register of Deeds", 12, INK_2)
	rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rov.add_child(rl)
	_stamp_box = PanelContainer.new()
	var ss: StyleBoxFlat = StyleBoxFlat.new()
	ss.bg_color = Color(0, 0, 0, 0)
	ss.border_color = STAMP
	ss.set_border_width_all(3)
	ss.set_corner_radius_all(5)
	ss.content_margin_left = 10
	ss.content_margin_right = 10
	_stamp_box.add_theme_stylebox_override("panel", ss)
	_stamp_box.visible = false
	_stamp = _ink("RECORDED", 22, STAMP, HORIZONTAL_ALIGNMENT_CENTER)
	_stamp.autowrap_mode = TextServer.AUTOWRAP_OFF
	_stamp_box.add_child(_stamp)
	# a holder, so the stamp can sit crooked the way a rubber stamp does
	var holder: Control = Control.new()
	holder.custom_minimum_size = Vector2(150, 34)
	rov.add_child(holder)
	holder.add_child(_stamp_box)
	_stamp_box.position = Vector2(4, -4)
	var sw: HBoxContainer = HBoxContainer.new()
	v.add_child(sw)
	var swl: Label = _ink("(Space above this line for recording data)", 11, INK_2)
	swl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sw.add_child(_paper_btn("Take office in an existing town instead" if not classic else "Found a new town instead", func():
		d["start"] = 0 if classic else 1
		d["runner"] = 0
		redo.call()))
	sw.add_child(swl)
	swl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if classic:
		v.add_child(_ink("OATH OF OFFICE", 32, INK, HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(_ink("TOWN OF PRAIRIE HOLLOW", 15, INK, HORIZONTAL_ALIGNMENT_CENTER))
		_row(v, [_ink("I,"), _blank(str(d["name"]), 330, func(t): d["name"] = t, "your full name"), _ink(", of"), _blank(str(d["home"]), 200, func(t): d["home"] = t, "city")])
		v.add_child(_ink("do solemnly swear that I will support the Constitution of the United States and the Constitution of the State of Northland, and that I will faithfully discharge the duties of the office of Mayor of the Town of Prairie Hollow according to the best of my ability.", 17))
		v.add_child(_ink("Subscribed and sworn to before me this %s." % _day_text(), 16))
	else:
		v.add_child(_ink("WARRANTY DEED", 34, INK, HORIZONTAL_ALIGNMENT_CENTER))
		var g: Array = _grantors(int(d["seed"]))
		v.add_child(_ink("%s and %s, husband and wife, GRANTORS, of Rural Route 2, %s, State of Northland, for and in consideration of TEN DOLLARS ($10.00) and other good and valuable consideration in hand paid, GRANT, CONVEY AND WARRANT to" % [g[0], g[1], county], 17))
		if sim:
			v.add_child(_ink("%s, GRANTEE, whose post office address is %s," % [who["name"], who["hometown"]], 17, PEN))
		else:
			_row(v, [_blank(str(d["name"]), 330, func(t): d["name"] = t, "your full name"), _ink(", GRANTEE, whose address is")])
			_row(v, [_blank(str(d["home"]), 260, func(t): d["home"] = t, "city"), _ink(", the following described real estate:")])
		var lg: Label = _ink(_legal(int(d["seed"]), county), 17)
		var lgm: MarginContainer = MarginContainer.new()
		lgm.add_theme_constant_override("margin_left", 30)
		lgm.add_theme_constant_override("margin_right", 30)
		lgm.add_child(lg)
		v.add_child(lgm)
		var pr: HBoxContainer = _row(v, [_ink("Parcel No.", 15, INK_2), _blank(str(d["seed"]), 130, func(t):
			if t.strip_edges().is_valid_int():
				d["seed"] = int(t.strip_edges()), ""), _ink("  " + _survey(int(d["seed"])) + "  ", 14, PEN)])
		pr.add_child(_paper_btn("Survey another parcel", func():
			d["seed"] = randi() % 999999 + 1
			redo.call()))
		v.add_child(_ink("Subject to easements, reservations and restrictions of record, and to the rights of the public in County Road 12.", 15))
		v.add_child(_ink("Dated this %s." % _day_text(), 16))
		# the sellers have already signed
		var sg: HBoxContainer = HBoxContainer.new()
		sg.add_theme_constant_override("separation", 30)
		v.add_child(sg)
		for nm in g:
			var col: VBoxContainer = VBoxContainer.new()
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var hs: Label = _ink(str(nm), 24, PEN)
			hs.add_theme_font_override("font", _hand())
			col.add_child(hs)
			var ln: ColorRect = ColorRect.new()
			ln.color = INK
			ln.custom_minimum_size = Vector2(0, 1)
			col.add_child(ln)
			col.add_child(_ink("%s, Grantor" % nm, 12, INK_2))
			sg.add_child(col)
		# the notary's acknowledgment, with a seal
		var ack: HBoxContainer = HBoxContainer.new()
		ack.add_theme_constant_override("separation", 16)
		v.add_child(ack)
		var at: Label = _ink("STATE OF NORTHLAND ) ss. COUNTY OF %s )\nOn this %s, before me, the undersigned officer, personally appeared %s and %s, known to me to be the persons described in the foregoing instrument, and acknowledged that they executed the same.   Notary Public, State of Northland. My commission expires %d." % [county.replace(" County", "").to_upper(), _day_text(), g[0], g[1], int(Time.get_date_dict_from_system()["year"]) + 4], 12, INK)
		at.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ack.add_child(at)
		var seal: PanelContainer = PanelContainer.new()
		var sls: StyleBoxFlat = StyleBoxFlat.new()
		sls.bg_color = Color(0, 0, 0, 0)
		sls.border_color = INK_2
		sls.set_border_width_all(2)
		sls.set_corner_radius_all(45)
		seal.add_theme_stylebox_override("panel", sls)
		seal.custom_minimum_size = Vector2(90, 90)
		seal.add_child(_ink("NOTARY\nPUBLIC\nSEAL", 11, INK_2, HORIZONTAL_ALIGNMENT_CENTER))
		ack.add_child(seal)
	_exhibit(v, classic, sim)
	# the new owner's signature
	var sig_box: VBoxContainer = VBoxContainer.new()
	v.add_child(sig_box)
	_sig = _ink("", 32, PEN)
	_sig.add_theme_font_override("font", _hand())
	_sig.custom_minimum_size = Vector2(0, 44)
	sig_box.add_child(_sig)
	var line: ColorRect = ColorRect.new()
	line.color = INK
	line.custom_minimum_size = Vector2(420, 1)
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sig_box.add_child(line)
	sig_box.add_child(_ink("Mayor" if classic else "Grantee, accepting this deed and Exhibit A", 12, INK_2))


## Exhibit A: the plan for the townsite, filled in like any attachment to a deed.
## It is where the game is chosen, in the same ink and paper.
func _exhibit(v: VBoxContainer, classic: bool, sim: bool) -> void:
	var d: Dictionary = _deed
	var redo: Callable = func(): _page_new()
	var rule: ColorRect = ColorRect.new()
	rule.color = INK_2
	rule.custom_minimum_size = Vector2(0, 1)
	v.add_child(rule)
	v.add_child(_ink("EXHIBIT A" if not classic else "TERMS OF OFFICE", 20, INK, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(_ink("Plan for the Townsite, made part of this deed" if not classic else "Town of Prairie Hollow, about 100 residents", 14, INK_2, HORIZONTAL_ALIGNMENT_CENTER))
	var item: Callable = func(n: int, text: String) -> HBoxContainer:
		var l: Label = _ink("%d.  %s" % [n, text], 16)
		return _row(v, [l])
	var n: int = 1
	if not classic:
		var r1: HBoxContainer = item.call(n, "Name of the townsite:")
		var tb: LineEdit = _blank(str(d["town"]), 260, func(t): d["town"] = t, "name your town")
		tb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r1.add_child(tb)
		n += 1
		item.call(n, "The townsite will be laid out by:")
		v.add_child(_indent(_checks(["the Grantee, who will run the town as its mayor", "automated by a Sim mayor, with the Grantee watching"], int(d["runner"]), func(i):
			d["runner"] = i
			redo.call())))
		if sim:
			var rs: HBoxContainer = _row(v, [_ink("        Sim mayor by seed No.", 15, INK_2), _blank(str(d["mayor_seed"]), 140, func(t):
				if t.strip_edges().is_valid_int():
					d["mayor_seed"] = int(t.strip_edges()), "")])
			rs.add_child(_paper_btn("Draw another Sim", func():
				d["mayor_seed"] = randi() % 999999 + 1
				redo.call()))
		n += 1
	if not sim:
		item.call(n, "The mayor shall serve:")
		v.add_child(_indent(_checks(["for life, appointed", "by election, two four-year terms at most"], 1 if bool(d["elected"]) else 0, func(i): d["elected"] = i == 1)))
		n += 1
		var r3: HBoxContainer = item.call(n, ("Grantee" if not classic else "Mayor") + "'s age:")
		var ab: SpinBox = _age_box()
		ab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r3.add_child(ab)
		var pl: Label = _ink("    pronouns:", 16)
		pl.autowrap_mode = TextServer.AUTOWRAP_OFF
		pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r3.add_child(pl)
		var pc: HBoxContainer = _checks(["they/them", "she/her", "he/him"], int(d["pronouns"]), func(i): d["pronouns"] = i)
		pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r3.add_child(pc)
		n += 1
	if not classic:
		item.call(n, "Difficulty:")
		v.add_child(_indent(_checks(["Easy ($5,000,000 to start)", "Medium ($1,000,000)", "Hard ($250,000)"], 2 - int(d["lottery"]), func(i): d["lottery"] = 2 - i)))
		n += 1
	var cal: CheckBox = CheckBox.new()
	_paper_check(cal)
	cal.text = "%d.  This instrument is dated today, and the town keeps the real calendar." % n
	cal.add_theme_font_size_override("font_size", 16)
	cal.button_pressed = bool(d["calendar"])
	cal.toggled.connect(func(on): d["calendar"] = on)
	v.add_child(cal)


func _indent(c: Control) -> MarginContainer:
	var m: MarginContainer = MarginContainer.new()
	m.add_theme_constant_override("margin_left", 34)
	m.add_child(c)
	return m


func _deed_buttons() -> HBoxContainer:
	var d: Dictionary = _deed
	var sim: bool = int(d["runner"]) == 1
	var classic: bool = int(d["start"]) == 1 and not sim
	var btns: HBoxContainer = HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_END
	btns.add_theme_constant_override("separation", 12)
	_back_btn = _menu_btn("Back", "", func():
		deed_layer.queue_free()
		deed_layer = null
		side.visible = true
		_page_main())
	_back_btn.custom_minimum_size = Vector2(140, 54)
	btns.add_child(_back_btn)
	_go = _menu_btn("Take the oath" if classic else ("Record the deed" if sim else "Sign the deed"), "", func(): _sign(), true)
	_go.custom_minimum_size = Vector2(240, 54)
	btns.add_child(_go)
	return btns


func _sign() -> void:
	var d: Dictionary = _deed
	var sim: bool = int(d["runner"]) == 1
	var classic: bool = int(d["start"]) == 1 and not sim
	var nm: String = str(d["name"]).strip_edges()
	if not sim and nm == "":
		main.hud.show_toast("Write your name on the deed first.")
		return
	_go.disabled = true
	_back_btn.disabled = true
	_sig.text = nm if not sim else str(LTMayorAI.make_persona(int(d["mayor_seed"]))["name"])
	var t: Dictionary = Time.get_time_dict_from_system()
	var dt: Dictionary = Time.get_date_dict_from_system()
	var hr: int = int(t["hour"])
	_filed.text = "Filed for record this %s, at %d:%02d o'clock %s.M., and recorded in Book %d of Deeds, page %d." % [_day_text(), (hr + 11) % 12 + 1, int(t["minute"]), "A" if hr < 12 else "P", 180 + int(d["doc"]) % 90, 100 + int(d["doc"]) % 800]
	_stamp.text = "SWORN" if classic else "RECORDED"
	_stamp_box.visible = true
	_stamp_box.pivot_offset = _stamp_box.size * 0.5
	_stamp_box.rotation = -0.15
	_stamp_box.scale = Vector2(1.7, 1.7)
	_stamp_box.modulate.a = 0.0
	var tw: Tween = create_tween()
	tw.set_parallel(true)
	tw.tween_property(_stamp_box, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK)
	tw.tween_property(_stamp_box, "modulate:a", 0.9, 0.12)
	tw.set_parallel(false)
	tw.tween_interval(1.1)
	tw.tween_callback(func(): _enter(func(): _start_from_deed()))


func _start_from_deed() -> void:
	var d: Dictionary = _deed
	var sim: bool = int(d["runner"]) == 1
	var mode: Dictionary = {
		"start": "classic" if int(d["start"]) == 1 and not sim else "founder",
		"elections": bool(d["elected"]),
		"lottery": [LTMoney.dollars(250000.0), LTMoney.dollars(1000000.0), LTMoney.dollars(5000000.0)][int(d["lottery"])],
		"real_calendar": bool(d["calendar"]),
		"player_name": str(d["name"]).strip_edges() if str(d["name"]).strip_edges() != "" else "Sam Carter",
		"map_seed": int(d["seed"]),
		"player_pronouns": ["they", "she", "he"][int(d["pronouns"])],
		"player_age": int(d["age"]),
		"player_hometown": str(d["home"]).strip_edges(),
		"town_name": str(d["town"]).strip_edges() if str(d["town"]).strip_edges() != "" else "New Hope",
	}
	if sim:
		mode["autonomous"] = true
		mode["mayor_seed"] = int(d["mayor_seed"])
	if deed_layer != null:
		deed_layer.queue_free()
		deed_layer = null
	side.visible = true
	_deed = {}
	main.new_town(randi() % 1000000, mode)


func _page_load() -> void:
	_clear()
	_heading("Load game")
	var any: bool = false
	var rows: Array = [[0, "Autosave", main.AUTOSAVE_PATH]]
	for n in range(1, main.SLOTS + 1):
		rows.append([n, "Slot %d" % n, main.slot_path(n)])
	for r in rows:
		var info: Dictionary = main.slot_info(str(r[2]))
		if info.is_empty():
			var empty: Button = _menu_btn("%s  ·  empty" % r[1], "", func(): pass)
			empty.disabled = true
			body.add_child(empty)
			continue
		any = true
		var n: int = int(r[0])
		var sub: String = "Saved %s" % str(info.get("saved", "")).replace("T", " ")
		if info.has("town"):
			sub = "%s  ·  %s  ·  %s people%s\n%s" % [info["town"], info.get("date", ""), str(info.get("people", "?")), "  ·  %s" % info["kind"] if info.has("kind") else "", sub]
		var go: Callable = func(): main.hud.show_toast(main.load_game(n))
		var b: Button = _menu_btn("%s" % r[1], sub, func(): _enter(go), false)
		b.custom_minimum_size = Vector2(0, 92)
		body.add_child(b)
	if not any:
		body.add_child(_label("No saved towns yet. Start a new game; it saves itself as you play, and Save in the Menu keeps a copy in a slot.", 16, TEXT_2))
	body.add_child(_back())


func _page_settings() -> void:
	_clear()
	_heading("Settings")
	var st: Dictionary = main.settings
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(Color(PANEL, 0.9), LINE))
	body.add_child(card)
	var g: VBoxContainer = VBoxContainer.new()
	g.add_theme_constant_override("separation", 16)
	card.add_child(g)
	var row: Callable = func(name: String, ctl: Control) -> void:
		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 16)
		var l: Label = _label(name, 18)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.custom_minimum_size = Vector2(150, 0)
		hb.add_child(l)
		ctl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(ctl)
		g.add_child(hb)
	var snd: CheckButton = CheckButton.new()
	snd.flat = true
	snd.text = "On" if bool(st["sound"]) else "Off"
	snd.button_pressed = bool(st["sound"])
	snd.toggled.connect(func(on):
		snd.text = "On" if on else "Off"
		st["sound"] = on
		main.save_settings())
	row.call("Sound", snd)
	var vol: HSlider = HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.05
	vol.value = float(st["volume"])
	vol.custom_minimum_size = Vector2(180, 32)
	vol.value_changed.connect(func(v):
		st["volume"] = v
		main.save_settings())
	row.call("Volume", vol)
	var gfx: OptionButton = OptionButton.new()
	for it in ["High: sharpest, full shadows", "Balanced", "Battery saver: lighter, no shadows"]:
		gfx.add_item(it)
	gfx.selected = int(st["graphics"])
	gfx.item_selected.connect(func(i):
		st["graphics"] = i
		main.save_settings())
	row.call("Graphics", gfx)
	var stop: OptionButton = OptionButton.new()
	for it in main.STOP_LEVELS:
		stop.add_item(str(it).replace("Stop time: ", ""))
	stop.selected = int(st["stop_level"])
	stop.item_selected.connect(func(i):
		st["stop_level"] = i
		if not main.demo:
			main.world.mode["stop_level"] = i
		main.save_settings())
	row.call("Fast stops for", stop)
	var steps: CheckButton = CheckButton.new()
	steps.flat = true
	steps.text = "Shown" if bool(st["steps"]) else "Hidden"
	steps.button_pressed = bool(st["steps"])
	steps.toggled.connect(func(on):
		steps.text = "Shown" if on else "Hidden"
		st["steps"] = on
		main.save_settings())
	row.call("Next steps", steps)
	var dn: CheckButton = CheckButton.new()
	dn.flat = true
	dn.text = "On" if bool(st.get("daynight", true)) else "Always daytime"
	dn.button_pressed = bool(st.get("daynight", true))
	dn.toggled.connect(func(on):
		dn.text = "On" if on else "Always daytime"
		st["daynight"] = on
		main.save_settings())
	row.call("Day and night", dn)
	var ui: OptionButton = OptionButton.new()
	for it in ["Normal", "Large (phones start here)", "Larger"]:
		ui.add_item(it)
	var cur: int = int(st.get("ui_size", -1))
	ui.selected = cur if cur >= 0 else (1 if OS.has_feature("mobile") else 0)
	ui.item_selected.connect(func(i):
		st["ui_size"] = i
		main.save_settings())
	row.call("Button size", ui)
	var pm: CheckButton = CheckButton.new()
	pm.flat = true
	pm.text = "Shown" if bool(st.get("perf", false)) else "Hidden"
	pm.button_pressed = bool(st.get("perf", false))
	pm.tooltip_text = "Frames per second, the slowest frame, and how long the town's day takes, to measure this device."
	pm.toggled.connect(func(on):
		pm.text = "Shown" if on else "Hidden"
		st["perf"] = on
		main.save_settings())
	row.call("Speed meter", pm)
	body.add_child(_label("Settings are kept on this device and apply right away.", 14, TEXT_2))
	body.add_child(_back())


func _page_help() -> void:
	_clear()
	_heading("How to play")
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(Color(PANEL, 0.9), LINE))
	body.add_child(card)
	card.add_child(_rich("""[b]You are the mayor, not a god.[/b] You cannot place businesses or hire anyone. Sims decide where to live, what to build and what to start, and every big decision goes in their history with the reason.

[b]Found the town.[/b] Draw roads off the county road; each one is a contract that builders bid on. Plot lots beside your roads and zone them. Settlers come, buy lots and build their own homes.

[b]Run it.[/b] Set taxes and laws, answer petitions, put schools, clinics and parks out to bid, and keep the budget in the black. At 25 residents the town incorporates; at 50 it elects a town board that votes on your laws.

[b]Every map is different.[/b] Open prairie, a mountain town, lake country or the north woods, with or without a railroad. Each is harder in its own way and pays back in its own way.

[b]Time.[/b] The speed keys show how much game time passes in one real second: 1x is real time, then 12 min/s, 8 hr/s, 4.4 days/s and 15 days/s. Today catches up to your own date and clock. The two fastest stop for big events (change it in Settings).

[b]Look closer.[/b] Tap any home, business, Sim or road for everything about it. The Dashboard has the town's numbers, its people and every business."""))
	body.add_child(_back())


func _page_credits() -> void:
	_clear()
	_heading("Credits")
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(Color(PANEL, 0.9), LINE))
	body.add_child(card)
	card.add_child(_rich("""[b]Living Town[/b]
Designed by KeiphCodes, built with Claude.

[b]Engine[/b]
Godot Engine 4.4, made by Juan Linietsky, Ariel Manzur and contributors. godotengine.org

[b]Thanks[/b]
To small towns everywhere, whose ways this game tries to get right: the co-op elevators, the town boards, the county roads and the people who show up."""))
	body.add_child(_back())


# ---------------------------------------------------------------- live a life

## How long a life town has been going when the player arrives.
const LIFE_YEARS: int = 3

var _hist: LTWorld = null
var _hist_target: int = 0
var _hist_seen: int = 0
var _hist_lines: Array = []
var _hist_bar: ProgressBar
var _hist_status: Label
var _hist_text: RichTextLabel
var _hist_cal: Dictionary = {}


func _page_life() -> void:
	_clear()
	_heading("Live a life")
	body.add_child(_label("Be one person in a small town that has been going for %d years: people with jobs, families, debts and history, businesses that opened and closed, a Sim mayor at city hall. You can be someone who lives there, be born into a family, or move in as someone you make." % LIFE_YEARS, 18, TEXT_2))
	body.add_child(_label("Who are you?", 22, TEXT))
	var nr: HBoxContainer = HBoxContainer.new()
	nr.add_theme_constant_override("separation", 8)
	var first: LineEdit = LineEdit.new()
	first.placeholder_text = "first name"
	first.custom_minimum_size = Vector2(150, 44)
	first.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var last: LineEdit = LineEdit.new()
	last.placeholder_text = "last name"
	last.custom_minimum_size = Vector2(150, 44)
	last.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nr.add_child(first)
	nr.add_child(last)
	body.add_child(nr)
	var ar: HBoxContainer = HBoxContainer.new()
	ar.add_theme_constant_override("separation", 8)
	var sex: OptionButton = OptionButton.new()
	sex.add_item("female")
	sex.add_item("male")
	sex.custom_minimum_size = Vector2(140, 44)
	ar.add_child(sex)
	var al: Label = _label("Starting age", 18, TEXT)
	al.autowrap_mode = TextServer.AUTOWRAP_OFF
	ar.add_child(al)
	var age: SpinBox = SpinBox.new()
	age.min_value = 0
	age.max_value = 80
	age.value = 25
	age.custom_minimum_size = Vector2(110, 44)
	ar.add_child(age)
	body.add_child(ar)
	body.add_child(_label("0 is a newborn. Under 18 you grow up in a family in town; under 10 you can roll your nature or spend points on it. At 18 and up you move to town. You pick the rest once you see the town.", 15, TEXT_2))
	var warn: Label = _label("", 16, GOLD)
	body.add_child(warn)
	body.add_child(_menu_btn("Find a town", "A new town each time", func():
		if first.text.strip_edges() == "":
			warn.text = "Write your first name."
			return
		start_life({"want": {"first": first.text.strip_edges(), "last": last.text.strip_edges(), "sex": "F" if sex.selected == 0 else "M", "age": int(age.value)}}), true))
	body.add_child(_back())


## Make the town and run its first years while the player watches the headlines.
func start_life(extra: Dictionary) -> void:
	var mode: Dictionary = {"start": "classic", "autonomous": true, "mayor_seed": randi() % 999999 + 1, "real_calendar": true,
		"life": {"cid": -1, "cards": [], "lives": []}, "stop_level": int(main.settings.get("stop_level", 1))}
	for k in extra:
		if k != "want":
			mode[k] = extra[k]
	if extra.has("want"):
		mode["life"]["want"] = extra["want"]
	mode["start"] = "classic"
	mode["autonomous"] = true
	var cfg: Dictionary = {}
	if bool(mode.get("real_calendar", false)):
		# the town was founded years ago, so the player arrives on today's date
		var cal: Dictionary = LTCalendar.from_today()
		cal["start_year"] = int(cal["start_year"]) - LIFE_YEARS
		cfg["calendar"] = cal
	_hist_cal = main.world.config.get("calendar", {}) if main.world != null else {}
	_hist = null
	# day 1 is the founding; the player arrives on today's date
	_hist_target = LIFE_YEARS * 365 + 1
	_hist_lines = []
	# the old town behind the menu is not drawn while the new one runs: all the time goes to the years
	main.view.visible = false
	_hist_bg(true)
	_clear()
	var head: Label = LTPal.heading(_label("A new town", 40, TEXT), 40, TEXT)
	body.add_child(head)
	var sub: Label = _label("Surveying the land and settling the first families...", 18, TEXT_2)
	body.add_child(sub)
	_hist_bar = ProgressBar.new()
	_hist_bar.min_value = 0
	_hist_bar.max_value = _hist_target
	_hist_bar.show_percentage = false
	_hist_bar.custom_minimum_size = Vector2(0, 12)
	body.add_child(_hist_bar)
	_hist_status = _label("Laying out streets and lots", 16, TEXT)
	body.add_child(_hist_status)
	_hist_text = _rich("")
	_hist_text.custom_minimum_size = Vector2(0, 300)
	body.add_child(_hist_text)
	var arrive: Button = _menu_btn("Arrive now", "Start with the town as it is today", func(): _finish_life(), true)
	arrive.disabled = true
	body.add_child(arrive)
	var gen_token: int = randi()
	_gen_token = gen_token
	body.add_child(_menu_btn("Cancel", "", func():
		_hist = null
		_gen_token = 0
		main.view.visible = true
		_hist_bg(false)
		if not _hist_cal.is_empty():
			LTCalendar.apply(_hist_cal)
		_page_main()))
	# let the page draw before the town is generated, which takes a few seconds
	await get_tree().process_frame
	await get_tree().process_frame
	if _gen_token != gen_token:
		return
	var hw: LTWorld = LTWorld.new()
	hw.new_town(randi() % 1000000, cfg, mode)
	if _gen_token != gen_token:
		return
	_hist = hw
	_hist_seen = _hist.chronicle.size()
	head.text = str(_hist.city["name"])
	sub.text = "The years before you arrive. Mayor %s runs the town." % _hist.player["name"]
	arrive.disabled = false
	_hist_step()


var _gen_token: int = 0


func _hist_step() -> void:
	var t0: int = Time.get_ticks_msec()
	while _hist.day < _hist_target and Time.get_ticks_msec() - t0 < 70:
		_hist.run_days(1)
	var ch: Array = _hist.chronicle
	for i in range(mini(_hist_seen, ch.size()), ch.size()):
		var e: Dictionary = ch[i]
		if not bool(e["important"]) or ["life", "weather"].has(str(e["kind"])):
			continue
		_hist_lines.append("[color=#93a1b5]%s[/color]  %s" % [LTCalendar.short(int(e["day"])), e["text"]])
	_hist_seen = ch.size()
	if _hist_lines.size() > 9:
		_hist_lines = _hist_lines.slice(_hist_lines.size() - 9)
	var open: int = 0
	for b in _hist.businesses:
		if str(b["status"]) == "open" and str(b["type"]) != "landlord":
			open += 1
	if _hist_bar != null and is_instance_valid(_hist_bar):
		_hist_bar.value = _hist.day
		_hist_status.text = "Year %d of %d: %d people, %d %s." % [mini(LIFE_YEARS, _hist.day / 365 + 1), LIFE_YEARS, _hist.residents(), open, "business" if open == 1 else "businesses"]
		_hist_text.text = "\n".join(_hist_lines)
	if _hist.day >= _hist_target:
		_finish_life()


func _finish_life() -> void:
	if _hist == null:
		return
	var w: LTWorld = _hist
	_hist = null
	_enter(func():
		main.view.visible = true
		_hist_bg(false)
		main.adopt_world(w))


var _bg: ColorRect


func _hist_bg(on: bool) -> void:
	if _bg == null:
		_bg = ColorRect.new()
		_bg.color = NAVY
		_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(_bg)
		root.move_child(_bg, 0)
	_bg.visible = on
