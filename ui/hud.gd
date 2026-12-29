extends CanvasLayer
## The mayor's desk. Everything the player can do goes through main.act(), which
## goes through LTWorld.apply_action(), so every choice is logged and replayable.
## Names in any text are links: click one to open that Sim, business, lot or project.

const ChartScript = preload("res://ui/chart.gd")
const DashScript = preload("res://ui/dash.gd")
const TABS: Array = ["Mayor", "Budget", "Laws", "Requests", "Projects", "People", "Business", "City", "News", "Help"]
const LEFT_W: int = 440   # the side sheet's narrowest
## The six sections on the rail; a section with several pages shows them as chips.
const GROUPS: Array = [
	["Me", "user", ["Mayor"]],
	["Town", "building-2", ["City", "Projects", "Requests"]],
	["Money", "wallet", ["Budget", "Business"]],
	["Laws", "scale", ["Laws"]],
	["People", "users", ["People"]],
	["News", "newspaper", ["News"]],
]
const RAIL_W: int = 72
const EDGE: int = 8
## The dashboard grows to most of the screen; the town view is a tap away.
var left_w: int = LEFT_W
const RIGHT_W: int = 440
const TOP_H: int = 66
const TOOL_H: int = 66
## The build tools stand in a column down the right edge.
const TOOL_COL_W: int = 176
## Phone layout: a bottom bar of sections, one panel at a time, one speed key.
const BOT_H: int = 64
var phone: bool = false
var bot_bar: PanelContainer
var bot_btns: Array = []
var build_btn: Button
var speed_one: MenuButton
var sheet_head: HBoxContainer
var sheet_close: Button
var tools_open: bool = false
var _top_hide: Array = []
const TOAST_LANE: float = 44.0   # the strip along the bottom for messages when no map shows

var main: Node
var root: Control
var top_bar: PanelContainer
var lbl_town: Label
var lbl_date: Label
var lbl_stats: Label
var speed_btns: Array = []
var left: PanelContainer
var tabs: TabContainer
var tab_btns: Array = []


func _mark_tab() -> void:
	var cur: String = TABS[tabs.current_tab]
	var gi: int = _group_of(cur)
	var pages: Array = GROUPS[gi][2] if gi >= 0 else []
	for i in tab_btns.size():
		var b: Button = tab_btns[i]
		b.set_pressed_no_signal(i == tabs.current_tab)
		# chips show only for a section with several pages
		b.visible = pages.size() > 1 and pages.has(TABS[i])
		if TABS[i] == "Mayor":
			b.text = "My Life" if main != null and main.world != null and w().mode.has("life") else "Mayor"
	for k in rail_btns.size():
		if is_instance_valid(rail_btns[k]):
			(rail_btns[k] as Button).set_pressed_no_signal(k == gi and left.visible)
	if sub_row != null:
		sub_row.visible = pages.size() > 1
		if sheet_head != null:
			sheet_head.visible = pages.size() > 1 or phone
	for k in bot_btns.size():
		if is_instance_valid(bot_btns[k]):
			(bot_btns[k] as Button).set_pressed_no_signal(k == gi and left.visible)
var tab_boxes: Dictionary = {}
var right: PanelContainer
var inspect_text: RichTextLabel
var inspect_form: VBoxContainer
var inspect_actions: HBoxContainer
var inspect_kind: String = ""
var inspect_id: int = -1
var feed_box: VBoxContainer
var feed_card: PanelContainer
var toast: Label
var notice: PanelContainer
var notice_text: RichTextLabel
var people_filter: OptionButton
var people_search: LineEdit
var chron_filter: OptionButton
var req_sort: OptionButton
var _collapsed: bool = false
var _need_inc: Dictionary = {"free_lot": true, "tax_break_years": 2, "grant": 0, "loan_guarantee": false}
var _toast_t: float = 0.0


func setup(p_main: Node) -> void:
	main = p_main
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _make_theme()
	add_child(root)
	_build_top()
	_build_left()
	_build_right()
	_build_feed()
	_build_tools()
	_build_bottom()
	_build_steps()
	# a notice card that stops time but never blocks the rest of the screen
	notice = PanelContainer.new()
	notice.anchor_left = 0.5
	notice.anchor_right = 0.5
	notice.offset_left = -270
	notice.offset_right = 270
	notice.offset_top = TOP_H + 6
	root.add_child(notice)
	var nv: VBoxContainer = VBoxContainer.new()
	notice.add_child(nv)
	notice_text = _rtl("")
	nv.add_child(notice_text)
	var nh: HBoxContainer = HBoxContainer.new()
	nh.alignment = BoxContainer.ALIGNMENT_END
	_page_btn = _btn("Next", func(): _show_page(_page_i + 1))
	_page_btn.visible = false
	nh.add_child(_page_btn)
	_keep_btn = _btn("Keep going", func():
		notice.visible = false
		main.set_speed(main.last_fast_speed))
	nh.add_child(_keep_btn)
	_ok_btn = _btn("OK", func(): notice.visible = false)
	nh.add_child(_ok_btn)
	nv.add_child(nh)
	notice.visible = false
	_build_follow_bar()
	# a first launch starts at the title screen and its deed, never a second form
	if main.resumed:
		show_toast("Welcome back to %s. Everything is as you left it on %s." % [w().city["name"], LTCalendar.short(w().day)])


func w() -> LTWorld:
	return main.world


# ================================================================ theme and helpers

func _make_theme() -> Theme:
	return LTPal.make_theme()


## A big, easy to hit button for the top bar and the build tools: at least 48
## pixels tall (the size touch guidelines ask for) with larger text.
func _big(b: Button, min_w: float = 0.0) -> Button:
	b.custom_minimum_size = Vector2(min_w, 48)
	b.add_theme_font_size_override("font_size", 17)
	LTPal.style_key(b, 10, 14, 8)
	return b


## Touch scrolling: a drag that starts on text or a button should scroll the
## panel, not get stuck on the control. PASS lets the control still take taps
## while the drag goes on to the scroll container.
func _scroll_friendly(node: Node) -> void:
	for ch in node.get_children():
		if ch is ScrollBar:
			continue
		if ch is Control:
			(ch as Control).mouse_filter = Control.MOUSE_FILTER_PASS
		_fit_width(ch)
		_scroll_friendly(ch)


## A long key or list never holds the sheet wider than the screen gives it: a
## key with a long name wraps its words over two lines, and a list shows its
## choice with "..." when it runs long. Keys in a row of chips keep one line.
func _fit_width(ch: Node) -> void:
	if ch is OptionButton:
		var ob: OptionButton = ch
		ob.fit_to_longest_item = false
		ob.clip_text = true
		ob.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ob.custom_minimum_size.x = maxf(ob.custom_minimum_size.x, 160.0)
		if ob.get_parent() is HBoxContainer:
			ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	elif ch is Button and not (ch.get_parent() is HFlowContainer) and (ch as Button).text.length() > 34:
		var b: Button = ch
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, 44.0)
		if b.get_parent() is HBoxContainer:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _make_scroll(sc: ScrollContainer) -> void:
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = 10
	sc.get_v_scroll_bar().custom_minimum_size = Vector2(22, 0)
	sc.get_v_scroll_bar().mouse_filter = Control.MOUSE_FILTER_STOP


func _btn(text: String, cb: Callable, tip: String = "") -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	b.icon = LTPal.icon(LTPal.icon_for(text))
	b.pressed.connect(cb)
	return b


func _lbl(text: String, size: int = 15, color: Color = LTPal.TEXT) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	# wrap long help text only; short labels in rows stay on one line
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if text.length() > 40 else TextServer.AUTOWRAP_OFF
	return l


# ================================================================ paper documents
## Contracts, permits, petitions, deeds and loans read as official papers in the
## bright look: a white page with a blue rule across the top, the city's
## letterhead, a number and date, a stamp, and a line for the mayor's signature.
## The newspaper keeps its own newsprint.

const PAPER: Color = Color("ffffff")
const INK: Color = Color("1b2433")
const INK_SOFT: String = "#556274"
const NEWS_PAPER: Color = Color(0.965, 0.94, 0.87)
const NEWS_INK: Color = Color(0.17, 0.14, 0.11)


func _paper_style() -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = PAPER
	sb.border_color = LTPal.PANEL_LINE
	sb.set_border_width_all(1)
	sb.border_width_top = 5
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(0.1, 0.2, 0.35, 0.16)
	sb.shadow_size = 12
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb


## Light panel colors swapped for inks that read on paper.
func _inkify(bb: String) -> String:
	return bb.replace("#556274", INK_SOFT).replace("#5f6b7c", INK_SOFT)


## Recolors everything inside a paper so it reads as ink.
func _ink_tree(node: Node) -> void:
	for ch in node.get_children():
		if ch is RichTextLabel:
			var r: RichTextLabel = ch
			r.add_theme_color_override("default_color", INK)
			r.text = _inkify(r.text)
		elif ch is CheckBox:
			# a checkbox on paper: ink text on a faint ruled box, not a dark button
			for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
				(ch as CheckBox).add_theme_color_override(k, INK)
			var box: StyleBoxFlat = StyleBoxFlat.new()
			box.bg_color = LTPal.CARD
			box.border_color = LTPal.KEY_LINE
			box.set_border_width_all(1)
			box.set_corner_radius_all(3)
			box.content_margin_left = 8
			box.content_margin_right = 8
			box.content_margin_top = 6
			box.content_margin_bottom = 6
			for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
				(ch as CheckBox).add_theme_stylebox_override(st, box)
		elif ch is Label:
			(ch as Label).add_theme_color_override("font_color", INK)
		if not (ch is Button or ch is LineEdit or ch is SpinBox):
			_ink_tree(ch)


## The top of an official paper. `day` is the game day the paper was made, which
## is the date it carries from then on (not today's date).
func _letterhead(doc: String, number: int, stamp: String = "", day: int = -1) -> String:
	var ww: LTWorld = w()
	var dated: String = LTCalendar.short(maxi(1, day)) if day >= 0 else ""
	var t: String = "[center][font_size=13][color=%s]THE TOWN OF %s[/color][/font_size]\n[b][font_size=19]%s[/font_size][/b]\n[font_size=13][color=%s]No. %04d     %s[/color][/font_size][/center]" % [INK_SOFT, str(ww.city["name"]).to_upper(), doc, INK_SOFT, number + 1, dated]
	if stamp != "":
		var col: String = {"APPROVED": LTPal.H_GOOD, "SIGNED": LTPal.H_GOOD, "DRAFT": LTPal.H_WARN, "DENIED": LTPal.H_BAD, "FILED": LTPal.H_LINK, "PAID": LTPal.H_GOOD, "CANCELLED": LTPal.H_BAD, "BUILT": LTPal.H_GOOD, "UNDER WAY": LTPal.H_WARN, "OUT FOR BID": LTPal.H_LINK}.get(stamp, LTPal.H_LINK)
		t += "\n[right][font_size=18][b][color=%s][ %s ][/color][/b][/font_size][/right]" % [col, stamp]
	return t + "\n"


func _signature(by_mayor: bool, note: String = "") -> String:
	var ww: LTWorld = w()
	var who: String = "%s, Mayor of %s" % [ww.player.get("name", "The mayor"), ww.city["name"]] if by_mayor else note
	return "\n[color=%s]________________________________\n[i]%s[/i][/color]" % [INK_SOFT, who]


## Wraps a card in paper with a letterhead and a signature line.
func _paper(inner: Control, doc: String, number: int, stamp: String, signature: String, day: int = -1) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _paper_style())
	var vb: VBoxContainer = VBoxContainer.new()
	pc.add_child(vb)
	vb.add_child(_rtl(_letterhead(doc, number, stamp, day)))
	vb.add_child(inner)
	if signature != "":
		vb.add_child(_rtl(signature))
	_ink_tree(pc)
	return pc


func _proj_doc(p: Dictionary) -> Array:
	var doc: String = "BUILDING PERMIT" if bool(p["private"]) else ("PUBLIC WORKS CONTRACT" if LTProjects.is_road(str(p["ptype"])) or p.has("spec") else "CONTRACT")
	var stamp: String = {"draft": "DRAFT", "bidding": "FILED", "review": "FILED", "building": "SIGNED", "done": "SIGNED", "cancelled": "CANCELLED"}.get(str(p["status"]), "")
	if bool(p["private"]):
		stamp = "APPROVED"
	return [doc, stamp]


func _pet_doc(p: Dictionary) -> Array:
	# the stamp is the mayor's answer, so there is none until the mayor gives one
	var stamp: String = {"gathering": "", "submitted": "FILED", "denied": "DENIED", "published": "APPROVED", "approved": "APPROVED", "approve_moved": "APPROVED", "approve_smaller": "APPROVED"}.get(str(p["status"]), "")
	if str(p["status"]) == "resolved":
		stamp = "DENIED" if p.has("response_reason") else "APPROVED"
	return ["PETITION TO THE MAYOR", stamp]


func _rtl(bb: String) -> RichTextLabel:
	var r: RichTextLabel = RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.selection_enabled = false
	r.text = bb
	r.meta_clicked.connect(_on_meta)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r


func _sep() -> HSeparator:
	return HSeparator.new()


func _clear(box: Node) -> void:
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()


func _h(text: String) -> Label:
	var l: Label = _lbl(text, 19, LTPal.TEXT)
	LTPal.heading(l, 19)
	l.add_theme_constant_override("line_spacing", 2)
	return l


func sim_link(cid: int) -> String:
	var c: Dictionary = w().cit(cid)
	if c.is_empty():
		return "nobody"
	return "[url=sim:%d][color=#1765cc]%s[/color][/url]" % [cid, w().full_name(c)]


func biz_link(bid: int) -> String:
	var b: Dictionary = w().biz(bid)
	if b.is_empty():
		return "a business"
	return "[url=biz:%d][color=#1765cc]%s[/color][/url]" % [bid, b["name"]]


func lot_link(lid: int) -> String:
	if lid < 0:
		return "no site"
	return "[url=lot:%d][color=#1765cc]%s[/color][/url]" % [lid, LTGeography.lot_label(w(), lid)]


func _money(c: int) -> String:
	return LTMoney.fmt(c)


func _bar(v: float) -> String:
	var n: int = int(clampf(v, 0.0, 100.0) / 10.0)
	var col: String = "#1b7a45" if v >= 60.0 else ("#94600a" if v >= 35.0 else "#c62828")
	return "[color=%s]%s[/color][color=#e1e7f0]%s[/color] %d" % [col, "|".repeat(n * 2), "|".repeat((10 - n) * 2), int(v)]


func _on_meta(meta) -> void:
	var s: String = str(meta)
	var parts: PackedStringArray = s.split(":")
	if parts.size() != 2:
		return
	var id: int = int(parts[1])
	match parts[0]:
		"sim":
			inspect("sim", id)
			main.focus_sim(id)
		"biz":
			inspect("biz", id)
			main.focus_lot(int(w().biz(id)["lot"]))
		"lot":
			inspect("lot", id)
			main.focus_lot(id)
		"proj":
			inspect("proj", id)
		"pet":
			inspect("pet", id)
		"debt":
			inspect("debt", id)


# ================================================================ layout

var chip_people: Label
var chip_cash: Label
var chip_appr: Label
var rail: PanelContainer
var rail_btns: Array = []
var sub_row: HFlowContainer


func _build_top() -> void:
	top_bar = PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = EDGE
	top_bar.offset_right = -EDGE
	top_bar.offset_top = EDGE
	top_bar.offset_bottom = TOP_H
	var tsb: StyleBoxFlat = LTPal.box(LTPal.BAR, 14, Color(0, 0, 0, 0), 0)
	tsb.content_margin_left = 8
	tsb.content_margin_right = 8
	tsb.content_margin_top = 5
	tsb.content_margin_bottom = 5
	tsb.shadow_color = Color(0.1, 0.2, 0.35, 0.14)
	tsb.shadow_size = 10
	tsb.shadow_offset = Vector2(0, 4)
	top_bar.add_theme_stylebox_override("panel", tsb)
	root.add_child(top_bar)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	top_bar.add_child(hb)
	var tg: Button = _icon_key("panel-left", _toggle_panels, "Show or hide the side sheet and the detail panel")
	hb.add_child(tg)
	_top_hide.append(tg)
	var names: VBoxContainer = VBoxContainer.new()
	names.add_theme_constant_override("separation", -2)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(names)
	lbl_town = LTPal.heading(_lbl("", 19, LTPal.TOWN), 19, LTPal.TOWN)
	lbl_town.autowrap_mode = TextServer.AUTOWRAP_OFF
	names.add_child(lbl_town)
	lbl_date = _lbl("", 13, LTPal.BAR_SUB)
	lbl_date.autowrap_mode = TextServer.AUTOWRAP_OFF
	names.add_child(lbl_date)
	# the town's three numbers as chips with a colored dot
	var chips: HBoxContainer = HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chips.clip_contents = true
	hb.add_child(chips)
	var cp: PanelContainer = LTPal.dot_chip("", LTPal.FAMILY)
	chip_people = cp.find_child("Text", true, false)
	chips.add_child(cp)
	var cc: PanelContainer = LTPal.dot_chip("", LTPal.MONEY)
	chip_cash = cc.find_child("Text", true, false)
	chips.add_child(cc)
	var ca: PanelContainer = LTPal.dot_chip("", LTPal.WORK)
	chip_appr = ca.find_child("Text", true, false)
	chips.add_child(ca)
	lbl_stats = _lbl("", 13, LTPal.BAR_SUB)
	lbl_stats.autowrap_mode = TextServer.AUTOWRAP_OFF
	lbl_stats.clip_text = true
	lbl_stats.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	lbl_stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chips.add_child(lbl_stats)
	_top_hide.append(lbl_stats)
	var speed_icons: Array = ["pause", "clock", "eye", "play", "fast-forward", "zap"]
	for i in main.SPEEDS.size():
		var sp: Dictionary = main.SPEEDS[i]
		var tip: String = str(sp["name"]) + ": " + ["Stop time to plan. Time also stops whenever the game is closed.", "Real time: one game second per real second. Use Today to match your own date and clock.", "One day in about two minutes. Watch Sims near the camera live their day.", "One day every few seconds.", "One week per step. Stops on events you care about.", "One month per step. Stops on events you care about."][i]
		tip += "  Key: %s." % ("Space" if i == 0 else str(i))
		var b: Button = _icon_key(str(speed_icons[i]), func():
			if i == 5:
				_ask_turbo()
			else:
				main.set_speed(i), tip)
		# the key says how fast it really runs, so it reads on a phone with no hover
		b.text = _speed_label(sp)
		b.set_meta("label", b.text)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_font_override("font", LTPal.font("bold"))
		b.add_theme_constant_override("h_separation", 5)
		b.toggle_mode = true
		speed_btns.append(b)
		hb.add_child(b)
	# on a phone the speeds fold into one key: tap it to pick
	speed_one = MenuButton.new()
	speed_one.flat = false
	speed_one.icon = LTPal.icon("play")
	speed_one.tooltip_text = "Pick a speed"
	speed_one.add_theme_font_override("font", LTPal.font("bold"))
	_bar_key(speed_one)
	speed_one.custom_minimum_size = Vector2(120, 48)
	var spm: PopupMenu = speed_one.get_popup()
	spm.add_theme_font_size_override("font_size", 22)
	spm.add_theme_constant_override("v_separation", 20)
	spm.add_theme_constant_override("item_start_padding", 18)
	spm.add_theme_constant_override("item_end_padding", 28)
	for i in range(1, main.SPEEDS.size()):
		spm.add_item("%s  (%s)" % [str(main.SPEEDS[i]["name"]), _speed_label(main.SPEEDS[i])], i)
	spm.add_item("Today: match my date and clock", 99)
	spm.id_pressed.connect(func(i):
		if i == 99:
			show_toast(main.match_real_time())
		elif i == 5:
			_ask_turbo()
		else:
			main.set_speed(i)
		_fit_speed_keys())
	speed_one.visible = false
	hb.add_child(speed_one)
	var today: Button = _btn("Today", func(): show_toast(main.match_real_time()), "Fast forward (only forward) until the town's date and clock match yours, then run live.")
	today.icon = null
	_bar_key(today)
	hb.add_child(today)
	_top_hide.append(today)
	# the things you do now and then live in one menu, so the bar has room for big keys
	var menu: MenuButton = MenuButton.new()
	menu.flat = false
	menu.icon = LTPal.icon("menu")
	menu.tooltip_text = "Menu"
	_bar_key(menu)
	var pm: PopupMenu = menu.get_popup()
	pm.add_theme_font_size_override("font_size", 20)
	pm.add_theme_constant_override("v_separation", 18)
	pm.add_theme_constant_override("item_start_padding", 16)
	pm.add_theme_constant_override("item_end_padding", 24)
	for it in ["Save", "Load", "New town", "Your profile", "Sound: on", "Show next steps", "Take over as mayor", "Stop time: major events", "Main menu", "Help", "Layout: automatic"]:
		pm.add_item(it)
	pm.id_pressed.connect(_on_menu)
	menu_popup = pm
	hb.add_child(menu)


## Where bids for a job of this base cost usually land: contractors' own cost
## (skill, workload, the building code) plus profit, and for outside crews travel.
func _bid_range(base: int) -> String:
	var lo: int = int(float(base) * 1.05) / 100000 * 100000
	var hi: int = int(float(base) * 1.45) / 100000 * 100000
	return "%s to %s" % [_money(lo), _money(hi)]


## Keys for time: Space pauses and picks up again at the last speed; 1 to 5 pick
## the speeds left to right (1x, 12 min/s, 8 hr/s, 4.4 days/s, 15 days/s).
var _resume_speed: int = 3


func _unhandled_key_input(event: InputEvent) -> void:
	if main.title.is_open or not root.visible or not (event is InputEventKey):
		return
	var k: InputEventKey = event
	if not k.pressed or k.echo or k.ctrl_pressed or k.alt_pressed or k.meta_pressed:
		return
	if k.keycode == KEY_SPACE:
		if main.speed == 0:
			if _resume_speed == 5:
				_ask_turbo()
			else:
				main.set_speed(maxi(1, _resume_speed))
		else:
			_resume_speed = main.speed
			main.set_speed(0)
		get_viewport().set_input_as_handled()
	elif k.keycode >= KEY_1 and k.keycode <= KEY_5:
		var i: int = int(k.keycode - KEY_1) + 1
		if i == 5:
			_ask_turbo()
		else:
			main.set_speed(i)
		_resume_speed = i
		get_viewport().set_input_as_handled()


## The label on speed key i, for help text that names the keys.
func _sl(i: int) -> String:
	return _speed_label(main.SPEEDS[i])


## A speed's real rate: game time per real second, in the shortest form.
## Live is real time (1x); the rest go too fast for a plain multiplier to mean much.
func _speed_label(sp: Dictionary) -> String:
	var days: float = float(sp["days"])
	var secs: float = float(sp["seconds"])
	if days <= 0.0 or secs <= 0.0:
		return ""
	var game_s: float = days * 86400.0 / secs
	if is_equal_approx(game_s, 1.0):
		return "1x"
	var mins: float = game_s / 60.0
	if mins < 60.0:
		return "%s min/s" % _short_num(mins)
	var hrs: float = mins / 60.0
	if hrs < 24.0:
		return "%s hr/s" % _short_num(hrs)
	return "%s days/s" % _short_num(hrs / 24.0)


func _short_num(x: float) -> String:
	return str(int(round(x))) if x >= 10.0 or is_equal_approx(x, round(x)) else "%.1f" % x


## A square key with only an icon, for the bar.
func _icon_key(icon_name: String, cb: Callable, tip: String) -> Button:
	var b: Button = Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.icon = LTPal.icon(icon_name)
	b.tooltip_text = tip
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(cb)
	_bar_key(b)
	b.custom_minimum_size = Vector2(46, 46)
	return b


func _bar_key(b: Button) -> Button:
	b.custom_minimum_size = Vector2(0, 46)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_constant_override("icon_max_width", 20)
	LTPal.style_key(b, 10, 11, 6)
	return b


var menu_popup: PopupMenu
var follow_bar: PanelContainer
var follow_lbl: Label
var _follow_t: float = 0.0


## A slim bar at the bottom middle while the camera follows a Sim: who, what
## they are doing right now, and a button to let go.
func _build_follow_bar() -> void:
	follow_bar = PanelContainer.new()
	follow_bar.anchor_left = 0.5
	follow_bar.anchor_right = 0.5
	follow_bar.anchor_top = 1.0
	follow_bar.anchor_bottom = 1.0
	follow_bar.offset_left = -260
	follow_bar.offset_right = 260
	follow_bar.offset_top = -64
	follow_bar.offset_bottom = -12
	var fsb: StyleBoxFlat = LTPal.box(LTPal.BAR, 14, LTPal.PANEL_LINE, 8)
	fsb.shadow_color = Color(0.1, 0.2, 0.35, 0.18)
	fsb.shadow_size = 10
	follow_bar.add_theme_stylebox_override("panel", fsb)
	root.add_child(follow_bar)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	follow_bar.add_child(hb)
	follow_lbl = _lbl("", 15, LTPal.BAR_TEXT)
	follow_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	follow_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hb.add_child(follow_lbl)
	hb.add_child(_btn("Open", func():
		if main.view.follow_cid >= 0:
			inspect("sim", main.view.follow_cid)))
	hb.add_child(_btn("Stop", func():
		main.follow_sim(-1)
		follow_bar.visible = false))
	follow_bar.visible = false


func _update_follow_bar(delta: float) -> void:
	if follow_bar == null:
		return
	_follow_t -= delta
	if _follow_t > 0.0:
		return
	_follow_t = 0.4
	var on: bool = main.view.follow_cid >= 0
	follow_bar.visible = on
	if on:
		follow_lbl.text = "Following: " + str(main.view.follow_text)


var steps_card: PanelContainer
var steps_text: RichTextLabel
var steps_hidden: bool = false
var steps_folded: bool = false
var steps_fold_btn: Button


## A small card under the top bar with the next few things to do.
func _build_steps() -> void:
	steps_card = PanelContainer.new()
	steps_card.anchor_left = 0.0
	steps_card.anchor_top = 0.0
	steps_card.offset_top = TOP_H + 6
	steps_card.custom_minimum_size = Vector2(380, 0)
	root.add_child(steps_card)
	var vb: VBoxContainer = VBoxContainer.new()
	steps_card.add_child(vb)
	var hb: HBoxContainer = HBoxContainer.new()
	var t: Label = _lbl("Next steps", 16, LTPal.ACCENT_TEXT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(t)
	# fold it down to its title so it stays out of the way of the town
	var fold: Button = _icon_key("chevron-up", func():
		steps_folded = not steps_folded
		steps_text.visible = not steps_folded
		steps_fold_btn.icon = LTPal.icon("chevron-down" if steps_folded else "chevron-up")
		steps_card.reset_size(), "Fold or open the list")
	fold.custom_minimum_size = Vector2(40, 40)
	steps_fold_btn = fold
	hb.add_child(fold)
	hb.add_child(_btn("Hide", func():
		steps_hidden = true
		steps_card.visible = false
		show_toast("Next steps hidden. Show them again from the Menu.")))
	vb.add_child(hb)
	steps_text = _rtl("")
	steps_text.custom_minimum_size = Vector2(360, 0)
	vb.add_child(steps_text)


func refresh_steps() -> void:
	if steps_card == null:
		return
	var all: Array = LTFounder.next_steps(w())
	var lines: Array = []
	var done_n: int = 0
	for st in all:
		if bool(st["done"]):
			done_n += 1
			continue
		lines.append(("[color=#94600a]> %s[/color]" if lines.is_empty() else "[color=#556274]- %s[/color]") % st["text"])
		if lines.size() >= 3:
			break
	if lines.is_empty():
		lines.append("Every goal reached. The town is yours to keep growing.")
	steps_text.text = "\n".join(lines) + "\n[color=#5f6b7c][font_size=12]%d of %d done[/font_size][/color]" % [done_n, all.size()]
	steps_card.visible = not steps_hidden and not w().mode.has("life")
	steps_card.offset_left = _left_edge()
	steps_card.offset_right = steps_card.offset_left + 380


func _on_menu(id: int) -> void:
	match id:
		0:
			show_toast(main.save_game())
		1:
			main.to_title()
			main.title._page_load()
		2:
			main.to_title()
			main.title._page_new()
		8:
			main.to_title()
		3:
			show_profile()
		4:
			main.sound.muted = not main.sound.muted
			main.settings["sound"] = not main.sound.muted
			main.save_settings()
			menu_popup.set_item_text(4, "Sound: off" if main.sound.muted else "Sound: on")
			show_toast("Sound off." if main.sound.muted else "Sound on.")
		5:
			steps_hidden = false
			refresh_steps()
		7:
			var lv: int = (main.stop_level() + 1) % main.STOP_LEVELS.size()
			w().mode["stop_level"] = lv
			refresh_menu()
			show_toast(["The two fastest speeds now stop only for decisions waiting on you: petitions, bids, variances, lot splits, a budget crisis, elections.", "The two fastest speeds stop for your decisions and for big events: businesses opening and closing, tornadoes, a major employer closing, milestones, and the Sims you watch.", "The two fastest speeds stop for every important event, including each business opening and closing, storms and bankruptcies."][lv])
		9:
			_show_tab("Help")
		10:
			var order: Array = ["auto", "phone", "computer"]
			var cur: String = str(main.settings.get("layout", "auto"))
			var nxt: String = order[(maxi(0, order.find(cur)) + 1) % order.size()]
			main.settings["layout"] = nxt
			main.save_settings()
			refresh_menu()
			show_toast({"auto": "Layout: automatic. Phones get the phone layout, tablets and computers the full one.", "phone": "Layout: phone. Sections along the bottom, one panel at a time.", "computer": "Layout: computer. The full layout with the rail and the tool column."}[nxt])
		6:
			if w().mode.has("life"):
				show_toast("You live as one Sim here. You would need to win an election to run the town.")
				return
			if not bool(w().mode.get("autonomous", false)):
				show_toast("You already run this town. Start a New town with a Sim mayor to watch one build it.")
				return
			var r: Dictionary = main.act({"kind": "take_over", "on": not bool(w().player.get("player_took_over", false))})
			show_toast(str(r["message"]))
			refresh_menu()


## The take over item reads right for the town on screen.
func refresh_menu() -> void:
	if menu_popup == null:
		return
	var auto: bool = bool(w().mode.get("autonomous", false))
	menu_popup.set_item_text(7, main.STOP_LEVELS[main.stop_level()])
	menu_popup.set_item_text(10, "Layout: %s" % {"auto": "automatic", "phone": "phone", "computer": "computer"}.get(str(main.settings.get("layout", "auto")), "automatic"))
	menu_popup.set_item_text(0, "Save (slot %d)" % int(main.slot))
	menu_popup.set_item_text(4, "Sound: off" if main.sound != null and main.sound.muted else "Sound: on")
	menu_popup.set_item_disabled(6, not auto)
	menu_popup.set_item_text(6, "Hand back to Mayor %s" % w().player["name"] if auto and bool(w().player.get("player_took_over", false)) else "Take over as mayor")


func _build_left() -> void:
	# the rail: six raised keys down the left edge
	rail = PanelContainer.new()
	rail.anchor_top = 0.0
	rail.anchor_bottom = 1.0
	rail.offset_top = TOP_H + EDGE
	rail.offset_bottom = -EDGE
	rail.offset_left = EDGE
	rail.offset_right = EDGE + RAIL_W
	var rsb: StyleBoxFlat = LTPal.box(LTPal.BAR, 14, Color(0, 0, 0, 0), 0)
	rsb.content_margin_top = 10
	rsb.content_margin_left = 7
	rsb.content_margin_right = 7
	rsb.shadow_color = Color(0.1, 0.2, 0.35, 0.14)
	rsb.shadow_size = 10
	rsb.shadow_offset = Vector2(0, 4)
	rail.add_theme_stylebox_override("panel", rsb)
	root.add_child(rail)
	var rv: VBoxContainer = VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	rail.add_child(rv)
	for gi in GROUPS.size():
		var g: Array = GROUPS[gi]
		var rb: Button = Button.new()
		rb.focus_mode = Control.FOCUS_NONE
		rb.toggle_mode = true
		rb.text = str(g[0])
		rb.icon = LTPal.icon(str(g[1]))
		rb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rb.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		rb.custom_minimum_size = Vector2(58, 62)
		rb.add_theme_font_size_override("font_size", 13)
		rb.add_theme_font_override("font", LTPal.font("bold"))
		rb.add_theme_constant_override("icon_max_width", 22)
		LTPal.style_key(rb, 10, 2, 6)
		rb.pressed.connect(func(): _on_rail(gi))
		rail_btns.append(rb)
		rv.add_child(rb)
	# the side sheet beside it
	left = PanelContainer.new()
	left.anchor_top = 0.0
	left.anchor_bottom = 1.0
	left.offset_top = TOP_H + EDGE
	left.offset_bottom = -EDGE
	left.offset_left = EDGE + RAIL_W + EDGE
	left.offset_right = left.offset_left + left_w
	root.add_child(left)
	var lv: VBoxContainer = VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)
	# a section's pages as chips; old code still names tabs one by one
	sheet_head = HBoxContainer.new()
	sheet_head.alignment = BoxContainer.ALIGNMENT_END
	lv.add_child(sheet_head)
	sub_row = HFlowContainer.new()
	sub_row.add_theme_constant_override("h_separation", 7)
	sub_row.add_theme_constant_override("v_separation", 7)
	sub_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_head.add_child(sub_row)
	sheet_close = _icon_key("x", func():
		_collapsed = true
		left.visible = false
		_mark_tab(), "Close")
	sheet_close.custom_minimum_size = Vector2(52, 52)
	sheet_close.visible = false
	sheet_head.add_child(sheet_close)
	for i in TABS.size():
		var tb: Button = Button.new()
		tb.text = str(TABS[i])
		tb.focus_mode = Control.FOCUS_NONE
		tb.toggle_mode = true
		tb.custom_minimum_size = Vector2(0, 38)
		tb.add_theme_font_size_override("font_size", 15)
		tb.add_theme_font_override("font", LTPal.font("bold"))
		LTPal.style_key(tb, 19, 14, 4)
		tb.pressed.connect(func(): _show_tab(str(TABS[i])))
		tab_btns.append(tb)
		sub_row.add_child(tb)
	tabs = TabContainer.new()
	tabs.tabs_visible = false
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(tabs)
	for t in TABS:
		var sc: ScrollContainer = ScrollContainer.new()
		sc.name = t
		_make_scroll(sc)
		tabs.add_child(sc)
		var vb: VBoxContainer = VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 8)
		sc.add_child(vb)
		tab_boxes[t] = vb
	tabs.tab_changed.connect(func(_i):
		_mark_tab()
		refresh_tab())
	_mark_tab()


## Which rail section a page belongs to.
func _group_of(tab: String) -> int:
	for gi in GROUPS.size():
		if (GROUPS[gi][2] as Array).has(tab):
			return gi
	return -1


func _on_rail(gi: int) -> void:
	var cur: String = TABS[tabs.current_tab]
	# the open section's key folds the sheet away; any other opens it
	if left.visible and _group_of(cur) == gi:
		_toggle_panels()
		_mark_tab()
		return
	_show_tab(str(GROUPS[gi][2][0]))


## The left edge of the open map: right of the sheet, or right of the rail.
func _left_edge() -> float:
	if phone:
		var pw: float = float(left_w)
		if left.visible:
			pw = maxf(pw, left.size.x)
		elif right.visible:
			pw = maxf(pw, right.size.x)
		return float(EDGE) + ((pw + EDGE) if left.visible or right.visible else 0.0)
	# the sheet's real width: a wide card inside can stretch it past left_w
	return float(EDGE + RAIL_W + EDGE) + ((maxf(float(left_w), left.size.x) + EDGE) if left.visible else 0.0)


func _build_right() -> void:
	right = PanelContainer.new()
	right.anchor_left = 1.0
	right.anchor_right = 1.0
	right.anchor_top = 0.0
	right.anchor_bottom = 1.0
	right.offset_left = -RIGHT_W - TOOL_COL_W - 16
	right.offset_right = -TOOL_COL_W - 16
	right.offset_top = TOP_H + 6
	right.offset_bottom = -8
	# wide content grows the panel to the left, never under the toolbar
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.clip_contents = true
	root.add_child(right)
	var vb: VBoxContainer = VBoxContainer.new()
	right.add_child(vb)
	inspect_actions = HBoxContainer.new()
	vb.add_child(inspect_actions)
	var sc: ScrollContainer = ScrollContainer.new()
	_make_scroll(sc)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)
	var body: VBoxContainer = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.custom_minimum_size = Vector2(RIGHT_W - 80, 0)
	sc.add_child(body)
	inspect_top = VBoxContainer.new()
	inspect_top.add_theme_constant_override("separation", 8)
	body.add_child(inspect_top)
	inspect_text = _rtl("")
	inspect_text.custom_minimum_size = Vector2(RIGHT_W - 80, 0)
	body.add_child(inspect_text)
	inspect_form = VBoxContainer.new()
	body.add_child(inspect_form)
	right.visible = false


var inspect_top: VBoxContainer
var tool_btns: Dictionary = {}
var tool_bar: PanelContainer
var zone_opt: OptionButton
var undo_btn: Button
var map_opt: OptionButton


func refresh_undo() -> void:
	if undo_btn != null:
		undo_btn.disabled = not main.can_undo()
		undo_btn.tooltip_text = ("Undo %s. Works until the next day begins." % str(main.undo_stack[main.undo_stack.size() - 1]["label"])) if main.can_undo() else "Nothing to undo today."


## Build tools: look around, draw roads, plot lots, take lots back.
func _build_tools() -> void:
	tool_bar = PanelContainer.new()
	tool_bar.anchor_left = 1.0
	tool_bar.anchor_right = 1.0
	tool_bar.anchor_top = 0.0
	tool_bar.anchor_bottom = 1.0
	tool_bar.offset_left = -TOOL_COL_W - 8
	tool_bar.offset_right = -8
	tool_bar.offset_top = TOP_H + 6
	tool_bar.offset_bottom = -8
	root.add_child(tool_bar)
	var sc: ScrollContainer = ScrollContainer.new()
	_make_scroll(sc)
	tool_bar.add_child(sc)
	var hb: VBoxContainer = VBoxContainer.new()
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_theme_constant_override("separation", 8)
	sc.add_child(hb)
	var tips: Dictionary = {
		"look": "Tap lots, roads and people to see them. Drag to move the map.",
		"road": "Drag to move the map. To draw, hold a moment where the street starts, then drag along the survey grid for a straight street or alley. It starts as a draft contract: set its terms, press Go live, and contractors bid to build it.",
		"plot": "Tap a street to plot lots along both sides of that block. Or hold a moment, then drag a rectangle beside a road for land of any size. A quick drag moves the map. Pick a lot width to cut a long strip into several lots.",
		"unplot": "Tap an empty lot the city still owns to return it to prairie.",
	}
	for t in [["look", "Look"], ["road", "Draw road"], ["plot", "Plot lots"], ["unplot", "Remove lot"]]:
		var b: Button = _big(_btn(t[1], func(): _set_tool(t[0]), tips[t[0]]), 0)
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tool_btns[t[0]] = b
		hb.add_child(b)
		if t[0] == "road":
			road_opt = _tool_opt(["Street", "Alley"], func(i): main.view.road_kind = "alley" if i == 1 else "street")
			hb.add_child(road_opt)
		elif t[0] == "plot":
			zone_opt = OptionButton.new()
			for z in LTGeography.ZONES:
				if z != "none":
					zone_opt.add_item(z)
			zone_opt.item_selected.connect(func(i): main.view.plot_zone = zone_opt.get_item_text(i))
			_style_tool_opt(zone_opt)
			hb.add_child(zone_opt)
			width_opt = _tool_opt(PLOT_WIDTHS.map(func(e): return str(e[1])), func(i): main.view.plot_width = float(PLOT_WIDTHS[i][0]))
			hb.add_child(width_opt)
	hb.add_child(_sep())
	map_opt = OptionButton.new()
	for k in main.view.OVERLAYS:
		map_opt.add_item("Map: normal" if k == "" else str({"value": "Map: value", "condition": "Map: condition", "happiness": "Map: happiness", "safety": "Map: safety", "sale": "Map: for sale"}[k]))
		map_opt.set_item_metadata(map_opt.item_count - 1, k)
	map_opt.item_selected.connect(func(i):
		var k: String = str(map_opt.get_item_metadata(i))
		main.view.set_overlay(k)
		if k != "":
			show_toast("%s. Red is low, yellow middling, green high.%s Lots left plain have nothing to show." % [main.view.OVERLAYS[k], " Blue lots are held for the city." if k == "sale" else ""]))
	map_opt.tooltip_text = "Color the map to see problems at a glance."
	_style_tool_opt(map_opt)
	hb.add_child(map_opt)
	undo_btn = _big(_btn("Undo", func():
		show_toast(main.undo())
		refresh_undo(), "Take back your last change. Works until the next day begins."), 0)
	undo_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(undo_btn)
	_set_tool("look")


## Lot widths for the plot tool: one lot as dragged, or cut into lots this wide.
const PLOT_WIDTHS: Array = [[0.0, "As drawn"], [12.0, "12 m shops"], [15.0, "15 m, 50 ft"], [20.0, "20 m, 66 ft"], [25.0, "25 m, 80 ft"], [30.0, "30 m, 100 ft"], [45.0, "45 m, 150 ft"]]
var road_opt: OptionButton
var width_opt: OptionButton


func _tool_opt(items: Array, cb: Callable) -> OptionButton:
	var o: OptionButton = OptionButton.new()
	for it in items:
		o.add_item(str(it))
	o.item_selected.connect(cb)
	_style_tool_opt(o)
	return o


func _style_tool_opt(o: OptionButton) -> void:
	o.focus_mode = Control.FOCUS_NONE
	o.clip_text = true
	o.add_theme_font_size_override("font_size", 16)
	o.tooltip_text = o.tooltip_text if o.tooltip_text != "" else "Tap to choose"
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_big(o, 0)
	o.get_popup().add_theme_font_size_override("font_size", 20)
	o.get_popup().add_theme_constant_override("v_separation", 16)


func _set_tool(t: String) -> void:
	main.view.set_tool(t)
	main.view.plot_zone = zone_opt.get_item_text(zone_opt.selected)
	for k in tool_btns:
		(tool_btns[k] as Button).button_pressed = k == t
	zone_opt.visible = t == "plot"
	width_opt.visible = t == "plot"
	road_opt.visible = t == "road"
	if t != "look":
		show_toast({"road": "Hold, then drag to draw a straight street or alley. A quick drag moves the map.", "plot": "Tap a street to plot lots along both sides of that block, or hold, then drag a rectangle up against a road. A quick drag moves the map.", "unplot": "Tap an empty city lot to take it back."}[t])


## The phone's bottom bar: the six sections and Build.
func _build_bottom() -> void:
	bot_bar = PanelContainer.new()
	bot_bar.anchor_left = 0.0
	bot_bar.anchor_right = 1.0
	bot_bar.anchor_top = 1.0
	bot_bar.anchor_bottom = 1.0
	bot_bar.offset_left = EDGE
	bot_bar.offset_right = -EDGE
	bot_bar.offset_top = -EDGE - BOT_H
	bot_bar.offset_bottom = -EDGE
	var bsb: StyleBoxFlat = LTPal.box(LTPal.BAR, 14, Color(0, 0, 0, 0), 0)
	bsb.content_margin_left = 6
	bsb.content_margin_right = 6
	bsb.content_margin_top = 4
	bsb.content_margin_bottom = 4
	bsb.shadow_color = Color(0.1, 0.2, 0.35, 0.14)
	bsb.shadow_size = 10
	bot_bar.add_theme_stylebox_override("panel", bsb)
	root.add_child(bot_bar)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	bot_bar.add_child(hb)
	for gi in GROUPS.size():
		var g: Array = GROUPS[gi]
		var b: Button = _bottom_key(str(g[0]), str(g[1]))
		b.pressed.connect(func(): _on_rail(gi))
		bot_btns.append(b)
		hb.add_child(b)
	build_btn = _bottom_key("Build", "hammer")
	build_btn.pressed.connect(func():
		tools_open = not tools_open
		tool_bar.visible = tools_open
		build_btn.set_pressed_no_signal(tools_open)
		if not tools_open:
			_set_tool("look"))
	hb.add_child(build_btn)
	bot_bar.visible = false


func _bottom_key(text: String, icon_name: String) -> Button:
	var b: Button = Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = true
	b.text = text
	b.icon = LTPal.icon(icon_name)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(48, 54)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_font_override("font", LTPal.font("bold"))
	b.add_theme_constant_override("icon_max_width", 22)
	LTPal.style_key(b, 10, 2, 4)
	return b


## Phone layout on a phone (or when chosen in the menu); the full layout otherwise.
func _want_phone() -> bool:
	if main == null:
		return false
	var mode: String = str(main.settings.get("layout", "auto"))
	if mode == "phone":
		return true
	if mode == "computer":
		return false
	return root.size.y < 620.0 or root.size.x < 1000.0


func _apply_layout() -> void:
	rail.visible = not phone
	bot_bar.visible = phone
	for c in _top_hide:
		(c as Control).visible = not phone
	speed_one.visible = phone
	for i in range(1, speed_btns.size()):
		(speed_btns[i] as Button).visible = not phone
	sheet_close.visible = phone
	tools_open = false
	build_btn.set_pressed_no_signal(false)
	tool_bar.visible = not phone
	if phone:
		right.anchor_left = 0.0
		right.anchor_right = 0.0
		right.grow_horizontal = Control.GROW_DIRECTION_END
		if left.visible and right.visible:
			right.visible = false
	else:
		left.offset_left = EDGE + RAIL_W + EDGE
		left.offset_right = left.offset_left + left_w
		left.offset_top = TOP_H + EDGE
		right.anchor_left = 1.0
		right.anchor_right = 1.0
		right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		right.offset_left = -RIGHT_W - TOOL_COL_W - 16
		right.offset_right = -TOOL_COL_W - 16
		right.offset_top = TOP_H + 6
		left_w = LEFT_W
		if feed_card != null:
			feed_card.offset_bottom = -10
			feed_card.offset_top = -10
	_mark_tab()
	refresh_top()
	refresh_tab()


## Where the phone's panels sit: the open one on the left, the map on the right,
## the build tools (when open) down the right edge above the bottom bar.
func _place_phone() -> void:
	var vw: float = root.size.x
	var sw: int = clampi(int(vw * 0.53), 320, maxi(320, int(vw) - 240))
	if sw != left_w:
		var big: bool = absi(sw - left_w) > 60
		left_w = sw
		if big:
			refresh_tab()
	left.offset_left = EDGE
	left.offset_right = EDGE + left_w
	left.offset_top = TOP_H + EDGE
	right.offset_left = EDGE
	right.offset_right = EDGE + left_w
	right.offset_top = TOP_H + EDGE
	if feed_card != null:
		feed_card.offset_bottom = -float(BOT_H + EDGE * 2) - 4.0
		feed_card.offset_top = feed_card.offset_bottom


func _build_feed() -> void:
	# one news lane: a card along the bottom of the open map, never over a panel
	feed_card = PanelContainer.new()
	feed_card.anchor_left = 0.0
	feed_card.anchor_right = 0.0
	feed_card.anchor_top = 1.0
	feed_card.anchor_bottom = 1.0
	feed_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	feed_card.offset_bottom = -10
	feed_card.offset_top = -10
	var fsb: StyleBoxFlat = LTPal.box(Color(LTPal.BAR, 0.96), 12, LTPal.PANEL_LINE, 10)
	fsb.shadow_color = Color(0.1, 0.2, 0.35, 0.14)
	fsb.shadow_size = 8
	feed_card.add_theme_stylebox_override("panel", fsb)
	feed_card.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(feed_card)
	feed_box = VBoxContainer.new()
	feed_box.add_theme_constant_override("separation", 4)
	feed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feed_card.add_child(feed_box)
	toast = _lbl("", 15, LTPal.BAR_TEXT)
	toast.anchor_left = 0.5
	toast.anchor_right = 0.5
	toast.offset_left = -300
	toast.offset_right = 300
	toast.offset_top = TOP_H + 8
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var tsb: StyleBoxFlat = StyleBoxFlat.new()
	tsb.bg_color = Color(LTPal.BAR, 0.97)
	tsb.border_color = LTPal.PANEL_LINE
	tsb.set_border_width_all(1)
	tsb.shadow_color = Color(0.1, 0.2, 0.35, 0.18)
	tsb.shadow_size = 10
	tsb.set_corner_radius_all(12)
	tsb.set_content_margin_all(10)
	toast.add_theme_stylebox_override("normal", tsb)
	toast.z_index = 5
	toast.modulate.a = 0.0
	root.add_child(toast)


func _toggle_panels() -> void:
	_collapsed = not _collapsed
	left.visible = not _collapsed
	if not _collapsed:
		notice.visible = false
	if _collapsed:
		right.visible = false
	_mark_tab()


## Last time a finger or the mouse touched a side panel, in milliseconds. While
## someone is reading or scrolling a panel it is not rebuilt under them.
var _panel_touch_ms: int = -100000
var _refresh_pending: bool = false
const PANEL_QUIET_MS: int = 2500


func _input(event: InputEvent) -> void:
	# only scrolling counts (a drag or the wheel), so a tap on a button still
	# updates the panel right away
	var pos: Vector2 = Vector2(-1, -1)
	if event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask != 0:
		pos = (event as InputEventMouse).position
	elif event is InputEventMouseButton and ((event as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_UP or (event as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_DOWN):
		pos = (event as InputEventMouse).position
	elif event is InputEventScreenDrag:
		pos = (event as InputEventScreenDrag).position
	if pos.x < 0.0:
		return
	for pnl in [left, right]:
		if pnl != null and pnl.visible and pnl.get_global_rect().has_point(pos):
			_panel_touch_ms = Time.get_ticks_msec()


func _panel_busy() -> bool:
	return Time.get_ticks_msec() - _panel_touch_ms < PANEL_QUIET_MS


func _process(delta: float) -> void:
	_update_follow_bar(delta)
	if _refresh_pending and not _panel_busy():
		_refresh_pending = false
		refresh_tab()
		if right.visible and inspect_kind != "":
			inspect(inspect_kind, inspect_id, false)
	if _toast_t > 0.0:
		_toast_t -= delta
		toast.modulate.a = clampf(_toast_t, 0.0, 1.0)
	var wp: bool = _want_phone()
	if wp != phone:
		phone = wp
		_apply_layout()
	if phone:
		_place_phone()
	# the dashboard takes about 60% of the screen, less when the detail panel is open
	var vw: float = root.size.x
	var avail: int = int(vw) - TOOL_COL_W - RAIL_W - 48 - ((RIGHT_W + 8) if right.visible else 0)
	if phone:
		pass
	elif avail < LEFT_W and right.visible and left.visible:
		left.visible = false
		_mark_tab()
	# the side sheet takes about 37% of the screen and leaves the town in view
	var want: int = clampi(int(vw * 0.37), LEFT_W, maxi(LEFT_W, avail))
	if phone:
		want = left_w
	if want != left_w:
		var big_change: bool = absi(want - left_w) > 60
		left_w = want
		left.offset_right = left.offset_left + left_w
		if big_change:
			refresh_tab()
	if steps_card != null:
		# the welcome and event cards sit in the same spot; the steps wait behind
		# them, and step aside when the panels leave no open map for them
		var sfs: Vector2 = free_span()
		steps_card.visible = not steps_hidden and not notice.visible and sfs.y - sfs.x >= 396.0 and not w().mode.has("life")
		steps_card.offset_left = sfs.x
		steps_card.offset_right = steps_card.offset_left + 380
	# cards that float over the map stay in the open map between the panels, so
	# nothing ever stacks on a panel, its tabs or its Close button
	var fs: Vector2 = free_span()
	var fw: float = fs.y - fs.x
	if notice != null:
		var nw: float = minf(540.0, fw - 16.0)
		notice.anchor_left = 0.0
		notice.anchor_right = 0.0
		notice.offset_left = fs.x + (fw - nw) * 0.5
		notice.offset_right = notice.offset_left + nw
	if feed_card != null:
		feed_card.offset_left = fs.x + 16.0
		feed_card.offset_right = feed_card.offset_left + minf(600.0, fw - 32.0)
		# the stopped-time card already shows the news; the lane waits behind it
		feed_card.visible = fw > 320.0 and feed_box.get_child_count() > 0 and not notice.visible and not (turbo_card != null and is_instance_valid(turbo_card))
	# when the panels leave no open map, messages get a lane of their own along
	# the bottom of the screen, so a toast never sits on a tab, card or button
	var lane: float = 0.0 if fw >= 380.0 or phone else TOAST_LANE
	for pnl in [left, rail, right, tool_bar]:
		if pnl != null:
			pnl.offset_bottom = -8.0 - lane - ((BOT_H + EDGE) if phone else 0.0)
	if bot_bar != null:
		bot_bar.offset_top = -EDGE - BOT_H - lane
		bot_bar.offset_bottom = -EDGE - lane
	if toast != null:
		var tw: float = minf(600.0, fw - 24.0)
		var tx: float = fs.x + (fw - tw) * 0.5
		if lane > 0.0:
			tw = root.size.x - 32.0
			tx = 16.0
		toast.anchor_left = 0.0
		toast.anchor_right = 0.0
		toast.anchor_top = 1.0
		toast.anchor_bottom = 1.0
		toast.offset_left = tx
		toast.offset_right = tx + tw
		toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
		toast.offset_bottom = (-20.0 - (feed_card.size.y if feed_card.visible else 0.0)) if lane == 0.0 else -6.0
		if phone:
			# above the bottom bar, across the open map
			toast.offset_bottom = -float(BOT_H + EDGE * 2) - 10.0 - (feed_card.size.y if feed_card.visible else 0.0)
		toast.offset_top = toast.offset_bottom


## Whether a screen point is over one of the panels, so the map leaves it alone.
func over_panel(p: Vector2) -> bool:
	for c in [left, rail, right, top_bar, tool_bar, notice, steps_card, bot_bar]:
		if c != null and (c as Control).is_visible_in_tree() and (c as Control).get_global_rect().has_point(p):
			return true
	return false


## The open stretch of map between the panels: [left edge, right edge].
func free_span() -> Vector2:
	var vw: float = root.size.x
	if phone:
		var pl: float = _left_edge()
		var pr: float = vw - ((TOOL_COL_W + 16.0) if tool_bar.visible else float(EDGE))
		return Vector2(pl, maxf(pl + 200.0, pr))
	var l: float = _left_edge()
	# the detail panel's real edge: on a small screen it can be wider than RIGHT_W
	var r: float = vw - TOOL_COL_W - 16.0 - ((RIGHT_W + 8.0) if right.visible else 0.0)
	if right.visible and right.size.x > 2.0:
		r = minf(r, right.get_global_rect().position.x - 8.0)
	return Vector2(l, maxf(l + 200.0, r))


func show_toast(text: String) -> void:
	toast.text = text
	_toast_t = 4.0
	toast.modulate.a = 1.0


func feed(events: Array) -> void:
	for e in events:
		if not bool(e["important"]):
			continue
		var r: RichTextLabel = _rtl("[color=#556274]%s[/color]  %s" % [LTCalendar.short(int(e["day"])), _linkify(str(e["text"]), e["refs"])])
		r.add_theme_font_size_override("normal_font_size", 14)
		r.mouse_filter = Control.MOUSE_FILTER_PASS
		r.set_meta("text", str(e["text"]))
		feed_box.add_child(r)
	while feed_box.get_child_count() > 4:
		var ch: Node = feed_box.get_child(0)
		feed_box.remove_child(ch)
		ch.queue_free()


func _linkify(text: String, refs: Array) -> String:
	var out: String = text
	for r in refs:
		var c: Dictionary = w().cit(int(r))
		if c.is_empty():
			continue
		var name: String = w().full_name(c)
		if out.contains(name) and not out.contains("sim:%d]" % int(r)):
			out = out.replace(name, sim_link(int(r)))
	return out


var turbo_card: PanelContainer


## Each time Turbo is turned on: skip the event notifications or not.
func _ask_turbo() -> void:
	if turbo_card != null and is_instance_valid(turbo_card):
		turbo_card.queue_free()
	if bool(w().mode.get("turbo_asked", false)):
		# asked once per town; the stop setting in the Menu changes it later
		main.set_speed(5)
		return
	refresh_top()
	turbo_card = PanelContainer.new()
	turbo_card.anchor_left = 0.5
	turbo_card.anchor_right = 0.5
	turbo_card.offset_left = -250
	turbo_card.offset_right = 250
	turbo_card.offset_top = TOP_H + 10
	root.add_child(turbo_card)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	turbo_card.add_child(vb)
	vb.add_child(_lbl("%s runs a month of town life in about two seconds." % _sl(5), 18, LTPal.ACCENT_TEXT))
	var living: bool = LTLife.is_on(w()) and not LTLife.is_mayor(w())
	vb.add_child(_lbl("Skip event notifications? With Yes, 15 days/s keeps going through openings, closings, storms and the news, and stops only for %s. Everything still goes in the news and the chronicle. You can change this later in the Menu." % ("your own life: decisions, trouble at home like rent or a lost job, and news about your family" if living else "decisions that need you: bids, petitions on your desk, variances, lot splits and a budget crisis"), 15))
	var hb: HBoxContainer = HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_END
	hb.add_theme_constant_override("separation", 10)
	hb.add_child(_big(_btn("Yes, skip them", func():
		w().mode["turbo_asked"] = true
		w().mode["stop_level"] = 0
		refresh_menu()
		turbo_card.queue_free()
		main.set_speed(5))))
	hb.add_child(_big(_btn("No, stop for events", func():
		w().mode["turbo_asked"] = true
		if main.stop_level() == 0:
			w().mode["stop_level"] = 1
		refresh_menu()
		turbo_card.queue_free()
		main.set_speed(5))))
	hb.add_child(_big(_btn("Cancel", func(): turbo_card.queue_free())))
	vb.add_child(hb)


func show_interrupt(events: Array) -> void:
	var linked: Array = []
	for e in events.slice(0, 6):
		linked.append("[color=#556274]%s[/color]  %s" % [LTCalendar.short(int(e["day"])), _linkify(str(e["text"]), e["refs"])])
	_pages = []
	_page_btn.visible = false
	_keep_btn.visible = true
	_ok_btn.text = "OK"
	notice_text.text = "[b]Time stopped because:[/b]\n" + "\n".join(linked)
	# each event shows once: the card has these, so the news lane lets them go
	var shown: Dictionary = {}
	for e in events:
		shown[str(e["text"])] = true
	for ch in feed_box.get_children():
		if shown.has(str(ch.get_meta("text", ""))):
			feed_box.remove_child(ch)
			ch.queue_free()
	notice.visible = true
	refresh_top()


## The new town card: how this town is played.
func show_setup(first: bool = false, on_cancel: Callable = Callable()) -> void:
	main.set_speed(0)
	var card: PanelContainer = PanelContainer.new()
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -300
	card.offset_right = 300
	card.offset_top = -270
	card.offset_bottom = 200
	root.add_child(card)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	vb.add_child(_h("Start a new town"))
	var start: OptionButton = OptionButton.new()
	start.add_item("Found a town: you, your savings, and empty prairie")
	start.add_item("Prairie Hollow: about 100 people already live here")
	vb.add_child(start)
	var runner: OptionButton = OptionButton.new()
	runner.add_item("You run the town")
	runner.add_item("Automated: a Sim runs the town, you watch (take over any time)")
	runner.add_item("Live as a Sim: a Sim mayor runs the town, you live one life in it")
	runner.tooltip_text = "The Sim mayor makes every decision from their own personality: government, roads, lots, contracts, taxes and laws. Each one goes in the town history with the reason."
	vb.add_child(runner)
	var rule: OptionButton = OptionButton.new()
	rule.add_item("Permanent mayor: the town is yours to run")
	rule.add_item("Elected mayor: win the vote and keep the people's trust")
	vb.add_child(rule)
	var lotto: OptionButton = OptionButton.new()
	lotto.add_item("Hard: $250,000 to start")
	lotto.add_item("Medium: $1,000,000 to start")
	lotto.add_item("Easy: $5,000,000 to start")
	lotto.selected = 1
	vb.add_child(lotto)
	start.item_selected.connect(func(i): lotto.visible = i == 0)
	var cal: CheckBox = CheckBox.new()
	cal.text = "Use the real calendar, starting today"
	cal.button_pressed = true
	vb.add_child(cal)
	var hb1: HBoxContainer = HBoxContainer.new()
	hb1.add_child(_lbl("Your name"))
	var pname: LineEdit = LineEdit.new()
	pname.text = "Sam Carter"
	pname.custom_minimum_size = Vector2(220, 0)
	hb1.add_child(pname)
	vb.add_child(hb1)
	var who: HBoxContainer = HBoxContainer.new()
	var pron: OptionButton = _opt(["they/them", "she/her", "he/him"], 0, func(_i): pass)
	who.add_child(pron)
	who.add_child(_lbl("Age"))
	var age: SpinBox = SpinBox.new()
	age.min_value = 18
	age.max_value = 99
	age.value = 38
	who.add_child(age)
	who.add_child(_lbl("From"))
	var home: LineEdit = LineEdit.new()
	home.text = "Riverton"
	home.custom_minimum_size = Vector2(130, 0)
	who.add_child(home)
	vb.add_child(who)
	var hbs: HBoxContainer = HBoxContainer.new()
	hbs.add_child(_lbl("Map seed"))
	var seed_edit: LineEdit = LineEdit.new()
	seed_edit.placeholder_text = "blank for a new random map"
	seed_edit.custom_minimum_size = Vector2(260, 0)
	seed_edit.tooltip_text = "Every map has a number. Type one you liked to play the same land again."
	hbs.add_child(seed_edit)
	vb.add_child(hbs)
	var hbm: HBoxContainer = HBoxContainer.new()
	hbm.add_child(_lbl("Mayor seed"))
	var mseed: LineEdit = LineEdit.new()
	mseed.placeholder_text = "blank for a new random Sim mayor"
	mseed.custom_minimum_size = Vector2(260, 0)
	mseed.tooltip_text = "Every Sim mayor has a number. Type one you liked to get the same person again."
	hbm.add_child(mseed)
	vb.add_child(hbm)
	hbm.visible = false
	var you_rows: Array = [rule, hb1, who]
	runner.item_selected.connect(func(i):
		hbm.visible = i >= 1
		for c in you_rows:
			c.visible = i == 0
		if i == 1:
			start.selected = 0
			lotto.visible = true
		if i == 2:
			# a life needs a town with people in it
			start.selected = 1
			lotto.visible = false
		start.disabled = i >= 1)
	var hb2: HBoxContainer = HBoxContainer.new()
	hb2.add_child(_lbl("Town name"))
	var tname: LineEdit = LineEdit.new()
	tname.text = "New Hope"
	tname.custom_minimum_size = Vector2(220, 0)
	hb2.add_child(tname)
	vb.add_child(hb2)
	vb.add_child(_lbl("Time stops whenever the game is closed. Press Today any time to fast forward to your own date and clock, then run live.", 13, LTPal.SUB))
	var hb3: HBoxContainer = HBoxContainer.new()
	hb3.alignment = BoxContainer.ALIGNMENT_END
	hb3.add_child(_btn("Keep this town" if first else "Cancel", func():
		card.queue_free()
		if on_cancel.is_valid():
			on_cancel.call()
		elif first:
			_welcome()))
	hb3.add_child(_btn("Start", func():
		var mode: Dictionary = {
			"start": "founder" if start.selected == 0 else "classic",
			"elections": rule.selected == 1,
			"lottery": [LTMoney.dollars(250000.0), LTMoney.dollars(1000000.0), LTMoney.dollars(5000000.0)][lotto.selected],
			"real_calendar": cal.button_pressed,
			"player_name": pname.text.strip_edges() if pname.text.strip_edges() != "" else "Sam Carter",
			"map_seed": int(seed_edit.text.strip_edges()) if seed_edit.text.strip_edges().is_valid_int() else 0,
			"player_pronouns": ["they", "she", "he"][pron.selected],
			"player_age": int(age.value),
			"player_hometown": home.text.strip_edges(),
			"town_name": tname.text.strip_edges() if tname.text.strip_edges() != "" else "New Hope",
		}
		if runner.selected >= 1:
			mode["autonomous"] = true
			mode["start"] = "founder" if runner.selected == 1 else "classic"
			mode["mayor_seed"] = int(mseed.text.strip_edges()) if mseed.text.strip_edges().is_valid_int() else randi() % 999999 + 1
		if runner.selected == 2:
			mode["life"] = {"cid": -1, "cards": [], "lives": []}
		card.queue_free()
		if runner.selected == 2:
			# a life starts in a town that has already been going a few years
			main.start_life_town(mode)
			return
		main.new_town(randi() % 1000000, mode)))
	vb.add_child(hb3)


func _welcome() -> void:
	if w().mode.has("life"):
		if LTLife.cid(w()) < 0:
			show_life_pick()
		else:
			_show_pages(["[b]Welcome back to %s.[/b]\nYou are %s. My Life, under Me on the left rail, has your work, money, home, people and goals." % [w().city["name"], w().full_name(LTLife.me(w()))]])
		return
	if LTMayorAI.is_on(w()):
		var pl: Dictionary = w().player
		_show_pages([
			"[b]Welcome to %s, population 1.[/b]\n%s, %d, from %s, bought a stretch of prairie on the highway with %s to build a town. %s is %s." % [w().city["name"], pl["name"], int(pl["age"]), pl["hometown"], _money(int(w().mode["lottery"])), w().player_pronoun("subject").capitalize(), LTMayorAI.describe(pl)],
			"[b]You are watching.[/b]\nThe Sim mayor decides everything: how the town is governed, where the roads and lots go, which contractors win, the taxes and the laws. Every decision goes in the town history with the reason.",
			"[b]Take over any time[/b] from the [b]Menu[/b], and hand it back the same way. The Mayor tab shows the mayor seed if you want this person again.\nPress [b]%s[/b] or a faster speed key at the top to start." % _sl(3)])
		return
	if str(w().mode.get("start", "classic")) == "founder":
		_show_pages([
			"[b]Welcome to %s, population 1.[/b]\n%s bought a stretch of prairie on the highway with %s to build a town. For now you live in a camper." % [w().city["name"], w().player["name"], _money(int(w().mode["lottery"]))],
			"[b]1. Roads.[/b] Use [b]Draw road[/b] on the right to lay out streets off the highway. Each one is a draft contract: set the terms, press [b]Go live[/b], and contractors bid to build it.",
			"[b]2. Lots.[/b] [b]Plot lots[/b] beside your roads and pick a zone. Settlers come, buy residential lots and build their own homes. Draft the mayor's house on the Projects tab and send it live.",
			"[b]3. A town.[/b] At %d residents the town incorporates and city taxes begin%s. You cannot build businesses or hire anyone: settlers decide that, and every big decision is written in their history with the reason." % [LTFounder.INCORPORATE_AT, ", followed by your first election" if bool(w().mode.get("elections", false)) else ""],
			"[b]Start time[/b] with [b]%s[/b] at the top, [b]%s[/b] for real time, or [b]Today[/b] to match your own date and clock. Help is in the [b]Menu[/b] at the top right." % [_sl(3), _sl(1)]])
		return
	_show_pages([
		"[b]Welcome, Mayor of %s.[/b]\n%d people live here. Most drive to the next town to work and shop. There is no grocery, no school, no clinic." % [w().city["name"], w().residents()],
		"[b]Your job.[/b] You cannot build a store or a school yourself. Zone land, set laws, answer petitions and the town's asks, and put public projects out to bid. The people decide the rest, and every big decision is written in their history with the reason.%s" % ("\nThis town holds elections. Keep the people's trust to stay mayor." if bool(w().mode.get("elections", false)) else ""),
		"[b]Start time[/b] with [b]%s[/b] at the top, [b]%s[/b] for real time, or [b]%s[/b] to see a single day up close. Help is in the [b]Menu[/b] at the top right." % [_sl(3), _sl(1), _sl(2)]])


## The welcome comes as short cards, one idea each, with Next between them.
var _pages: Array = []
var _page_i: int = 0
var _page_btn: Button
var _keep_btn: Button
var _ok_btn: Button


func _show_pages(pages: Array) -> void:
	_pages = pages
	_show_page(0)


func _show_page(i: int) -> void:
	_page_i = clampi(i, 0, maxi(0, _pages.size() - 1))
	var more: bool = _page_i < _pages.size() - 1
	notice_text.text = str(_pages[_page_i]) + ("\n[color=#6b7a90]%d of %d[/color]" % [_page_i + 1, _pages.size()] if _pages.size() > 1 else "")
	_page_btn.visible = more
	_keep_btn.visible = false
	_ok_btn.text = "Skip" if more else "OK"
	notice.visible = true


# ================================================================ refresh

func on_new_world() -> void:
	inspect_kind = ""
	_lp = {}
	right.visible = false
	# a town opens on its map with the welcome card; the Dashboard waits to be asked for
	_collapsed = true
	left.visible = false
	refresh_menu()
	_welcome()
	_clear(feed_box)
	refresh_all()


func refresh_all() -> void:
	_life_cards()
	var living: bool = w().mode.has("life")
	if tab_btns.size() > 0:
		(tab_btns[0] as Button).text = "My Life" if living else "Mayor"
	# the mayor's map tools are not yours in a life
	var tools_off: bool = living and not LTLife.is_mayor(w())
	for k in ["road", "plot", "unplot"]:
		if tool_btns.has(k):
			(tool_btns[k] as Button).visible = not tools_off
	if road_opt != null:
		road_opt.visible = not tools_off and road_opt.visible
	refresh_undo()
	refresh_steps()
	refresh_top()
	if _panel_busy():
		# someone is scrolling or reading: refresh once they let go
		_refresh_pending = true
		return
	refresh_tab()
	if right.visible and inspect_kind != "":
		inspect(inspect_kind, inspect_id, false)


func refresh_clock() -> void:
	var h: int = int(main.hour)
	var mf: float = (main.hour - float(h)) * 60.0
	var m: int = int(mf)
	if main.speed == 1:
		lbl_date.text = "%s  %02d:%02d:%02d" % [LTCalendar.text(w().day), h, m, int((mf - float(m)) * 60.0)]
	else:
		lbl_date.text = "%s  %02d:%02d" % [LTCalendar.text(w().day), h, m]


func refresh_top() -> void:
	var ww: LTWorld = w()
	lbl_town.text = str(ww.city["name"])
	if main.is_hourly():
		refresh_clock()
	else:
		lbl_date.text = LTCalendar.text(ww.day)
	var pop: int = ww.residents()
	var appr: String = "%d%% approval" % int(LTCivic.approval(ww)) if ww.alive_count() > 0 else "no one to ask yet"
	chip_people.text = "%d %s" % [pop, "resident" if pop == 1 else "people"]
	chip_cash.text = _money(ww.ledger.bal("city"))
	chip_cash.tooltip_text = "The city's cash"
	chip_appr.text = appr
	if phone:
		chip_people.text = str(pop)
		chip_appr.text = "%d%%" % int(LTCivic.approval(ww)) if ww.alive_count() > 0 else "-"
	# the same count as Businesses open on the Business page
	var shops: int = ww.open_businesses().size()
	lbl_stats.text = "%s, %s · %d %s" % [LTCalendar.season(ww.day), str(ww.weather).to_lower(), shops, "business" if shops == 1 else "businesses"]
	lbl_stats.tooltip_text = "Season and weather, and Sim run businesses open"
	_fit_speed_keys()


## On a narrow screen (a tablet at large buttons) only the running speed keeps
## its words; the others show their icon, so the bar never runs off the edge.
func _fit_speed_keys() -> void:
	if speed_one != null:
		var shown: int = main.speed if main.speed > 0 else clampi(_resume_speed, 1, main.SPEEDS.size() - 1)
		speed_one.text = "%s ▾" % _speed_label(main.SPEEDS[shown])
		speed_one.button_pressed = main.speed > 0
	var narrow: bool = root.size.x < 1320.0
	for i in speed_btns.size():
		var b: Button = speed_btns[i]
		b.button_pressed = i == main.speed
		b.text = str(b.get_meta("label", "")) if (not narrow or i == main.speed) and i > 0 else ""
		b.custom_minimum_size.x = 56.0 if b.text == "" else 0.0


func refresh_tab() -> void:
	if tabs == null:
		return
	var t: String = TABS[tabs.current_tab]
	var sc: ScrollContainer = tab_boxes[t].get_parent()
	var keep: int = sc.scroll_vertical
	match t:
		"Mayor":
			if w().mode.has("life"):
				_tab_life()
			else:
				_tab_mayor()
		"Budget":
			_tab_budget()
		"Laws":
			_tab_laws()
		"Requests":
			_tab_requests()
		"Projects":
			_tab_projects()
		"People":
			_tab_people(false)
		"Business":
			_tab_business()
		"City":
			_tab_city()
		"News":
			_tab_chronicle()
		"Help":
			_tab_help()
	_scroll_friendly(tab_boxes[TABS[tabs.current_tab]])
	sc.set_deferred("scroll_vertical", keep)


# ================================================================ Mayor desk


## A card: a rounded panel with a title, holding whatever is added to the box it returns.
func _card(parent: Control, title: String, sub: String = "") -> VBoxContainer:
	var pc: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = LTPal.box(LTPal.CARD, 12, LTPal.CARD_LINE, 14)
	# a card sits a little raised off the panel, like the keys
	sb.border_width_bottom = 3
	pc.add_theme_stylebox_override("panel", sb)
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(pc)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	pc.add_child(vb)
	if title != "":
		vb.add_child(LTPal.heading(_lbl(title, 17, LTPal.TEXT), 17))
	if sub != "":
		vb.add_child(_lbl(sub, 14, LTPal.SUB))
	return vb


func _cols(parent: Control, n: int) -> GridContainer:
	var g: GridContainer = GridContainer.new()
	g.columns = n
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	parent.add_child(g)
	return g


func _hist_col(key: String) -> Array:
	var out: Array = []
	# residents count the mayor too, as the top bar does, so the numbers always match
	var extra: int = 1 if key == "population" and not w().player.is_empty() else 0
	for h in w().stats_history:
		out.append(h.get(key, 0) + extra if extra > 0 else h.get(key, 0))
	out.append(w().snapshot().get(key, 0) + extra if extra > 0 else w().snapshot().get(key, 0))
	return out



## Town government: the form, the mayor's terms, the board and its votes, the
## appointed officials, and the charter.
func _gov_card(parent: Control, ww: LTWorld) -> void:
	var gv: Dictionary = LTGov.g(ww)
	var mine: bool = not LTMayorAI.is_on(ww) and not bool(ww.city.get("player_out", false))
	var form: String = "Rule by decree since %s" % LTCalendar.short(int(gv["decree_day"])) if LTGov.by_decree(ww) else ("Elected mayor and town board" if bool(ww.city.get("elections", false)) else "Appointed for life: no elections")
	var gc: VBoxContainer = _card(parent, "Town government", form)
	if not bool(ww.city.get("incorporated", true)):
		gc.add_child(_lbl("The county governs the settlement until it incorporates at %d residents." % LTFounder.INCORPORATE_AT, 13, LTPal.SUB))
		return
	var lim: int = int(gv["term_limit"])
	gc.add_child(_rtl("[b]Mayor %s[/b]   [color=#556274]%s[/color]" % [ww.player["name"], ("serves for life, no elections" if not bool(ww.city.get("elections", false)) else ("term %d, charter allows %d in a row%s" % [maxi(1, int(gv["mayor_terms"]) + (0 if bool(ww.city.get("held_election", false)) else 1)), lim, "" if LTGov.can_run(ww) else ": cannot run again"]) if lim > 0 else "no term limits")]))
	# the board
	if not gv["board"].is_empty():
		var names: Array = []
		for st in gv["board"]:
			names.append("%s [color=#556274](to %s)[/color]" % [sim_link(int(st["cid"])), LTCalendar.short(int(st["ends"]))])
		gc.add_child(_rtl("[b]Town board[/b]  " + ", ".join(names)))
		if int(gv["board_next"]) >= 0:
			gc.add_child(_lbl("Next board election %s. It votes on laws, bonds, city loans and the mayor's appointments." % LTCalendar.short(int(gv["board_next"])), 13, LTPal.SUB))
		var vt: String = ""
		for i in range(gv["votes"].size() - 1, maxi(-1, gv["votes"].size() - 6), -1):
			var v: Dictionary = gv["votes"][i]
			vt += "%s %s  %d to %d  [color=#556274]%s[/color]\n" % ["[color=#1b7a45]passed[/color]" if bool(v["passed"]) else "[color=#c62828]failed[/color]", str(v["what"]), int(v["yes"]), int(v["no"]), LTCalendar.short(int(v["day"]))]
		if vt != "":
			gc.add_child(_rtl(vt.strip_edges()))
	elif bool(ww.city.get("elections", false)):
		gc.add_child(_lbl("A town board of %d is elected once %d people live here (now %d)%s." % [LTGov.board_size(ww), LTGov.BOARD_AT, ww.residents(), ", election %s" % LTCalendar.short(int(gv["board_next"])) if int(gv["board_next"]) >= 0 else ""], 13, LTPal.SUB))
	# officials
	gc.add_child(_lbl("Appointed officials", 14, LTPal.TEXT))
	for role in LTGov.ROLES:
		var cfg: Dictionary = LTGov.ROLES[role]
		var cid: int = int(gv["officials"].get(role, -1))
		if cid >= 0:
			gc.add_child(_rtl("%s: %s  [color=#556274]%d%% qualified, %s[/color]" % [cfg["label"], sim_link(cid), int(LTGov.quality(ww.cit(cid), role) * 100.0), cfg["does"]]))
		else:
			gc.add_child(_rtl("%s: [color=#94600a]vacant[/color]  [color=#556274]%s[/color]" % [cfg["label"], cfg["does"]]))
			if mine:
				var hb: HBoxContainer = HBoxContainer.new()
				gc.add_child(hb)
				for c in LTGov.nominees(ww, role):
					var cc: int = int(c["id"])
					var rr: String = role
					hb.add_child(_btn("%s %d%%" % [ww.full_name(c), int(LTGov.quality(c, role) * 100.0)], func():
						show_toast(str(main.act({"kind": "appoint", "role": rr, "citizen_id": cc})["message"]))
						_tab_mayor(), "Nominate for %s%s." % [str(cfg["label"]).to_lower(), "; the board votes to confirm" if LTGov.board_seated(ww) else ""]))
	# the charter
	if not gv["referendum"].is_empty():
		gc.add_child(_rtl("[b]On the ballot %s:[/b] %s" % [LTCalendar.short(int(gv["referendum"]["day"])), gv["referendum"]["question"]]))
	if mine and bool(ww.city.get("elections", false)) and gv["referendum"].is_empty():
		gc.add_child(_btn("Ask voters to drop term limits" if lim > 0 else "Ask voters to restore term limits", func():
			show_toast(str(main.act({"kind": "charter", "change": "no_term_limits" if lim > 0 else "term_limits"})["message"]))
			_tab_mayor(), "A charter amendment: a special election in 60 days decides."))
	if mine and bool(ww.city.get("elections", false)) and bool(ww.city.get("held_election", false)):
		gc.add_child(_btn("Cancel elections and rule by decree", func():
			show_toast(str(main.act({"kind": "decree", "why": "the mayor wanted a free hand"})["message"]))
			_tab_mayor(), "No more elections or board. Trust falls hard, people protest, and the state courts can order elections back."))


## The railroad: who owns it, how busy it is, and the city's steps to a public
## loading track, done the real way.
func _rail_card(parent: Control, ww: LTWorld) -> void:
	if LTTerrain.t(ww).is_empty():
		return
	var rr: Dictionary = LTRail.r(ww)
	var mine: bool = not LTMayorAI.is_on(ww) and not bool(ww.city.get("player_out", false))
	if not LTTerrain.has(ww, "rail"):
		var nc: VBoxContainer = _card(parent, "Railroad", "None on this map")
		var nl: Dictionary = rr["new_line"]
		var stt: String = str(nl.get("status", ""))
		nc.add_child(_rtl("No railroad reaches %s. Everything ships by truck, which costs about three times as much per ton. A railroad builds a branch line on its own at about %d cars a year of freight, and asks the town to pay part at about %d. The town's shippers would load about %d.\n%s" % [ww.city["name"], int(LTRail.CARS_RAILROAD_PAYS), int(LTRail.CARS_SHARED), int(LTRail.expected_cars(ww)),
			{"asked": "Waiting for the railroad's answer, due %s." % LTCalendar.short(int(nl.get("due", 0))), "share": "[b]The railroad will build if the town pays %s.[/b]" % _money(int(nl.get("share", 0))), "building": "[b]The railroad is building the line.[/b] Trains by %s." % LTCalendar.short(int(nl.get("done", 0))), "declined": "The railroad said no. Ask again in a year if the town ships more."}.get(stt, "")]))
		if mine and bool(ww.city.get("incorporated", true)):
			if stt == "share":
				nc.add_child(_btn("Pay the town's share", func():
					show_toast(str(main.act({"kind": "rail_share"})["message"]))
					_tab_mayor(), "The town board votes on it first."))
			elif stt == "" or stt == "declined":
				nc.add_child(_btn("Ask a railroad to build a branch line", func():
					show_toast(str(main.act({"kind": "rail_new_line"})["message"]))
					_tab_mayor(), "The railroad answers in about four months."))
		return
	var rc: VBoxContainer = _card(parent, "Railroad", "Owned by %s%s" % [rr["owner"], ", run by the %s" % LTRail.SHORT_LINE if str(rr["owner"]) != LTRail.RAILROAD else ""])
	if not LTRail.has_line(ww):
		rc.add_child(_lbl("The rails came up. Everything ships by truck.", 13, LTPal.SUB))
		return
	var pax: String
	if LTRail.passenger_service(ww):
		pax = "[b]Passenger trains stop here twice a day[/b] (%d riders today)." % int(ww.city.get("riders_today", 0))
	elif bool(rr["pax_ok"]):
		pax = "The %s agreed to stop here: build a station beside the track (Projects)." % LTRail.PAX_SERVICE
	else:
		pax = "Passenger trains pass through without stopping. They would expect about %d riders a year here and want about %d; %s" % [LTRail.expected_riders(ww), LTRail.RIDERS_NEEDED, {"asked": "the city's request is in.", "declined": "they said no for now."}.get(str(rr["pax"].get("status", "")), "the city can ask for a stop.")]
	rc.add_child(_rtl(pax))
	if mine and bool(ww.city.get("incorporated", true)) and not bool(rr["pax_ok"]) and str(rr["pax"].get("status", "")) != "asked":
		rc.add_child(_btn("Ask the passenger trains to stop here", func():
			show_toast(str(main.act({"kind": "rail_stop"})["message"]))
			_tab_mayor(), "They answer in about 90 days, on expected riders: townspeople and visitors."))
	rc.add_child(_rtl("%s.\n[color=#556274]Cars last year:[/color] %d   [color=#556274]Town shippers would load:[/color] about %d a year" % ["A light branch line" if bool(rr["branch"]) else "A busy main line", int(rr["cars_last"]) if int(rr["cars_last"]) > 0 else int(rr["base_cars"]), int(LTRail.expected_cars(ww))]))
	if int(rr["abandon_day"]) >= 0:
		rc.add_child(_rtl("[color=#c62828][b]The railroad has filed to abandon this line.[/b][/color] The rails come up %s unless the state buys it." % LTCalendar.short(int(rr["abandon_day"]))))
		if mine and rr["state_request"].is_empty():
			rc.add_child(_btn("Ask the state to buy the line", func():
				show_toast(str(main.act({"kind": "rail_state"})["message"]))
				_tab_mayor(), "The state rail board decides in about 90 days, on traffic and jobs."))
	rc.add_child(_rtl("[b]Public loading track:[/b] %s" % LTRail.next_step(ww)))
	var steps: Array = [
		["The town incorporates", bool(ww.city.get("incorporated", true))],
		["The railroad signs an industry track agreement (it wants about %d cars a year)" % int(LTRail.CARS_FOR_AGREEMENT), str(rr["agreement"]) == "signed"],
		["State rail aid, up to half (optional)", int(rr["grant_amt"]) > 0],
		["The town board approves the money, and builders bid (Projects)", LTRail.has_depot(ww)],
	]
	var st: String = ""
	for s2 in steps:
		st += "%s %s\n" % ["[color=#1b7a45]●[/color]" if bool(s2[1]) else "[color=#aab6c6]○[/color]", s2[0]]
	rc.add_child(_rtl(st.strip_edges()))
	if mine and LTRail.has_line(ww) and not LTRail.has_depot(ww):
		if str(rr["agreement"]) != "signed" and rr["request"].is_empty() and bool(ww.city.get("incorporated", true)):
			rc.add_child(_btn("Ask the railroad for an agreement", func():
				show_toast(str(main.act({"kind": "rail_request"})["message"]))
				_tab_mayor(), "The railroad answers in about 45 days, based on the cars the town's shippers would load."))
		elif str(rr["agreement"]) == "signed" and int(rr["grant_amt"]) == 0 and (rr["grant"].is_empty() or str(rr["grant"].get("status", "")) != "pending"):
			rc.add_child(_btn("Apply for state rail aid", func():
				show_toast(str(main.act({"kind": "rail_grant"})["message"]))
				_tab_mayor(), "The state decides in about 90 days and can pay up to half."))

func _tab_mayor() -> void:
	var box: VBoxContainer = tab_boxes["Mayor"]
	_clear(box)
	var ww: LTWorld = w()
	var wide: bool = left_w >= 900
	var pl: Dictionary = ww.player
	box.add_child(_h("Mayor's office"))
	_plan_cards(box, ww)
	var num: Callable = func(v): return str(int(round(float(v))))
	var tiles: GridContainer = _cols(box, 4 if wide else 2)
	var t1: Control = DashScript.new()
	tiles.add_child(t1)
	# nobody can poll a town of a handful of people
	var poll: Callable = func(v): return "too few" if ww.residents() < 5 else str(int(round(float(v))))
	t1.as_kpi("Approval", _hist_col("approval"), poll, true, DashScript.SERIES[0])
	var t2: Control = DashScript.new()
	tiles.add_child(t2)
	t2.as_kpi("Happiness", _hist_col("happiness"), poll, true, DashScript.SERIES[2])
	var t3: Control = DashScript.new()
	tiles.add_child(t3)
	t3.as_kpi("Residents", _hist_col("population"), num, true, DashScript.SERIES[0])
	var got: Dictionary = ww.city.get("milestones", {}) if ww.city.get("milestones", {}) is Dictionary else {}
	var ms: Array = []
	for m in LTFounder.MILESTONES:
		if str(ww.mode.get("start", "")) != "founder" and ["first_settler", "incorporated"].has(m[0]):
			continue
		ms.append(m)
	var done_n: int = 0
	for m in ms:
		if got.has(m[0]):
			done_n += 1
	var t4: Control = DashScript.new()
	tiles.add_child(t4)
	t4.as_kpi("Milestones reached", [done_n], func(v): return "%d of %d" % [int(v), ms.size()], true, DashScript.SERIES[2])
	var row: GridContainer = _cols(box, 2 if wide else 1)
	# you
	var you: VBoxContainer = _card(row, "You")
	var where: String = "the mayor's house" if int(pl.get("home_lot", -1)) >= 0 else "a camper by the highway"
	you.add_child(_rtl("[b]%s[/b] (%s), %d, from %s.\nMayor of %s, living in %s." % [pl["name"], {"they": "they/them", "he": "he/him", "she": "she/her"}.get(str(pl.get("pronouns", "they")), "they/them"), ww.player_age(), pl.get("hometown", "somewhere"), ww.city["name"], where]))
	you.add_child(_rtl("[color=#556274]Game:[/color] %s, %s.%s" % ["founded from nothing" if str(ww.mode.get("start", "")) == "founder" else "Prairie Hollow", "elected mayor" if bool(ww.city.get("elections", false)) else "permanent mayor", "" if bool(ww.city.get("incorporated", true)) else " Not incorporated yet: %d of %d residents. The county taxes and serves the settlement until then." % [ww.residents(), LTFounder.INCORPORATE_AT]]))
	you.add_child(_btn("Edit your profile", func(): show_profile(), "Your name, pronouns, age, hometown, color, and the town's name."))
	if bool(ww.mode.get("autonomous", false)):
		you.add_child(_rtl("[color=#94600a]Sim mayor[/color] [b]%s[/b], %d, from %s: %s. [color=#556274]Mayor seed[/color] [b]%d[/b]. %s" % [pl["name"], int(pl.get("age", 40)), pl.get("hometown", ""), LTMayorAI.describe(pl), int(pl.get("mayor_seed", 0)), "[color=#c2410c]You have taken over. Hand it back from the Menu.[/color]" if bool(pl.get("player_took_over", false)) else "Every decision is in the town history. Take over from the Menu."]))
	# elections
	var el: VBoxContainer = _card(row, "Elections")
	if bool(ww.city.get("elections", false)) and not bool(ww.city.get("incorporated", true)):
		el.add_child(_lbl("The first election comes once the town incorporates at %d residents. Until then you lead the settlement as its founder." % LTFounder.INCORPORATE_AT, 14))
	elif bool(ww.city.get("elections", false)):
		var left_days: int = int(ww.city["next_election_day"]) - ww.day
		el.add_child(_lbl("Next election %s, in %d days." % [LTCalendar.short(int(ww.city["next_election_day"])), maxi(0, left_days)], 15))
		var ch: Dictionary = ww.cit(int(ww.city.get("challenger", -1)))
		if not ch.is_empty() and ww.is_present(ch):
			el.add_child(_rtl("Running against you: %s, promising %s." % [sim_link(int(ch["id"])), ww.city["platform"]]))
		else:
			el.add_child(_lbl("No challenger yet. One steps up when people have real grievances.", 13, LTPal.SUB))
		el.add_child(_lbl("Approval above 50 usually wins. It moves with happiness, trust in the city and how petitions are answered.", 13, LTPal.SUB))
	else:
		el.add_child(_lbl("You are mayor for as long as you like. Elections can be turned on when starting a new town.", 13, LTPal.SUB))
	if bool(ww.city.get("player_out", false)) or not bool(ww.city.get("mayor_in_office", true)):
		el.add_child(_rtl("[color=#c62828][b]You are out of office.[/b] %s is mayor now and runs the town. You can keep watching, or start a new town.[/color]" % ww.player["name"]))
	_gov_card(row, ww)
	_rail_card(row, ww)
	# milestones
	var mc: VBoxContainer = _card(box, "Milestones", "%d of %d reached" % [done_n, ms.size()])
	var mg: GridContainer = _cols(mc, 2 if wide else 1)
	for m in ms:
		var ok: bool = got.has(m[0])
		mg.add_child(_rtl("%s %s%s" % ["[color=#1b7a45]●[/color]" if ok else "[color=#aab6c6]○[/color]", m[1], "  [color=#556274]%s[/color]" % LTCalendar.short(int(got[m[0]])) if ok else ""]))
	# the land
	var tt: Dictionary = LTTerrain.t(ww)
	if not tt.is_empty():
		var lakes: Array = tt["lakes"].map(func(lk): return str(lk["name"]))
		var land: VBoxContainer = _card(box, "The land", LTTerrain.kind_name(ww))
		var feats: Array = []
		if LTTerrain.has(ww, "forest"):
			feats.append(str(tt["forest_name"]))
		if LTTerrain.has(ww, "mountain"):
			feats.append(str(tt["park_name"]))
		feats.append_array(lakes)
		var missing: Array = []
		for k in [["forest", "no forest"], ["mountain", "no mountain"], ["lake", "no lake"], ["rail", "no railroad"]]:
			if not LTTerrain.has(ww, k[0]):
				missing.append(k[1])
		land.add_child(_rtl("%s.%s\n[color=#556274]Map seed[/color] [b]%d[/b]: type it in New town to play this map again." % [LTHomes._join(feats) if not feats.is_empty() else "Open prairie in every direction", (" This map has %s, so it plays harder." % LTHomes._join(missing)) if not missing.is_empty() else "", int(tt["seed"])]))
		var named: Array = []
		for m in LTTerrain.landmarks(ww):
			if ["farmstead", "elevator", "church", "schoolhouse"].has(str(m["kind"])):
				named.append(str(m["name"]))
		var rail: String = "[color=#556274]Railroad:[/color] %s" % ("the old grade is a trail now; the rails came up." if not LTRail.has_line(ww) else "%s line. %s " % [LTRail.operator(ww), LTRail.next_step(ww)])
		var spurs: Array = []
		for b in ww.businesses:
			if bool(b.get("rail_spur", false)) and str(b["status"]) == "open":
				spurs.append(str(b["name"]))
		if LTRail.has_line(ww):
			rail += ("Spurs: %s." % ", ".join(spurs)) if not spurs.is_empty() else "No business has its own spur yet."
		land.add_child(_rtl(rail))
		if not named.is_empty():
			land.add_child(_rtl("[color=#556274]Here before the town:[/color] %s, the railroad and the power line along the highway, windmills, lake cabins and a fire lookout on the mountain." % ", ".join(named)))


# ================================================================ Budget

const TAX_LAWS: Array = [["property_tax", "property_tax"], ["sales_tax", "sales_tax"], ["income_tax", "income_tax"], ["business_tax", "business_tax"], ["transfer_tax", "transfer_tax"]]


## The town's asks and the goals ahead, at the top of the mayor's office.
func _plan_cards(box: VBoxContainer, ww: LTWorld) -> void:
	var asks: Array = LTPlan.open_asks(ww)
	var ab: VBoxContainer = _card(box, "The town asks", "What is holding the town back now, and what is behind it. Answer the usual way here, or do it yourself on the map.")
	if asks.is_empty():
		ab.add_child(_lbl("Nothing pressing. The town will ask when growth stalls or a need builds up.", 14, LTPal.SUB))
	for a in asks:
		var id: String = str(a["id"])
		ab.add_child(_lbl(str(a["title"]), 16, LTPal.TEXT))
		ab.add_child(_rtl(str(a["why"])))
		var row: HBoxContainer = HBoxContainer.new()
		var answered: bool = int(a.get("answered_day", -1)) >= 0
		var b: Button = _btn(str(a["label"]), func():
			var r: Dictionary = main.act({"kind": "plan_ask", "ask": id})
			show_toast(str(r.get("message", "")))
			refresh_tab(), "Sends it out the usual way. Bids, votes and builders take their time.")
		row.add_child(b)
		if answered:
			row.add_child(_lbl("  Under way since %s." % LTCalendar.short(int(a["answered_day"])), 13, LTPal.SUB))
		elif a.has("deferred_day"):
			row.add_child(_lbl("  Promised for next year; people wait until %s." % LTCalendar.short(int(a["deferred_day"]) + LTPlan.PROMISE_DAYS), 13, LTPal.SUB))
		else:
			row.add_child(_btn("Next year", func():
				var r2: Dictionary = main.act({"kind": "defer_ask", "ask": id})
				show_toast(str(r2.get("message", "")))
				refresh_tab(), "Say at the next meeting that it goes in next year's plan. People give you a year; a broken promise costs more than silence."))
		ab.add_child(row)
	var gb: VBoxContainer = _card(box, "Goals ahead", "Each one brings something real when the town reaches it.")
	for g in LTPlan.GOALS:
		var id2: String = str(g["id"])
		var pr: Array = LTPlan.goal_progress(ww, id2)
		var met: bool = LTPlan.goal_met(ww, id2)
		var line: String = "[b]%s[/b]  %s" % [g["label"], ("reached " + LTCalendar.short(int(ww.city["goals_met"][id2]))) if met else ("%d of %d" % [int(pr[0]), int(pr[1])] if int(pr[1]) > 1 else "not yet")]
		gb.add_child(_rtl(line + "\n[color=#556274]%s[/color]" % g["reward"]))
		if not met and int(pr[1]) > 1:
			var bar: ProgressBar = ProgressBar.new()
			bar.max_value = float(pr[1])
			bar.value = float(pr[0])
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(0, 8)
			gb.add_child(bar)


## The year's budget: each line is a law the board votes on with the budget.
func _budget_card(box: VBoxContainer, ww: LTWorld) -> void:
	if not bool(ww.city.get("incorporated", false)):
		return
	var bp: Dictionary = LTPlan.budget(ww)
	var open: bool = str(bp.get("status", "")) == "open"
	var title: String = "Year %d budget" % int(bp.get("year", LTCalendar.year(ww.day)))
	var sub: String = "Proposed in January; the board votes on it." if open else ("Adopted %s." % LTCalendar.short(int(bp["adopted_day"])) if str(bp.get("status", "")) == "adopted" else "The next budget is due in January.")
	var cb: VBoxContainer = _card(box, title, sub)
	if bp.has("hearing"):
		cb.add_child(_rtl("[color=#556274]At the hearing, residents said:[/color] %s." % "; ".join(bp["hearing"])))
	var spend: Dictionary = {}
	var bm: Array = ww.city["budget_months"]
	for i in range(maxi(0, bm.size() - 12), bm.size()):
		for k in bm[i]["spend"]:
			spend[k] = int(spend.get(k, 0)) + int(bm[i]["spend"][k])
	var cat: Dictionary = {"road_funding": "road patching", "police_funding": "police (county sheriff contract)", "fire_funding": "fire protection", "parks_funding": "park upkeep"}
	for ln in LTPlan.BUDGET_LINES:
		var key: String = str(ln[0])
		var cfg: Dictionary = LTCivic.LAWS[key]
		var v: float = float(ww.city["laws"].get(key, LTCivic.DEFAULT_LAWS[key]))
		var row: HBoxContainer = HBoxContainer.new()
		var shown: String = ("%.2f%%" % (v * 100.0)) if bool(cfg.get("pct", false)) else ("%.2fx" % v)
		var last: String = (", %s last 12 months" % _money(int(spend.get(cat.get(key, ""), 0)))) if cat.has(key) else ""
		var l: Label = _lbl("%s: %s%s" % [ln[1], shown, last], 14)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.tooltip_text = str(ln[2])
		row.add_child(l)
		for dir in [-1, 1]:
			var nv: float = clampf(v + float(dir) * float(cfg["step"]), float(cfg["min"]), float(cfg["max"]))
			var bb: Button = _btn("−" if dir < 0 else "+", func():
				var r: Dictionary = main.act({"kind": "set_law", "law": key, "value": nv})
				show_toast(str(r.get("message", "")))
				refresh_tab(), str(ln[2]))
			bb.icon = null
			bb.custom_minimum_size = Vector2(56, 48)
			bb.add_theme_font_size_override("font_size", 22)
			bb.disabled = nv == v
			row.add_child(bb)
		cb.add_child(row)
	var gap: int = LTFinance.city_regular_income(ww) - LTFinance.city_regular_spend(ww)
	cb.add_child(_rtl("Regular money in against money out: [b]%s a year %s[/b]." % [_money(absi(gap * 12)), "to spare" if gap >= 0 else "short"]))
	var owed: int = 0
	for d in LTFinance.debts_of(ww, "city", 0):
		owed += int(d["balance"])
	var acts: HFlowContainer = HFlowContainer.new()
	if open:
		acts.add_child(_btn("Send the budget to the board", func():
			var r: Dictionary = main.act({"kind": "adopt_budget"})
			show_toast(str(r.get("message", "")))
			refresh_tab(), "The board votes. If it fails, change a line and try again before February."))
	if owed > 0:
		for amt in [25000.0, 100000.0]:
			var a2: int = LTMoney.dollars(amt)
			acts.add_child(_btn("Pay %s off the debt" % _money(mini(a2, owed)), func():
				var r2: Dictionary = main.act({"kind": "pay_down", "amount": a2})
				show_toast(str(r2.get("message", "")))
				refresh_tab(), "Less interest later, less cash now. The city owes %s." % _money(owed)))
	cb.add_child(acts)


func _tab_budget() -> void:
	var box: VBoxContainer = tab_boxes["Budget"]
	_clear(box)
	var ww: LTWorld = w()
	var wide: bool = left_w >= 900
	var cash: Callable = func(v): return _short_money(int(v))
	var bm: Array = ww.city["budget_months"]
	box.add_child(_h("City budget"))
	box.add_child(_lbl("Credit standing %s. Hover the charts to read any month." % LTFinance.city_credit_rating(ww), 13, LTPal.SUB))
	_budget_card(box, ww)
	var inc: Array = []
	var spd: Array = []
	var net: Array = []
	var cash_end: Array = []
	var months: Array = []
	for m in bm:
		inc.append(int(m.get("total_income", 0)))
		spd.append(int(m.get("total_spend", 0)))
		net.append(int(m.get("total_income", 0)) - int(m.get("total_spend", 0)))
		cash_end.append(int(m.get("cash_end", 0)))
		months.append(LTCalendar.short(int(m.get("day", ww.day))))
	cash_end.append(ww.ledger.bal("city"))
	var owed: int = 0
	var pay: int = 0
	for d in LTFinance.debts_of(ww, "city", 0):
		owed += int(d["balance"])
		pay += int(d["payment"])
	var tiles: GridContainer = _cols(box, 4 if wide else 2)
	for kr in [["City cash", cash_end, true, 2], ["Income last month", inc if not inc.is_empty() else [0], true, 0], ["Spending last month", spd if not spd.is_empty() else [0], false, 1], ["Debt owed", [owed], false, 1]]:
		var tile: Control = DashScript.new()
		tiles.add_child(tile)
		tile.as_kpi(str(kr[0]), kr[1], cash, bool(kr[2]), DashScript.SERIES[int(kr[3])])
	var charts: GridContainer = _cols(box, 2 if wide else 1)
	var c1: Control = DashScript.new()
	charts.add_child(c1)
	c1.as_lines("Income and spending by month", inc, spd, ["Income", "Spending"], months, cash)
	var c2: Control = DashScript.new()
	charts.add_child(c2)
	# month ends, then today, so the chart ends on the same figure as the card above
	c2.as_line("City cash", cash_end, months + ["Today"], cash, DashScript.SERIES[2])
	# a year of money in and out, by where it comes from and goes
	var ins: Dictionary = {}
	var outs: Dictionary = {}
	for m in bm.slice(maxi(0, bm.size() - 12)):
		for k in m["income"]:
			ins[k] = int(ins.get(k, 0)) + int(m["income"][k])
		for k in m["spend"]:
			outs[k] = int(outs.get(k, 0)) + int(m["spend"][k])
	var to_rows: Callable = func(d: Dictionary) -> Array:
		var rows: Array = []
		for k in d:
			if str(k) in ["city_start_reserve", "unwind"]:
				continue
			rows.append([str(k).replace("_", " ").capitalize(), int(d[k]), 0])
		rows.sort_custom(func(x, y): return int(x[1]) > int(y[1]))
		return rows.slice(0, 8)
	var pair: GridContainer = _cols(box, 2 if wide else 1)
	var b1: Control = DashScript.new()
	pair.add_child(b1)
	b1.as_bars("Where the money comes from (12 months)", to_rows.call(ins), ["Income"], cash)
	var b2: Control = DashScript.new()
	pair.add_child(b2)
	b2.as_bars("Where it goes (12 months)", to_rows.call(outs), ["Spending"], cash)
	# taxes, each with what it brought in
	box.add_child(_h("Taxes"))
	var tg: GridContainer = _cols(box, 2 if wide else 1)
	for tx in TAX_LAWS:
		var got_y: int = int(ins.get(str(tx[1]), 0))
		var card: VBoxContainer = _card(tg, "", "")
		card.add_child(_law_row(str(tx[0])))
		card.add_child(_lbl("Brought in over the last 12 months: %s" % _money(got_y), 13, LTPal.SUB))
	# borrowing and bonds, with the payment shown before you commit
	box.add_child(_h("Borrowing"))
	var bg: GridContainer = _cols(box, 2 if wide else 1)
	var rating: String = LTFinance.city_credit_rating(ww)
	var loan: VBoxContainer = _card(bg, "Bank loan", "15 years from %s" % LTFinance.BANK_NAME)
	var amt: SpinBox = SpinBox.new()
	amt.min_value = 10000
	amt.max_value = 1000000
	amt.step = 10000
	amt.value = 100000
	amt.prefix = "$"
	loan.add_child(amt)
	var loan_note: Label = _lbl("", 13, LTPal.SUB)
	loan_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	loan.add_child(loan_note)
	var loan_rate: float = 0.045 + (0.0 if rating == "A" else 0.015) + float(ww.bank["tightness"]) * 0.02
	var upd_loan: Callable = func(_v = 0.0):
		var room: int = LTFinance.city_borrow_room(ww, loan_rate, 180)
		loan_note.text = "Will not lend: credit standing C." if rating == "C" else "About %.1f%%: %s a month for 15 years. Most it will lend now: %s (city debt is capped at %d%% of taxable property, and payments at a quarter of regular income)." % [loan_rate * 100.0, _money(LTFinance.amortized_payment(int(amt.value) * 100, loan_rate, 180)), _money(room), int(LTFinance.CITY_DEBT_LIMIT * 100.0)]
	upd_loan.call()
	amt.value_changed.connect(upd_loan)
	loan.add_child(_btn("Borrow", func():
		show_toast(str(main.act({"kind": "city_borrow", "amount": int(amt.value) * 100, "purpose": "city needs"})["message"]))
		_tab_budget()))
	var bond: VBoxContainer = _card(bg, "Bonds", "20 years, sold to investors outside town")
	var bamt: SpinBox = SpinBox.new()
	bamt.min_value = 50000
	bamt.max_value = 2000000
	bamt.step = 50000
	bamt.value = 250000
	bamt.prefix = "$"
	bond.add_child(bamt)
	var bond_note: Label = _lbl("", 13, LTPal.SUB)
	bond_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bond.add_child(bond_note)
	var bond_rate: float = 0.038 + (0.0 if rating == "A" else 0.012) + (1.0 - LTRegion.index(ww)) * 0.02
	var upd_bond: Callable = func(_v = 0.0):
		bond_note.text = "Investors will not buy: credit standing C." if rating == "C" else "About %.1f%%: %s a month for 20 years." % [bond_rate * 100.0, _money(LTFinance.amortized_payment(int(bamt.value) * 100, bond_rate, 240))]
	upd_bond.call()
	bamt.value_changed.connect(upd_bond)
	bond.add_child(_btn("Sell bonds", func():
		show_toast(str(main.act({"kind": "issue_bond", "amount": int(bamt.value) * 100, "purpose": "city projects"})["message"]))
		_tab_budget()))
	if owed > 0:
		var dc: VBoxContainer = _card(box, "City debt", "%s owed, %s a month in payments" % [_money(owed), _money(pay)])
		for d in LTFinance.debts_of(ww, "city", 0):
			dc.add_child(_rtl("[url=debt:%d]%s[/url]: %s left, %s a month, %.1f%%." % [int(d["id"]), str(d["type"]).replace("_", " ").capitalize(), _money(int(d["balance"])), _money(int(d["payment"])), float(d["rate"]) * 100.0]))
	# the bank
	var bank: VBoxContainer = _card(box, "The bank", LTFinance.BANK_NAME)
	bank.add_child(_rtl("Lending tightness [b]%d%%[/b]. Losses in the last year about %s.\n%s" % [int(float(ww.bank["tightness"]) * 100.0), _money(int(ww.bank["losses_12m"])), ww.bank["note"]]))
	var lb: Dictionary = LTServices.local_bank(ww)
	if not lb.is_empty():
		bank.add_child(_rtl("Local bank: %s, %d loans made. Its interest stays in town." % [biz_link(int(lb["id"])), int(lb.get("loans_made", 0))]))


# ================================================================ Laws

const LAW_GROUPS: Array = [
	["Services", "What the city pays for. More money, better service, higher costs.", ["school_funding", "police_funding", "fire_funding", "health_funding", "welfare", "bus_service"]],
	["Business rules", "The rules every business decides under.", ["min_wage", "license_fee", "health_code", "pollution_rule", "bank_charter", "mining", "hunting_season"]],
	["Housing and land", "What can be built, and how renters and borrowers are treated.", ["building_code", "zoning_density", "lot_coverage", "height_limit", "rent_cap", "late_fee_cap"]],
]


func _tab_laws() -> void:
	var box: VBoxContainer = tab_boxes["Laws"]
	_clear(box)
	var ww: LTWorld = w()
	var wide: bool = left_w >= 900
	box.add_child(_h("Laws"))
	box.add_child(_lbl("A law changes the numbers Sims and businesses decide with. It never sets an outcome. Move a slider to see the estimate before you pass it. Taxes are on the Budget tab.", 13, LTPal.SUB))
	for g in LAW_GROUPS:
		box.add_child(_h(str(g[0])))
		box.add_child(_lbl(str(g[1]), 13, LTPal.SUB))
		var grid: GridContainer = _cols(box, 2 if wide else 1)
		for key in g[2]:
			if not LTCivic.LAWS.has(key):
				continue
			var card: VBoxContainer = _card(grid, "")
			card.add_child(_law_row(str(key)))
			# the last time it changed, and what happened
			for i in range(ww.laws_log.size() - 1, -1, -1):
				var e: Dictionary = ww.laws_log[i]
				if str(e["law"]) == str(key):
					var tr: String = str(e["tracked"][e["tracked"].size() - 1]) if not e["tracked"].is_empty() else "tracking starts after a month"
					card.add_child(_rtl("[color=#556274]Changed %s from %s. Since then: %s[/color]" % [LTCalendar.short(int(e["day"])), LTCivic.law_text(str(key), float(e["old"])), tr]))
					break
	box.add_child(_h("Every law passed: estimate against what happened"))
	if ww.laws_log.is_empty():
		box.add_child(_lbl("No laws changed yet.", 14, LTPal.SUB))
	for i in range(ww.laws_log.size() - 1, -1, -1):
		var e2: Dictionary = ww.laws_log[i]
		var lc: VBoxContainer = _card(box, "%s, %s" % [e2["label"], LTCalendar.short(int(e2["day"]))], "%s to %s" % [LTCivic.law_text(str(e2["law"]), float(e2["old"])), LTCivic.law_text(str(e2["law"]), float(e2["new"]))])
		lc.add_child(_rtl("[color=#0f766e]Estimate:[/color] %s\n[color=#1765cc]Tracked:[/color] %s" % [e2["estimate"]["hits"], "\n".join(e2["tracked"]) if not e2["tracked"].is_empty() else "Tracking starts after a month."]))


# ================================================================ Contractors (on Projects)

func _contractor_cards(box: VBoxContainer) -> void:
	var ww: LTWorld = w()
	box.add_child(_h("Contractors"))
	box.add_child(_lbl("The firms that bid on city work. Their record follows them from job to job.", 13, LTPal.SUB))
	var grid: GridContainer = _cols(box, 3 if left_w >= 1150 else (2 if left_w >= 900 else 1))
	for co in ww.companies:
		var g: String = LTProjects._grade(LTProjects._avg(co["quality_hist"]))
		var c: VBoxContainer = _card(grid, str(co["name"]), "From out of town. The money leaves town and the crew is not local.")
		c.add_child(_rtl("Quality grade [b]%s[/b]   Jobs %d\nOver budget %d   Late %d   Defects %d" % [g, int(co["jobs"]), int(co["overruns"]), int(co["late"]), int(co["defects"])]))
	for b in ww.open_businesses("construction"):
		var c2: VBoxContainer = _card(grid, str(b["name"]), "Local: wages and profit stay in town.")
		c2.add_child(_rtl("Public jobs done %d   Crew quality %d\nOver budget %d   Defects %d\n%s" % [int(b["jobs_done"]), int(float(b.get("crew_quality", 0.0)) * 100.0), int(b["overruns"]), int(b["defects"]), biz_link(int(b["id"]))]))


# ================================================================ Publish a city need (on Requests)

func _publish_need(box: VBoxContainer) -> void:
	var ww: LTWorld = w()
	box.add_child(_h("Ask for a business"))
	var card: VBoxContainer = _card(box, "Publish a city need", "Say what the town needs and offer help. A Sim still decides whether to take it, and the one who does may not be good at it.")
	var need_opt: OptionButton = OptionButton.new()
	for k in LTEconomy.all_types():
		if k == "landlord":
			continue
		need_opt.add_item(str(LTEconomy.tcfg(k)["display"]))
		need_opt.set_item_metadata(need_opt.item_count - 1, k)
	card.add_child(need_opt)
	var lot_opt: OptionButton = OptionButton.new()
	lot_opt.add_item("Best fitting empty lot")
	lot_opt.set_item_metadata(0, -1)
	for l in ww.lots:
		if str(l["use"]) == "empty":
			lot_opt.add_item("Lot %d (%s, %s)" % [int(l["id"]) + 1, LTGeography.lot_street(ww, int(l["id"]))["name"], l["zone"]])
			lot_opt.set_item_metadata(lot_opt.item_count - 1, int(l["id"]))
	card.add_child(lot_opt)
	card.add_child(_incentive_editor())
	card.add_child(_btn("Publish this need", func():
		var r: Dictionary = main.act({"kind": "publish_need", "need": need_opt.get_item_metadata(need_opt.selected), "lot": int(lot_opt.get_item_metadata(lot_opt.selected)), "incentives": _need_inc.duplicate()})
		show_toast(str(r["message"]))))
	var open_needs: Array = []
	for n in ww.city_needs:
		var tb: String = ""
		if int(n["taken_by"]) >= 0:
			tb = ", taken by %s" % biz_link(int(n["taken_by"]))
		open_needs.append("%s on %s: %s%s" % [str(LTEconomy.tcfg(n["need"])["display"]), lot_link(int(n["lot"])), n["status"], tb])
	if not open_needs.is_empty():
		var pc: VBoxContainer = _card(box, "Published needs")
		pc.add_child(_rtl("\n".join(open_needs)))


func _incentive_editor() -> VBoxContainer:
	var vb: VBoxContainer = VBoxContainer.new()
	var fl: CheckBox = CheckBox.new()
	fl.text = "Free lot (no lease payments)"
	fl.button_pressed = bool(_need_inc["free_lot"])
	fl.toggled.connect(func(v): _need_inc["free_lot"] = v)
	vb.add_child(fl)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_child(_lbl("Years with no business tax"))
	var tb: SpinBox = SpinBox.new()
	tb.min_value = 0
	tb.max_value = 10
	tb.value = int(_need_inc["tax_break_years"])
	tb.value_changed.connect(func(v): _need_inc["tax_break_years"] = int(v))
	hb.add_child(tb)
	vb.add_child(hb)
	var hb2: HBoxContainer = HBoxContainer.new()
	hb2.add_child(_lbl("Start up grant"))
	var gr: SpinBox = SpinBox.new()
	gr.min_value = 0
	gr.max_value = 50000
	gr.step = 1000
	gr.prefix = "$"
	gr.value = int(_need_inc["grant"]) / 100
	gr.value_changed.connect(func(v): _need_inc["grant"] = int(v) * 100)
	hb2.add_child(gr)
	vb.add_child(hb2)
	var lg: CheckBox = CheckBox.new()
	lg.text = "City guarantees the bank loan (the city pays if it fails)"
	lg.button_pressed = bool(_need_inc["loan_guarantee"])
	lg.toggled.connect(func(v): _need_inc["loan_guarantee"] = v)
	vb.add_child(lg)
	return vb


func _law_row(key: String) -> VBoxContainer:
	var ww: LTWorld = w()
	var cfg: Dictionary = LTCivic.LAWS[key]
	var vb: VBoxContainer = VBoxContainer.new()
	var cur: float = float(ww.city["laws"][key])
	var hb: HBoxContainer = HBoxContainer.new()
	var name_l: Label = _lbl("%s: %s" % [cfg["label"], LTCivic.law_text(key, cur)], 14)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(name_l)
	vb.add_child(hb)
	var hb2: HBoxContainer = HBoxContainer.new()
	var sl: HSlider = HSlider.new()
	sl.min_value = float(cfg["min"])
	sl.max_value = float(cfg["max"])
	sl.step = float(cfg["step"])
	sl.value = cur
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.custom_minimum_size = Vector2(200, 0)
	var val_l: Label = _lbl(LTCivic.law_text(key, cur), 14, Color(1, 0.9, 0.6))
	val_l.custom_minimum_size = Vector2(70, 0)
	var est_l: RichTextLabel = _rtl("")
	var pass_b: Button = _btn("Pass", func():
		var r: Dictionary = main.act({"kind": "set_law", "law": key, "value": sl.value})
		show_toast(str(r["message"]).substr(0, 160)))
	pass_b.disabled = true
	sl.value_changed.connect(func(v):
		val_l.text = LTCivic.law_text(key, v)
		var changed: bool = not is_equal_approx(v, float(w().city["laws"][key]))
		pass_b.disabled = not changed
		if changed:
			var e: Dictionary = LTCivic.law_estimate(w(), key, v)
			est_l.text = "[color=#0f766e]Estimate if passed:[/color] %s" % e["hits"]
		else:
			est_l.text = "")
	hb2.add_child(sl)
	hb2.add_child(val_l)
	hb2.add_child(pass_b)
	vb.add_child(hb2)
	vb.add_child(est_l)
	return vb


# ================================================================ Requests inbox

func _plat_card(p: Dictionary) -> PanelContainer:
	var vb: VBoxContainer = VBoxContainer.new()
	var t: String = "%s asks to split %s.\n%s\nTheir reason: %s.\nNeighbors: %d for, %d against.\n" % [sim_link(int(p["cid"])), lot_link(int(p["lot"])), p["text"], p["why"], int(p["for"]), int(p["against"])]
	for vo in p["voices"]:
		t += "- %s\n" % vo
	t += "Asked %s. Lapses %s." % [LTCalendar.short(int(p["day"])), LTCalendar.short(int(p["day"]) + 60)]
	vb.add_child(_rtl(t))
	var hb: HBoxContainer = HBoxContainer.new()
	var pid: int = int(p["id"])
	hb.add_child(_big(_btn("Approve", func():
		var r: Dictionary = main.act({"kind": "decide_plat", "plat_id": pid, "approve": true})
		show_toast(str(r["message"]))
		refresh_all(), "A new building lot goes on the market. More homes and more property tax; neighbors against it may not like it.")))
	hb.add_child(_big(_btn("Deny", func():
		var r: Dictionary = main.act({"kind": "decide_plat", "plat_id": pid, "approve": false})
		show_toast(str(r["message"]))
		refresh_all(), "The lot stays as it was platted.")))
	vb.add_child(hb)
	return _paper(vb, "APPLICATION TO SPLIT A LOT", pid, "FILED", "", int(p["day"]))


func _variance_card(v: Dictionary) -> PanelContainer:
	var ww: LTWorld = w()
	var vb: VBoxContainer = VBoxContainer.new()
	var head: Dictionary = ww.cit(int(v["cid"]))
	var t: String = "%s asks to [b]%s[/b] at %s.\n" % [sim_link(int(v["cid"])) if not head.is_empty() else "The %s family" % v["family"], v["want"]["label"], lot_link(int(v["lot"]))]
	t += "Their reason: %s.\nThe rule it breaks: %s.\nCost to them: %s.\n" % [v["want"]["why"], v["rule"], _money(int(v["cost"]))]
	t += "Neighbors: %d for, %d against.\n" % [int(v["for"]), int(v["against"])]
	for vo in v["voices"]:
		t += "- %s\n" % vo
	t += "Asked %s. Lapses %s." % [LTCalendar.short(int(v["day"])), LTCalendar.short(int(v["day"]) + 60)]
	vb.add_child(_rtl(t))
	var hb: HBoxContainer = HBoxContainer.new()
	var vid: int = int(v["id"])
	hb.add_child(_big(_btn("Grant", func():
		var r: Dictionary = main.act({"kind": "decide_variance", "variance_id": vid, "approve": true})
		show_toast(str(r["message"]))
		refresh_all(), "Let them build it. The family will remember; neighbors against it may not like it.")))
	hb.add_child(_big(_btn("Deny", func():
		var r: Dictionary = main.act({"kind": "decide_variance", "variance_id": vid, "approve": false})
		show_toast(str(r["message"]))
		refresh_all(), "The rule stands. The family keeps the house as it is.")))
	vb.add_child(hb)
	return _paper(vb, "REQUEST FOR A ZONING VARIANCE", vid, "FILED", "", int(v["day"]))


## The numbers at the top of a business's page: tiles and its monthly trends.
func _biz_charts(b: Dictionary) -> void:
	var inf: Dictionary = _biz_info(b)
	var cash: Callable = func(v): return _short_money(int(v))
	var tiles: GridContainer = GridContainer.new()
	tiles.columns = 2
	tiles.add_theme_constant_override("h_separation", 8)
	tiles.add_theme_constant_override("v_separation", 8)
	inspect_top.add_child(tiles)
	var rows: Array = [["Sales last month", inf["revenue"], true, 0], ["Profit last month", inf["profit"], true, 2],
		["Cash on hand", [w().biz_cash(b)], true, 2], ["Customers today", [int(b.get("customers_today", 0))], true, 0]]
	for r in rows:
		var tile: Control = DashScript.new()
		tiles.add_child(tile)
		tile.as_kpi(str(r[0]), r[1] if not r[1].is_empty() else [0], cash if r[0] != "Customers today" else func(v): return str(int(v)), bool(r[2]), DashScript.SERIES[int(r[3])])
	var months: Array = []
	var n: int = inf["revenue"].size()
	for i in n:
		months.append("%d month%s ago" % [n - 1 - i, "" if n - 1 - i == 1 else "s"] if i < n - 1 else "Last month")
	for lr in [["Sales by month", inf["revenue"], 0], ["Profit by month", inf["profit"], 2]]:
		var ch: Control = DashScript.new()
		inspect_top.add_child(ch)
		var lbs: Array = months if lr[1].size() == n else []
		ch.as_line(str(lr[0]), lr[1], lbs, cash, DashScript.SERIES[int(lr[2])])


## A city building's public record, open to anyone as a real town's is: the
## numbers up top like a business, then who built it, who paid, the staff and
## their pay, and what it spends.
func _civic_record(lot_id: int) -> void:
	var rp: Dictionary = LTCivic.public_report(w(), lot_id)
	if rp.is_empty():
		return
	var cash: Callable = func(v): return _short_money(int(v))
	var count: Callable = func(v): return str(int(v))
	var tiles: GridContainer = GridContainer.new()
	tiles.columns = 2
	tiles.add_theme_constant_override("h_separation", 8)
	tiles.add_theme_constant_override("v_separation", 8)
	inspect_top.add_child(tiles)
	var spend: Array = rp["spend_hist"]
	var use: Array = rp["use_hist"]
	var staffed: int = 0
	for st in rp["staff"]:
		if int(st["holder"]) >= 0:
			staffed += 1
	var rows: Array = [
		["Staff payroll a month", [int(rp["payroll_month"])], cash, false],
		["Running costs last month", spend if not spend.is_empty() else [0], cash, false],
		[str(rp.get("use_label", "Use")), use if not use.is_empty() else [0], cash if str(rp["kind"]) == "depot" else count, true],
		["Staff", [staffed], count, true],
	]
	var k: int = 0
	for r in rows:
		var tile: Control = DashScript.new()
		tiles.add_child(tile)
		tile.as_kpi(str(r[0]), r[1], r[2], bool(r[3]), DashScript.SERIES[k % DashScript.SERIES.size()])
		k += 1
	for lr in [["Running costs by month", spend, cash, 2], [str(rp.get("use_label", "Use")) + " by month", use, cash if str(rp["kind"]) == "depot" else count, 0]]:
		if (lr[1] as Array).size() >= 2:
			var ch: Control = DashScript.new()
			inspect_top.add_child(ch)
			var labels: Array = []
			var n: int = (lr[1] as Array).size()
			for i in n:
				labels.append(("%d month%s ago" % [n - 1 - i, "" if n - 1 - i == 1 else "s"]) if i < n - 1 else "Last month")
			ch.as_line(str(lr[0]), lr[1], labels, lr[2], DashScript.SERIES[int(lr[3])])
	var t: String = "\n[b]PUBLIC RECORD[/b]\n[color=#556274]A city building: its records are open to every resident.[/color]\n"
	t += "Opened %s. Condition %d of 100.\n" % [LTCalendar.short(int(rp["opened"])), int(rp["condition"])]
	if rp.has("builder"):
		t += "Built by %s for %s under [url=proj:%d]a public contract[/url]%s.\n" % [rp["builder"], _money(int(rp["contract_price"])), int(rp["project_id"]), (", finished %s" % LTCalendar.short(int(rp["built_on"]))) if int(rp.get("built_on", -1)) >= 0 else ""]
	t += "Who pays: %s\n" % rp.get("funding", "the city budget.")
	for g in rp["grants"]:
		t += "Grant: %s\n" % g
	for nt in rp.get("notes", []):
		t += "%s\n" % nt
	t += "\n[b]%s[/b]\n" % {"school": "Staff, paid by the school district", "clinic": "Staff, paid by the regional health system"}.get(str(rp.get("kind", "")), "Staff on the city payroll")
	if (rp["staff"] as Array).is_empty():
		t += "None: the town contracts the work out.\n"
	for st in rp["staff"]:
		var who: String = sim_link(int(st["holder"])) if int(st["holder"]) >= 0 else "[color=#556274]open position[/color]"
		t += "- %s: %s, %s a day (%s a year)\n" % [str(st["title"]).capitalize(), who, _money(int(st["wage"])), _money(int(st["wage"]) * 5 * 52)]
	var fees: Array = rp["fees_hist"]
	if not fees.is_empty() and int(fees[-1]) > 0:
		t += "\n%s last month: %s.\n" % ["Billed for visits" if str(rp.get("kind", "")) == "clinic" else "Fees it brought in", _money(int(fees[-1]))]
	inspect_form.add_child(_rtl(t))


## The plans for an apartment building: every unit, what it costs, why, the drawing.
func _apt_plans(l: Dictionary, spec: Dictionary, title: String) -> void:
	var ww: LTWorld = w()
	var t: String = "\n[b]%s[/b]\nBuilt by %s. %s.\n" % [title, spec.get("builder", "a builder"), LTApartments.text(spec)]
	t += "\n[b]The homes[/b]\n"
	for i in spec["units"].size():
		var u: Dictionary = spec["units"][i]
		var who: String = ""
		if i < l["units"].size() and int(l["units"][i]) >= 0:
			var hh: Dictionary = ww.hh(int(l["units"][i]))
			var ad: Array = ww.household_adults(hh)
			who = "  %s household of %d" % [sim_link(int(ad[0]["id"])) if not ad.is_empty() else "a", ww.household_members(hh).size()]
		elif i < l["units"].size():
			who = "  [color=#556274]empty[/color]"
		t += "Apt %d: %s, %d sq ft, %s bath%s, %s a month%s%s\n" % [i + 1, str(LTApartments.TYPES[str(u["type"])]["label"]).to_lower(), int(u["sqft"]), str(u["baths"]).trim_suffix(".0"), "" if float(u["baths"]) == 1.0 else "s", _money(int(u["rent"])), ", accessible" if bool(spec.get("accessible", false)) and i < int(ceil(float(spec["units"].size()) / float(maxi(1, int(spec["stories"]))))) else "", who]
	t += "\n[b]Cost to build[/b]\n"
	for ln in LTApartments.price_list(spec):
		t += "%s   %s\n" % [ln[0], _money(LTMoney.dollars(float(ln[1])))]
	t += "[b]Total about %s[/b]\n" % _money(LTApartments.cost(spec))
	if not spec.get("why", []).is_empty():
		t += "\n[b]Why it was built this way[/b]\n"
		for y in spec["why"]:
			t += "- " + str(y).substr(0, 1).to_upper() + str(y).substr(1) + ".\n"
	inspect_form.add_child(_rtl(t))
	var fp: Control = preload("res://ui/floor_plan.gd").new()
	inspect_form.add_child(fp)
	fp.set_generic(l, LTApartments.site_parts(l, spec), LTApartments.floor_plan(l, spec))


## The plans for a business building, drawn the same way as a house.
func _biz_plans(l: Dictionary, plan: Dictionary, title: String) -> void:
	if plan.is_empty():
		return
	var t: String = "\n[b]%s[/b]\n%s.\n" % [title, LTBuildings.text(plan)]
	for ln in LTBuildings.price_list(plan):
		t += "%s   %s\n" % [ln[0], _money(LTMoney.dollars(float(ln[1])))]
	t += "[b]Total about %s[/b]\n" % _money(LTBuildings.cost(plan))
	var rooms: Array = LTBuildings.rooms_of(plan)
	if not rooms.is_empty():
		t += "\n[b]Rooms[/b]\n"
		for r in rooms:
			t += "%s   %s sq ft%s\n" % [r["label"], LTGeography._thousands(int(r["sqft"])), "   (customers)" if str(r.get("zone", "")) == "f" else ""]
		var lm: Array = LTBuildings.limits(plan)
		if not lm.is_empty():
			t += "[b]Serves about %d customers a day[/b]" % int(LTBuildings.capacity(plan))
			var bn: String = LTBuildings.bottleneck(plan)
			t += (". The %s is the bottleneck: more floor there would serve more.\n" % bn) if bn != "" else ". The rooms are in balance.\n"
	var eq: Array = LTBuildings.equipment_list(plan)
	if not eq.is_empty():
		t += "\n[b]Equipment installed[/b]\n"
		var et: int = 0
		for e in eq:
			t += "%s   %s\n" % [e[0], _money(LTMoney.dollars(float(e[1]))) if int(e[1]) > 0 else "in the building price"]
			et += int(e[1])
		t += "[b]Equipment about %s[/b]\n" % _money(LTMoney.dollars(float(et)))
	var code: Array = LTBuildings.code_list(plan)
	if not code.is_empty():
		t += "\n[b]Built to code[/b]\n"
		for c in code:
			t += "[color=#1b7a45]✓[/color] %s  [color=#556274](%s)[/color]\n" % [c[0], c[1]]
	if not plan.get("why", []).is_empty():
		t += "\n[b]Why the owner built it this way[/b]\n"
		for y in plan["why"]:
			t += "- " + str(y).substr(0, 1).to_upper() + str(y).substr(1) + ".\n"
	inspect_form.add_child(_rtl(t))
	var fp: Control = preload("res://ui/floor_plan.gd").new()
	inspect_form.add_child(fp)
	fp.set_generic(l, LTBuildings.site_parts(l, plan), LTBuildings.floor_plan(l, plan))


## The plans for a house: what it costs, why the family chose it, and the drawing.
func _home_plans(l: Dictionary, spec: Dictionary, title: String) -> void:
	var sp: Dictionary = LTHomes.upgrade(spec)
	var t: String = "\n[b]%s[/b]\n%s.\n" % [title, LTHomes.text(sp)]
	for ln in LTHomes.price_list(sp):
		t += "%s   %s\n" % [ln[0], _money(LTMoney.dollars(float(ln[1])))]
	t += "[b]Total about %s[/b]\n" % _money(LTHomes.home_cost(sp))
	if not sp.get("why", []).is_empty():
		t += "\n[b]Why they built it this way[/b]\n"
		for y in sp["why"]:
			t += "- " + str(y).substr(0, 1).to_upper() + str(y).substr(1) + ".\n"
	var lab: RichTextLabel = _rtl(t)
	inspect_form.add_child(lab)
	var fp: Control = preload("res://ui/floor_plan.gd").new()
	inspect_form.add_child(fp)
	fp.set_plan(l, sp)

func _tab_requests() -> void:
	var box: VBoxContainer = tab_boxes["Requests"]
	_clear(box)
	var ww: LTWorld = w()
	var vars: Array = LTHomes.pending_variances(ww)
	if not vars.is_empty():
		box.add_child(_h("Zoning variances"))
		box.add_child(_lbl("A family wants to build something the zoning rules do not allow. Ordinary permits that meet the code are issued by the building inspector; only exceptions come to you. Unanswered requests lapse after 60 days.", 13, LTPal.SUB))
		for v in vars:
			box.add_child(_variance_card(v))
	var plats: Array = LTLand.pending_plats(ww)
	if not plats.is_empty():
		box.add_child(_h("Lot splits"))
		box.add_child(_lbl("An owner wants to split a lot to make a new building lot. Splits need the mayor's approval; combining lots an owner already holds is filed by the county without you. Unanswered requests lapse after 60 days.", 13, LTPal.SUB))
		for p in plats:
			box.add_child(_plat_card(p))
	box.add_child(_h("Requests from citizens"))
	box.add_child(_lbl("Petitions come from real needs Sims feel. They gather signatures over time. Answer them here.", 13, LTPal.SUB))
	var sort: OptionButton = OptionButton.new()
	for s in ["Sort by need strength", "Sort by signatures", "Sort by cost", "Newest first"]:
		sort.add_item(s)
	if req_sort != null:
		sort.selected = req_sort.selected
	req_sort = sort
	sort.item_selected.connect(func(_i): _tab_requests())
	box.add_child(sort)
	var list: Array = ww.petitions.duplicate()
	match sort.selected:
		0:
			list.sort_custom(func(a, b): return float(a["strength"]) > float(b["strength"]))
		1:
			list.sort_custom(func(a, b): return a["signers"].size() > b["signers"].size())
		2:
			list.sort_custom(func(a, b): return LTCivic.petition_cost_estimate(ww, a) < LTCivic.petition_cost_estimate(ww, b))
		3:
			list.sort_custom(func(a, b): return int(a["created_day"]) > int(b["created_day"]))
	var open_first: Array = []
	var rest: Array = []
	for p in list:
		if ["gathering", "submitted"].has(str(p["status"])):
			open_first.append(p)
		else:
			rest.append(p)
	if open_first.is_empty():
		box.add_child(_lbl("No open petitions right now.", 14))
	for p in open_first:
		box.add_child(_petition_card(p, true))
	if not rest.is_empty():
		box.add_child(_sep())
		box.add_child(_h("Answered"))
		for p in rest:
			box.add_child(_petition_card(p, false))
	_publish_need(box)


func _petition_card(p: Dictionary, actions: bool) -> Control:
	var ww: LTWorld = w()
	var vb: VBoxContainer = VBoxContainer.new()
	var ready: bool = str(p["status"]) == "submitted"
	var t: String = "[b][url=pet:%d]%s[/url][/b]  [color=#556274](%s, %d of %d signatures needed%s)[/color]\n" % [p["id"], p["title"], p["status"], p["signers"].size(), p["threshold"], ", ready for you" if ready else ""]
	var priv: int = LTCivic.petition_private_cost(ww, p)
	var cost_line: String = ("Rough cost: %s." % _money(LTCivic.petition_cost_estimate(ww, p))) if priv <= 0 else ("Rough cost to build: about %s, paid by whoever opens it, not the city. Incentives like a free lot or a tax break cost the city about %s." % [_money(priv), _money(LTCivic.petition_cost_estimate(ww, p))])
	t += "%s\nStarted by %s on %s. %s. %s" % [p["why"], sim_link(int(p["starter"])), LTCalendar.short(int(p["created_day"])), _pet_site(p), cost_line]
	for o in p["offers"]:
		t += "\nOffer: " + str(o["text"])
	for o in p["outcome"]:
		t += "\n[color=#0f766e]%s[/color]" % o
	vb.add_child(_rtl(t))
	if actions:
		var hb: HFlowContainer = HFlowContainer.new()
		var pid: int = int(p["id"])
		hb.add_child(_btn("Approve as asked", func(): _answer(pid, "approve", {})))
		if str(p["kind"]) != "road":
			var alt: OptionButton = OptionButton.new()
			alt.add_item("Different site...")
			alt.set_item_metadata(0, -1)
			for l in ww.lots:
				if str(l["use"]) == "empty" and int(l["id"]) != int(p["site"]):
					alt.add_item("Lot %d (%s)" % [int(l["id"]) + 1, l["zone"]])
					alt.set_item_metadata(alt.item_count - 1, int(l["id"]))
			alt.item_selected.connect(func(i):
				var lid: int = int(alt.get_item_metadata(i))
				if lid >= 0:
					_answer(pid, "approve_moved", {"lot": lid}))
			hb.add_child(alt)
		hb.add_child(_btn("Approve smaller", func(): _answer(pid, "approve_smaller", {})))
		if not ["school", "clinic", "park", "road", "city_hall"].has(str(p["kind"])):
			var need: String = "grocery" if str(p["kind"]) == "grocery" else "general_store"
			hb.add_child(_btn("Publish need with incentives", func(): _answer(pid, "publish_need", {"need": need, "incentives": _need_inc.duplicate()}), "Uses the incentives set on the Mayor tab"))
		var deny: OptionButton = OptionButton.new()
		deny.add_item("Deny because...")
		for r in LTCivic.DENY_REASONS:
			deny.add_item(r)
		deny.item_selected.connect(func(i):
			if i > 0:
				_answer(pid, "deny", {"reason": LTCivic.DENY_REASONS[i - 1]}))
		hb.add_child(deny)
		vb.add_child(hb)
	var pd: Array = _pet_doc(p)
	var paper: PanelContainer = _paper(vb, pd[0], int(p["id"]), pd[1], "\n[color=%s]Signed by %d residents of %s.[/color]" % [INK_SOFT, p["signers"].size(), w().city["name"]], int(p.get("created_day", -1)))
	var gap: VBoxContainer = VBoxContainer.new()
	gap.add_child(paper)
	gap.add_theme_constant_override("separation", 10)
	gap.add_child(Control.new())
	return gap


func _answer(pid: int, response: String, extra: Dictionary) -> void:
	var a: Dictionary = {"kind": "respond_petition", "petition_id": pid, "response": response}
	for k in extra:
		a[k] = extra[k]
	var r: Dictionary = main.act(a)
	show_toast(str(r["message"]).substr(0, 200))


# ================================================================ Projects and bids

func _tab_projects() -> void:
	var box: VBoxContainer = tab_boxes["Projects"]
	_clear(box)
	var ww: LTWorld = w()
	box.add_child(_h("Public projects"))
	box.add_child(_lbl("The city never builds. Define a project and a budget ceiling, put it out to bid, then pick a contractor. Cheapest is a choice, not the default.", 13, LTPal.SUB))
	var types: OptionButton = OptionButton.new()
	var tlist: Array = ["road_repair", "road_patch", "school", "school_small", "clinic", "clinic_small", "city_hall", "city_hall_small", "park"]
	if int(ww.player.get("home_lot", -1)) < 0:
		tlist.insert(0, "mayor_house")
	if LTRail.has_line(ww) and not LTRail.has_depot(ww) and str(LTRail.r(ww)["agreement"]) == "signed":
		tlist.append("depot")
	if LTRail.has_line(ww) and not LTRail.has_station(ww) and bool(LTRail.r(ww)["pax_ok"]):
		tlist.append("station")
	for t in tlist:
		types.add_item("%s (bids usually %s)" % [str(LTProjects.TITLES[t]).replace(" %s", "").replace("%s", "a street"), _bid_range(int(LTProjects.BASE_COST[t]))])
	box.add_child(types)
	var tgt: OptionButton = OptionButton.new()
	var fill_targets: Callable = func():
		tgt.clear()
		var pt: String = tlist[types.selected]
		if LTProjects.is_road(pt):
			for st in ww.streets:
				if str(st["kind"]) == "county" or str(st["kind"]) == "highway":
					continue
				tgt.add_item("%s (condition %d)" % [st["name"], int(LTGeography.street_condition(ww, int(st["id"])))])
				tgt.set_item_metadata(tgt.item_count - 1, int(st["id"]))
		else:
			var zl: Array = ["civic", "mixed", "park"] if pt == "park" else ["civic", "mixed"]
			if pt == "mayor_house":
				zl = LTGeography.ZONES
			elif pt == "depot" or pt == "station":
				zl = ["civic", "mixed", "industrial", "commercial"]
			for l in ww.lots:
				if str(l["use"]) == "empty" and zl.has(str(l["zone"])) and (pt != "depot" or LTRail.depot_lot_ok(ww, l) == "") and (pt != "station" or LTRail.station_lot_ok(ww, l) == ""):
					tgt.add_item("Lot %d (%s, %s)" % [int(l["id"]) + 1, LTGeography.lot_street(ww, int(l["id"]))["name"], l["zone"]])
					tgt.set_item_metadata(tgt.item_count - 1, int(l["id"]))
			if tgt.item_count == 0:
				tgt.add_item("No empty lot zoned for this. Rezone one first.")
				tgt.set_item_metadata(0, -1)
	fill_targets.call()
	types.item_selected.connect(func(_i): fill_targets.call())
	box.add_child(tgt)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_child(_lbl("Budget ceiling"))
	# typical bids run about a third over the bare cost of the work (overhead,
	# profit, travel), so the ceiling is set from that estimate, not from $0
	var ceil_s: OptionButton = OptionButton.new()
	for co in [["Suggested: estimate plus 10%", 1.45], ["Tight: the estimate itself", 1.32], ["Roomy: estimate plus 25%", 1.65]]:
		ceil_s.add_item(str(co[0]))
		ceil_s.set_item_metadata(ceil_s.item_count - 1, float(co[1]))
	ceil_s.tooltip_text = "The most the city will pay. Bids above it can still be read, but signing one means paying more than you planned. You can type an exact figure on the contract."
	hb.add_child(ceil_s)
	box.add_child(hb)
	box.add_child(_btn("Draft contract", func():
		var r: Dictionary = main.act({"kind": "define_project", "ptype": tlist[types.selected], "target": int(tgt.get_item_metadata(tgt.selected)) if tgt.item_count > 0 else -1, "ceiling": 0})
		if bool(r.get("ok", false)) and ceil_s.selected > 0:
			var np: Dictionary = w().projects[int(r["project_id"])]
			main.act({"kind": "edit_project", "project_id": int(r["project_id"]), "changes": {"ceiling": int(float(np["base_cost"]) * float(ceil_s.get_item_metadata(ceil_s.selected)))}})
		show_toast(str(r["message"]))
		if bool(r.get("ok", false)):
			inspect("proj", int(r["project_id"])), "Write the contract first. Nothing goes out to bid until you press Go live."))
	box.add_child(_sep())
	var plist: Array = ww.projects.duplicate()
	plist.reverse()
	box.add_child(_h("Your contracts"))
	var mine: int = 0
	for p in plist:
		if not bool(p["private"]):
			box.add_child(_project_card(p))
			mine += 1
	if mine == 0:
		box.add_child(_lbl("None yet. Draw a road or draft a project above. Nothing goes out to bid until you press Go live.", 13, LTPal.SUB))
	var priv: Array = plist.filter(func(p): return bool(p["private"]))
	if not priv.is_empty():
		box.add_child(_h("Private builds"))
		box.add_child(_lbl("Settlers and developers hiring their own builders. Not your contracts: you only see them.", 13, LTPal.SUB))
		for p in priv:
			box.add_child(_project_card(p))
	_contractor_cards(tab_boxes["Projects"])


func _project_card(p: Dictionary) -> Control:
	var ww: LTWorld = w()
	var vb: VBoxContainer = VBoxContainer.new()
	var t: String = "[b][url=proj:%d]%s[/url][/b]  [color=#556274]%s%s[/color]" % [p["id"], p["title"], {"draft": "draft, not live", "bidding": "live, taking bids", "review": "bids in, waiting for you"}.get(str(p["status"]), str(p["status"])) if not bool(p["private"]) else str(p["status"]), ", the owner's own job" if bool(p["private"]) else ""]
	t += "\nCeiling %s. Bids for work like this usually come in at %s. %s" % [_money(int(p["ceiling"])), _bid_range(int(p.get("base_cost", 0))), "Bids close " + LTCalendar.short(int(p["bid_close_day"])) if str(p["status"]) == "bidding" else ("[color=#94600a]Draft: contractors cannot see it until you press Go live.[/color]" if str(p["status"]) == "draft" else "")]
	if p.has("spec") and not bool(p["private"]):
		t += "\n[color=#556274]Terms: %s.[/color]" % LTProjects.spec_text(p)
	match str(p["status"]):
		"building":
			var stg: String = str(p["stage"]) if str(p["stage"]) != "" else LTProjects._stage_name(str(p["ptype"]), float(p["progress"]))
			t += "\nBuilt by %s for %s. Stage: %s, %d%% done. Promised %d days, started %s, due about %s." % [p["winner_name"], _money(int(p["price"]) + int(p["change_orders"])), stg, int(float(p["progress"]) * 100.0), p["days_promised"], LTCalendar.short(int(p["start_day"])), LTCalendar.short(int(p["start_day"]) + int(p["days_promised"]))]
		"done":
			t += "\nBuilt by %s. Quality %d of 100. Finished %s. %s" % [p["winner_name"], int(float(p["quality"]) * 100.0), LTCalendar.short(int(p["done_day"])), ("Expected to need repair in about %d days." % int(p.get("expected_repair_days", 0))) if LTProjects.is_road(str(p["ptype"])) else ""]
	vb.add_child(_rtl(t))
	if LTProjects.spec_editable(p):
		var pide: int = int(p["id"])
		var row2: HBoxContainer = HBoxContainer.new()
		row2.add_child(_btn("Edit contract", func(): inspect("proj", pide), "Change what is built, the deadline and the budget before it is signed."))
		if str(p["status"]) == "draft":
			row2.add_child(_go_live_btn(pide))
		vb.add_child(row2)
	if str(p["status"]) == "review" and not bool(p["private"]):
		vb.add_child(_bid_compare(p))
		var pid2: int = int(p["id"])
		vb.add_child(_btn("Cancel project", func(): show_toast(str(main.act({"kind": "cancel_project", "project_id": pid2})["message"]))))
	var pd: Array = _proj_doc(p)
	var sig: String = _signature(true) if not bool(p["private"]) else _signature(false, "Permit issued by the town of %s to %s" % [w().city["name"], str(p["developer"].get("name", "the owner"))])
	var paper: PanelContainer = _paper(vb, pd[0], int(p["id"]), pd[1], sig, int(p.get("created_day", -1)))
	var gap: VBoxContainer = VBoxContainer.new()
	gap.add_theme_constant_override("separation", 10)
	gap.add_child(paper)
	gap.add_child(Control.new())
	return gap


## The bids side by side: the same rows in every card so they compare at a glance,
## with the lowest price, the fastest job and the best record marked.
func _bid_compare(p: Dictionary, cols: int = -1) -> GridContainer:
	var bids: Array = p["bids"]
	var grid: GridContainer = GridContainer.new()
	grid.columns = clampi(bids.size(), 1, cols if cols > 0 else (3 if left_w >= 900 else 2))
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	var low_price: int = -1
	var fast: int = -1
	var best: int = -1
	var grades: String = "FEDCBA"
	for i in bids.size():
		var b: Dictionary = bids[i]
		if low_price < 0 or int(b["price"]) < int(bids[low_price]["price"]):
			low_price = i
		if fast < 0 or int(b["days"]) < int(bids[fast]["days"]):
			fast = i
		if best < 0 or grades.find(str(b["grade"]).left(1)) > grades.find(str(bids[best]["grade"]).left(1)):
			best = i
	# a record only stands out when no other bidder matches it
	var tied: int = 0
	for b in bids:
		if best >= 0 and str(b["grade"]).left(1) == str(bids[best]["grade"]).left(1) and str(b["record"]) == str(bids[best]["record"]):
			tied += 1
	if tied > 1:
		best = -1
	for i in bids.size():
		var b: Dictionary = bids[i]
		var over: bool = int(b["price"]) > int(p["ceiling"])
		var card: PanelContainer = PanelContainer.new()
		var cs: StyleBoxFlat = StyleBoxFlat.new()
		cs.bg_color = LTPal.CARD
		cs.border_color = LTPal.KEY_LINE
		cs.set_border_width_all(1)
		cs.set_corner_radius_all(6)
		cs.set_content_margin_all(10)
		card.add_theme_stylebox_override("panel", cs)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cv: VBoxContainer = VBoxContainer.new()
		card.add_child(cv)
		var tags: Array = []
		if i == low_price:
			tags.append("lowest price")
		if i == fast:
			tags.append("fastest")
		if i == best:
			tags.append("best record")
		var t: String = "[b]%s[/b]\n[color=#556274]%s[/color]\n" % [b["name"], "local firm" if bool(b["local"]) else "outside firm"]
		if not tags.is_empty():
			t += "[color=%s][b]%s[/b][/color]\n" % [LTPal.H_GOOD, ", ".join(tags).capitalize()]
		t += "\n[font_size=20][b]%s[/b][/font_size]%s\n" % [_money(int(b["price"])), "  [color=#c62828]over the ceiling[/color]" if over else ""]
		t += "%d days    warranty %d yr\ncrew of %d    grade [b]%s[/b]\n[color=#556274]%s[/color]" % [int(b["days"]), int(b["warranty_years"]), int(b["crew"]), b["grade"], b["record"]]
		cv.add_child(_rtl(t))
		var pid: int = int(p["id"])
		var bi: int = i
		var aw: Button = _btn("Award", func():
			var r: Dictionary = main.act({"kind": "award_bid", "project_id": pid, "bid_index": bi})
			show_toast(str(r["message"])), "%s. %s" % [b["name"], b["money_note"]])
		aw.disabled = over
		cv.add_child(aw)
		grid.add_child(card)
	return grid


# ================================================================ People and businesses

const PEOPLE_FILTERS: Array = [
	"Everyone in town", "Watched", "Work in town", "Commute out of town", "City staff", "Business owners", "Out of work",
	"Little kids (under 5)", "School age (5 to 17)", "Young adults (18 to 24)", "Adults (25 to 44)", "Middle age (45 to 64)", "Seniors (65 and up)",
	"Retired", "Homeowners", "Renters", "Without a home", "Newcomers (this past year)", "Sick or hurt", "Behind on debts", "Gone (died or moved away)",
]
const PEOPLE_SORTS: Array = ["Sort: by family", "Sort: name", "Sort: oldest first", "Sort: youngest first", "Sort: most money", "Sort: least money"]
var people_sort: OptionButton


func _tab_people(keep: bool) -> void:
	var box: VBoxContainer = tab_boxes["People"]
	if people_filter == null or not is_instance_valid(people_filter):
		_clear(box)
		box.add_child(_h("People"))
		var stats: VBoxContainer = VBoxContainer.new()
		stats.name = "Stats"
		stats.add_theme_constant_override("separation", 8)
		box.add_child(stats)
		people_search = LineEdit.new()
		people_search.placeholder_text = "Search by name or job"
		people_search.text_changed.connect(func(_t): _people_list())
		box.add_child(people_search)
		var row: HBoxContainer = HBoxContainer.new()
		box.add_child(row)
		people_filter = OptionButton.new()
		people_filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for f in PEOPLE_FILTERS:
			people_filter.add_item(f)
		people_filter.item_selected.connect(func(_i): _people_list())
		row.add_child(people_filter)
		people_sort = OptionButton.new()
		for so in PEOPLE_SORTS:
			people_sort.add_item(so)
		people_sort.item_selected.connect(func(_i): _people_list())
		row.add_child(people_sort)
		var list_box: VBoxContainer = VBoxContainer.new()
		list_box.name = "List"
		box.add_child(list_box)
	_people_stats()
	_people_list()


## What kind of town it is: ages split by men and women, what people do all day,
## savings, homes. All of it counts only the people living in town now.
func _people_stats() -> void:
	var box: VBoxContainer = tab_boxes["People"]
	var stats: VBoxContainer = box.get_node_or_null("Stats")
	if stats == null:
		return
	_clear(stats)
	var ww: LTWorld = w()
	var ages: Array = [["Under 5", 0, 0], ["5 to 17", 0, 0], ["18 to 24", 0, 0], ["25 to 44", 0, 0], ["45 to 64", 0, 0], ["65 and up", 0, 0]]
	var doing: Dictionary = {"Work in town": 0, "Commute out": 0, "City staff": 0, "Own a business": 0, "Out of work": 0, "In school": 0, "Retired": 0, "Too young for school": 0}
	var money: Array = [["Under $1,000", 0, 0], ["$1,000 to $10,000", 0, 0], ["$10,000 to $50,000", 0, 0], ["$50,000 and up", 0, 0]]
	var n: int = 0
	var age_sum: int = 0
	var own: int = 0
	var rent: int = 0
	var none: int = 0
	var sick: int = 0
	var hhs: Dictionary = {}
	for c in ww.citizens:
		if not ww.is_present(c):
			continue
		n += 1
		var age: int = ww.age_years(c)
		age_sum += age
		var band: int = 0 if age < 5 else (1 if age < 18 else (2 if age < 25 else (3 if age < 45 else (4 if age < 65 else 5))))
		ages[band][1 if str(c.get("sex", "M")) != "F" else 2] += 1
		var kind: String = str(c["job"]["kind"])
		if age < 5:
			doing["Too young for school"] += 1
		elif age < 18:
			doing["In school"] += 1
		elif kind == "owner":
			doing["Own a business"] += 1
		elif kind == "city":
			doing["City staff"] += 1
		elif kind == "business":
			doing["Work in town"] += 1
		elif kind == "outside":
			doing["Commute out"] += 1
		elif bool(c["retired"]):
			doing["Retired"] += 1
		else:
			doing["Out of work"] += 1
		if age >= 18:
			var cash: int = ww.cash(c)
			var mb: int = 0 if cash < LTMoney.dollars(1000.0) else (1 if cash < LTMoney.dollars(10000.0) else (2 if cash < LTMoney.dollars(50000.0) else 3))
			money[mb][1] += 1
		if int(c.get("sick_days", 0)) > 0:
			sick += 1
		var h: Dictionary = ww.hh(int(c["household"]))
		if not h.is_empty() and not hhs.has(int(h["id"])):
			hhs[int(h["id"])] = true
			match str(h["tenure"]):
				"own":
					own += 1
				"rent":
					rent += 1
				_:
					none += 1
	var wide: bool = left_w >= 900
	var num: Callable = func(v): return str(int(v))
	var tiles: GridContainer = GridContainer.new()
	tiles.columns = 4 if wide else 2
	tiles.add_theme_constant_override("h_separation", 8)
	tiles.add_theme_constant_override("v_separation", 8)
	stats.add_child(tiles)
	var kpis: Array = [
		["Residents", [n], num, true],
		["Average age", [int(round(float(age_sum) / maxf(1.0, float(n))))], num, true],
		["Households", [hhs.size()], num, true],
		["Own their home", [int(round(100.0 * float(own) / maxf(1.0, float(hhs.size()))))], func(v): return "%d%%" % int(v), true],
		["Rent", [rent], num, true],
		["Without a home", [none], num, false],
		["Out of work", [int(doing["Out of work"])], num, false],
		["Sick or hurt today", [sick], num, false],
	]
	var k: int = 0
	for r in kpis:
		var tile: Control = DashScript.new()
		tiles.add_child(tile)
		tile.as_kpi(str(r[0]), r[1], r[2], bool(r[3]), DashScript.SERIES[k % DashScript.SERIES.size()])
		k += 1
	var pair: GridContainer = GridContainer.new()
	pair.columns = 2 if wide else 1
	pair.add_theme_constant_override("h_separation", 8)
	pair.add_theme_constant_override("v_separation", 8)
	stats.add_child(pair)
	var bars: Control = DashScript.new()
	pair.add_child(bars)
	bars.as_bars("Ages", ages, ["Men and boys", "Women and girls"], num)
	var donut: Control = DashScript.new()
	pair.add_child(donut)
	var dv: Array = []
	var dn: Array = []
	for key in doing:
		if int(doing[key]) > 0:
			dv.append(int(doing[key]))
			dn.append(key)
	donut.as_donut("What people do", dv, dn, num)
	var mbars: Control = DashScript.new()
	pair.add_child(mbars)
	var mrows: Array = []
	for m in money:
		mrows.append([m[0], m[1], 0])
	mbars.as_bars("Adults by cash and savings", mrows, ["Adults"], num)


func _people_match(ww: LTWorld, c: Dictionary, f: int) -> bool:
	var age: int = ww.age_years(c)
	var kind: String = str(c["job"]["kind"])
	var h: Dictionary = ww.hh(int(c["household"]))
	match f:
		1:
			return ww.watch_list.has(int(c["id"]))
		2:
			return kind == "business"
		3:
			return kind == "outside"
		4:
			return kind == "city"
		5:
			return not c["owns"].is_empty()
		6:
			return age >= 18 and not bool(c["retired"]) and kind == "none"
		7:
			return age < 5
		8:
			return age >= 5 and age < 18
		9:
			return age >= 18 and age < 25
		10:
			return age >= 25 and age < 45
		11:
			return age >= 45 and age < 65
		12:
			return age >= 65
		13:
			return bool(c["retired"])
		14:
			return not h.is_empty() and str(h["tenure"]) == "own"
		15:
			return not h.is_empty() and str(h["tenure"]) == "rent"
		16:
			return h.is_empty() or str(h["tenure"]) == "none"
		17:
			return ww.day - int(c.get("moved_in", -99999)) <= 365 and int(c.get("moved_in", 0)) > 0
		18:
			return int(c.get("sick_days", 0)) > 0
		19:
			for d in LTFinance.personal_exposure(ww, c):
				if str(d["status"]) != "current" and str(d["status"]) != "assumed":
					return true
			return false
	return true


func _people_list() -> void:
	var box: VBoxContainer = tab_boxes["People"]
	var list_box: VBoxContainer = box.get_node_or_null("List")
	if list_box == null:
		return
	_clear(list_box)
	var ww: LTWorld = w()
	var q: String = people_search.text.to_lower()
	var f: int = people_filter.selected
	var gone: int = PEOPLE_FILTERS.size() - 1
	var pick: Array = []
	for c in ww.citizens:
		var present: bool = ww.is_present(c)
		if f == gone:
			if present:
				continue
		elif not present:
			continue
		var age: int = ww.age_years(c)
		var job: String = str(c["job"]["title"]) if str(c["job"]["kind"]) != "none" else ("retired" if bool(c["retired"]) else ("student" if age < 18 else "no job"))
		if q != "" and not ww.full_name(c).to_lower().contains(q) and not job.to_lower().contains(q):
			continue
		if f != gone and not _people_match(ww, c, f):
			continue
		pick.append([c, job])
	var so: int = people_sort.selected if people_sort != null else 0
	match so:
		1:
			pick.sort_custom(func(a, b): return str(a[0]["last_name"]) + str(a[0]["first_name"]) < str(b[0]["last_name"]) + str(b[0]["first_name"]))
		2:
			pick.sort_custom(func(a, b): return ww.age_years(a[0]) > ww.age_years(b[0]))
		3:
			pick.sort_custom(func(a, b): return ww.age_years(a[0]) < ww.age_years(b[0]))
		4:
			pick.sort_custom(func(a, b): return ww.cash(a[0]) > ww.cash(b[0]))
		5:
			pick.sort_custom(func(a, b): return ww.cash(a[0]) < ww.cash(b[0]))
	var lines: Array = []
	for pr in pick:
		var c: Dictionary = pr[0]
		var present: bool = ww.is_present(c)
		var extra: String = ""
		if so >= 4:
			extra = " %s." % _money(ww.cash(c))
		lines.append("%s%s, %d, %s.%s %s" % ["[color=#94600a]*[/color] " if ww.watch_list.has(int(c["id"])) else "", sim_link(int(c["id"])), ww.age_years(c), pr[1], extra, "" if present else ("died" if not bool(c["alive"]) else "moved away")])
		if lines.size() >= 300:
			break
	list_box.add_child(_rtl("%d of %d shown\n" % [lines.size(), pick.size()] + "\n".join(lines)))


var biz_filter: String = "open"
var biz_sort: int = 0


## A business's numbers for the cards and the detail panel.
func _biz_info(b: Dictionary) -> Dictionary:
	var ww: LTWorld = w()
	var owner: Dictionary = ww.cit(int(b["owners"][0]))
	var st: String = str(b["status"])
	var since: String = "Open since %s" % LTCalendar.short(maxi(1, int(b["opened_day"])))
	if st == "closed":
		since = "Closed %s" % LTCalendar.short(maxi(1, int(b["closed_day"])))
	elif st == "building":
		since = "Opening when the building is done"
	var where: String = "run from home" if bool(b.get("home_based", false)) else str(LTGeography.lot_street(ww, int(b["lot"])).get("name", ""))
	return {"name": str(b["name"]), "kind": "%s, %s" % [str(LTEconomy.tcfg(b["type"])["display"]), where], "status": st,
		"owner": ww.full_name(owner) if not owner.is_empty() else "nobody", "revenue": b.get("customers_hist", []).duplicate(),
		"profit": b.get("month_profit_hist", []).duplicate(), "staff": b["staff"].size(), "target": int(b.get("target_staff", 0)),
		"reputation": float(b.get("reputation", 50.0)), "since": since, "fmt": func(v): return _short_money(int(v))}


func _tab_business() -> void:
	var box: VBoxContainer = tab_boxes["Business"]
	_clear(box)
	var ww: LTWorld = w()
	var wide: bool = left_w >= 900
	box.add_child(_h("Businesses"))
	box.add_child(_lbl("Every business here was started by a Sim. You cannot place, run or close one. Tap a card for everything about it.", 13, LTPal.SUB))
	# the totals
	var open_n: int = 0
	var rev: Array = [0, 0]
	var prof: Array = [0, 0]
	var paying: int = 0
	var jobs: int = 0
	for b in ww.businesses:
		if str(b["status"]) != "open" or str(b["type"]) == "landlord":
			continue
		open_n += 1
		jobs += b["staff"].size() + 1
		var rh: Array = b.get("customers_hist", [])
		var ph: Array = b.get("month_profit_hist", [])
		if rh.size() >= 1:
			rev[1] += int(rh[rh.size() - 1])
		if rh.size() >= 2:
			rev[0] += int(rh[rh.size() - 2])
		if ph.size() >= 1:
			prof[1] += int(ph[ph.size() - 1])
			if int(ph[ph.size() - 1]) > 0:
				paying += 1
		if ph.size() >= 2:
			prof[0] += int(ph[ph.size() - 2])
	var latent: int = 0
	for k in ww.spend_book:
		latent += int(ww.spend_book[k].get("last_latent", 0)) + int(ww.spend_book[k].get("last_outside", 0))
	var opened: Array = []
	for h in ww.stats_history:
		opened.append(int(h.get("businesses_open", 0)))
	opened.append(open_n)
	var num: Callable = func(v): return str(int(round(float(v))))
	var cash: Callable = func(v): return _short_money(int(v))
	var tiles: GridContainer = GridContainer.new()
	tiles.columns = 4 if wide else 2
	tiles.add_theme_constant_override("h_separation", 8)
	tiles.add_theme_constant_override("v_separation", 8)
	box.add_child(tiles)
	for kr in [["Businesses open", opened, num, true, 0], ["Jobs they give", [jobs], num, true, 2],
			["Sales last month", rev, cash, true, 0], ["Profit last month", prof, cash, true, 2],
			["Making money", [paying], func(v): return "%d of %d" % [int(v), open_n], true, 2], ["Spent out of town a month", [latent], cash, false, 1]]:
		var tile: Control = DashScript.new()
		tiles.add_child(tile)
		tile.as_kpi(str(kr[0]), kr[1], kr[2], bool(kr[3]), DashScript.SERIES[int(kr[4])])
	# filters and sort in one row above the cards
	var bar: HBoxContainer = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	box.add_child(bar)
	for f in [["open", "Open"], ["building", "Being built"], ["closed", "Closed"], ["all", "All"]]:
		var fb: Button = _btn(str(f[1]), func():
			biz_filter = str(f[0])
			_tab_business())
		fb.toggle_mode = true
		fb.button_pressed = biz_filter == str(f[0])
		bar.add_child(fb)
	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)
	var sort: OptionButton = _opt(["Sort: most sales", "Sort: most profit", "Sort: newest", "Sort: name"], biz_sort, func(i):
		biz_sort = i
		_tab_business())
	sort.custom_minimum_size = Vector2(210, 0)
	bar.add_child(sort)
	# the cards
	var list: Array = []
	for b in ww.businesses:
		var st: String = str(b["status"])
		if st == "never_opened" or str(b["type"]) == "landlord":
			continue
		if biz_filter != "all" and st != biz_filter:
			continue
		list.append(b)
	var last: Callable = func(b: Dictionary, key: String) -> int:
		var a2: Array = b.get(key, [])
		return int(a2[a2.size() - 1]) if not a2.is_empty() else 0
	match biz_sort:
		0:
			list.sort_custom(func(x, y): return last.call(x, "customers_hist") > last.call(y, "customers_hist"))
		1:
			list.sort_custom(func(x, y): return last.call(x, "month_profit_hist") > last.call(y, "month_profit_hist"))
		2:
			list.sort_custom(func(x, y): return int(x["opened_day"]) > int(y["opened_day"]))
		3:
			list.sort_custom(func(x, y): return str(x["name"]) < str(y["name"]))
	if list.is_empty():
		box.add_child(_lbl({"open": "No businesses open yet.", "building": "Nothing being built.", "closed": "None have closed.", "all": "No businesses yet."}[biz_filter], 14, LTPal.SUB))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3 if left_w >= 1150 else (2 if wide else 1)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	for b in list:
		var card: Control = DashScript.new()
		grid.add_child(card)
		card.as_biz(_biz_info(b))
		var bid: int = int(b["id"])
		card.pressed.connect(func():
			inspect("biz", bid)
			main.focus_lot(int(w().biz(bid)["lot"])))


# ================================================================ City dashboard

func _tab_city() -> void:
	var box: VBoxContainer = tab_boxes["City"]
	_clear(box)
	var ww: LTWorld = w()
	var s: Dictionary = ww.snapshot()
	var c: Dictionary = ww.counters
	box.add_child(_h("Town overview"))
	box.add_child(_lbl("%s. Hover a chart to read any month." % LTCalendar.text(ww.day), 13, LTPal.SUB))
	var waiting: int = LTFounder.waiting(ww)
	var free_homes: int = LTPeople.vacancy_count(ww)
	var free_lots: int = 0
	for l in ww.lots:
		if str(l["use"]) == "empty" and not bool(l.get("removed", false)) and ["residential", "mixed"].has(str(l["zone"])):
			free_lots += 1
	var wcard: VBoxContainer = _card(box, "Room to grow", "")
	var lm: Dictionary = ww.city.get("land_mkt", {})
	if not lm.is_empty():
		var chg: float = LTLand.land_change_year(ww)
		var trend: String = "about flat"
		if chg > 0.005:
			trend = "up %d%%" % int(round(chg * 100.0))
		elif chg < -0.005:
			trend = "down %d%%" % int(round(-chg * 100.0))
		var mo: float = float(lm.get("months", 0.0))
		var pace: String = ("About %.1f months of house lots left at the pace they sell." % mo) if mo < 60.0 else "Lots are selling slowly."
		wcard.add_child(_rtl("Land market: city lots sell for [b]%d%%[/b] of their appraised value, %s over the past year. %s" % [int(round(LTLand.land_index(ww) * 100.0)), trend, pace]))
	wcard.add_child(_rtl("Empty house lots: [b]%d[/b]. Homes or apartments for rent: [b]%d[/b]. Families who looked for a place in the last three months and found none: %s[b]%d[/b][/color]." % [free_lots, free_homes, "[color=#c62828]" if waiting > 0 else "[color=#1b2433]", waiting] + (" Plot a new street of house lots or zone more for homes to let them in." if waiting > 0 and free_lots == 0 else "")))
	var cut: Dictionary = LTFounder.cut_off_lots(ww)
	if int(cut["n"]) > 0:
		wcard.add_child(_rtl("[color=#c62828]%s[/color]" % cut["text"]))
	var hist: Array = ww.stats_history.duplicate()
	hist.append(s)
	var extra: int = 1 if not ww.player.is_empty() else 0
	var col: Callable = func(key: String) -> Array:
		# residents count the mayor too, as the top bar and Mayor tab do
		var out: Array = []
		for h in hist:
			out.append(int(h.get(key, 0)) + extra if key == "population" else h.get(key, 0))
		return out
	var months: Array = []
	for h in hist:
		months.append(LTCalendar.short(int(h.get("day", ww.day))))
	var num: Callable = func(v): return str(int(round(float(v))))
	var pct: Callable = func(v): return "%d%%" % int(round(float(v) * 100.0))
	var cash: Callable = func(v): return _short_money(int(v))
	var poll: Callable = func(v): return "too few" if ww.residents() < 5 else str(int(round(float(v))))
	# headline numbers, each with the change since last month and a sparkline
	var wide: bool = left_w >= 900
	var tiles: GridContainer = GridContainer.new()
	tiles.columns = 4 if wide else 2
	tiles.add_theme_constant_override("h_separation", 8)
	tiles.add_theme_constant_override("v_separation", 8)
	box.add_child(tiles)
	var k_rows: Array = [
		["Population", "population", num, true, 0], ["Unemployment", "unemployment", pct, false, 1],
		["City cash", "city_cash", cash, true, 2], ["Approval", "approval", poll, true, 0],
		["Happiness", "happiness", poll, true, 2], ["Businesses open", "businesses_open", num, true, 0],
		["Average day's pay", "avg_daily_wage", cash, true, 2], ["Homeless", "homeless", num, false, 1],
	]
	for kr in k_rows:
		var tile: Control = DashScript.new()
		tiles.add_child(tile)
		tile.as_kpi(str(kr[0]), col.call(str(kr[1])), kr[2], bool(kr[3]), DashScript.SERIES[int(kr[4])])
	# trends, side by side when there is room
	var trend_grid: GridContainer = GridContainer.new()
	trend_grid.columns = 3 if left_w >= 1150 else (2 if wide else 1)
	trend_grid.add_theme_constant_override("h_separation", 8)
	trend_grid.add_theme_constant_override("v_separation", 8)
	box.add_child(trend_grid)
	for lr in [["Population", "population", num, 0], ["City cash", "city_cash", cash, 2], ["Unemployment", "unemployment", pct, 1], ["Happiness", "happiness", num, 2], ["Businesses open", "businesses_open", num, 0], ["Average day's pay", "avg_daily_wage", cash, 2]]:
		var ch: Control = DashScript.new()
		trend_grid.add_child(ch)
		ch.as_line(str(lr[0]), col.call(str(lr[1])), months, lr[2], DashScript.SERIES[int(lr[3])])
	# where working age adults work
	var outside_jobs: int = int(s["employed"]) - int(s["local_jobs"])
	var pair: GridContainer = GridContainer.new()
	pair.columns = 2 if wide else 1
	pair.add_theme_constant_override("h_separation", 8)
	pair.add_theme_constant_override("v_separation", 8)
	box.add_child(pair)
	var donut: Control = DashScript.new()
	pair.add_child(donut)
	donut.as_donut("Working age adults (18 to 64)", [int(s["local_jobs"]), outside_jobs, int(s["adults"]) - int(s["employed"])], ["Work in town", "Work out of town", "Not working"], num)
	# where the money goes, the biggest categories first
	var spend_rows: Array = []
	for k in ww.spend_book:
		var e2: Dictionary = ww.spend_book[k]
		var loc: int = int(e2["last_local"])
		var outv: int = int(e2["last_outside"]) + int(e2["last_latent"])
		if loc + outv > 0:
			spend_rows.append([{"lodging": "Lodging", "real_estate": "Realtors", "camping": "Camping", "outdoor_gear": "Outdoor gear", "repairs": "Repairs", "childcare": "Child care", "medical": "Doctor visits", "guiding": "Guides", "boating": "Boating", "pharmacy": "Pharmacy", "tuition": "Private school", "storage": "Storage", "freight": "Freight", "bar": "Nights out", "funeral": "Funerals", "legal": "Lawyers"}.get(str(k), str(k).replace("_", " ").capitalize()), loc, outv])
	spend_rows.sort_custom(func(x, y): return int(x[1]) + int(x[2]) > int(y[1]) + int(y[2]))
	var bars: Control = DashScript.new()
	pair.add_child(bars)
	bars.as_bars("Monthly spending by category", spend_rows.slice(0, 8), ["In town", "Out of town"], cash)
	box.add_child(_h("Since the town began"))
	box.add_child(_rtl("Births %d, deaths %d, moved in %d, moved out %d.\nBusinesses opened %d, closed %d. Bankruptcies %d. Evictions %d. Thefts %d.\nSafety %d. Services: %s." % [c["births"], c["deaths"], c["moved_in"], c["moved_out"], c["businesses_opened"], c["businesses_closed"], c["bankruptcies"], c["evictions"], c["thefts"], int(LTCivic.safety_level(ww)), _services_text()]))
	box.add_child(_h("The county around town"))
	var r: Dictionary = ww.region
	var emps: Array = []
	for e in r["employers"]:
		emps.append("%s%s" % [e["name"], "" if bool(e["open"]) else " (closed)"])
	box.add_child(_rtl("Economy: [b]%s[/b], index %.2f. County unemployment %d%%. Storms this game %d.\nEmployers: %s.%s" % [r["phase"], float(r["index"]), int(float(r["unemployment"]) * 100.0), r["storms"], ", ".join(emps), _shortage_text()]))
	box.add_child(_h("Health"))
	var preg: int = 0
	var dep: int = 0
	var add: int = 0
	var dis: int = 0
	var jail: int = 0
	for cc in ww.citizens:
		if not ww.is_present(cc):
			continue
		if not cc.get("pregnant", {}).is_empty():
			preg += 1
		if bool(cc.get("depressed", false)):
			dep += 1
		if LTHealth.level(cc) >= 60.0:
			add += 1
		if bool(cc.get("disability", false)):
			dis += 1
		if LTJustice.in_jail(ww, cc):
			jail += 1
	box.add_child(_rtl("Expecting: %d. Depressed: %d. Struggling with addiction: %d. Living with a disability: %d." % [preg, dep, add, dis]))
	_charities(box)
	box.add_child(_h("Courts"))
	var cl: Array = []
	for i in range(ww.cases.size() - 1, maxi(-1, ww.cases.size() - 13), -1):
		var cs: Dictionary = ww.cases[i]
		cl.append("%s: %s, %s. %s%s" % [LTCalendar.short(int(cs["filed_day"])), sim_link(int(cs["defendant"])), LTJustice.CHARGES[cs["charge"]]["label"], cs["status"], ", " + str(cs["sentence"]) if str(cs["sentence"]) != "" else ""])
	box.add_child(_rtl("In the county jail now: %d.\n%s" % [jail, "\n".join(cl) if not cl.is_empty() else "No cases yet."]))
	box.add_child(_h("Happiness by district"))
	var dd: Dictionary = {}
	for cc2 in ww.citizens:
		if not ww.is_present(cc2):
			continue
		var hl2: int = int(ww.hh(int(cc2["household"]))["lot"])
		var key2: String = "No home" if hl2 < 0 else LTGeography.district(ww, hl2)
		if not dd.has(key2):
			dd[key2] = [0.0, 0]
		dd[key2][0] += LTPeople.happiness(cc2)
		dd[key2][1] += 1
	var dl: Array = []
	for k2 in dd:
		dl.append("%s: %s (%d people)" % [k2, _bar(float(dd[k2][0]) / float(dd[k2][1])), dd[k2][1]])
	box.add_child(_rtl("\n".join(dl)))
	box.add_child(_h("Happiness by street"))
	var rows: Dictionary = {}
	for cc in ww.citizens:
		if not ww.is_present(cc):
			continue
		var hl: int = int(ww.hh(int(cc["household"]))["lot"])
		var key: String = "No home" if hl < 0 else str(LTGeography.lot_street(ww, hl)["name"])
		if not rows.has(key):
			rows[key] = [0.0, 0]
		rows[key][0] += LTPeople.happiness(cc)
		rows[key][1] += 1
	var rl: Array = []
	for k in rows:
		rl.append("%s: %s (%d people)" % [k, _bar(float(rows[k][0]) / float(rows[k][1])), rows[k][1]])
	box.add_child(_rtl("\n".join(rl)))
	box.add_child(_h("Roads"))
	var rd: Array = []
	for st in ww.streets:
		if str(st["kind"]) == "county":
			continue
		rd.append("%s: %s" % [st["name"], _bar(LTGeography.street_condition(ww, int(st["id"])))])
	box.add_child(_rtl("\n".join(rd)))


## Money in a few characters for chart labels: $950, $12.4K, $4.3M.
## Local charities: a public record, as a charity's filings are in real life.
func _charities(box: VBoxContainer) -> void:
	var ww: LTWorld = w()
	box.add_child(_h("Local charities"))
	var fl: Array = LTFoundations.list(ww)
	if fl.is_empty():
		box.add_child(_rtl("None yet. When a real need lasts (families short on groceries, medical bills, storm damage without insurance, no park for the kids, the old schoolhouse falling in), a generous neighbor or someone who went through it may start one."))
		return
	var mine: bool = not LTMayorAI.is_on(ww) and not bool(ww.city.get("player_out", false))
	for i in range(fl.size() - 1, -1, -1):
		var f: Dictionary = fl[i]
		var open: bool = LTFoundations.is_active(f)
		var cb: VBoxContainer = _card(box, str(f["name"]), "%s. For %s." % [LTFoundations.status_text(f), LTFoundations.CAUSES[str(f["cause"])]["label"]])
		var board: Array = []
		for bid in f["board"]:
			board.append(sim_link(int(bid)) + (" (treasurer)" if int(bid) == int(f["treasurer"]) else ""))
		var lines: Array = []
		lines.append("Founded %s by %s%s." % [LTCalendar.short(int(f["founded_day"])), sim_link(int(f["founder"])), ", " + LTFoundations.lived_text(f) if bool(f["lived"]) else ""])
		if open:
			lines.append("Board: %s." % ", ".join(board))
		lines.append("Raised %s from %d donors%s. Gave %s to %d %s. In the bank: %s." % [_money(int(f["raised"])), f["donors"].size(), ", %s of it from the city" % _money(int(f["city_grants"])) if int(f["city_grants"]) > 0 else "", _money(int(f["given"])), f["helped"].size(), "person" if f["helped"].size() == 1 else "people", _money(ww.ledger.bal(LTFoundations.acct(f)))])
		if int(f["goal"]) > 0 and open:
			lines.append("Goal: %s.%s" % [_money(int(f["goal"])), {"pledged": " Reached and pledged; waiting on the city.", "restoring": " The contractor is at work.", "done": " Done."}.get(str(f["stage"]), "")])
		if str(f["status"]) == "exempt":
			lines.append("IRS: 501(c)(3) since %s. Next yearly filing due %s." % [LTCalendar.short(int(f["exempt_day"])), LTCalendar.short(int(f["next_filing"]))])
		elif str(f["status"]) == "pending":
			lines.append("IRS: Form %s filed; the letter is expected about %s." % [f["irs_form"], LTCalendar.short(int(f["irs_due"]))])
		var recent: Array = []
		for j in range(f["log"].size() - 1, maxi(-1, f["log"].size() - 7), -1):
			var e: Dictionary = f["log"][j]
			recent.append("[color=#556274]%s[/color]  %s" % [LTCalendar.short(int(e["day"])), e["text"]])
		cb.add_child(_rtl("\n".join(lines) + "\n" + "\n".join(recent)))
		if mine and open and str(f["status"]) != "revoked":
			var hb: HBoxContainer = HBoxContainer.new()
			hb.add_theme_constant_override("separation", 8)
			hb.add_child(_lbl("Give city money:", 14, LTPal.SUB))
			for amt in [1000, 5000, 10000]:
				var fid: int = int(f["id"])
				var cents: int = LTMoney.dollars(float(amt))
				hb.add_child(_btn(_money(cents), func():
					show_toast(str(main.act({"kind": "grant_foundation", "fid": fid, "amount": cents})["message"]))
					refresh_tab(), "The council votes on it if a board is seated. The charity reports how it is spent."))
			cb.add_child(hb)


func _short_money(cents: int) -> String:
	var d: float = float(cents) / 100.0
	var sign: String = "-" if d < 0.0 else ""
	d = absf(d)
	if d >= 999500.0:
		return "%s$%.2fM" % [sign, d / 1000000.0] if d < 10000000.0 else "%s$%.1fM" % [sign, d / 1000000.0]
	if d >= 10000.0:
		return "%s$%dK" % [sign, int(round(d / 1000.0))]
	if d >= 1000.0:
		return "%s$%.1fK" % [sign, d / 1000.0]
	return "%s$%d" % [sign, int(round(d))]


func _services_text() -> String:
	var ww: LTWorld = w()
	var out: Array = []
	for s in ww.city["services"]:
		out.append("%s (quality %d)" % [s["kind"], int(float(s["quality"]) * 100.0)])
	return "none yet. Kids ride a bus to the county school and the nearest clinic is the county medical center" if out.is_empty() else ", ".join(out)


func _shortage_text() -> String:
	var ww: LTWorld = w()
	var out: Array = []
	for k in ww.region["shortages"]:
		if int(ww.region["shortages"][k]) >= ww.day:
			out.append(str(k).replace("_", " "))
	return "" if out.is_empty() else "\nShortages at Valley Wholesale right now: %s." % ", ".join(out)


var paper_day: int = -1
var _serif: Font
var _serif_b: Font


func _paper_fonts() -> void:
	if _serif != null:
		return
	var names: PackedStringArray = PackedStringArray(["Georgia", "Times New Roman", "Noto Serif", "DejaVu Serif", "Liberation Serif", "Droid Serif", "serif"])
	var f: SystemFont = SystemFont.new()
	f.font_names = names
	_serif = f
	var fb: SystemFont = SystemFont.new()
	fb.font_names = names
	fb.font_weight = 700
	_serif_b = fb


func _ink(text: String, size: int, bold: bool = false, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_override("font", _serif_b if bold else _serif)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", NEWS_INK)
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _ink_rtl(bb: String, size: int) -> RichTextLabel:
	var r: RichTextLabel = _rtl(bb)
	r.add_theme_font_override("normal_font", _serif)
	r.add_theme_font_override("bold_font", _serif_b)
	r.add_theme_font_override("italics_font", _serif)
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_font_size_override("italics_font_size", size)
	r.add_theme_color_override("default_color", NEWS_INK)
	return r


func _rule(thick: float = 1.0) -> ColorRect:
	var r: ColorRect = ColorRect.new()
	r.color = NEWS_INK
	r.custom_minimum_size = Vector2(0, thick)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r


## The town's paper for a day, laid out like a real one: masthead, dateline,
## a front page story, the sections in columns, the town at a glance and the
## classifieds down the side. Page back and forward through the days.
func _newspaper_page(box: VBoxContainer) -> void:
	_paper_fonts()
	var ww: LTWorld = w()
	var first_day: int = 0 if ww.chronicle.is_empty() else int(ww.chronicle[0]["day"])
	if paper_day < 0 or paper_day > ww.day:
		paper_day = ww.day
	var day: int = paper_day
	var nav: HBoxContainer = HBoxContainer.new()
	var prev: Button = _btn("< Day before", func():
		paper_day = maxi(first_day, day - 1)
		_tab_chronicle())
	prev.disabled = day <= first_day
	nav.add_child(prev)
	var tdy: Button = _btn("Today's paper", func():
		paper_day = -1
		_tab_chronicle())
	tdy.disabled = day == ww.day
	nav.add_child(tdy)
	var nxt: Button = _btn("Day after >", func():
		paper_day = mini(ww.day, day + 1)
		_tab_chronicle())
	nxt.disabled = day >= ww.day
	nav.add_child(nxt)
	box.add_child(nav)
	var ed: Dictionary = LTCivic.daily_paper(ww, day)
	var sheet: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = NEWS_PAPER
	sb.set_content_margin_all(18)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	sheet.add_theme_stylebox_override("panel", sb)
	box.add_child(sheet)
	var pg: VBoxContainer = VBoxContainer.new()
	pg.add_theme_constant_override("separation", 6)
	sheet.add_child(pg)
	# the ears and the masthead
	var ears: HBoxContainer = HBoxContainer.new()
	ears.add_child(_ink("Vol. %d, No. %d" % [int(ed["volume"]), int(ed["number"])], 12))
	ears.add_child(_ink(LTCalendar.text(day), 12, false, HORIZONTAL_ALIGNMENT_CENTER))
	ears.add_child(_ink(str(ed["price"]), 12, false, HORIZONTAL_ALIGNMENT_RIGHT))
	pg.add_child(ears)
	pg.add_child(_rule(1.0))
	pg.add_child(_ink(str(ed["paper"]), 40, true, HORIZONTAL_ALIGNMENT_CENTER))
	var sub: String = str(ed["edition"]) if str(ed["edition"]) != "" else "Serving %s and the county since %d" % [ww.city["name"], LTCalendar.year(0)]
	var by: String = ""
	if int(ed["editor"]) >= 0:
		by = "Edited by %s" % ww.full_name(ww.cit(int(ed["editor"])))
	else:
		by = "From the county desk. %s has no paper of its own yet." % ww.city["name"]
	pg.add_child(_ink(sub, 13, false, HORIZONTAL_ALIGNMENT_CENTER))
	pg.add_child(_rule(3.0))
	pg.add_child(_rule(1.0))
	pg.add_child(_ink(by, 12, false, HORIZONTAL_ALIGNMENT_CENTER))
	# the front page story
	var lead: Dictionary = ed["lead"]
	if lead.is_empty():
		pg.add_child(_ink("A Quiet Day in %s" % ww.city["name"], 30, true))
		pg.add_child(_ink_rtl("No big news today. Shops opened, people went to work and school, and the town went to bed on time." + (" The regular reports are below." if not ed["sections"].is_empty() else ""), 16))
	else:
		pg.add_child(_ink(str(lead["headline"]), 30, true))
		if str(lead["body"]) != "":
			pg.add_child(_ink_rtl(_linkify(str(lead["body"]), lead["refs"]), 16))
	pg.add_child(_rule(1.0))
	# sections in columns, with a sidebar on a wide page
	var wide: bool = left_w >= 760
	var body: HBoxContainer = HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	pg.add_child(body)
	var cols: GridContainer = GridContainer.new()
	cols.columns = 2 if wide else 1
	cols.add_theme_constant_override("h_separation", 18)
	cols.add_theme_constant_override("v_separation", 12)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_stretch_ratio = 2.6
	body.add_child(cols)
	for sec in ed["sections"]:
		var col: VBoxContainer = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		col.add_child(_ink(str(sec[0]).to_upper(), 13, true))
		col.add_child(_rule(2.0))
		for st in sec[1]:
			col.add_child(_ink(str(st["headline"]), 17, true))
			if str(st["body"]) != "":
				col.add_child(_ink_rtl(_linkify(str(st["body"]), st["refs"]), 14))
			col.add_child(_rule(0.5))
		cols.add_child(col)
	var side: VBoxContainer = VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.size_flags_stretch_ratio = 1.0
	side.add_child(_ink("THE TOWN AT A GLANCE", 13, true))
	side.add_child(_rule(2.0))
	side.add_child(_ink_rtl("\n".join(ed["glance"]), 14))
	if str(ed["editorial"]) != "":
		side.add_child(_ink("FROM THE EDITOR", 13, true))
		side.add_child(_rule(2.0))
		side.add_child(_ink_rtl("[i]%s[/i]" % ed["editorial"], 14))
	side.add_child(_ink("CLASSIFIEDS", 13, true))
	side.add_child(_rule(2.0))
	side.add_child(_ink_rtl("\n\n".join(ed["classifieds"]) if not ed["classifieds"].is_empty() else "No ads today.", 13))
	if wide:
		body.add_child(side)
	else:
		pg.add_child(side)


func _tab_chronicle() -> void:
	var box: VBoxContainer = tab_boxes["News"]
	_clear(box)
	var ww: LTWorld = w()
	_newspaper_page(box)
	box.add_child(_sep())
	box.add_child(_h("Town chronicle"))
	var f: OptionButton = OptionButton.new()
	var kinds: Array = ["all", "business", "debt", "bankruptcy", "estate", "death", "birth", "family", "move", "petition", "project", "city", "law", "housing", "work", "crime", "protest", "health", "region", "election"]
	for k in kinds:
		f.add_item(k)
	if chron_filter != null:
		f.selected = chron_filter.selected
	chron_filter = f
	f.item_selected.connect(func(_i): _tab_chronicle())
	box.add_child(f)
	var lines: Array = []
	var want: String = kinds[f.selected]
	for i in range(ww.chronicle.size() - 1, -1, -1):
		var e: Dictionary = ww.chronicle[i]
		if want != "all" and str(e["kind"]) != want:
			continue
		lines.append("[color=#556274]%s[/color]  %s" % [LTCalendar.short(int(e["day"])), _linkify(str(e["text"]), e["refs"])])
		if lines.size() >= 250:
			break
	box.add_child(_rtl("\n".join(lines)))


func _tab_help() -> void:
	var box: VBoxContainer = tab_boxes["Help"]
	_clear(box)
	box.add_child(_h("How to play"))
	box.add_child(_rtl("""You are the mayor of [b]%s[/b]. You do not build the town. The people do.

[b]What you can do[/b]
Zone empty lots (click a lot). In a founded town, draw streets and alleys and plot lots of any size anywhere with the tools down the right side. Pass laws and set taxes on the Mayor tab. Publish a city need with incentives. Answer petitions on the Requests tab. Put public projects out to bid and award them on the Projects tab. Borrow money for the city. Watch anyone.

[b]What you cannot do[/b]
Place a business, hire or fire anyone, set a shop price, or force anyone to stay. Sims decide all of that, and every big decision is written in their history with the reason.

[b]Time[/b]
Each speed key says how much game time passes in one real second. On a keyboard, Space pauses and starts again, and 1 to 5 pick the speeds from left to right. Pause to plan. 1x is real time. 12 min/s shows one day in two minutes, and Sims near the camera walk, drive and work their real day. Most of the day people are indoors, at home, at work or in a shop, so you see them only when they are out: on the way somewhere, in the yard, or at outdoor work like building sites, farms, the quarry and the docks. Open any Sim and press Watch to put them on your list and have the camera follow them; the bar at the bottom says what they are doing. Drag the map to let go. 8 hr/s runs a day every three seconds. 4.4 days/s and 15 days/s cover a week or a month in about two seconds and stop when something important happens. Living as a Sim, anything that lands on your own household stops time at once: rent you could not pay, a shut off notice, an eviction notice, a debt sent to collections, losing or being offered a job, your business losing money. Each comes as a card with two or three ways to answer. Pause stops within a day. Every speed runs the full daily simulation, spread over several frames so the screen stays smooth.

[b]Camera[/b]
Right drag to turn, middle drag or Shift and left drag to move, wheel to zoom. W A S D or the arrow keys move, Q and E turn. On a touch screen drag with one finger, pinch with two.

[b]Growing the town[/b]
When every house lot is taken and families still come looking, the news says so and Next steps puts it first; the City tab's Room to grow card shows empty lots, homes for rent, how many families found no place lately, and how land prices are moving. City land for sale gets dearer when lots sell faster than you plot them, and cheaper when they sit.

[b]Reading the town[/b]
A lit shop with crates in the window is doing fine. A dim one with a SALE sign is struggling. Boards over the windows mean it closed. Roads turn brown as they wear. Construction sites rise in stages. Clothes show work: blue commutes out of town, green works in a local shop, red owns one, navy works for the city, gold marks someone you are watching.

[b]Living as a Sim[/b]
Choose "Live a life" on the title screen to live one life in a town a Sim mayor runs. The town is made fresh and runs through its first three years while you watch the headlines (or press Arrive now), so you arrive to people with jobs, families and history, and businesses already open. First you say who you are: your name and the age you arrive at. A child (under 18) is born into a family already living there that you choose; under 10 you either roll your nature by the dice or spend 400 points across the traits (10 to 90 each); from 10 on it is already set. Adults come as a newcomer with the schooling and skills you pick. You can also step into the life of someone already living there. Your day runs on its own: work, meals, shopping, sleep, friends and family. The big decisions are yours, on the My Life tab and on cards that stop time: apply for jobs, ask for a raise, quit, extra shifts, night classes, a short month, retiring, renting, buying with the bank's loan offers, remodeling, selling. Each goes through the same rules as everyone: owners decide on hiring, the bank on loans, landlords on credit. Set goals to work toward. When your Sim dies you go on as your spouse or a grown child.
You can start as someone who lives here, be born into a family in town, or move in as someone you make: personality, schooling, what you are good at, and whether a spouse and kids come with you. A child's parents run the home; you choose how hard to study, what to do after school, a first job at 16, dropping out or a GED, and what comes at 18, including two years at the county college.
Grown, you can date, propose, marry at the courthouse or with a wedding, decide when to try for children, and divorce. You can look at what business you could start and start it, then set pay, borrow, sell or close; when it loses money the hard calls come to you. The Town page lets you sign or start petitions, give to or start a charity, volunteer, and run for the town board or for mayor: file, knock on doors, buy signs. You have no mayor powers unless you win; then the Mayor's desk is yours.
Your personality is not known at birth. A baby shows none of it; a child shows a little more each year, and the rest comes out as you make choices: asking someone out shows how outgoing you are, buying land how much risk you take. Skills show once you have learned something.

[b]Land, a house and a business of your own[/b]
Grown, open Land and building. Buy an empty lot from the city or from an owner, with cash or a land loan (30%% down, 10 years, credit of 640 or better). Then design a house on it room by room. The guide marks what the building code requires, what your family needs (bedrooms for everyone, enough baths, a laundry, a basement or storm shelter for tornado season) and tips; anything past that is up to you and your money. The builders' price list prices every room. Pay cash, or take a construction loan that becomes a 30-year mortgage: the bank lends up to 80%% of land and house together. Builders bid and you choose who builds it; when it is done your family moves in.
Under Business, Plan my own business lets you pick any kind, a place zoned for it (land you own, city land to lease, an empty building, or your home for some trades), the size, parking, look and extras. Things the law requires, like a kitchen hood for a cafe, are added for you. You see the start up costs, what to expect a month and what the bank will think before you commit. Before anything is signed, a sheet shows the total, who puts in what (your savings, a grant, the bank, investors, who can never take more than 49%%), the share you keep, your expected pay, and whether your household's bills are still covered. On your business card, Pay myself sets a weekly draw; the business always keeps a little cash for the till.

[b]Work[/b]
The Work tab lists openings in town and, under Jobs in the next town, work a commute away with the drive costed in. Unemployment benefits count toward your income for up to six months. When someone quits or retires, their employer posts the opening.

[b]Charities[/b]
When a real need lasts, a Sim may start a charity: a food fund, medical relief, storm relief, a scholarship, a park group, a historical society for the old schoolhouse, or shelter for people with nowhere to live. It files with the state and the IRS, raises money from neighbors, businesses, suppers and grants, and gives it where it is needed. The City tab shows each one's public record, and you can give city money (the council votes if one is seated). Donors tire, a treasurer can steal, and a board that skips its yearly IRS filing three years running loses its tax exempt status. Living as a Sim, you can start one yourself from 18 under My Life, Charity: name it, and run it by hand: invite and remove directors, choose who keeps the books, hold a pancake supper, a 5K, an auction or a raffle, ask businesses and the city, apply for a state grant, pick each family to help (for a shelter fund: a month's rent and deposit to get a family back into a home, or shelter beds tonight), or set a monthly budget and let the fund help those in most need. File the yearly IRS return when it comes due.

[b]Money is real[/b]
Every dollar moves between accounts. Nothing is created by a sale or deleted by a closure. Debts carry interest, late payments climb a ladder, and a Sim may file for bankruptcy when their own math says they cannot pay. When someone dies, the estate pays their debts in legal order. Children do not inherit debt.""" % w().city["name"]))


# ================================================================ Inspect panel

func inspect(kind: String, id: int, show: bool = true) -> void:
	# a refresh while the mayor is typing in the form keeps the form as it is
	var typing: bool = false
	var fo: Control = get_viewport().gui_get_focus_owner()
	if not show and fo != null and inspect_form.is_ancestor_of(fo) and inspect_kind == kind and inspect_id == id:
		typing = true
	inspect_kind = kind
	inspect_id = id
	if show:
		right.visible = true
		if phone:
			left.visible = false
			_mark_tab()
		# looking at something closes the welcome card
		notice.visible = false
	_clear(inspect_actions)
	if not typing:
		_clear(inspect_form)
		_clear(inspect_top)
	var t: String = ""
	match kind:
		"sim":
			t = _sim_text(id)
			var c: Dictionary = w().cit(id)
			var watching: bool = w().watch_list.has(id)
			var following: bool = main.view.follow_cid == id
			# Watch puts them on your list and the camera on them, following along
			inspect_actions.add_child(_btn("Stop watching" if watching else "Watch", func():
				main.act({"kind": "watch", "citizen_id": id})
				if w().watch_list.has(id):
					main.follow_sim(id)
				elif main.view.follow_cid == id:
					main.follow_sim(-1)
				inspect("sim", id)))
			if watching:
				inspect_actions.add_child(_btn("Stop following" if following else "Follow", func():
					main.follow_sim(-1 if main.view.follow_cid == id else id)
					inspect("sim", id)))
			inspect_actions.add_child(_btn("Find", func(): main.focus_sim(id)))
		"biz":
			t = _biz_text(id)
			inspect_actions.add_child(_btn("Find", func(): main.focus_lot(int(w().biz(id)["lot"]))))
			var bz: Dictionary = w().biz(id)
			if not typing and not bz.is_empty():
				_biz_charts(bz)
			if not typing and LTRail.SHIPPERS.has(str(bz.get("type", ""))) and int(bz.get("lot", -1)) >= 0:
				var rd: float = LTRail.distance(w(), w().lot(int(bz["lot"])))
				var ship: String = "own rail spur, %d meters off the main line, since %s: about 7%% better on every load" % [int(bz.get("spur_m", 0)), LTCalendar.short(int(bz.get("spur_day", 0)))] if bool(bz.get("rail_spur", false)) else ("loads rail cars at the city's public loading track: about 4%% better than trucking, less the city's fee" if LTRail.ship_factor(w(), bz) > 1.0 else "by truck")
				inspect_form.add_child(_rtl("\n[b]SHIPPING[/b]\n%s by %s. The tracks are %d meters away.%s" % [str(LTRail.SHIPPERS[str(bz["type"])]).capitalize(), ship, int(rd), "" if bool(bz.get("rail_spur", false)) or rd > LTRail.REACH else " A spur would cost about %s." % _money(LTRail.spur_cost(w(), w().lot(int(bz["lot"]))))]))
			if not typing and bz.has("acres"):
				inspect_form.add_child(_rtl("[b]Farmland[/b] %d acres." % int(bz["acres"])))
			if not typing and bz.has("bplan") and int(bz["lot"]) >= 0:
				_biz_plans(w().lot(int(bz["lot"])), bz["bplan"], "THE BUILDING")
		"lot":
			t = _lot_text(id)
			main.view.select_lot(id)
			main.view.select_road(-1)
			var l: Dictionary = w().lot(id)
			if ["empty", "closed"].has(str(l["use"])) and str(l["owner_kind"]) != "city":
				var z: OptionButton = OptionButton.new()
				z.add_item("Rezone...")
				for zone in LTGeography.ZONES:
					if zone != str(l["zone"]):
						z.add_item(zone)
				z.item_selected.connect(func(i):
					if i > 0:
						var r: Dictionary = main.act({"kind": "zone_lot", "lot": id, "zone": z.get_item_text(i)})
						show_toast(str(r["message"]))
						inspect("lot", id))
				inspect_actions.add_child(z)
			if not typing:
				if str(l["use"]) == "civic":
					_civic_record(id)
				_lot_form(id)
				if str(l["use"]) == "house" and l.has("home"):
					_home_plans(l, l["home"], "THE HOUSE AS BUILT")
				elif str(l["use"]) == "apartment" and l.has("apt"):
					_apt_plans(l, l["apt"], "THE BUILDING AS BUILT")
		"road":
			t = _road_text(id)
			main.view.select_lot(-1)
			main.view.select_road(id)
			var rp: int = _road_project(id)
			if rp >= 0:
				inspect_actions.add_child(_btn("Contract", func(): inspect("proj", rp)))
			if not typing:
				_road_form(id)
		"proj":
			t = _proj_text(id)
			var pp: Dictionary = w().projects[id] if id >= 0 and id < w().projects.size() else {}
			if not pp.is_empty() and str(pp["ptype"]) == "road_build":
				inspect_actions.add_child(_btn("Find", func():
					main.view.focus_street(int(pp["street"]))
					main.view.select_road(int(pp["street"]))))
			elif not pp.is_empty() and int(pp["lot"]) >= 0:
				inspect_actions.add_child(_btn("Find", func(): main.focus_lot(int(pp["lot"]))))
			if not typing and not pp.is_empty():
				_contract_form(pp)
				var pbz: Dictionary = w().biz(int(pp.get("business_id", -1)))
				if not pbz.is_empty() and (pp.has("bplan") or pbz.has("bplan")):
					_biz_plans(w().lot(int(pp["lot"])), pp.get("bplan", pbz.get("bplan", {})), "THE PLANS")
				if pp.has("home") and int(pp["lot"]) >= 0:
					_home_plans(w().lot(int(pp["lot"])), pp["home"], "THE PLANS")
				elif pp.has("apt") and int(pp["lot"]) >= 0:
					_apt_plans(w().lot(int(pp["lot"])), pp["apt"], "THE PLANS")
		"pet":
			t = _pet_text(id)
		"landmark":
			t = _landmark_text(id)
		"animal":
			t = _animal_text(id)
		"debt":
			t = _debt_text(id)
			if not typing:
				_debt_charts(id)
	inspect_actions.add_child(_btn("Close", func():
		right.visible = false
		main.view.select_lot(-1)
		main.view.select_road(-1)))
	# documents (contracts, permits, petitions, deeds, loans) are shown on paper
	var doc: Array = _doc_for(kind, id)
	if doc.is_empty():
		right.remove_theme_stylebox_override("panel")
		inspect_text.remove_theme_color_override("default_color")
		inspect_text.text = t
	else:
		right.add_theme_stylebox_override("panel", _paper_style())
		inspect_text.add_theme_color_override("default_color", INK)
		inspect_text.text = _inkify(_letterhead(str(doc[0]), int(doc[4]) if doc.size() > 4 else id, str(doc[1]), int(doc[3]) if doc.size() > 3 else -1) + t + str(doc[2]))
		_ink_tree(inspect_form)
	_scroll_friendly(inspect_text.get_parent())


## A place that was here before the town, and its story.
func _landmark_text(id: int) -> String:
	var lr: Dictionary = LTLore.landmark(w(), id)
	if lr.is_empty():
		return "Nothing is known about this place."
	var t: String = "[font_size=22][b]%s[/b][/font_size]\n[color=#94600a]%s[/color]\n\n" % [lr["title"], lr["status"]]
	for f in lr["facts"]:
		t += "[color=#556274]%s[/color]  %s\n" % [f[0], f[1]]
	t += "\n[b]Its story[/b]\n"
	for line in lr["story"]:
		t += "%s\n\n" % line
	t += "[color=#556274]Every town's countryside has its own history. A new game tells new stories.[/color]"
	return t


## An animal and how it is doing.
func _animal_text(id: int) -> String:
	var kind: String = str(main.view.animal_kinds.get(id, ""))
	var a: Dictionary = LTLore.animal(w(), kind, id, main.hour)
	if a.is_empty():
		return "It ran off."
	var hc: String = "#1b7a45" if int(a["health"]) >= 70 else ("#d28e05" if int(a["health"]) >= 50 else "#c62828")
	var t: String = "[font_size=22][b]%s[/b][/font_size]\n\n" % a["title"]
	for f in a["facts"]:
		var v: String = str(f[1])
		if str(f[0]) == "Health":
			v = "[color=%s]%s[/color]" % [hc, v]
		t += "[color=#556274]%s[/color]  %s\n" % [f[0], v]
	t += "\n%s" % a["note"]
	return t


## [title, stamp, signature] when what is inspected is an official paper, else [].
func _doc_for(kind: String, id: int) -> Array:
	var ww: LTWorld = w()
	match kind:
		"proj":
			if id < 0 or id >= ww.projects.size():
				return []
			var p: Dictionary = ww.projects[id]
			var pd: Array = _proj_doc(p)
			var sig: String = _signature(true) if not bool(p["private"]) else _signature(false, "Permit issued by the town of %s to %s" % [ww.city["name"], str(p["developer"].get("name", "the owner"))])
			return [pd[0], pd[1], sig, int(p.get("created_day", -1))]
		"pet":
			if id < 0 or id >= ww.petitions.size():
				return []
			var pt: Dictionary = ww.petitions[id]
			var pdd: Array = _pet_doc(pt)
			return [pdd[0], pdd[1], "\n[color=%s]Signed by %d residents of %s.[/color]" % [INK_SOFT, pt["signers"].size(), ww.city["name"]] + _signature(true), int(pt.get("created_day", -1))]
		"lot":
			var l: Dictionary = ww.lot(id)
			if l.is_empty():
				return []
			var owned: bool = str(l["owner_kind"]) == "city"
			var rec: Array = l.get("record", [])
			return ["LAND RECORD AND DEED", "FILED", _signature(true) if owned else _signature(false, "Recorded by the town of %s" % ww.city["name"]), int(rec[0]["day"]) if not rec.is_empty() else int(l.get("built_day", -1))]
		"road":
			# the road record carries its contract's number and the contract's state;
			# a road the county built and keeps has no town contract at all
			for rp in ww.projects:
				if int(rp.get("street", -1)) == id and str(rp["ptype"]) == "road_build":
					var rs: String = {"draft": "DRAFT", "bidding": "OUT FOR BID", "review": "OUT FOR BID", "building": "UNDER WAY", "done": "BUILT", "cancelled": "CANCELLED"}.get(str(rp["status"]), "")
					return ["ROAD RECORD", rs, _signature(true), int(rp["created_day"]), int(rp["id"]) if rp.has("id") else ww.projects.find(rp)]
			return ["ROAD RECORD", "COUNTY ROAD", _signature(false, "Kept by the county"), -1, id]
		"debt":
			var dd: Dictionary = ww.debt(id)
			var paidoff: bool = not dd.is_empty() and str(dd["status"]) == "paid"
			return ["PROMISSORY NOTE" if dd.has("terms") else "LOAN RECORD", "PAID" if paidoff else "", _signature(false, "Signed by %s for %s" % [LTFinance.debtor_name(ww, dd), LTFinance.creditor_name(ww, dd)] if not dd.is_empty() else "Recorded by the lender"), int(dd.get("opened_day", -1))]
	return []


func _sim_text(id: int) -> String:
	var ww: LTWorld = w()
	var c: Dictionary = ww.cit(id)
	if c.is_empty():
		return "Nobody."
	var age: int = ww.age_years(c)
	var h: Dictionary = ww.hh(int(c["household"]))
	var t: String = "[font_size=19][b]%s[/b][/font_size]\n" % ww.full_name(c)
	var status: String = "alive"
	if not bool(c["alive"]):
		status = "died %s of %s" % [LTCalendar.short(int(c["death_day"])), c["death_cause"]]
	elif bool(c["left_town"]):
		status = "moved away"
	var arch: String = LTPeople.archetype(c)
	t += "%d, %s, %s. %s.\n%s\n" % [age, LTPeople.life_stage(ww, c).to_lower(), "woman" if str(c["sex"]) == "F" else "man", status.capitalize(), "Nothing unusual in their personality." if arch == "ordinary" else "Their personality reads like a %s." % arch]
	var home: String = "no home" if int(h["lot"]) < 0 else "%s at %s" % ["owns a home" if str(h["tenure"]) == "own" else "rents", lot_link(int(h["lot"]))]
	t += "Home: %s. Household of %d.\n" % [home, ww.household_members(h).size()]
	var job: Dictionary = c["job"]
	var jt: String = "no job"
	match str(job["kind"]):
		"outside":
			jt = "%s outside town, %s a day, drives to the next town" % [job["title"], _money(int(job["daily_wage"]))]
		"business":
			jt = "%s at %s, %s a day" % [job["title"], biz_link(int(job["employer"])), _money(int(job["daily_wage"]))]
		"owner":
			jt = "owns and runs %s" % biz_link(int(job["employer"]))
		"city":
			jt = "%s for the city, %s a day" % [job["title"], _money(int(job["daily_wage"]))]
	if age < 18:
		jt = "student at the %s" % c["student"] if str(c["student"]) != "none" else "too young for school"
		if str(c["student"]) == "dropout":
			jt = "dropped out of school"
	elif bool(c["retired"]):
		jt = "retired"
	elif str(job["kind"]) == "none":
		jt += ", looking for %d days" % int(c["days_unemployed"])
	t += "Work: %s.\n" % jt
	var ft: String = LTFreeTime.line(ww, c) if bool(c["alive"]) and not bool(c["left_town"]) else ""
	if ft != "":
		t += "Today: %s\n" % ft
	var doing: Array = []
	if not c.get("side_job", {}).is_empty():
		doing.append("extra work: %s until %s" % [c["side_job"].get("what", "extra shifts"), LTCalendar.short(int(c["side_job"]["until"]))])
	if not c.get("study", {}).is_empty():
		doing.append("night classes in %s until %s" % [c["study"]["skill"], LTCalendar.short(int(c["study"]["until"]))])
	if str(c.get("volunteer", "")) != "":
		doing.append("volunteers with %s" % LTChoices.VOLUNTEER_KINDS.get(str(c["volunteer"]), "a local group"))
	if bool(c.get("caregiver", false)):
		doing.append("looks after an aging parent")
	for bf in LTFoundations.boards_of(ww, id):
		doing.append("%s %s" % ["founded and runs" if int(bf["founder"]) == id else "sits on the board of", bf["name"]])
	if not doing.is_empty():
		t += "Also: %s.\n" % "; ".join(doing)
	if age >= 18:
		t += "Education %d.\n" % int(c["education"])
	else:
		t += "Education so far %d.\n" % int(c["education"])
	# family
	var fam: Array = []
	if int(c["spouse"]) >= 0:
		fam.append("spouse " + sim_link(int(c["spouse"])))
	for k in c["rel"]:
		var r: Dictionary = c["rel"][k]
		if str(r["kind"]) == "child":
			fam.append("child " + sim_link(int(k)))
		elif str(r["kind"]) == "parent":
			fam.append("parent " + sim_link(int(k)))
	if not fam.is_empty():
		t += "Family: %s.\n" % ", ".join(fam)
	var friends: Array = []
	for k in c["rel"]:
		var r2: Dictionary = c["rel"][k]
		if ["friend", "neighbor", "coworker", "employer", "employee", "acquaintance"].has(str(r2["kind"])):
			friends.append("%s (%s, trust %d)" % [sim_link(int(k)), r2["kind"], int(r2["trust"])])
	if not friends.is_empty():
		t += "Knows: %s.\n" % ", ".join(friends.slice(0, 8))
	# money and debt in plain words
	t += "\n[b]Money[/b]\nCash and savings %s. Credit: %s.\n" % [_money(ww.cash(c)), LTFinance.score_text(c)]
	var exp: Array = LTFinance.personal_exposure(ww, c)
	if exp.is_empty():
		t += "Owes nothing.\n"
	else:
		for d in exp:
			var whose: String = ""
			if str(d["debtor_kind"]) == "b":
				var b: Dictionary = ww.biz(int(d["debtor_id"]))
				if str(b["legal_form"]) == "sole":
					whose = " Business debt of %s, but as a sole owner it is theirs personally too." % biz_link(int(b["id"]))
				else:
					whose = " Debt of %s (an LLC). Theirs only because they signed a personal guarantee." % biz_link(int(b["id"]))
			elif d["joint"].has(id):
				whose = " A joint debt with %s. Both owe all of it." % sim_link(int(d["debtor_id"]))
			t += "- [url=debt:%d]%s[/url] to %s: %s left, %s a month, %s.%s\n" % [d["id"], str(d["type"]).replace("_", " "), LTFinance.creditor_name(ww, d), _money(int(d["balance"])), _money(LTFinance.min_due(d)), LTFinance.status_text(str(d["status"])), whose]
	for bid in c["owns"]:
		var bo: Dictionary = ww.biz(int(bid))
		if str(bo["legal_form"]) == "llc":
			t += "Owns %s as an LLC: its debts stay with the company unless they guaranteed them.\n" % biz_link(int(bid))
		else:
			t += "Owns %s as a sole proprietor: if it fails, its debts reach their house and savings.\n" % biz_link(int(bid))
	if not c["bk"].is_empty():
		t += "Bankruptcy: filed %s under %s, now %s.\n" % [LTCalendar.short(int(c["bk"]["filed"])), "liquidation" if int(c["bk"]["chapter"]) == 7 else "a repayment plan", c["bk"]["status"]]
	if c.has("estate"):
		var e: Dictionary = c["estate"]
		t += "Estate: %s in, %s paid to creditors, %s unpaid and lost by creditors, %s to heirs.\n" % [_money(int(e["assets"])), _money(int(e["paid"])), _money(int(e["unpaid"])), _money(int(e["to_heirs"]))]
	t += "Trust in the city: %d.\n" % int(c["trust_city"])
	var notes: Array = []
	if LTJustice.in_jail(ww, c):
		notes.append("[color=#c62828]In the county jail until %s.[/color]" % LTCalendar.short(int(c["jail_until"])))
	elif int(c.get("probation_until", -1)) > ww.day:
		notes.append("On probation until %s." % LTCalendar.short(int(c["probation_until"])))
	var rec: Array = []
	for r2 in c.get("record", []):
		rec.append("%s (%s)" % [LTJustice.CHARGES[r2["charge"]]["label"], LTCalendar.short(int(r2["day"]))])
	if not rec.is_empty() or int(c["theft_record"]) > 0:
		notes.append("Criminal record: %s." % (", ".join(rec) if not rec.is_empty() else "theft"))
	if not c.get("pregnant", {}).is_empty():
		notes.append("Expecting a baby around %s." % LTCalendar.short(int(c["pregnant"]["due"])))
	if int(c.get("leave_until", -1)) > ww.day:
		notes.append("On leave until %s." % LTCalendar.short(int(c["leave_until"])))
	if bool(c.get("depressed", false)):
		notes.append("Struggling with depression.")
	var ad: Dictionary = c.get("addiction", {})
	for k3 in ad:
		if float(ad[k3]) >= 30.0:
			notes.append("%s habit: %d of 100%s." % [{"alcohol": "Drinking", "gambling": "Gambling", "drugs": "Drug"}[k3], int(ad[k3]), ", an addiction" if float(ad[k3]) >= 60.0 else ""])
	if int(c.get("treatment_until", -1)) > ww.day:
		notes.append("In a treatment program until %s." % LTCalendar.short(int(c["treatment_until"])))
	if bool(c.get("disability", false)):
		notes.append("Has a lasting disability from an injury.")
	if int(c.get("mentored_by", -1)) >= 0:
		notes.append("Mentored by %s." % sim_link(int(c["mentored_by"])))
	if not notes.is_empty():
		t += "\n[b]Life right now[/b]\n" + "\n".join(notes) + "\n"
	# needs, traits, skills
	t += "\n[b]Needs[/b]  (happiness %d)\n" % int(LTPeople.happiness(c))
	for k in LTPeople.NEED_KEYS:
		t += "%s %s\n" % [str(k).replace("_", " ").rpad(15), _bar(float(c["needs"][k]))]
	if int(c["sick_days"]) > 0 or bool(c["chronic"]):
		t += "Health note: %s.\n" % (c["health_cond"] if str(c["health_cond"]) != "" else "chronic condition")
	t += "\n[b]Personality[/b]\n"
	var known: Array = LTLife.known_traits(ww, c)
	var tp: Array = []
	for k in LTPeople.TRAIT_KEYS:
		if known.has(k):
			tp.append("%s %d" % [k, int(c["traits"][k])])
	if tp.is_empty():
		t += "Too young to tell.\n"
	else:
		t += ", ".join(tp) + "\n"
		if tp.size() < LTPeople.TRAIT_KEYS.size():
			t += "[color=#556274]%d more still to find out, as you grow and choose.[/color]\n" % (LTPeople.TRAIT_KEYS.size() - tp.size())
	var sk: Array = LTPeople.SKILL_KEYS.duplicate()
	sk.sort_custom(func(a, b): return float(c["skills"][a]) > float(c["skills"][b]))
	var sp: Array = []
	for k in sk.slice(0, 5):
		# a skill shows once it is really there
		if float(c["skills"][k]) >= 10.0:
			sp.append("%s %d" % [k, int(c["skills"][k])])
	t += "[b]Best skills[/b]: %s\n" % (", ".join(sp) if not sp.is_empty() else "none yet")
	if not c["memory"].is_empty():
		var mm: Array = []
		for m in c["memory"]:
			mm.append(str(m["kind"]).replace("_", " "))
		t += "[b]Remembers[/b]: %s\n" % ", ".join(mm)
	t += "\n[b]History, newest first[/b]\n"
	var hist: Array = c["history"]
	for i in range(hist.size() - 1, maxi(-1, hist.size() - 61), -1):
		var e2: Dictionary = hist[i]
		t += "[color=#556274]%s[/color] %s%s%s\n" % [LTCalendar.short(maxi(1, int(e2["day"]))), "" if bool(e2["major"]) else "[color=#5f6b7c]", e2["text"], "" if bool(e2["major"]) else "[/color]"]
	return t


func _biz_text(id: int) -> String:
	var ww: LTWorld = w()
	var b: Dictionary = ww.biz(id)
	if b.is_empty():
		return "No business."
	var owners: Array = []
	for o in b["owners"]:
		owners.append(sim_link(int(o)))
	var t: String = "[font_size=19][b]%s[/b][/font_size]\n%s on %s. %s since %s.\n" % [b["name"], str(LTEconomy.tcfg(b["type"])["display"]), lot_link(int(b["lot"])), "Open" if str(b["status"]) == "open" else ("Building, not open yet" if str(b["status"]) == "building" else "Closed " + LTCalendar.short(int(b["closed_day"])) + ": " + str(b["close_reason"])), LTCalendar.short(maxi(1, int(b["opened_day"])))]
	if bool(b.get("home_based", false)):
		t += "Run from the owner's home.\n"
	if b.has("costs"):
		t += "Start up: %s.\n" % LTEconomy.costs_text(b["costs"])
	if str(b["status"]) == "building" and int(b.get("project_id", -1)) >= 0:
		t += "The building: [url=proj:%d]%s[/url].\n" % [int(b["project_id"]), ww.projects[int(b["project_id"])]["title"]]
	t += "Owner: %s. Legal form: %s.\n" % [", ".join(owners), "LLC, so its debts stay with the company unless the owner guaranteed them" if str(b["legal_form"]) == "llc" else "sole proprietorship, so the owner and the business are one legal pocket"]
	t += "Cash %s. Reputation %d. Condition %d, cleanliness %d.\n" % [_money(ww.biz_cash(b)), int(b["reputation"]), int(b["condition"]), int(b["cleanliness"])]
	if str(b["type"]) != "landlord":
		t += "Staff (%d of %d wanted): " % [b["staff"].size(), b["target_staff"]]
		var st: Array = []
		for sid in b["staff"]:
			st.append(sim_link(int(sid)))
		t += ("none" if st.is_empty() else ", ".join(st)) + ". Pays %s a day.\n" % _money(int(b["wage"]))
	if ["grocery", "cafe", "general_store"].has(str(b["type"])):
		t += "Stock on the shelves: %d units. Prices %d%% of the outside supermarket. Supplier: %s.\nCustomers today %d. Average customer experience %d.\n" % [int(b["stock"]), int(float(b["price_level"]) * 100.0), b["supplier"], b["customers_today"], int(b["experience_avg"])]
	elif str(b["type"]) == "farm":
		t += "Produce in storage: %d units. Sells to town first, surplus to the outside co-op.\n" % int(b["produce"])
	elif str(b["type"]) == "construction":
		t += "Public jobs done %d. Crew quality %d.\n" % [b["jobs_done"], int(float(b["crew_quality"]) * 100.0)]
	if bool(b.get("unlicensed", false)):
		t += "[color=#c62828]Running without a business license.[/color]\n"
	if float(b.get("pollution", 0.0)) > 0.05:
		t += "Pollution reaching nearby homes: %.2f.\n" % float(b["pollution"])
	if str(b["type"]) == "bank":
		t += "Loans made: %d.\n" % int(b.get("loans_made", 0))
	if bool(b["free_lot"]) or int(b["tax_break_until"]) > ww.day:
		t += "City incentives: %s%s.\n" % ["free lot " if bool(b["free_lot"]) else "", "no business tax until " + LTCalendar.short(int(b["tax_break_until"])) if int(b["tax_break_until"]) > ww.day else ""]
	var ph: Array = b["month_profit_hist"]
	if not ph.is_empty():
		var pp: Array = []
		for v in ph.slice(maxi(0, ph.size() - 6)):
			pp.append(_money(int(v)))
		t += "Profit by month: %s.\n" % ", ".join(pp)
	var ds: Array = LTFinance.debts_of(ww, "b", id)
	if not ds.is_empty():
		t += "\n[b]Debts[/b]\n"
		for d in ds:
			t += "- [url=debt:%d]%s[/url] to %s: %s, %s.%s\n" % [d["id"], str(d["type"]).replace("_", " "), LTFinance.creditor_name(ww, d), _money(int(d["balance"])), LTFinance.status_text(str(d["status"])), " Personally guaranteed by %s." % sim_link(int(d["guarantor"])) if int(d["guarantor"]) >= 0 else ""]
	if str(b["start_reason"]) != "":
		t += "\n[b]Why it started[/b]\n%s\n" % b["start_reason"]
	t += "\n[b]History, newest first[/b]\n"
	var hist: Array = b["history"]
	for i in range(hist.size() - 1, maxi(-1, hist.size() - 41), -1):
		t += "[color=#556274]%s[/color] %s\n" % [LTCalendar.short(maxi(1, int(hist[i]["day"]))), hist[i]["text"]]
	return t


func _lot_text(id: int) -> String:
	var ww: LTWorld = w()
	var l: Dictionary = ww.lot(id)
	var t: String = "[font_size=19][b]Lot %d[/b][/font_size]\n%s. Zoned %s. Value %s.\n" % [id + 1, LTGeography.lot_street(ww, id)["name"], l["zone"], _money(int(l["value"]))]
	var owner: String = "the city"
	match str(l["owner_kind"]):
		"sim":
			owner = sim_link(int(l["owner_id"]))
		"business":
			owner = biz_link(int(l["owner_id"]))
		"outside":
			owner = "an outside owner"
	t += "Owner: %s.\n" % owner
	match str(l["use"]):
		"house", "apartment":
			t += "%s. Condition %d.\n" % [str(l["use"]).capitalize(), int(l["condition"])]
			if l.has("home"):
				t += "The house: %s.\n" % LTGeography.home_text(l["home"])
			for hb in ww.businesses:
				if int(hb["lot"]) == id and bool(hb.get("home_based", false)) and str(hb["status"]) == "open":
					t += "Run from here: %s.\n" % biz_link(int(hb["id"]))
			var aspec: Dictionary = l.get("apt", {})
			if not aspec.is_empty():
				var occ: int = 0
				for u in l["units"]:
					if int(u) >= 0:
						occ += 1
				t += "%s. %d of %d homes rented. Rents %s.\n" % [LTApartments.text(aspec), occ, l["units"].size(), LTApartments.rent_range(aspec)]
			t += "Who lives here:\n"
			for ui in l["units"].size():
				var u = l["units"][ui]
				var ulabel: String = (LTApartments.unit_label(aspec, ui) + ": ") if not aspec.is_empty() else ""
				if int(u) < 0:
					var er: int = LTApartments.rent_for(ww, l, ui)
					t += "- %sempty%s\n" % [ulabel, ", rent %s" % _money(er) if er > 0 else ""]
				else:
					var hh: Dictionary = ww.hh(int(u))
					var ms: Array = []
					for m in ww.household_members(hh):
						ms.append(sim_link(int(m["id"])))
					t += "- %s%s%s\n" % [ulabel, ", ".join(ms), " (rent %s)" % _money(int(hh["rent"])) if str(hh["tenure"]) == "rent" else ""]
		"business", "closed":
			t += "Business: %s.\n" % biz_link(int(l["ref"]))
		"civic":
			t += "City %s.\n" % str(l["building"]).replace("_", " ")
		"mayor_house":
			t += "The mayor's house. %s lives here.\n" % w().player.get("name", "The mayor")
		"site", "reserved":
			var lp: Dictionary = ww.projects[int(l["ref"])]
			t += "Project: [url=proj:%d]%s[/url].\n" % [int(l["ref"]), lp["title"]]
			if lp.has("home"):
				t += "Being built: %s, %s.\n" % [LTGeography.home_text(lp["home"]), _money(int(lp["raw_cost"]))]
		"empty":
			t += "Empty. You can rezone it. A Sim may build here if the zone fits what they want.\n"
	if str(l["zone"]) == "commercial" and str(l["use"]) == "empty":
		t += "Lease if a business opens here: %s a month (about 6%% of the land's value a year)%s.\n" % [_money(LTCivic.lot_rent(ww, id)), ", lease only" if bool(l.get("lease_only", false)) else ", or a business may buy it"]
	if ["business", "closed"].has(str(l["use"])) and int(l.get("ref", -1)) >= 0:
		var lb: Dictionary = ww.biz(int(l["ref"]))
		if not lb.is_empty():
			if str(l.get("owner_kind", "")) == "business" and int(l.get("owner_id", -1)) == int(lb["id"]):
				t += "The business owns this land: no lease.\n"
			elif bool(lb.get("free_lot", false)):
				t += "The city lets the business use this land free, as an incentive.\n"
			elif LTEconomy.leases_lot(ww, lb):
				t += "Leased from the city: %s a month.\n" % _money(LTCivic.lot_rent(ww, id) * (3 if bool(lb.get("building_lease", false)) else 1))
	t += "Size: %d by %d feet.\n" % [int(LTGeography.lot_frontage(l) * 3.28), int(LTGeography.lot_depth(l) * 3.28)]
	if l.has("for_sale"):
		t += "For sale by its owner: %s.\n" % _money(int(l["for_sale"]))
	for rec in l.get("record", []):
		t += "%s: %s\n" % [LTCalendar.short(int(rec["day"])), rec["text"]]
	return t


func _proj_text(id: int) -> String:
	var ww: LTWorld = w()
	if id < 0 or id >= ww.projects.size():
		return "No project."
	var p: Dictionary = ww.projects[id]
	var t: String = "[font_size=19][b]%s[/b][/font_size]\nStatus %s. Ceiling %s.\n" % [p["title"], p["status"], _money(int(p["ceiling"]))]
	if p.has("spec") and not bool(p["private"]):
		t += "Terms: %s.\n" % LTProjects.spec_text(p)
	if int(p.get("penalty_paid", 0)) > 0:
		t += "Late penalties collected: %s.\n" % _money(int(p["penalty_paid"]))
	if int(p["petition_id"]) >= 0:
		t += "Came from the petition [url=pet:%d]%s[/url].\n" % [p["petition_id"], ww.petitions[int(p["petition_id"])]["title"]]
	if str(p["winner_name"]) != "":
		t += "Contractor %s. Price %s plus %s in change orders. Paid so far %s.\n" % [p["winner_name"], _money(int(p["price"])), _money(int(p["change_orders"])), _money(int(p["paid"]))]
	if str(p["status"]) == "done":
		t += "Quality %d of 100. Warranty until %s.\n" % [int(float(p["quality"]) * 100.0), LTCalendar.short(int(p["warranty_until"]))]
	t += "\n[b]Paper trail[/b]\n"
	for e in p["events"]:
		t += "[color=#556274]%s[/color] %s\n" % [LTCalendar.short(maxi(1, int(e["day"]))), e["text"]]
	return t


## Where a petition's project goes: the signers' suggestion, or once it is
## approved, the lot the project was actually placed on.
func _pet_site(p: Dictionary) -> String:
	var pid: int = int(p.get("project_id", -1))
	if pid >= 0 and pid < w().projects.size():
		var pr: Dictionary = w().projects[pid]
		var lid: int = int(pr.get("lot", -1)) if not LTProjects.is_road(str(pr["ptype"])) else -1
		if lid >= 0 and not w().lot(lid).is_empty():
			return "Built on: %s" % lot_link(lid)
		return "Placed by the mayor: %s" % ("[url=proj:%d]the project[/url]" % pid)
	if str(p["kind"]) == "road" or int(p.get("site", -1)) < 0:
		var st: String = str(p.get("site_text", ""))
		return "Suggested site: %s" % (st if st != "" and st != "no site" else "none given, the mayor chooses")
	return "Suggested site: %s" % lot_link(int(p["site"]))


func _pet_text(id: int) -> String:
	var ww: LTWorld = w()
	var p: Dictionary = ww.petitions[id]
	var t: String = "[font_size=19][b]%s[/b][/font_size]\nStatus: %s.\n%s\n" % [p["title"], p["status"], p["why"]]
	t += "Started by %s. %s.\nSigned by (%d): " % [sim_link(int(p["starter"])), _pet_site(p), p["signers"].size()]
	var ss: Array = []
	for s in p["signers"]:
		ss.append(sim_link(int(s)))
	t += ", ".join(ss) + "\n"
	if str(p["response"]) != "":
		t += "Your answer: %s %s\n" % [str(p["response"]).replace("_", " "), p["response_reason"]]
	for o in p["outcome"]:
		t += "%s\n" % o
	return t


## The numbers at the top of a loan: tiles, this month's payment split, the balance
## over the life of the loan and what each year pays in principal and interest.
func _debt_charts(id: int) -> void:
	var ww: LTWorld = w()
	var d: Dictionary = ww.debt(id)
	if d.is_empty():
		return
	var cash: Callable = func(v): return _short_money(int(v))
	var t: Dictionary = d.get("terms", {})
	var tiles: GridContainer = _cols(inspect_top, 2)
	var left: int = maxi(0, int(t.get("amort", d["term"])) - int(t.get("months_paid", 0)))
	var payoff: String = LTCalendar.short(ww.day + left * 30) if left > 0 and str(d["status"]) != "paid" else ("paid off" if str(d["status"]) == "paid" else "-")
	for kr in [["Balance owed", [int(d["original"]), int(d["balance"])], cash, false, 0], ["Interest rate", [float(t.get("start_rate", d["rate"])), float(d["rate"])], func(v): return "%.2f%%" % (float(v) * 100.0), false, 1],
			["Monthly payment", [int(d["payment"]) + int(t.get("ins_month", 0) if float(t.get("insurance", 0.0)) > 0.0 else 0)], cash, false, 0], ["Paid so far", [int(d["paid_total"])], cash, true, 2]]:
		var tile: Control = DashScript.new()
		tiles.add_child(tile)
		tile.as_kpi(str(kr[0]), kr[1], kr[2], bool(kr[3]), DashScript.SERIES[int(kr[4])])
	inspect_top.add_child(_lbl("APR %s   Paid off by %s" % ["%.2f%%" % (float(t["apr"]) * 100.0) if t.has("apr") else "-", payoff], 13, LTPal.SUB))
	if str(d["status"]) == "paid" or int(d["term"]) <= 0:
		return
	# this month's payment: how much goes to interest and how much repays the loan
	var it: int = int(float(d["balance"]) * float(d["rate"]) / 12.0)
	var io: bool = int(t.get("months_paid", 0)) < int(t.get("io_months", 0))
	var pr: int = 0 if io else maxi(0, int(d["payment"]) - it)
	var parts: Array = [pr, it]
	var names: Array = ["Principal", "Interest"]
	if float(t.get("insurance", 0.0)) > 0.0:
		parts.append(int(t.get("ins_month", 0)))
		names.append("Mortgage insurance")
	var dn: Control = DashScript.new()
	inspect_top.add_child(dn)
	dn.as_donut("Where this month's payment goes", parts, names, cash)
	if not t.is_empty():
		var sch: Array = LTLoans.schedule(d)
		var bals: Array = sch[0]
		var labels: Array = []
		for i in bals.size():
			labels.append("Month %d" % i)
		var ch: Control = DashScript.new()
		inspect_top.add_child(ch)
		ch.as_line("Balance as scheduled", bals, labels, cash, DashScript.SERIES[0])
		var yrs: Array = sch[1]
		var bars: Control = DashScript.new()
		inspect_top.add_child(bars)
		bars.as_bars("Each year: principal and interest paid", yrs.slice(0, 10) if yrs.size() > 10 else yrs, ["Principal", "Interest"], cash)


func _debt_text(id: int) -> String:
	var ww: LTWorld = w()
	var d: Dictionary = ww.debt(id)
	if d.is_empty():
		return "No debt."
	var t: Dictionary = d.get("terms", {})
	var title: String = str(t.get("name", str(d["type"]).replace("_", " ").capitalize()))
	var s: String = "[font_size=19][b]%s[/b][/font_size]\n" % title
	s += "Borrower %s. Lender %s.%s\n" % [LTFinance.debtor_name(ww, d), LTFinance.creditor_name(ww, d), " Personally guaranteed by %s." % sim_link(int(d["guarantor"])) if int(d["guarantor"]) >= 0 else ""]
	s += "Signed %s. Status: [b]%s[/b].\n" % [LTCalendar.short(maxi(1, int(d["opened_day"]))), LTFinance.status_text(str(d["status"]))]
	s += "\n[b]Terms[/b]\n"
	s += "Amount borrowed %s. Owed now %s.\n" % [_money(int(d["original"])), _money(int(d["balance"]))]
	if t.is_empty():
		s += "Rate %.2f%%. %s\n" % [float(d["rate"]) * 100.0, "Payment %s a month for %d months." % [_money(int(d["payment"])), int(d["term"])] if int(d["term"]) > 0 else "A revolving balance, minimum payment due monthly."]
	else:
		var rt: String = "Fixed at %.2f%%" % (float(d["rate"]) * 100.0)
		if str(t["rate_type"]) == "arm":
			rt = "Adjustable: started at %.2f%%, now %.2f%%. Fixed for %d years, then resets every year to the market rate plus %.2f%%, at most %d%% a year and %d%% over the life of the loan" % [float(t["start_rate"]) * 100.0, float(d["rate"]) * 100.0, int(t["fixed_months"]) / 12, LTLoans.ARM_MARGIN * 100.0, int(LTLoans.ARM_CAP_LATER * 100.0), int(LTLoans.ARM_CAP_LIFE * 100.0)]
		s += "Interest: %s. APR %.2f%% (the true yearly cost with fees).\n" % [rt, float(t["apr"]) * 100.0]
		s += "Term %d years%s.\n" % [int(t["term"]) / 12, ", payments figured over %d years with a balloon of about %s due at the end" % [int(t["amort"]) / 12, _money(int(t.get("balloon_amount", 0)))] if bool(t.get("balloon", false)) else ""]
		if int(t["io_months"]) > 0:
			s += "Interest only for the first %d months (%s a month), then %s a month.\n" % [int(t["io_months"]), _money(int(t.get("io_payment", 0))), _money(int(t["pi"]))]
		else:
			s += "Principal and interest %s a month.\n" % _money(int(d["payment"]))
		if float(t.get("insurance", 0.0)) > 0.0:
			s += "Mortgage insurance %s a month (%.2f%% a year)%s.\n" % [_money(int(t["ins_month"])), float(t["insurance"]) * 100.0, ", for the life of the loan (FHA)" if float(t["insurance"]) >= 0.0055 else ", until the loan is down to 78% of the home's value"]
		s += "Late fee 5%% of the payment after a %d day grace period, at most %s by city law.\n" % [LTLoans.GRACE_DAYS, _money(int(ww.city["laws"].get("late_fee_cap", 3500)))]
		var pp: String = str(t.get("prepay_penalty", "none"))
		s += "Paying early: %s.\n" % ("no penalty" if pp == "none" else "a penalty of 3% of what is paid early in the first year, 2% in the second, 1% in the third")
		if int(t.get("extra_paid", 0)) > 0:
			s += "Extra principal paid so far: %s.\n" % _money(int(t["extra_paid"]))
		s += "Payments made: %d of %d.\n" % [int(t["months_paid"]), int(t["amort"]) if not bool(t.get("balloon", false)) else int(t["term"])]
		s += "\n[b]Closing costs[/b]\n"
		for ln in t.get("fees", []):
			s += "%s   %s\n" % [ln[0], _money(int(ln[1]))]
		s += "[b]Total %s[/b]\n" % _money(int(t.get("fee_total", 0)))
	if str(d["secured_by"]) != "":
		s += "\nSecured by the %s%s.\n" % [d["secured_by"], " (%s)" % lot_link(int(d["collateral_lot"])) if int(d["collateral_lot"]) >= 0 else ""]
	if not bool(d["dischargeable"]):
		s += "Bankruptcy cannot erase this kind of debt.\n"
	var offers: Array = d.get("offers", [])
	if offers.size() > 1:
		s += "\n[b]What the bank offered[/b]\n"
		for o in offers:
			s += "%s%s: %.2f%%, APR %.2f%%, %s a month, %s at closing, %s interest in all%s\n" % ["[b]" if bool(o["chosen"]) else "", o["name"], float(o["rate"]) * 100.0, float(o["apr"]) * 100.0, _money(int(o["payment"])), _money(int(o["fee_total"])), _money(int(o["total_interest"])), "  (chosen)[/b]" if bool(o["chosen"]) else ""]
	if str(d.get("choice", "")) != "":
		s += "[b]Why this one:[/b] %s.\n" % (str(d["choice"]).substr(0, 1).to_upper() + str(d["choice"]).substr(1))
	s += "\n[b]Paper trail[/b]\n"
	for i in range(d["history"].size() - 1, -1, -1):
		var e: Dictionary = d["history"][i]
		s += "[color=#7a6a52]%s[/color] %s\n" % [LTCalendar.short(maxi(1, int(e["day"]))), e["text"]]
	return s

func _road_project(street_id: int) -> int:
	var best: int = -1
	for p in w().projects:
		if int(p["street"]) == street_id and LTProjects.is_road(str(p["ptype"])) and str(p["status"]) != "cancelled":
			best = int(p["id"])
	return best


func _road_len(m: float) -> String:
	return "%d m (%d ft)" % [int(round(m)), int(round(m * 3.281))]


func _road_text(id: int) -> String:
	var ww: LTWorld = w()
	if id < 0 or id >= ww.streets.size():
		return "No road."
	var st: Dictionary = ww.streets[id]
	# lengths in metres (and feet), from the segments themselves, not a count of grid steps
	var planned: float = 0.0
	var built: float = 0.0
	for sid in st["segments"]:
		var sg: Dictionary = ww.roads[int(sid)]
		if bool(sg.get("removed", false)):
			continue
		var ln: float = LTGeography.GRID
		if sg.has("a") and sg.has("b"):
			ln = LTGeography.node_pos(ww, int(sg["a"])).distance_to(LTGeography.node_pos(ww, int(sg["b"])))
		if bool(sg.get("planned", false)):
			planned += ln
		else:
			built += ln
	var t: String = "[font_size=19][b]%s[/b][/font_size]\n" % st["name"]
	if str(st["kind"]) == "highway":
		return t + "Northland State Highway 12: two lanes, one each way, with white edge lines and paved shoulders. It runs edge to edge, 55 mph out on the prairie and 30 through town. The state highway department keeps it up, not the city. Every trip out of town uses it.\n"
	if str(st["kind"]) == "county":
		var fm: Array = LTTerrain.landmarks(ww)
		var fi: int = int(st.get("farm", -1))
		var who: String = str(fm[fi]["name"]).capitalize() if fi >= 0 and fi < fm.size() else "a farm"
		return t + "A gravel township road out to the %s, older than the town. The township grades it, not the city. Farm families drive it to town to shop. A town street can meet it, and lots can be plotted facing it.\n" % who
	if built > 0.0:
		t += "%s built. Condition %d of 100, quality %d of 100.\n" % [_road_len(built), int(LTGeography.street_condition(ww, id)), int(LTGeography.street_quality(ww, id) * 100.0)]
		var feat: Array = []
		if st.has("width"):
			feat.append(str(LTProjects.WIDTHS[str(st["width"])]["label"]))
		if st.has("surface"):
			feat.append(str(LTProjects.SURFACES[str(st["surface"])]["label"]).to_lower())
		if bool(st.get("sidewalks", false)):
			feat.append("sidewalks")
		if bool(st.get("lights", false)):
			feat.append("streetlights")
		if not feat.is_empty():
			t += "Built as: %s.\n" % ", ".join(feat)
	var pid: int = _road_project(id)
	if planned > 0.0:
		var drafted: bool = pid >= 0 and str(ww.projects[pid]["status"]) == "draft"
		t += "%s %s.\n" % [_road_len(planned), "drawn on your plan only" if drafted else "staked out and waiting to be built"]
	if pid >= 0:
		var p: Dictionary = ww.projects[pid]
		t += "Project: [url=proj:%d]%s[/url], %s.\n" % [pid, p["title"], _status_words(p)]
	return t


func _status_words(p: Dictionary) -> String:
	match str(p["status"]):
		"draft":
			return "a draft, not out to bid yet"
		"bidding":
			return "out to bid until %s" % LTCalendar.short(int(p["bid_close_day"]))
		"review":
			return "bids are in and waiting for you"
		"building":
			return "being built by %s, %d%% done" % [p["winner_name"], int(float(p["progress"]) * 100.0)]
		"done":
			return "finished %s" % LTCalendar.short(int(p["done_day"]))
	return str(p["status"])


func _road_form(street_id: int) -> void:
	var ww: LTWorld = w()
	if street_id < 0 or street_id >= ww.streets.size() or str(ww.streets[street_id]["kind"]) == "highway" or str(ww.streets[street_id]["kind"]) == "county":
		return
	var pid: int = _road_project(street_id)
	if pid >= 0 and str(ww.projects[pid]["ptype"]) == "road_build":
		_contract_form(ww.projects[pid])


func _form_row(label: String, ctl: Control) -> void:
	var hb: HBoxContainer = HBoxContainer.new()
	var l: Label = _lbl(label, 14)
	l.custom_minimum_size = Vector2(120, 0)
	hb.add_child(l)
	ctl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(ctl)
	inspect_form.add_child(hb)


func _opt(items: Array, selected: int, cb: Callable) -> OptionButton:
	var o: OptionButton = OptionButton.new()
	for it in items:
		o.add_item(str(it))
	o.select(selected)
	o.item_selected.connect(cb)
	# long choices are trimmed on the button (the full text shows in the list)
	o.clip_text = true
	o.custom_minimum_size = Vector2(120, 0)
	return o


func _edit_project(pid: int, changes: Dictionary) -> void:
	var r: Dictionary = main.act({"kind": "edit_project", "project_id": pid, "changes": changes})
	show_toast(str(r["message"]))
	inspect(inspect_kind, inspect_id)


const DEADLINES: Array = [0, 30, 60, 90, 120, 180, 270, 365]


## The contract the mayor writes before a project is signed: what to build, how
## well, how fast, and the most the city will pay.
func _contract_form(p: Dictionary) -> void:
	var pid: int = int(p["id"])
	var editable: bool = LTProjects.spec_editable(p)
	inspect_form.add_child(_sep())
	inspect_form.add_child(_h("Contract"))
	if not p.has("spec"):
		inspect_form.add_child(_rtl("[color=#556274]This project was written before contracts had details.[/color]"))
		return
	if bool(p["private"]):
		inspect_form.add_child(_rtl("[color=#556274]A private job. %s wrote the contract, not the city.[/color]" % str(p["developer"].get("name", "The owner")).capitalize()))
		return
	var sp: Dictionary = p["spec"]
	if str(p["ptype"]) == "road_build":
		var nm: LineEdit = LineEdit.new()
		nm.text = str(w().streets[int(p["street"])]["name"])
		nm.max_length = 40
		nm.text_submitted.connect(func(tx): _edit_project(pid, {"name": tx}))
		nm.focus_exited.connect(func():
			if nm.text != str(w().streets[int(p["street"])]["name"]):
				_edit_project(pid, {"name": nm.text}))
		_form_row("Road name", nm)
	if not editable:
		inspect_form.add_child(_rtl("Terms: %s. Budget ceiling %s.\n[color=#556274]The contract is signed, so its terms are fixed. Only the name can change.[/color]" % [LTProjects.spec_text(p), _money(int(p["ceiling"]))]))
		return
	if str(p["ptype"]) == "road_build":
		var sk: Array = LTProjects.SURFACES.keys()
		var sl: Array = []
		for k in sk:
			sl.append("%s (%s)" % [LTProjects.SURFACES[k]["label"], LTProjects.SURFACES[k]["note"]])
		_form_row("Surface", _opt(sl, sk.find(str(sp["surface"])), func(i): _edit_project(pid, {"surface": sk[i]})))
		var wk: Array = LTProjects.WIDTHS.keys()
		var wl: Array = []
		for k in wk:
			wl.append(LTProjects.WIDTHS[k]["label"])
		_form_row("Width", _opt(wl, wk.find(str(sp["width"])), func(i): _edit_project(pid, {"width": wk[i]})))
		var sw: CheckBox = CheckBox.new()
		sw.text = "Sidewalks (+%d%%, families like them)" % int(LTProjects.SIDEWALK_COST * 100.0)
		sw.button_pressed = bool(sp["sidewalks"])
		sw.toggled.connect(func(on): _edit_project(pid, {"sidewalks": on}))
		inspect_form.add_child(sw)
		var lt: CheckBox = CheckBox.new()
		lt.text = "Streetlights (+%d%%, safer at night)" % int(LTProjects.LIGHTS_COST * 100.0)
		lt.button_pressed = bool(sp["lights"])
		lt.toggled.connect(func(on): _edit_project(pid, {"lights": on}))
		inspect_form.add_child(lt)
	else:
		var gk: Array = LTProjects.GRADES.keys()
		var gl: Array = []
		for k in gk:
			gl.append(LTProjects.GRADES[k]["label"])
		_form_row("Materials", _opt(gl, gk.find(str(sp.get("grade", "standard"))), func(i): _edit_project(pid, {"grade": gk[i]})))
	var dl: Array = []
	for d in DEADLINES:
		dl.append("No deadline" if int(d) == 0 else "Within %d days" % int(d))
	var di: int = DEADLINES.find(int(sp["deadline"]))
	_form_row("Deadline", _opt(dl, maxi(0, di), func(i): _edit_project(pid, {"deadline": DEADLINES[i]})))
	if int(sp["deadline"]) > 0:
		var pen: CheckBox = CheckBox.new()
		pen.text = "Late penalty (%.1f%% of the price a day, up to 20%%)" % (LTProjects.LATE_PENALTY * 100.0)
		pen.button_pressed = bool(sp["penalty"])
		pen.toggled.connect(func(on): _edit_project(pid, {"penalty": on}))
		inspect_form.add_child(pen)
	var ce: SpinBox = SpinBox.new()
	ce.min_value = 1
	ce.max_value = 100000
	ce.step = 1
	ce.prefix = "$"
	ce.suffix = "k"
	ce.value = roundf(float(int(p["ceiling"])) / 100000.0)
	ce.get_line_edit().text_submitted.connect(func(_tx): ce.apply())
	ce.value_changed.connect(func(v): _edit_project(pid, {"ceiling": int(v) * 100000}))
	_form_row("Budget ceiling", ce)
	var auto: Button = _btn("Use the suggested ceiling", func(): _edit_project(pid, {"ceiling": 0}), "Estimate plus 10%: room for an honest bid, not a blank check.")
	auto.disabled = not bool(p.get("ceiling_set", false))
	inspect_form.add_child(auto)
	var est: String = "The work itself, materials and labor: about %s and %d days. Contractors add overhead and profit, so expect bids near %s. The suggested ceiling is that plus 10%%." % [_money(int(p["base_cost"])), int(p["base_days"]), _money(int(float(p["base_cost"]) * 1.32))]
	if int(sp["deadline"]) > 0 and int(sp["deadline"]) < int(p["base_days"]):
		est += " The deadline is tighter than that, so expect rush pricing."
	if str(p["status"]) == "draft":
		est += "\n[color=#94600a]Draft. Contractors cannot see this until you press Go live. Bidding then runs %d days.[/color]" % LTProjects.BID_DAYS
	elif str(p["status"]) == "review":
		est += "\n[color=#94600a]Bids are in. Changing a term sends it back out to bid.[/color]"
	else:
		est += "\nBids close %s." % LTCalendar.short(int(p["bid_close_day"]))
	inspect_form.add_child(_rtl(est))
	if str(p["status"]) == "draft":
		var gl: Button = _go_live_btn(pid)
		gl.custom_minimum_size = Vector2(0, 44)
		inspect_form.add_child(gl)
	var hb: HBoxContainer = HBoxContainer.new()
	if str(p["status"]) == "review" and not bool(p["private"]):
		# the bids right here, side by side, to compare and award
		inspect_form.add_child(_lbl("The bids", 16))
		inspect_form.add_child(_bid_compare(p, 2))
	hb.add_child(_btn("Delete draft" if str(p["status"]) == "draft" else "Cancel project", func():
		show_toast(str(main.act({"kind": "cancel_project", "project_id": pid})["message"]))
		inspect(inspect_kind, inspect_id)))
	inspect_form.add_child(hb)


func _go_live_btn(pid: int) -> Button:
	var b: Button = _btn("Go live", func():
		var r: Dictionary = main.act({"kind": "go_live", "project_id": pid})
		show_toast(str(r["message"]))
		if bool(r.get("ok", false)):
			main.sound.chime("good")
		inspect(inspect_kind, inspect_id)
		refresh_tab(), "Send this contract out to bid. Contractors will see it and bid on these terms.")
	LTPal.primary(b)
	return b


const PRICE_PCTS: Array = [50, 75, 100, 125, 150, 200]


## Details of city lots the mayor still owns: zone, asking price, hold, name.
## Lots plotted in one stroke can be changed together.
func _lot_form(id: int) -> void:
	var ww: LTWorld = w()
	var l: Dictionary = ww.lot(id)
	if l.is_empty() or str(l["owner_kind"]) != "city" or not ["empty", "closed"].has(str(l["use"])):
		return
	var group: Array = LTGeography.plot_group_lots(ww, int(l.get("plot_group", 0)))
	inspect_form.add_child(_sep())
	inspect_form.add_child(_h("Lot details"))
	var all: CheckBox = CheckBox.new()
	all.text = "Apply to all %d lots plotted together" % group.size()
	all.button_pressed = _lot_all
	all.visible = group.size() > 1
	all.toggled.connect(func(on): _lot_all = on)
	inspect_form.add_child(all)
	var ids: Callable = func() -> Array: return group if (_lot_all and group.size() > 1) else [id]
	var zs: Array = []
	for z in LTGeography.ZONES:
		zs.append(z)
	_form_row("Zone", _opt(zs, zs.find(str(l["zone"])), func(i): _edit_lots(ids.call(), {"zone": zs[i]})))
	var pl: Array = []
	for pc in PRICE_PCTS:
		pl.append("%d%% of value (%s)" % [int(pc), _money(int(float(l["value"]) * float(pc) / 100.0))])
	var pi: int = PRICE_PCTS.find(int(l.get("price_pct", 100)))
	_form_row("Asking price", _opt(pl, maxi(0, pi), func(i): _edit_lots(ids.call(), {"price_pct": PRICE_PCTS[i]})))
	var hold: CheckBox = CheckBox.new()
	hold.text = "Hold for the city (not for sale or lease)"
	hold.button_pressed = bool(l.get("hold", false))
	hold.toggled.connect(func(on): _edit_lots(ids.call(), {"hold": on}))
	inspect_form.add_child(hold)
	var lease: CheckBox = CheckBox.new()
	lease.text = "Lease only: a business may rent it from the city but never buy it"
	lease.button_pressed = bool(l.get("lease_only", false))
	lease.toggled.connect(func(on): _edit_lots(ids.call(), {"lease_only": on}))
	inspect_form.add_child(lease)
	var nm: LineEdit = LineEdit.new()
	nm.text = str(l["name"])
	nm.placeholder_text = "a name for the map, optional"
	nm.max_length = 40
	nm.text_submitted.connect(func(tx): _edit_lots([id], {"name": tx}))
	nm.focus_exited.connect(func():
		if nm.text != str(w().lot(id)["name"]):
			_edit_lots([id], {"name": nm.text}))
	_form_row("Name", nm)
	var note: String = "Cheaper lots sell first. Above full value, many families keep looking."
	if str(l["zone"]) == "commercial":
		note += " A business here would lease it for %s a month." % _money(LTCivic.lot_rent(ww, id))
	inspect_form.add_child(_rtl("[color=#556274]%s[/color]" % note))
	inspect_form.add_child(_btn("Return to prairie", func():
		var r: Dictionary = main.act({"kind": "unplot", "lot": id})
		show_toast(str(r["message"]))
		if bool(r.get("ok", false)):
			right.visible = false
			main.view.select_lot(-1)
		else:
			inspect("lot", id)))


var _lot_all: bool = true


func _edit_lots(ids: Array, changes: Dictionary) -> void:
	var r: Dictionary = main.act({"kind": "edit_lots", "lots": ids, "changes": changes})
	show_toast(str(r["message"]))
	inspect(inspect_kind, inspect_id)


func _show_tab(name: String) -> void:
	if phone:
		right.visible = false
	left.visible = true
	_collapsed = false
	notice.visible = false
	tabs.current_tab = maxi(0, TABS.find(name))
	_mark_tab()
	refresh_tab()


## A card where the player says who they are, any time during the game.
func show_profile() -> void:
	var ww: LTWorld = w()
	var pl: Dictionary = ww.player
	var card: PanelContainer = PanelContainer.new()
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -230
	card.offset_right = 230
	card.offset_top = -190
	card.offset_bottom = 190
	root.add_child(card)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	vb.add_child(_h("Your profile"))
	var rows: GridContainer = GridContainer.new()
	rows.columns = 2
	vb.add_child(rows)
	var add: Callable = func(label: String, ctl: Control) -> void:
		rows.add_child(_lbl(label, 14))
		ctl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rows.add_child(ctl)
	var nm: LineEdit = LineEdit.new()
	nm.text = str(pl["name"])
	nm.max_length = 40
	add.call("Name", nm)
	var pk: Array = ["they", "she", "he"]
	var pron: OptionButton = _opt(["they/them", "she/her", "he/him"], maxi(0, pk.find(str(pl.get("pronouns", "they")))), func(_i): pass)
	add.call("Pronouns", pron)
	var age: SpinBox = SpinBox.new()
	age.min_value = 18
	age.max_value = 99
	age.value = ww.player_age()
	add.call("Age", age)
	var home: LineEdit = LineEdit.new()
	home.text = str(pl.get("hometown", ""))
	home.max_length = 40
	add.call("Hometown", home)
	var ck: Array = LTWorld.PLAYER_COLORS.keys()
	var col: OptionButton = _opt(ck.map(func(k): return str(k).capitalize()), maxi(0, ck.find(str(pl.get("color", "blue")))), func(_i): pass)
	add.call("Your color", col)
	var tn: LineEdit = LineEdit.new()
	tn.text = str(ww.city["name"])
	tn.max_length = 40
	add.call("Town name", tn)
	vb.add_child(_lbl("Your color trims the camper and the mayor's house.", 13, LTPal.SUB))
	var hb: HBoxContainer = HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_END
	hb.add_child(_btn("Cancel", func(): card.queue_free()))
	hb.add_child(_btn("Save", func():
		var r: Dictionary = main.act({"kind": "set_profile", "name": nm.text, "pronouns": pk[pron.selected], "age": int(age.value), "hometown": home.text, "color": ck[col.selected], "town_name": tn.text})
		show_toast(str(r["message"]))
		card.queue_free()
		refresh_all()))
	vb.add_child(hb)


# ================================================================ Life mode

var life_card: PanelContainer = null
var life_pick_card: PanelContainer = null
var life_sub: String = "work"


func _life_act(a: Dictionary) -> Dictionary:
	a["kind"] = "life"
	var r: Dictionary = main.act(a)
	show_toast(str(r["message"]))
	return r


## The player's own new Sim, built over two steps: who, then where and how.
var _lp: Dictionary = {}


func _life_card_shell() -> VBoxContainer:
	if life_pick_card != null and is_instance_valid(life_pick_card):
		life_pick_card.queue_free()
	life_pick_card = PanelContainer.new()
	life_pick_card.anchor_left = 0.5
	life_pick_card.anchor_right = 0.5
	life_pick_card.anchor_top = 0.5
	life_pick_card.anchor_bottom = 0.5
	life_pick_card.offset_left = -380
	life_pick_card.offset_right = 380
	life_pick_card.offset_top = -330
	life_pick_card.offset_bottom = 330
	var psb: StyleBoxFlat = LTPal.box(LTPal.PANEL, 16, LTPal.PANEL_LINE, 16)
	psb.shadow_color = Color(0, 0, 0, 0.3)
	psb.shadow_size = 16
	life_pick_card.add_theme_stylebox_override("panel", psb)
	root.add_child(life_pick_card)
	var outer: VBoxContainer = VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	life_pick_card.add_child(outer)
	return outer


func _life_scroll(outer: VBoxContainer) -> VBoxContainer:
	var sc: ScrollContainer = ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(sc)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	sc.add_child(vb)
	return vb


## Picking who to be, at the start of a life mode town.
func show_life_pick() -> void:
	main.set_speed(0)
	notice.visible = false
	var ww: LTWorld = w()
	var want: Dictionary = ww.mode["life"].get("want", {})
	if not want.is_empty() and _lp.is_empty():
		_lp_new(str(want.get("first", "")), str(want.get("last", "")), str(want.get("sex", "F")), int(want.get("age", 25)))
		_life_step2()
		return
	var outer: VBoxContainer = _life_card_shell()
	outer.add_child(_h("Who will you be in %s?" % ww.city["name"]))
	var yrs: int = ww.day / 365
	if yrs >= 1:
		var nb: int = 0
		for b in ww.businesses:
			if str(b["status"]) == "open" and str(b["type"]) != "landlord":
				nb += 1
		outer.add_child(_lbl("%s has been going for %d %s: %d people, %d %s. The News tab has its story so far. Mayor %s runs the town." % [ww.city["name"], yrs, "year" if yrs == 1 else "years", ww.residents(), nb, "business" if nb == 1 else "businesses", ww.player["name"]], 14, LTPal.WARN))
	var vb: VBoxContainer = _life_scroll(outer)
	vb.add_child(_h("Your life"))
	var nr: HBoxContainer = HBoxContainer.new()
	nr.add_theme_constant_override("separation", 6)
	var first: LineEdit = LineEdit.new()
	first.placeholder_text = "first name"
	first.text = str(_lp.get("first", ""))
	first.custom_minimum_size = Vector2(130, 0)
	var last: LineEdit = LineEdit.new()
	last.placeholder_text = "last name"
	last.text = str(_lp.get("last", ""))
	last.custom_minimum_size = Vector2(130, 0)
	var sex: OptionButton = _opt(["female", "male"], 0 if str(_lp.get("sex", "F")) == "F" else 1, func(_i): pass)
	var age: SpinBox = SpinBox.new()
	age.min_value = 0
	age.max_value = 80
	age.value = int(_lp.get("age", 25))
	nr.add_child(first)
	nr.add_child(last)
	nr.add_child(sex)
	nr.add_child(_lbl("Age"))
	nr.add_child(age)
	vb.add_child(nr)
	vb.add_child(_lbl("Under 18 you belong to a family in town and take its name. Under 10 you can roll your nature or spend points on it. Older, your nature is what life has made it. At 18 and up you move to town.", 13, LTPal.SUB))
	vb.add_child(_btn("Continue", func():
		if first.text.strip_edges() == "":
			show_toast("Write a first name.")
			return
		_lp_new(first.text.strip_edges(), last.text.strip_edges(), "F" if sex.selected == 0 else "M", int(age.value))
		_life_step2()))
	vb.add_child(_h("Or be someone who already lives here"))
	for c in LTLife.candidates(ww, 10):
		var h: Dictionary = ww.hh(int(c["household"]))
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var job: String = "retired" if bool(c["retired"]) else ("out of work" if str(c["job"]["kind"]) == "none" else ("owns %s" % ww.biz(int(c["job"]["employer"])).get("name", "a business") if str(c["job"]["kind"]) == "owner" else "%s, %s a day" % [c["job"]["title"], _money(int(c["job"]["daily_wage"]))]))
		var fam: String = "Lives alone" if ww.household_members(h).size() == 1 else "Household of %d" % ww.household_members(h).size()
		var info: Label = _lbl("%s, %d. %s. %s, %s. Savings %s." % [ww.full_name(c), ww.age_years(c), job.substr(0, 1).to_upper() + job.substr(1), fam, "owns the home" if str(h["tenure"]) == "own" else "rents", _money(ww.cash(c))], 14)
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var pid: int = int(c["id"])
		row.add_child(_btn("Be this person", func(): _life_begin({"do": "pick", "cid": pid})))
		vb.add_child(row)


func _lp_new(first: String, last: String, sex: String, age: int) -> void:
	var tr: Dictionary = {}
	for k in LTPeople.TRAIT_KEYS:
		tr[k] = LTLife.TRAIT_POINTS / LTPeople.TRAIT_KEYS.size()
	_lp = {"first": first, "last": last, "sex": sex, "age": clampi(age, 0, 80), "family": -1, "nature": "roll", "traits": tr,
		"school": 1, "focus": 0, "with": 0, "work": 0}


func _lp_spent() -> int:
	var t: int = 0
	for k in _lp["traits"]:
		t += int(_lp["traits"][k])
	return t


## Step two: a family for a child, a nature for a young one, a background for a grown up.
func _life_step2() -> void:
	var ww: LTWorld = w()
	var age: int = int(_lp["age"])
	var outer: VBoxContainer = _life_card_shell()
	var nm: String = str(_lp["first"]) + ((" " + str(_lp["last"])) if age >= 18 and str(_lp["last"]) != "" else "")
	outer.add_child(_h("%s, %s" % [nm, "a newborn" if age == 0 else "%d" % age]))
	var vb: VBoxContainer = _life_scroll(outer)
	if age < 18:
		vb.add_child(_h("Your family"))
		vb.add_child(_lbl("A home in %s with a parent who was 18 to 44 when you were born. You take the family's last name." % ww.city["name"], 13, LTPal.SUB))
		var fams: Array = LTLife.child_families(ww, age, 8)
		if fams.is_empty():
			vb.add_child(_lbl("No family in town fits that age. Try another age.", 14))
		for p in fams:
			var h: Dictionary = ww.hh(int(p["household"]))
			var sp: Dictionary = ww.cit(int(p["spouse"]))
			var kids: int = 0
			for k in h["members"]:
				if ww.age_years(ww.cit(int(k))) < 18:
					kids += 1
			var who: String = ww.full_name(p) + (" and " + ww.full_name(sp) if ww.is_present(sp) and int(sp["household"]) == int(h["id"]) else ", not married")
			var row: HBoxContainer = HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			var info: Label = _lbl("%s. %s, %s. %s." % [who, "Owns a house" if str(h["tenure"]) == "own" else "Rents", _sim_doing(p).to_lower(), "No other children" if kids == 0 else "%d %s at home" % [kids, "child" if kids == 1 else "children"]], 14)
			info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(info)
			var pid: int = int(p["id"])
			var b: Button = _btn("Chosen" if int(_lp["family"]) == pid else "Choose", func():
				_lp["family"] = pid
				_life_step2())
			b.toggle_mode = true
			b.button_pressed = int(_lp["family"]) == pid
			row.add_child(b)
			vb.add_child(row)
	if age < 10:
		vb.add_child(_h("Your nature"))
		var nr: HBoxContainer = HBoxContainer.new()
		nr.add_theme_constant_override("separation", 6)
		for m in [["roll", "Roll the dice"], ["points", "Spend %d points" % LTLife.TRAIT_POINTS]]:
			var key: String = str(m[0])
			var b2: Button = _btn(str(m[1]), func():
				_lp["nature"] = key
				_life_step2())
			b2.toggle_mode = true
			b2.button_pressed = str(_lp["nature"]) == key
			nr.add_child(b2)
		vb.add_child(nr)
		if str(_lp["nature"]) == "roll":
			vb.add_child(_lbl("Half from your parents, half chance, the way it goes for anyone.", 13, LTPal.SUB))
		else:
			var left: int = LTLife.TRAIT_POINTS - _lp_spent()
			vb.add_child(_lbl("Points left: %d. Each trait from %d to %d; the town's average is 50. Greed and risk cost points like the rest." % [left, LTLife.TRAIT_MIN, LTLife.TRAIT_MAX], 14, LTPal.WARN if left > 0 else LTPal.SUB))
			var g: GridContainer = GridContainer.new()
			g.columns = 4
			g.add_theme_constant_override("h_separation", 8)
			for k in LTPeople.TRAIT_KEYS:
				var kk: String = str(k)
				var l: Label = _lbl(str(LTLife.TRAIT_LABELS[kk]), 14)
				l.custom_minimum_size = Vector2(150, 0)
				g.add_child(l)
				g.add_child(_btn("-5", func():
					_lp["traits"][kk] = maxi(LTLife.TRAIT_MIN, int(_lp["traits"][kk]) - 5)
					_life_step2()))
				var v: Label = _lbl(str(int(_lp["traits"][kk])), 16)
				v.custom_minimum_size = Vector2(40, 0)
				v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				g.add_child(v)
				g.add_child(_btn("+5", func():
					var room: int = LTLife.TRAIT_POINTS - _lp_spent()
					_lp["traits"][kk] = mini(LTLife.TRAIT_MAX, int(_lp["traits"][kk]) + mini(5, room))
					_life_step2()))
			vb.add_child(g)
	elif age < 18:
		vb.add_child(_lbl("By %d your nature is set: half from your parents, half what life has made it." % age, 13, LTPal.SUB))
	if age >= 18:
		_life_adult_opts(vb)
	var row2: HBoxContainer = HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	row2.add_child(_btn("Back", func():
		w().mode["life"].erase("want")
		show_life_pick()))
	row2.add_child(_big(_btn("Begin this life", func(): _life_begin_mine())))
	outer.add_child(row2)


func _life_adult_opts(vb: VBoxContainer) -> void:
	vb.add_child(_h("Moving to town"))
	var g: GridContainer = GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 6)
	vb.add_child(g)
	var rows: Array = [
		["Schooling", "school", LTLife.SCHOOLING.keys().map(func(k): return str(LTLife.SCHOOLING[k]["label"]))],
		["Good at", "focus", (["none"] + LTPeople.SKILL_KEYS).map(func(k): return "nothing in particular" if k == "none" else str(k))],
		["Moving with", "with", ["nobody", "a spouse", "a spouse and kids"]],
		["Work", "work", ["keep a job in the next town", "look for work here"]],
	]
	for r in rows:
		g.add_child(_lbl(str(r[0])))
		var key: String = str(r[1])
		var o: OptionButton = _opt(r[2], int(_lp[key]), func(i): _lp[key] = i)
		o.custom_minimum_size = Vector2(300, 0)
		g.add_child(o)
	vb.add_child(_lbl("Your nature rolls as anyone's does. Savings, credit and debts are what is usual for that age and schooling; a degree often comes with a student loan. You rent whatever is free.", 13, LTPal.SUB))


func _life_begin_mine() -> void:
	var age: int = int(_lp["age"])
	if age < 18:
		if int(_lp["family"]) < 0:
			show_toast("Choose a family first.")
			return
		var a: Dictionary = {"do": "child", "parent": int(_lp["family"]), "first": str(_lp["first"]), "sex": str(_lp["sex"]), "age": age}
		if age < 10 and str(_lp["nature"]) == "points":
			a["traits"] = _lp["traits"].duplicate()
		_life_begin(a)
		return
	var sch: Array = LTLife.SCHOOLING.keys()
	var skills: Array = ["none"] + LTPeople.SKILL_KEYS
	_life_begin({"do": "newcomer", "first": str(_lp["first"]), "last": str(_lp["last"]), "sex": str(_lp["sex"]), "age": age,
		"opts": {"school": str(sch[int(_lp["school"])]), "focus": str(skills[int(_lp["focus"])]), "family": ["single", "couple", "family"][int(_lp["with"])], "work": "looking" if int(_lp["work"]) == 1 else "job"}})


func _life_begin(a: Dictionary) -> void:
	var r: Dictionary = _life_act(a)
	if not bool(r["ok"]):
		return
	_lp = {}
	w().mode["life"].erase("want")
	if life_pick_card != null and is_instance_valid(life_pick_card):
		life_pick_card.queue_free()
	main.follow_sim(LTLife.cid(w()))
	if _collapsed:
		_toggle_panels()
	tabs.current_tab = TABS.find("Mayor")
	refresh_all()


## A decision waiting for the player, shown over the map.
func _life_cards() -> void:
	var ww: LTWorld = w()
	if not LTLife.is_on(ww):
		if life_card != null and is_instance_valid(life_card):
			life_card.queue_free()
		return
	var cards: Array = LTLife.L(ww)["cards"]
	if cards.is_empty():
		if life_card != null and is_instance_valid(life_card):
			life_card.queue_free()
		return
	var card: Dictionary = cards[0]
	if life_card != null and is_instance_valid(life_card) and int(life_card.get_meta("card", -1)) == int(card["id"]):
		return
	if life_card != null and is_instance_valid(life_card):
		life_card.queue_free()
	life_card = PanelContainer.new()
	life_card.set_meta("card", int(card["id"]))
	life_card.anchor_left = 0.5
	life_card.anchor_right = 0.5
	life_card.offset_left = -270
	life_card.offset_right = 270
	life_card.offset_top = TOP_H + 10
	root.add_child(life_card)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	life_card.add_child(vb)
	vb.add_child(_lbl(str(card["title"]), 18, LTPal.ACCENT_TEXT))
	var tl: Label = _lbl(str(card["text"]), 15)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(tl)
	for o in card["options"]:
		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		var cid_: int = int(card["id"])
		var key: String = str(o[0])
		hb.add_child(_big(_btn(str(o[1]), func():
			_life_act({"do": "card", "card": cid_, "key": key})
			if life_card != null and is_instance_valid(life_card):
				life_card.queue_free()
			main.follow_sim(LTLife.cid(w()))
			refresh_all())))
		if str(o[2]) != "":
			var d: Label = _lbl(str(o[2]), 13, LTPal.SUB)
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_child(d)
		vb.add_child(hb)


func _need_bar(parent: Control, label: String, v: float) -> void:
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var l: Label = _lbl(label, 14)
	l.custom_minimum_size = Vector2(130, 0)
	hb.add_child(l)
	var pb: ProgressBar = ProgressBar.new()
	pb.min_value = 0
	pb.max_value = 100
	pb.value = clampf(v, 0.0, 100.0)
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(160, 14)
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = LTPal.GOOD if v >= 60.0 else (LTPal.WARN if v >= 35.0 else LTPal.BAD)
	fill.set_corner_radius_all(6)
	pb.add_theme_stylebox_override("fill", fill)
	hb.add_child(pb)
	parent.add_child(hb)


func _tab_life() -> void:
	var box: VBoxContainer = tab_boxes["Mayor"]
	_clear(box)
	var ww: LTWorld = w()
	var lf: Dictionary = ww.mode["life"]
	if bool(lf.get("ended", false)):
		box.add_child(_h("Your life in %s has ended" % ww.city["name"]))
		box.add_child(_rtl("%s\nThe town goes on. You can pick someone else who lives here." % str(lf.get("end_why", ""))))
		box.add_child(_btn("Live as someone else", func():
			ww.mode["life"]["ended"] = false
			show_life_pick()))
		return
	var c: Dictionary = LTLife.me(ww)
	if c.is_empty():
		box.add_child(_btn("Pick who to be", func(): show_life_pick()))
		return
	var h: Dictionary = ww.hh(int(c["household"]))
	var mood: float = LTPeople.happiness(c)
	var me_id: int = int(c["id"])
	var bills: int = LTPeople.monthly_bills(ww, h)
	var income: int = LTFinance.monthly_income(ww, c) + LTFinance.benefits_monthly(ww, c)
	var owed: int = 0
	for d in LTFinance.debts_of(ww, "p", int(c["id"])):
		owed += int(d["balance"])
	var home_txt: String = "Lives with family" if ww.age_years(c) < 18 else ("Owns a home" if str(h["tenure"]) == "own" else ("Rents for %s a month" % _money(int(h["rent"])) if str(h["tenure"]) == "rent" else "No home yet"))
	# who you are: a round badge, your name, your age and work, and your mood
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	box.add_child(head)
	var badge: PanelContainer = PanelContainer.new()
	badge.custom_minimum_size = Vector2(52, 52)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("panel", LTPal.box(LTPal.FAMILY, 26, Color(0, 0, 0, 0), 0))
	var ini: Label = _lbl("%s%s" % [str(c["first_name"]).substr(0, 1), str(c["last_name"]).substr(0, 1)], 19, LTPal.SEL_TEXT)
	ini.add_theme_font_override("font", LTPal.font("bold"))
	ini.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ini.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_child(ini)
	head.add_child(badge)
	var who: VBoxContainer = VBoxContainer.new()
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_theme_constant_override("separation", 0)
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(who)
	who.add_child(LTPal.heading(_lbl(ww.full_name(c), 22), 22))
	var subl: Label = _lbl("%d · %s · %s" % [ww.age_years(c), _sim_doing(c), home_txt], 14, LTPal.SUB)
	subl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	who.add_child(subl)
	var mv: VBoxContainer = VBoxContainer.new()
	mv.custom_minimum_size = Vector2(96, 0)
	mv.alignment = BoxContainer.ALIGNMENT_CENTER
	mv.add_theme_constant_override("separation", 4)
	head.add_child(mv)
	var ml: Label = _lbl("Mood %d" % int(mood), 13, LTPal.SUB)
	ml.add_theme_font_override("font", LTPal.font("bold"))
	ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mv.add_child(ml)
	var mb: ProgressBar = ProgressBar.new()
	mb.show_percentage = false
	mb.custom_minimum_size = Vector2(96, 9)
	mb.value = mood
	mb.add_theme_stylebox_override("fill", LTPal.box(LTPal.GOOD if mood >= 60.0 else (LTPal.WARN if mood >= 35.0 else LTPal.BAD), 5, Color(0, 0, 0, 0), 0))
	mv.add_child(mb)
	var fol: Button = _icon_key("crosshair", func(): main.follow_sim(me_id), "Follow me on the map")
	fol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(fol)
	# four numbers, each with its colored icon
	var tiles: GridContainer = _cols(box, 4 if left_w >= 900 else 2)
	var stats: Array = [
		["Cash", _money(ww.cash(c)), LTPal.MONEY, "banknote", ("owes %s" % _money(owed)) if owed > 0 else ""],
		["Income", "%s a month" % _money(income), LTPal.WORK, "trending-up", _life_pay_text(ww, c) if str(c["job"]["kind"]) != "none" else ""],
		["Family bills" if ww.age_years(c) < 18 else "Bills", "%s a month" % _money(bills), LTPal.HOME, "receipt", ""],
		["Credit score", str(int(c["credit"]["score"])) if bool(c["credit"]["has_file"]) else "no file yet", LTPal.FAMILY, "star", ""],
	]
	for st in stats:
		_stat_card(tiles, str(st[0]), str(st[1]), st[2], str(st[3]), str(st[4]))
	# the pages of your life as colored chips
	var nav: HFlowContainer = HFlowContainer.new()
	nav.add_theme_constant_override("h_separation", 7)
	nav.add_theme_constant_override("v_separation", 7)
	var subs: Array = [["work", "School" if ww.age_years(c) < 18 else "Work", LTPal.WORK], ["money", "Money", LTPal.MONEY], ["home", "Home", LTPal.HOME], ["people", "Love and family", LTPal.FAMILY]]
	if ww.age_years(c) >= 18:
		subs.append(["land", "Land", LTPal.LAND])
		subs.append(["business", "Business", LTPal.BUSINESS])
	subs.append_array([["town", "Town", LTPal.WORK], ["charity", "Charity", LTPal.FAMILY], ["needs", "Needs", LTPal.MONEY], ["goals", "Goals", LTPal.BUSINESS], ["story", "My story", LTPal.MUTED]])
	if LTLife.is_mayor(ww):
		subs.append(["mayor", "Mayor's desk", LTPal.HOME])
	for s in subs:
		var key: String = str(s[0])
		var b: Button = Button.new()
		b.text = str(s[1])
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.button_pressed = life_sub == key
		b.icon = LTPal.icon("dot")
		b.custom_minimum_size = Vector2(0, 36)
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_font_override("font", LTPal.font("bold"))
		b.add_theme_color_override("icon_normal_color", s[2])
		b.add_theme_color_override("icon_hover_color", s[2])
		b.add_theme_constant_override("icon_max_width", 10)
		LTPal.style_key(b, 18, 12, 4)
		b.pressed.connect(func():
			life_sub = key
			refresh_tab())
		nav.add_child(b)
	box.add_child(nav)
	_next_step(box, ww, c, lf, bills)
	match life_sub:
		"work":
			_life_work(box, ww, c)
		"money":
			_life_money(box, ww, c)
		"home":
			_life_home(box, ww, c)
		"people":
			_life_family(box, ww, c)
			_life_people(box, ww, c)
		"business":
			_life_business(box, ww, c)
		"land":
			_life_land(box, ww, c)
		"town":
			_life_town(box, ww, c)
		"charity":
			_life_charity(box, ww, c)
		"mayor":
			if LTLife.is_mayor(ww):
				_tab_mayor()
				var back: Button = _btn("Back to My Life", func():
					life_sub = "work"
					refresh_tab())
				box.add_child(back)
				box.move_child(back, 0)
		"needs":
			var nb: VBoxContainer = _card(box, "Needs", "Low bars pull your mood down. Most fill on their own as the day goes.")
			for k in LTPeople.NEED_KEYS:
				_need_bar(nb, str(k).replace("_", " ").capitalize(), float(c["needs"][k]))
		"goals":
			_life_goals(box, ww, c)
		"story":
			var lines: Array = []
			var hist: Array = c["history"]
			for i in range(hist.size() - 1, maxi(-1, hist.size() - 61), -1):
				var e: Dictionary = hist[i]
				lines.append("[color=#556274]%s[/color]  %s" % [LTCalendar.short(int(e["day"])), e["text"]])
			box.add_child(_rtl("\n".join(lines)))


## A number on a small card with a colored square icon beside it.
func _stat_card(parent: Control, label: String, value: String, col: Color, icon_name: String, note: String = "") -> void:
	var pc: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = LTPal.box(LTPal.CARD, 11, LTPal.CARD_LINE, 10)
	sb.border_width_bottom = 3
	pc.add_theme_stylebox_override("panel", sb)
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(pc)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	pc.add_child(hb)
	var sq: PanelContainer = PanelContainer.new()
	sq.custom_minimum_size = Vector2(34, 34)
	sq.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sq.add_theme_stylebox_override("panel", LTPal.box(LTPal.deep(col), 9, Color(0, 0, 0, 0), 7))
	var ic: TextureRect = TextureRect.new()
	ic.texture = LTPal.icon(icon_name)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(20, 20)
	ic.modulate = LTPal.on(col)
	sq.add_child(ic)
	hb.add_child(sq)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", -1)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	var l1: Label = _lbl(label, 13, LTPal.SUB)
	l1.add_theme_font_override("font", LTPal.font("semi"))
	vb.add_child(l1)
	var l2: Label = _lbl(value, 18, LTPal.TEXT)
	l2.add_theme_font_override("font", LTPal.font("bold"))
	vb.add_child(l2)
	if note != "":
		vb.add_child(_lbl(note, 12, LTPal.MUTED))


## The one thing most worth doing now, with a single key to do it.
func _next_step(box: VBoxContainer, ww: LTWorld, c: Dictionary, lf: Dictionary, bills: int) -> void:
	var title: String = ""
	var text: String = ""
	var key_text: String = ""
	var go: Callable
	var adult: bool = ww.age_years(c) >= 18
	var h: Dictionary = ww.hh(int(c["household"])) if int(c["household"]) >= 0 else {}
	if not lf["cards"].is_empty():
		title = "A decision is waiting"
		text = str(lf["cards"][0]["title"]) + "."
		key_text = "Decide now"
		go = func(): _life_cards()
	elif adult and str(c["job"]["kind"]) == "none" and not bool(c["retired"]) and c.get("college", {}).is_empty():
		title = "Find work"
		text = "Every week out of work draws down your savings. Look at the openings in town and nearby."
		key_text = "See jobs"
		go = func():
			life_sub = "work"
			refresh_tab()
	elif adult and not h.is_empty() and str(h["tenure"]) == "none":
		title = "Find a place to live"
		text = "Rentals, rooms and homes for sale are on the Home page."
		key_text = "Look for a home"
		go = func():
			life_sub = "home"
			refresh_tab()
	elif adult and bills > 0 and ww.cash(c) < bills:
		title = "Money is tight"
		text = "You have %s and bills of %s a month. See where it goes and what can change." % [_money(ww.cash(c)), _money(bills)]
		key_text = "Open Money"
		go = func():
			life_sub = "money"
			refresh_tab()
	else:
		for g in lf.get("goals", []):
			if int(g["done"]) < 0:
				title = "Keep at it: %s" % str(LTLife.GOALS.get(str(g["key"]), g["key"]))
				text = str(LTLife.goal_progress(ww, c, g)[1])
				key_text = "See goals"
				break
		if title == "":
			title = "Pick something to work toward"
			text = "A goal gives your days a direction, and reaching one lifts your mood."
			key_text = "Choose a goal"
		go = func():
			life_sub = "goals"
			refresh_tab()
	var pc: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = LTPal.box(LTPal.CARD, 12, LTPal.CARD_LINE, 14)
	sb.border_width_bottom = 3
	pc.add_theme_stylebox_override("panel", sb)
	box.add_child(pc)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	pc.add_child(vb)
	var tag: Label = _lbl("NEXT STEP", 12, LTPal.ACCENT_TEXT)
	tag.add_theme_font_override("font", LTPal.font("bold"))
	vb.add_child(tag)
	vb.add_child(LTPal.heading(_lbl(title, 18), 18))
	vb.add_child(_lbl(text, 15, LTPal.SUB))
	var row: HBoxContainer = HBoxContainer.new()
	var k: Button = LTPal.primary(_btn(key_text, go))
	k.icon = LTPal.icon("chevron-right")
	row.add_child(k)
	vb.add_child(row)


func _cap(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1)


func _sim_doing(c: Dictionary) -> String:
	var ww: LTWorld = w()
	var job: Dictionary = c["job"]
	match str(job["kind"]):
		"business":
			return "%s at %s" % [_cap(str(job["title"])), ww.biz(int(job["employer"])).get("name", "a business")]
		"outside":
			return "%s outside town" % _cap(str(job["title"]))
		"city":
			return "%s for the city" % _cap(str(job["title"]))
		"owner":
			return "Owns %s" % ww.biz(int(job["employer"])).get("name", "a business")
		"nonprofit":
			return "%s at %s" % [_cap(str(job["title"])), LTFoundations.get_f(ww, int(job["employer"])).get("name", "a nonprofit")]
	var age: int = ww.age_years(c)
	if age < 18:
		if ["town school", "outside school"].has(str(c["student"])):
			return "In school"
		return "At home" if age < 16 else "Out of school"
	if not c.get("college", {}).is_empty():
		return "In college"
	return "Retired" if bool(c["retired"]) else "Out of work"


func _life_work(box: VBoxContainer, ww: LTWorld, c: Dictionary) -> void:
	var lf: Dictionary = ww.mode["life"]
	var kind: String = str(c["job"]["kind"])
	_life_school(box, ww, c)
	if ww.age_years(c) < 16:
		return
	var cb: VBoxContainer = _card(box, "Your work", _sim_doing(c) + (", since %s" % LTCalendar.short(int(c["job"]["since"])) if kind != "none" else ""))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	if kind != "none" and kind != "owner":
		row.add_child(_btn("Ask for a raise", func():
			_life_act({"do": "raise"})
			refresh_tab(), "Your boss looks at the books, your skill and how long you have been there."))
		row.add_child(_btn("Quit", func():
			_life_act({"do": "quit", "why": "wanted something else"})
			refresh_tab()))
		row.add_child(_btn("Stop extra shifts" if not c.get("side_job", {}).is_empty() else "Take extra shifts", func():
			_life_act({"do": "extra"})
			refresh_tab(), "About 30% more pay for four months; less rest and family time."))
	if kind == "none" and not bool(c["retired"]):
		row.add_child(_btn("Stop looking" if bool(lf["searching"]) else "Keep looking every week", func():
			_life_act({"do": "search", "on": not bool(lf["searching"])})
			refresh_tab(), "Each week you look here and in the next towns. Hiring in the county depends on the economy."))
	cb.add_child(row)
	var sk: Array = []
	for k in LTPeople.SKILL_KEYS:
		sk.append([k, float(c["skills"][k])])
	sk.sort_custom(func(a, b): return float(a[1]) > float(b[1]))
	cb.add_child(_rtl("Skills: %s.\nEducation %d." % [", ".join(sk.slice(0, 5).map(func(x): return "%s %d" % [x[0], int(x[1])])), int(c["education"])]))
	var jb: VBoxContainer = _card(box, "Jobs open in town", "Apply and the owner decides, from your skill, your record and how they know you.")
	var ops: Array = LTLife.openings(ww, c)
	if ops.is_empty():
		jb.add_child(_lbl("Nobody in town is hiring right now.", 14))
	for o in ops:
		var hb: HBoxContainer = HBoxContainer.new()
		var l: Label = _lbl("%s at %s, %s a day. Needs %s; yours is %d." % [_cap(str(o["title"])), o["name"], _money(int(o["wage"])), o["skill"], int(c["skills"].get(str(o["skill"]), 0))], 14)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hb.add_child(l)
		var ek: String = str(o["employer_kind"])
		var oid: int = int(o["id"])
		hb.add_child(_btn("Apply", func():
			_life_act({"do": "apply", "employer_kind": ek, "id": oid})
			refresh_tab()))
		jb.add_child(hb)
	if ww.age_years(c) < 18:
		return
	if kind != "owner" and not bool(c["retired"]):
		var ob: VBoxContainer = _card(box, "Jobs in the next town", "About 40 miles each way. The commute costs gas and time, but the pay is real. New openings every couple of weeks.")
		var offers: Array = LTLifeD.outside_offers(ww, c)
		for i in offers.size():
			var o2: Dictionary = offers[i]
			var oi: int = i
			var hb2: HBoxContainer = _row_text(ob, "%s, %s a day; the drive costs about %s a day. Needs %s; yours is %d." % [_cap(str(o2["title"])), _money(int(o2["wage"])), _money(int(o2["commute"])), o2["skill"], int(c["skills"].get(str(o2["skill"]), 0))])
			hb2.add_child(_btn("Apply", func():
				_life_act({"do": "take_outside", "idx": oi})
				refresh_tab(), "Takes the place of the job you have now." if kind != "none" else "The employer decides from your schooling and record."))
	var sb: VBoxContainer = _card(box, "Night classes at the county college", "%s a term, %d days, two nights a week. Paid from savings, a local scholarship if one is open, or a student loan." % [_money(LTChoices.CLASS_TUITION), LTChoices.CLASS_DAYS])
	if not c.get("study", {}).is_empty():
		sb.add_child(_lbl("In class: %s until %s." % [c["study"]["skill"], LTCalendar.short(int(c["study"]["until"]))], 14))
	else:
		var g: GridContainer = _cols(sb, 4)
		for k in LTPeople.SKILL_KEYS:
			var kk: String = str(k)
			g.add_child(_btn(kk.capitalize(), func():
				_life_act({"do": "classes", "skill": kk})
				refresh_tab()))


func _life_money(box: VBoxContainer, ww: LTWorld, c: Dictionary) -> void:
	var h: Dictionary = ww.hh(int(c["household"]))
	var cb: VBoxContainer = _card(box, "The month", "")
	var bills: int = LTPeople.monthly_bills(ww, h)
	var income: int = LTFinance.monthly_income(ww, c)
	var debt_pay: int = 0
	for d in LTFinance.debts_of(ww, "p", int(c["id"])):
		debt_pay += int(d.get("payment", 0))
	cb.add_child(_rtl("Your income: about %s a month before tax.\nHousehold bills (rent or house costs, utilities, food, gas): about %s.\nDebt payments: %s.\nLeft over: [b]%s[/b]. Household cash: %s." % [_money(income), _money(bills), _money(debt_pay), _money(income - bills - debt_pay), _money(ww.household_cash(h))]))
	var db: VBoxContainer = _card(box, "What you owe", "")
	var any: bool = false
	for d in LTFinance.debts_of(ww, "p", int(c["id"])):
		any = true
		db.add_child(_rtl("%s to %s: [b]%s[/b] left at %.1f%%, %s a month. %s." % [str(d["type"]).replace("_", " ").capitalize(), LTFinance.creditor_name(ww, d), _money(int(d["balance"])), float(d["rate"]) * 100.0, _money(int(d.get("payment", 0))), str(d["status"]).replace("_", " ")]))
	if not any:
		db.add_child(_lbl("Nothing. You owe no one.", 14))
	var cr: Dictionary = c["credit"]
	var crb: VBoxContainer = _card(box, "Credit", "")
	if not bool(cr["has_file"]):
		crb.add_child(_lbl("No credit file yet. A card or a small loan paid on time builds one.", 14))
	else:
		crb.add_child(_rtl("Score [b]%d[/b]. %d months of history, %d payments on time, %d late, %d in collections." % [int(cr["score"]), int(cr["months"]), int(cr["on_time"]), int(cr["late"]), int(cr["collections"])]))
	var advice: Dictionary = c.get("bank_advice", {})
	if not advice.is_empty():
		crb.add_child(_lbl("The banker's last advice (%s): %s" % [LTCalendar.short(int(advice["day"])), advice["text"]], 13, LTPal.SUB))


func _life_home(box: VBoxContainer, ww: LTWorld, c: Dictionary) -> void:
	var lf: Dictionary = ww.mode["life"]
	var h: Dictionary = ww.hh(int(c["household"]))
	var hb0: VBoxContainer = _card(box, "Where you live", "")
	if int(h["lot"]) >= 0:
		hb0.add_child(_rtl("%s %s at %s." % ["You own" if str(h["tenure"]) == "own" else "You rent", "a house" if str(ww.lot(int(h["lot"]))["use"]) == "house" else "an apartment", lot_link(int(h["lot"]))] + (" Rent %s a month." % _money(int(h["rent"])) if str(h["tenure"]) == "rent" else "")))
	else:
		hb0.add_child(_lbl("You have no home.", 14))
	if str(h["tenure"]) == "own":
		var l: Dictionary = ww.lot(int(h["lot"]))
		if int(lf["listing"]) >= 0:
			hb0.add_child(_lbl("Listed for sale at %s." % _money(int(l.get("for_sale", 0))), 14))
			hb0.add_child(_btn("Take it off the market", func():
				_life_act({"do": "unlist"})
				refresh_tab()))
		else:
			var sr: HBoxContainer = HBoxContainer.new()
			sr.add_theme_constant_override("separation", 8)
			sr.add_child(_lbl("Sell it (worth about %s):" % _money(int(l["value"])), 14))
			for f in [0.95, 1.0, 1.1]:
				var price: int = int(float(l["value"]) * f)
				sr.add_child(_btn(_money(price), func():
					_life_act({"do": "sell", "price": price})
					refresh_tab(), "Priced at or under what it is worth sells in a month or two. Over, it can sit."))
			hb0.add_child(sr)
		if l.has("home"):
			var rb: VBoxContainer = _card(box, "Remodel", "Builders bid on the job. Paid with cash, or a home equity loan if the house has the value.")
			var spec: Dictionary = LTHomes.upgrade(l["home"])
			var g: GridContainer = _cols(rb, 2)
			for k in LTLife.REMODELS:
				var kk: String = str(k)
				var cost: int = int(LTHomes.apply_want(spec, kk)[1])
				g.add_child(_btn("%s, about %s" % [_cap(str(LTLife.REMODELS[k])), _money(cost)], func():
					_life_act({"do": "remodel", "key": kk})
					refresh_tab()))
	var fs: VBoxContainer = _card(box, "Houses for sale", "The bank checks your income, debts and credit. You see the loans it offers before you buy.")
	var houses: Array = LTLife.for_sale_houses(ww)
	if houses.is_empty():
		fs.add_child(_lbl("None listed right now.", 14))
	for l2 in houses.slice(0, 8):
		var row: HBoxContainer = HBoxContainer.new()
		var lab: Label = _lbl("%s: %s" % [LTGeography.lot_label(ww, int(l2["id"])), _money(int(l2.get("for_sale", l2["value"])))], 14)
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lab)
		var lid: int = int(l2["id"])
		row.add_child(_btn("See the loans", func(): _life_mortgage(lid)))
		fs.add_child(row)
	if str(h["tenure"]) != "own":
		var rr: VBoxContainer = _card(box, "Places to rent", "The landlord checks your credit and wants first month and a deposit.")
		var rl: Array = LTLife.rentals(ww, c)
		if rl.is_empty():
			rr.add_child(_lbl("Nothing open.", 14))
		for r in rl.slice(0, 8):
			var row2: HBoxContainer = HBoxContainer.new()
			var lab2: Label = _lbl("%s on %s, %s a month" % [_cap(str(r["what"])), LTGeography.lot_label(ww, int(r["lot"])), _money(int(r["rent"]))], 14)
			lab2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row2.add_child(lab2)
			var rlot: int = int(r["lot"])
			var runit: int = int(r["unit"])
			row2.add_child(_btn("Move here", func():
				_life_act({"do": "rent", "lot": rlot, "unit": runit})
				refresh_tab()))
			rr.add_child(row2)


## The loan officer's offers on one house, before committing.
func _life_mortgage(lot_id: int) -> void:
	var ww: LTWorld = w()
	var c: Dictionary = LTLife.me(ww)
	var l: Dictionary = ww.lot(lot_id)
	var o: Dictionary = LTLife.preview_mortgage(ww, c, l)
	if life_card != null and is_instance_valid(life_card):
		life_card.queue_free()
	life_card = PanelContainer.new()
	life_card.set_meta("card", -1)
	life_card.anchor_left = 0.5
	life_card.anchor_right = 0.5
	life_card.offset_left = -290
	life_card.offset_right = 290
	life_card.offset_top = TOP_H + 10
	root.add_child(life_card)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	life_card.add_child(vb)
	vb.add_child(_lbl("The house on %s" % LTGeography.lot_label(ww, lot_id), 18, LTPal.ACCENT_TEXT))
	if not bool(o["ok"]):
		var t0: Label = _lbl("The bank would say no: %s. Advice: %s." % [o["reason"], o["advice"]], 15)
		t0.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(t0)
	else:
		var t1: Label = _lbl("Price %s. %s program: %s down, loan %s. Closing costs and a lawyer come on top." % [_money(int(o["price"])), o["program"], _money(int(o["down"])), _money(int(o["loan"]))], 15)
		t1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(t1)
		var prods: Array = o["products"]
		for i in prods.size():
			var p: Dictionary = prods[i]
			var idx: int = i
			vb.add_child(_btn("%s at %.2f%%: %s a month" % [p["name"], float(p["rate"]) * 100.0, _money(int(p["payment"]))], func():
				_life_act({"do": "buy", "lot": lot_id, "product": idx})
				if life_card != null and is_instance_valid(life_card):
					life_card.queue_free()
				refresh_all()))
	vb.add_child(_btn("Close", func(): life_card.queue_free()))


func _life_people(box: VBoxContainer, ww: LTWorld, c: Dictionary) -> void:
	var rows: Array = []
	for k in c["rel"]:
		var r: Dictionary = c["rel"][k]
		var o: Dictionary = ww.cit(int(k))
		if o.is_empty() or not bool(o["alive"]):
			continue
		rows.append([float(r["affection"]) + (100.0 if ["spouse", "child", "parent"].has(str(r["kind"])) else 0.0), "%s, your %s. Trust %d, affection %d." % [sim_link(int(k)), str(r["kind"]).replace("_", " "), int(r["trust"]), int(r["affection"])]])
	rows.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	var cb: VBoxContainer = _card(box, "The people in your life", "")
	cb.add_child(_rtl("\n".join(rows.map(func(x): return x[1])) if not rows.is_empty() else "Nobody close yet."))


func _life_goals(box: VBoxContainer, ww: LTWorld, c: Dictionary) -> void:
	var lf: Dictionary = ww.mode["life"]
	var cb: VBoxContainer = _card(box, "Your goals", "Pick what you are working toward. Reaching one lifts your mood.")
	var have: Dictionary = {}
	for g in lf["goals"]:
		have[str(g["key"])] = true
		var pr: Array = LTLife.goal_progress(ww, c, g)
		cb.add_child(_rtl("%s %s: %s" % ["[color=#1b7a45]Done[/color]" if int(g["done"]) >= 0 else "-", LTLife.GOALS[str(g["key"])], "reached %s" % LTCalendar.short(int(g["done"])) if int(g["done"]) >= 0 else str(pr[1])]))
	var gg: GridContainer = _cols(cb, 2)
	for k in LTLife.GOALS:
		var kk: String = str(k)
		gg.add_child(_btn(("Drop: " if have.has(kk) else "Add: ") + str(LTLife.GOALS[k]), func():
			_life_act({"do": "goal", "goal": kk})
			refresh_tab()))


func _life_school(box: VBoxContainer, ww: LTWorld, c: Dictionary) -> void:
	var age: int = ww.age_years(c)
	var st: String = str(c["student"])
	if age < 5:
		_card(box, "Too young for school", "School starts at 5. Until then, home with family.")
		return
	if age < 18 and st != "dropout":
		var cb: VBoxContainer = _card(box, "School", "%s. Education %d." % [_cap(st), int(c["education"])])
		var row: HFlowContainer = HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 6)
		var eff: String = str(c.get("study_effort", "balanced"))
		for e in [["hard", "Study hard"], ["balanced", "Keep a balance"], ["coast", "Coast"]]:
			var ek: String = str(e[0])
			var b: Button = _btn(str(e[1]), func():
				_life_act({"do": "effort", "key": ek})
				refresh_tab())
			b.toggle_mode = true
			b.button_pressed = eff == ek
			row.add_child(b)
		cb.add_child(row)
		if age >= 12:
			var act: String = str(c.get("activity", ""))
			cb.add_child(_lbl("After school: %s." % LTLife.ACTIVITIES.get(act if act != "" else "none", "nothing"), 14))
			var ar: HFlowContainer = HFlowContainer.new()
			ar.add_theme_constant_override("h_separation", 6)
			for k in LTLife.ACTIVITIES:
				var kk: String = str(k)
				ar.add_child(_btn(_cap(str(LTLife.ACTIVITIES[k])), func():
					_life_act({"do": "activity", "key": kk})
					refresh_tab()))
			cb.add_child(ar)
		if age >= 16:
			cb.add_child(_btn("Drop out of school", func():
				_life_act({"do": "drop_out"})
				refresh_tab(), "You can work full time. Many jobs and the county college want a diploma or a GED."))
	if st == "dropout" and age >= 16:
		var gb: VBoxContainer = _card(box, "No diploma", "A GED takes about three months of classes at the library and %s for the tests." % _money(LTLife.GED_FEE))
		if not c.get("ged", {}).is_empty():
			gb.add_child(_lbl("Studying for the GED. Tests on %s." % LTCalendar.short(int(c["ged"]["until"])), 14))
		else:
			gb.add_child(_btn("Study for the GED", func():
				_life_act({"do": "ged"})
				refresh_tab()))
	if age >= 18:
		var col: Dictionary = c.get("college", {})
		var kb: VBoxContainer = _card(box, "County college", "An associate degree in two years, about %s a year. Savings first, then family, a local scholarship, or a federal student loan." % _money(LTLife.COLLEGE_TERM * 2))
		if not col.is_empty():
			kb.add_child(_lbl("Studying %s. Finishes %s." % [col["skill"], LTCalendar.short(int(col["until"]))], 14))
		elif st == "graduated":
			var g: GridContainer = _cols(kb, 4)
			for k in LTPeople.SKILL_KEYS:
				var kk: String = str(k)
				g.add_child(_btn(_cap(kk), func():
					_life_act({"do": "college", "skill": kk})
					refresh_tab()))
		else:
			kb.add_child(_lbl("Needs a diploma or a GED.", 14))


func _life_family(box: VBoxContainer, ww: LTWorld, c: Dictionary) -> void:
	var lf: Dictionary = ww.mode["life"]
	if ww.age_years(c) < 18:
		return
	var sp: Dictionary = ww.cit(int(c["spouse"]))
	if int(c["spouse"]) >= 0 and not sp.is_empty():
		var mb: VBoxContainer = _card(box, "Married to %s" % ww.full_name(sp), "")
		var aff: float = float(c["rel"].get(int(sp["id"]), {}).get("affection", 0.0))
		mb.add_child(_lbl("How close you are: %d." % int(aff), 14))
		var plan: String = str(lf.get("kids", ""))
		mb.add_child(_lbl("Children: %s." % {"trying": "trying for a baby", "not now": "not now"}.get(plan, "whatever happens"), 14))
		var row: HFlowContainer = HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 6)
		for k in [["trying", "Try for a baby"], ["not now", "Not now"], ["", "Let it happen"]]:
			var kk: String = str(k[0])
			var b: Button = _btn(str(k[1]), func():
				_life_act({"do": "kids", "plan": kk})
				refresh_tab())
			b.toggle_mode = true
			b.button_pressed = plan == kk
			row.add_child(b)
		row.add_child(_btn("File for divorce", func():
			_life_act({"do": "divorce"})
			refresh_tab(), "A lawyer and the court cost about %s. The house and the children are settled by the court." % _money(LTLife.DIVORCE_FEE)))
		mb.add_child(row)
		return
	var dt: Dictionary = ww.cit(int(lf.get("dating", -1)))
	if not dt.is_empty() and int(lf.get("dating", -1)) >= 0:
		var db: VBoxContainer = _card(box, "Seeing %s" % ww.full_name(dt), "Since %s. Dates run about %s a month." % [LTCalendar.short(int(lf.get("dating_since", ww.day))), _money(LTLife.DATE_MONTHLY)])
		var theirs: float = float(dt["rel"].get(int(c["id"]), {}).get("affection", 0.0))
		db.add_child(_lbl("How %s feels about you: %d." % [dt["first_name"], int(theirs)], 14))
		var r2: HFlowContainer = HFlowContainer.new()
		r2.add_theme_constant_override("h_separation", 6)
		r2.add_child(_btn("Propose", func():
			_life_act({"do": "propose"})
			refresh_all(), "Wait a few months. The answer depends on how they feel."))
		r2.add_child(_btn("Break up", func():
			_life_act({"do": "break_up"})
			refresh_tab()))
		db.add_child(r2)
		return
	var pb: VBoxContainer = _card(box, "Single", "Ask someone out. People who already like you say yes more often.")
	var pool: Array = LTLife.dating_pool(ww, c, 6)
	if pool.is_empty():
		pb.add_child(_lbl("Nobody single near your age in town right now.", 14))
	for o in pool:
		var row3: HBoxContainer = HBoxContainer.new()
		var aff2: float = float(c["rel"].get(int(o["id"]), {}).get("affection", 0.0))
		var l: Label = _lbl("%s, %d, %s.%s" % [ww.full_name(o), ww.age_years(o), _sim_doing(o).to_lower(), " You like each other." if aff2 >= 60.0 else (" You know each other." if aff2 > 0.0 else "")], 14)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row3.add_child(l)
		var oid: int = int(o["id"])
		row3.add_child(_btn("Ask out", func():
			_life_act({"do": "ask_out", "who": oid})
			refresh_tab()))
		pb.add_child(row3)


func _life_business(box: VBoxContainer, ww: LTWorld, c: Dictionary) -> void:
	var lf: Dictionary = ww.mode["life"]
	var b: Dictionary = LTLife.my_business(ww, c)
	if not b.is_empty():
		var hist: Array = b.get("month_profit_hist", [])
		var last: String = _money(int(hist[-1])) if not hist.is_empty() else "no month yet"
		var bb: VBoxContainer = _card(box, str(b["name"]), "%s. Last month: %s. In the account: %s. Staff %d of %d, paid %s a day." % [_cap(str(b["status"])), last, _money(ww.biz_cash(b)), b["staff"].size(), int(b["target_staff"]), _money(int(b["wage"]))])
		var row: HFlowContainer = HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 6)
		row.add_child(_btn("Raise pay 5%", func():
			_life_act({"do": "biz_pay", "up": true})
			refresh_tab(), "Your staff are happier and stay."))
		row.add_child(_btn("Cut pay 5%", func():
			_life_act({"do": "biz_pay", "up": false})
			refresh_tab(), "Saves money; staff notice. Never below the minimum wage."))
		var prow: HFlowContainer = HFlowContainer.new()
		prow.add_theme_constant_override("h_separation", 6)
		prow.add_child(_lbl("Pay myself: %s" % (("%s a month" % _money(int(b["owner_pay"]))) if b.has("owner_pay") else "what is left over"), 14))
		for amt in [1000, 2000, 3000, 4500]:
			var cents: int = LTMoney.dollars(float(amt))
			prow.add_child(_btn("$%s" % LTGeography._thousands(amt), func():
				_life_act({"do": "biz_draw", "amount": cents})
				refresh_tab(), "A set monthly pay, drawn weekly while the account can cover it."))
		prow.add_child(_btn("Leftover", func():
			_life_act({"do": "biz_draw", "amount": -1})
			refresh_tab(), "Take what is above a few months of costs, as most owners do."))
		bb.add_child(prow)
		row.add_child(_btn("Borrow $5,000", func():
			_life_act({"do": "biz_loan"})
			refresh_tab()))
		row.add_child(_btn("Sell it", func():
			_life_act({"do": "biz_sell"})
			refresh_all(), "Buyers pay about two and a half years of profit."))
		row.add_child(_btn("Close it", func():
			_life_act({"do": "biz_close"})
			refresh_all()))
		bb.add_child(row)
		bb.add_child(_rtl("Its page: %s" % biz_link(int(b["id"]))))
		return
	var sb: VBoxContainer = _card(box, "Start a business", "You look at what you could run with your skills, what it costs to start, and what the bank would think. About half of new businesses close within five years.")
	var srow: HFlowContainer = HFlowContainer.new()
	srow.add_theme_constant_override("h_separation", 6)
	srow.add_child(_btn("Plan my own business", func(): _biz_designer({}), "Any kind, anywhere it is zoned for, built the way you want."))
	srow.add_child(_btn("Show me good fits", func():
		_life_act({"do": "biz_look"})
		refresh_tab(), "What your skills and the town's needs suggest."))
	sb.add_child(srow)
	var plans: Array = lf.get("plans", [])
	if plans.is_empty() or ww.day - int(lf.get("plans_day", -999)) > 30:
		return
	for i in plans.size():
		var p: Dictionary = plans[i]
		var cfg: Dictionary = LTEconomy.tcfg(str(p["type"]))
		var row2: HBoxContainer = HBoxContainer.new()
		var where: String = "from home" if bool(p.get("home", false)) else LTGeography.lot_label(ww, int(p["lot"]))
		var txt: String = "%s, %s. Start up %s; you expect about %s a month. Paid with %s.%s" % [str(cfg["display"]), where, _money(int(p["startup"])), _money(int(p["est_monthly"])), p["funding"], (" The worry: %s." % p["doubt"]) if str(p["doubt"]) != "" else ""]
		var l: Label = _lbl(txt, 14)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row2.add_child(l)
		var idx: int = i
		row2.add_child(_btn("Look closer", func(): _biz_confirm(p, {"do": "biz_start", "idx": idx}), "See the money, the share you keep and your pay before you sign."))
		sb.add_child(row2)


func _life_town(box: VBoxContainer, ww: LTWorld, c: Dictionary) -> void:
	var lf: Dictionary = ww.mode["life"]
	var adult: bool = ww.age_years(c) >= 18
	# elections
	var eb: VBoxContainer = _card(box, "Elections", "")
	if bool(ww.city.get("elections", false)):
		var eday: int = int(ww.city.get("next_election_day", -1))
		eb.add_child(_lbl("Mayor %s. Next election %s." % [ww.player["name"], LTCalendar.short(eday) if eday >= 0 else "not set"], 14))
		if LTLife.is_mayor(ww):
			eb.add_child(_lbl("You are the mayor. The Mayor's desk is in the list above.", 14))
		elif int(lf.get("on_ballot", -1)) >= 0:
			eb.add_child(_lbl("You are on the ballot. Campaign: %d." % int(float(lf.get("campaign", 0.0))), 14))
		elif bool(lf.get("run_mayor", false)):
			eb.add_child(_lbl("You filed to run for mayor. The race starts 60 days before the election.", 14))
		var row: HFlowContainer = HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 6)
		if adult and not LTLife.is_mayor(ww) and not bool(lf.get("run_mayor", false)) and int(lf.get("on_ballot", -1)) < 0:
			row.add_child(_btn("Run for mayor", func():
				_life_act({"do": "run_mayor"})
				refresh_tab(), "25 or older. Neighbors vote for people they know and like."))
		if int(lf.get("on_ballot", -1)) >= 0 or bool(lf.get("run_mayor", false)):
			row.add_child(_btn("Knock on doors", func():
				_life_act({"do": "knock"})
				refresh_tab(), "Once a week: meet about ten neighbors."))
			row.add_child(_btn("Yard signs and an ad (%s)" % _money(LTLife.CAMPAIGN_AD), func():
				_life_act({"do": "ad"})
				refresh_tab()))
		var gv: Dictionary = LTGov.g(ww)
		if adult and int(gv.get("board_next", -1)) >= ww.day and not bool(lf.get("run_board", false)):
			row.add_child(_btn("Run for the town board", func():
				_life_act({"do": "run_board"})
				refresh_tab(), "Election on %s." % LTCalendar.short(int(gv["board_next"]))))
		eb.add_child(row)
	else:
		eb.add_child(_lbl("The town does not hold elections yet.", 14))
	# petitions
	var pb: VBoxContainer = _card(box, "Petitions", "Enough names and the mayor has to answer.")
	var any: bool = false
	for p in ww.petitions:
		if str(p["status"]) != "gathering":
			continue
		any = true
		var row2: HBoxContainer = HBoxContainer.new()
		var l: Label = _lbl("\"%s\": %d of %d names." % [p["title"], p["signers"].size(), int(p["threshold"])], 14)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row2.add_child(l)
		if adult and not p["signers"].has(int(c["id"])):
			var pid: int = int(p["id"])
			row2.add_child(_btn("Sign", func():
				_life_act({"do": "sign", "id": pid})
				refresh_tab()))
		pb.add_child(row2)
	if not any:
		pb.add_child(_lbl("None gathering names.", 14))
	if adult:
		var kinds: Array = LTLife.petition_kinds(ww)
		if not kinds.is_empty():
			var g: HFlowContainer = HFlowContainer.new()
			g.add_theme_constant_override("h_separation", 6)
			for k in kinds:
				var kk: String = str(k)
				g.add_child(_btn("Start: %s" % LTCivic.PETITION_KINDS[kk]["title"], func():
					_life_act({"do": "petition", "what": kk})
					refresh_tab()))
			pb.add_child(g)
	var gob: Button = _btn("Charity: give to a fund, or start your own", func():
		life_sub = "charity"
		refresh_tab())
	box.add_child(gob)
	# volunteering
	var vb: VBoxContainer = _card(box, "Volunteering", "Now: %s." % LTChoices.VOLUNTEER_KINDS.get(str(c.get("volunteer", "")), "nothing"))
	var vr: HFlowContainer = HFlowContainer.new()
	vr.add_theme_constant_override("h_separation", 6)
	for k in LTChoices.VOLUNTEER_KINDS:
		var kk2: String = str(k)
		vr.add_child(_btn(_cap(str(LTChoices.VOLUNTEER_KINDS[k])), func():
			_life_act({"do": "volunteer", "what": kk2})
			refresh_tab()))
	if str(c.get("volunteer", "")) != "":
		vr.add_child(_btn("Stop volunteering", func():
			_life_act({"do": "volunteer", "what": "stop"})
			refresh_tab()))
	vb.add_child(vr)


func _life_charity(box: VBoxContainer, ww: LTWorld, c: Dictionary) -> void:
	var adult: bool = ww.age_years(c) >= 18
	var mf: Dictionary = LTLifeC.my_fund(ww, c)
	if not mf.is_empty() and LTNonprofit.is_org(mf):
		_life_org(box, ww, c, mf)
	if not mf.is_empty():
		_life_my_charity(box, ww, c, mf)
	if adult and mf.is_empty():
		_life_org_start(box, ww, c)
	# charity
	var cb: VBoxContainer = _card(box, "Give, or start a volunteer fund", "Give to a local fund. Or start an all volunteer fund: no staff, no pay, every dollar to the need." if adult else "You can give now. Starting a charity takes an adult to sign the state papers, at 18.")
	for f in LTFoundations.list(ww):
		if not LTFoundations.is_active(f) or int(f["id"]) == int(mf.get("id", -1)):
			continue
		var row3: HBoxContainer = HBoxContainer.new()
		var l3: Label = _lbl("%s (%s): raised %s." % [f["name"], LTFoundations.status_text(f), _money(int(f["raised"]))], 14)
		l3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l3.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row3.add_child(l3)
		var fid: int = int(f["id"])
		for amt in [25, 100, 500]:
			var cents: int = LTMoney.dollars(float(amt))
			row3.add_child(_btn("$%d" % amt, func():
				_life_act({"do": "donate", "fid": fid, "amount": cents})
				refresh_tab()))
		cb.add_child(row3)
	if adult and mf.is_empty():
		var needed: Array = LTLife.charity_causes(ww)
		var nrow: HBoxContainer = HBoxContainer.new()
		nrow.add_child(_lbl("Its name:", 14))
		var ne: LineEdit = LineEdit.new()
		ne.placeholder_text = "leave blank for a usual name"
		ne.max_length = 40
		ne.custom_minimum_size = Vector2(280, 0)
		nrow.add_child(ne)
		cb.add_child(nrow)
		for cause in LTFoundations.CAUSES:
			var cs: String = str(cause)
			var taken: bool = false
			for of in LTFoundations.list(ww):
				if str(of["cause"]) == cs and LTFoundations.is_active(of):
					taken = true
			if taken:
				continue
			cb.add_child(_btn("Start a fund: %s%s" % [str(LTFoundations.CAUSES[cs].get("label", cs)), "" if needed.has(cs) else " (little need in town now)"], func():
				_life_act({"do": "charity", "cause": cs, "name": ne.text})
				refresh_tab(), "State and IRS filing fees come first. Then you run it: the board, the fundraisers and who gets help."))


## Found a nonprofit organization: a mission of your own, paid staff, you as director.
func _life_org_start(box: VBoxContainer, ww: LTWorld, c: Dictionary) -> void:
	var ob: VBoxContainer = _card(box, "Start a nonprofit organization", "Like a food bank or a housing program: you are the executive director, the board sets your pay, you hire staff, and donors and grants pay for the work. Filing costs %s (State of Northland articles and the full IRS Form 1023)." % _money(LTNonprofit.STATE_FEE + LTNonprofit.IRS_FEE))
	var r1: HBoxContainer = HBoxContainer.new()
	r1.add_child(_lbl("Name:", 14))
	var ne: LineEdit = LineEdit.new()
	ne.placeholder_text = "e.g. Prairie Hollow Food Bank"
	ne.max_length = 40
	ne.custom_minimum_size = Vector2(300, 0)
	r1.add_child(ne)
	ob.add_child(r1)
	var r2: HBoxContainer = HBoxContainer.new()
	r2.add_child(_lbl("Mission:", 14))
	var me: LineEdit = LineEdit.new()
	me.placeholder_text = "the need you see and what you will do about it"
	me.max_length = 160
	me.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.add_child(me)
	ob.add_child(r2)
	var r3: HBoxContainer = HBoxContainer.new()
	r3.add_child(_lbl("The work:", 14))
	var op: OptionButton = OptionButton.new()
	var keys: Array = []
	for cause in LTFoundations.CAUSES:
		keys.append(str(cause))
		op.add_item(_cap(str(LTFoundations.CAUSES[cause]["label"])))
	r3.add_child(op)
	ob.add_child(r3)
	ob.add_child(_btn("File the papers and start it", func():
		_life_act({"do": "found_org", "name": ne.text, "mission": me.text, "cause": keys[maxi(0, op.selected)]})
		refresh_tab()))


func _life_org(box: VBoxContainer, ww: LTWorld, c: Dictionary, f: Dictionary) -> void:
	var fa: Callable = func(a: Dictionary):
		a["do"] = "fdn"
		_life_act(a)
		refresh_tab()
	var y: Dictionary = f["yr"]
	var rev: int = int(y["gifts"]) + int(y["region"]) + int(y["grants"]) + int(y["events"])
	var hb: VBoxContainer = _card(box, "Run %s" % f["name"], "%s. Mission: %s" % [_cap(LTFoundations.status_text(f)), f.get("mission", "")])
	hb.add_child(_lbl("In the bank %s. This year: %s in (neighbors %s, county donors %s, grants %s, appeal %s), %s out, %d%% to programs. Reputation %d of 100. Families reached %d%s." % [_money(ww.ledger.bal(LTFoundations.acct(f))), _money(rev), _money(int(y["gifts"])), _money(int(y["region"])), _money(int(y["grants"])), _money(int(y["events"])), _money(LTNonprofit.expenses(y)), int(LTNonprofit.program_ratio(y) * 100.0), int(float(f["reputation"]) * 100.0), int(f["served"]), (", about %d meals" % int(f["meals"])) if int(f["meals"]) > 0 else ""], 14))
	var ly: Dictionary = f.get("last_yr", {})
	if not ly.is_empty():
		hb.add_child(_lbl("Last year's 990: %s in, %s out, %d%% to programs, director paid %s." % [_money(int(ly["gifts"]) + int(ly["region"]) + int(ly["grants"]) + int(ly["events"])), _money(LTNonprofit.expenses(ly)), int(LTNonprofit.program_ratio(ly) * 100.0), _money(int(ly["ceo"]))], 13, LTPal.SUB))
	# the director's job
	var holds: bool = str(c["job"]["kind"]) == "nonprofit" and int(c["job"]["employer"]) == int(f["id"])
	var jb: VBoxContainer = _card(box, "Your job", "%s. Salary set by the board: %s. Similar charities this size pay up to about %s." % ["Full time executive director" if holds else "Director, unpaid", _money(int(f["ceo_salary"])) + " a year" if int(f["ceo_salary"]) > 0 else "none", _money(LTNonprofit.pay_ceiling(ww, f))])
	var jr: HFlowContainer = HFlowContainer.new()
	jr.add_theme_constant_override("h_separation", 6)
	jr.add_child(_lbl("Ask the board for:", 14))
	for k in [35000, 45000, 55000, 65000, 80000, 100000]:
		var cents: int = LTMoney.dollars(float(k))
		jr.add_child(_btn("$%dK" % (k / 1000), func(): fa.call({"what": "org_pay", "amount": cents}), "A year. Ask the board: you leave the room and the others vote, with what similar charities pay and the bank balance in front of them."))
	if int(f["ceo_salary"]) > 0 and not holds:
		jr.add_child(_btn("Take the job full time", func(): fa.call({"what": "org_take_job"}), "You leave your current job and draw the salary every week."))
	if int(f["ceo_salary"]) > 0:
		jr.add_child(_btn("Serve unpaid", func(): fa.call({"what": "org_pay", "amount": 0})))
	jb.add_child(jr)
	# space
	var sb: VBoxContainer = _card(box, "Space", "Now: %s. %s" % [LTNonprofit.SPACES[str(f["space"])]["label"], LTNonprofit.SPACES[str(f["space"])]["text"]])
	var sr: HFlowContainer = HFlowContainer.new()
	sr.add_theme_constant_override("h_separation", 6)
	for sk in LTNonprofit.SPACES:
		if str(sk) == str(f["space"]):
			continue
		var spk: String = str(sk)
		sr.add_child(_btn(str(LTNonprofit.SPACES[sk]["label"]), func(): fa.call({"what": "org_space", "space": spk}), str(LTNonprofit.SPACES[sk]["text"])))
	sb.add_child(sr)
	# staff
	var stb: VBoxContainer = _card(box, "Staff", "%d of %d desks filled. Payroll about %s a month with taxes." % [f["staff"].size(), LTNonprofit.staff_room(f), _money(LTNonprofit._staff_month(f))])
	for st in f["staff"]:
		var p: Dictionary = ww.cit(int(st["cid"]))
		var row: HBoxContainer = HBoxContainer.new()
		var l: Label = _lbl("%s, %s, $%.2f an hour, since %s" % [ww.full_name(p), LTNonprofit.ROLES[str(st["role"])]["title"], float(int(st["wage"])) / 800.0, LTCalendar.short(int(st["since"]))], 14)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var pid: int = int(st["cid"])
		row.add_child(_btn("Lay off", func(): fa.call({"what": "org_lay_off", "cid": pid})))
		stb.add_child(row)
	for i in f["openings"].size():
		var opn: Dictionary = f["openings"][i]
		var idx: int = i
		stb.add_child(_lbl("Opening: %s at $%.2f an hour, posted %s." % [LTNonprofit.ROLES[str(opn["role"])]["title"], float(int(opn["wage"])) / 800.0, LTCalendar.short(int(opn["posted"]))], 14, LTPal.WARN))
		var ar: HFlowContainer = HFlowContainer.new()
		ar.add_theme_constant_override("h_separation", 6)
		var apps: Array = LTNonprofit.applicants(ww, f, i)
		for ap in apps:
			var o: Dictionary = ww.cit(int(ap["cid"]))
			var ocid: int = int(ap["cid"])
			ar.add_child(_btn("Hire %s (skill %d, %s)" % [ww.full_name(o), int(ap["skill"]), "out of work" if str(ap["now"]) == "none" else "has a job"], func(): fa.call({"what": "org_hire", "idx": idx, "cid": ocid})))
		if apps.is_empty():
			ar.add_child(_lbl("No one has applied yet.", 13, LTPal.SUB))
		ar.add_child(_btn("Take it down", func(): fa.call({"what": "org_unpost", "idx": idx})))
		stb.add_child(ar)
	var pr: HFlowContainer = HFlowContainer.new()
	pr.add_theme_constant_override("h_separation", 6)
	pr.add_child(_lbl("Post a job:", 14))
	for rk in LTNonprofit.ROLES:
		var role: Dictionary = LTNonprofit.ROLES[rk]
		var rkey: String = str(rk)
		var wage: int = maxi(int(role["wage"]), LTCivic.min_daily_wage(ww))
		pr.add_child(_btn("%s, $%.2f/hr" % [_cap(str(role["title"])), float(wage) / 800.0], func(): fa.call({"what": "org_post", "role": rkey, "wage": wage}), str(role["text"])))
	stb.add_child(pr)
	# operations
	var vols: Array = LTNonprofit.volunteers(ww, f)
	var opb: VBoxContainer = _card(box, "Operations", "%d volunteers give about %d hours a month (worth %s). Staff health plan: %s." % [vols.size(), vols.size() * 8, _money(int(float(vols.size() * 8) * LTNonprofit.VOLUNTEER_HOUR * 100.0)), "yes, %s a person a month" % _money(LTNonprofit.BENEFITS) if bool(f.get("benefits", false)) else "none"])
	var orow: HFlowContainer = HFlowContainer.new()
	orow.add_theme_constant_override("h_separation", 6)
	orow.add_child(_btn("Recruit volunteers", func(): fa.call({"what": "org_recruit"}), "Every two months. Each volunteer moves about 900 lb of food or $400 of program work a month."))
	orow.add_child(_btn("Drop the health plan" if bool(f.get("benefits", false)) else "Add a staff health plan", func(): fa.call({"what": "org_benefits"}), "About one in five nonprofit staff leave each year; low pay and no health plan push that up."))
	if str(f["cause"]) == "food":
		orow.add_child(_btn("Apply to be a USDA (TEFAP) partner", func(): fa.call({"what": "org_tefap"}), "Federal commodities each month for a 501(c)(3) with a warehouse and staff, plus a handling allowance."))
	opb.add_child(orow)
	if str(f["cause"]) == "food":
		var fo: Dictionary = f.get("food_ops", {})
		var lm: Dictionary = fo.get("last", {})
		opb.add_child(_lbl("On the shelves: %s lb.%s%s" % [LTNonprofit._n(float(fo.get("lbs", 0.0))), (" Last month: %s lb bought, %s lb rescued from stores, %s lb from USDA; %s lb went out to %d town families and about %d county households; %s lb spoiled." % [LTNonprofit._n(float(lm["bought"])), LTNonprofit._n(float(lm["rescued"])), LTNonprofit._n(float(lm["tefap"])), LTNonprofit._n(float(lm["out"])), int(lm["town_families"]), int(lm["county_households"]), LTNonprofit._n(float(lm["spoiled"]))]) if not lm.is_empty() else "", " TEFAP partner." if bool(fo.get("tefap", false)) else ""], 14))
	var mins: Array = []
	for e in f["log"]:
		if str(e["text"]).begins_with("Board met"):
			mins.append("%s: %s" % [LTCalendar.short(int(e["day"])), e["text"]])
	for mline in mins.slice(maxi(0, mins.size() - 2)):
		opb.add_child(_lbl(str(mline), 13, LTPal.SUB))
	# programs
	var pb: VBoxContainer = _card(box, "Programs", ("Food is bought by the pound: $%.2f a pound %s. Town families who run short get a week of groceries first; the rest goes out through partner pantries in the county, as far as staff and volunteers can move it." % [float(LTNonprofit.FOOD_PRICE[str(f["space"])]), "wholesale from the warehouse dock" if str(f["space"]) == "warehouse" else "at retail, without a warehouse"]) if str(f["cause"]) == "food" else ("In town you choose who gets help below, or set a monthly budget. Across the county, set what the program spends a month: about %s helps one family, and the staff and volunteers can deliver up to %s a month." % [_money(LTNonprofit.cost_per_family(f)), _money(LTNonprofit.delivery_cap(ww, f))]))
	var cr: HFlowContainer = HFlowContainer.new()
	cr.add_theme_constant_override("h_separation", 6)
	cr.add_child(_lbl("%s: %s a month." % ["Food purchases" if str(f["cause"]) == "food" else "County program", _money(int(f["county_budget"]))], 14))
	for k2 in [0, 2000, 5000, 10000, 20000, 40000]:
		var c2: int = LTMoney.dollars(float(k2))
		cr.add_child(_btn("$%s" % ("0" if k2 == 0 else "%dK" % (k2 / 1000)), func(): fa.call({"what": "org_county", "amount": c2})))
	pb.add_child(cr)
	# grants and the appeal
	var gb: VBoxContainer = _card(box, "Grants and the appeal", "Grant makers read the record: staff, filings on time, and how much goes to programs.")
	for gk in LTNonprofit.GRANTS:
		var gr: Dictionary = LTNonprofit.GRANTS[gk]
		if not (gr["causes"] as Array).is_empty() and not (gr["causes"] as Array).has(str(f["cause"])):
			continue
		var g: Dictionary = f["grants"].get(str(gk), {})
		var state: String = ""
		if int(g.get("due", -1)) >= 0:
			state = "applied, answer by %s" % LTCalendar.short(int(g["due"]))
		elif int(g.get("months_left", 0)) > 0:
			state = "paying %s a month, %d months left" % [_money(int(g["monthly"])), int(g["months_left"])]
		var gkey: String = str(gk)
		var grow: HBoxContainer = HBoxContainer.new()
		var gl: Label = _lbl("%s: %s to %s a year. %s%s" % [gr["label"], _money(int(gr["min"])), _money(int(gr["max"])), gr["text"], (" Now: %s." % state) if state != "" else ""], 14)
		gl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		grow.add_child(gl)
		grow.add_child(_btn("Apply", func(): fa.call({"what": "org_grant", "grant": gkey})))
		gb.add_child(grow)
	gb.add_child(_btn("Ask for gifts in person", func(): fa.call({"what": "org_ask"}), "Sit down with friends, the well off in town and names around the county. Once a season. How every charity gets its start."))
	gb.add_child(_btn("Mail the year end appeal", func(): fa.call({"what": "org_appeal"}), "November or December. A letter to every home in town and every donor on the county list."))


# ================================================================ life part c: land, your own house, your own business, your charity

var _hd: Dictionary = {}   # the house on the drawing board: {lot, spec}
var _bd: Dictionary = {}   # the business on the drawing board


func _life_close_shell() -> void:
	if life_pick_card != null and is_instance_valid(life_pick_card):
		life_pick_card.queue_free()
	life_pick_card = null


func _row_text(parent: Control, text: String, size: int = 14) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var l: Label = _lbl(text, size)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(l)
	parent.add_child(row)
	return row


func _guide_lines(parent: Control, lines: Array) -> void:
	var out: Array = []
	for g in lines:
		var lvl: String = str(g[1])
		var met: bool = bool(g[2])
		var tag: String = {"code": "[color=#c62828]Code[/color]", "need": "[color=#94600a]Need[/color]", "tip": "[color=#1765cc]Tip[/color]"}[lvl]
		out.append("%s %s  %s" % ["[color=#1b7a45]✔[/color]" if met else "[color=#5f6b7c]○[/color]", tag, g[0]])
	parent.add_child(_rtl("\n".join(out)))


func _life_land(box: VBoxContainer, ww: LTWorld, c: Dictionary) -> void:
	# a house of mine going up
	for p in ww.projects:
		if str(p["developer"].get("kind", "")) == "life" and int(p["developer"].get("id", -1)) == int(c["id"]) and not ["done", "cancelled"].has(str(p["status"])):
			var pb: VBoxContainer = _card(box, str(p["title"]), "")
			var st: String = {"bidding": "Out to bid until %s." % LTCalendar.short(int(p["bid_close_day"])), "review": "Bids are in: pick a builder on the decision card.", "building": "%s is building it: %d%% done, %s." % [p["winner_name"], int(float(p["progress"]) * 100.0), p.get("stage", "")]}.get(str(p["status"]), str(p["status"]))
			pb.add_child(_lbl(st, 14))
			pb.add_child(_lbl(LTHomes.text(p.get("home", {})), 13, LTPal.SUB))
	var mb: VBoxContainer = _card(box, "My land", "Build on it, or sell it. A lot you own is taxed like any other.")
	var mine: Array = LTLifeC.my_land(ww, c)
	if mine.is_empty():
		mb.add_child(_lbl("You do not own any empty land.", 14))
	for l in mine:
		var lid: int = int(l["id"])
		var ld: Dictionary = LTLifeC.land_debt(ww, lid)
		var row: HBoxContainer = _row_text(mb, "%s, worth about %s%s%s" % [LTGeography.lot_label(ww, lid), _money(int(l["value"])), (", land loan %s left" % _money(int(ld["balance"]))) if not ld.is_empty() else "", (". Listed at %s" % _money(int(l["for_sale"]))) if l.has("for_sale") else ""])
		if str(l["use"]) != "empty":
			continue
		if ["residential", "mixed"].has(str(l["zone"])):
			row.add_child(_btn("Design a house", func(): _house_designer(lid, {}), "Lay it out room by room. The guide shows what your family needs."))
			row.add_child(_btn("Build apartments", func(): _apt_designer(lid, 0), "An apartment building to rent out, as tall as the homes need, the lot holds and the law allows."))
		if l.has("for_sale"):
			row.add_child(_btn("Unlist", func():
				_life_act({"do": "list_land", "lot": lid, "price": 0})
				refresh_tab()))
		else:
			for f in [1.0, 1.2]:
				var price: int = int(float(l["value"]) * f)
				row.add_child(_btn("Sell %s" % _money(price), func():
					_life_act({"do": "list_land", "lot": lid, "price": price})
					refresh_tab(), "Near what it is worth sells in a few months. Over, it can sit."))
	_lot_lines(box, ww, c)
	var fb: VBoxContainer = _card(box, "Land for sale", "Pay cash, or take a land loan: %d%% down, %d years, a point and a half over the mortgage rate, credit of 640 or better. Closing is %s." % [int(LTLifeC.LAND_DOWN * 100.0), LTLifeC.LAND_YEARS, _money(LTLifeC.LAND_CLOSING)])
	var sale: Array = LTLifeC.land_for_sale(ww, c)
	if sale.is_empty():
		fb.add_child(_lbl("No land is for sale right now. The town grows when new streets are plotted.", 14))
	for s in sale.slice(0, 14):
		var lid2: int = int(s["lot"])
		var t: Dictionary = LTLifeC.land_terms(ww, c, int(s["price"]))
		var row2: HBoxContainer = _row_text(fb, "%s, %s, %s sq ft, from %s: %s" % [s["label"], s["zone"], LTGeography._thousands(int(s["sqft"])), s["seller"], _money(int(s["price"]))])
		row2.add_child(_btn("Buy with cash", func():
			_life_act({"do": "buy_land", "lot": lid2, "loan": false})
			refresh_tab()))
		row2.add_child(_btn("Land loan", func():
			_life_act({"do": "buy_land", "lot": lid2, "loan": true})
			refresh_tab(), "%s down, then %s a month at %.2f%%." % [_money(int(t["down"])), _money(int(t["payment"])), float(t["rate"]) * 100.0]))


## Lot lines: combine lots you own, split off a new lot for the city to approve,
## or move a side line by selling a strip to the neighbors or buying one from
## them. Lots stay four-sided, as nearly all real platted lots are.
var _ll: Dictionary = {}   # lot id -> {feet, low}


func _lot_lines(box: VBoxContainer, ww: LTWorld, c: Dictionary) -> void:
	var lots: Array = LTLand.my_lots(ww, c)
	if lots.is_empty():
		return
	var cb: VBoxContainer = _card(box, "Lot lines", "Combine lots you own, split off a new lot (the mayor approves it), or sell or buy a strip along a side line. A strip needs a boundary survey (%s) and the city's review (%s); the lot left over must meet the zoning." % [_money(LTLand.SURVEY_COST), _money(LTLand.ADJUST_FEE)])
	for l in lots:
		var lid: int = int(l["id"])
		var fw: float = LTGeography.lot_frontage(l)
		var dp: float = LTGeography.lot_depth(l)
		var st: Dictionary = _ll.get(lid, {"feet": 10, "low": true})
		cb.add_child(_lbl("%s: %d by %d feet, %s" % [LTGeography.lot_label(ww, lid), int(round(fw * 3.28)), int(round(dp * 3.28)), "your house" if str(l["use"]) == "house" else "empty"], 15, LTPal.TEXT))
		for n in LTLand.side_neighbors(ww, l):
			if LTLand.same_owner(l, n) and (str(n["use"]) == "empty" or str(l["use"]) == "empty") and str(n["zone"]) == str(l["zone"]):
				var nid: int = int(n["id"])
				var crow: HBoxContainer = HBoxContainer.new()
				crow.add_child(_btn("Combine with lot %d" % (nid + 1), func():
					_life_act({"do": "lot_line", "how": "combine", "lot": lid, "other": nid})
					refresh_tab(), "One lot, one deed and one tax bill. The county records it."))
				cb.add_child(crow)
		var pick: HFlowContainer = HFlowContainer.new()
		pick.add_child(_lbl("Side:", 14, LTPal.SUB))
		for low in [true, false]:
			var lw: bool = low
			var sb: Button = _btn(_cap(LTLand.side_name(l, low)), func():
				_ll[lid] = {"feet": int(st["feet"]), "low": lw}
				refresh_tab())
			sb.toggle_mode = true
			sb.button_pressed = bool(st["low"]) == low
			pick.add_child(sb)
		pick.add_child(_lbl("  Width:", 14, LTPal.SUB))
		for ft in [5, 10, 15, 20, 25, 30, 40, 50, 66]:
			if float(ft) / 3.28 >= fw:
				continue
			var f2: int = ft
			var wb: Button = _btn("%d ft" % ft, func():
				_ll[lid] = {"feet": f2, "low": bool(st["low"])}
				refresh_tab())
			wb.toggle_mode = true
			wb.button_pressed = int(st["feet"]) == ft
			pick.add_child(wb)
		cb.add_child(pick)
		var feet: int = int(st["feet"])
		var low2: bool = bool(st["low"])
		var width: float = float(feet) / 3.28
		var side: String = LTLand.side_name(l, low2)
		var acts: HFlowContainer = HFlowContainer.new()
		var sp: Dictionary = LTLand.split_plan(ww, l, width, 0 if low2 else 1)
		var lv: int = LTGeography.land_value(str(l["zone"]), width * dp)
		var plat_b: Button = _btn("Split off the %s %d ft as a new lot" % [side, feet], func():
			var r: Dictionary = _life_act({"do": "lot_line", "how": "plat", "lot": lid, "feet": feet, "low": low2, "ask": int(float(lv) * 1.1)})
			if bool(r.get("ok", false)):
				_ll.erase(lid)
			refresh_tab(), ("A new building lot to sell, listed at about %s once the mayor approves." % _money(int(float(lv) * 1.1))) if bool(sp["ok"]) else "Not allowed: %s." % sp["why"])
		plat_b.disabled = not bool(sp["ok"])
		acts.add_child(plat_b)
		var nb: Dictionary = LTLand.neighbor_on(ww, l, low2)
		if not nb.is_empty() and not LTLand.same_owner(l, nb):
			var who: String = _lot_owner_name(ww, nb)
			var ss: Dictionary = LTLand.strip_plan(ww, l, width, low2)
			for f in [1.0, 1.2]:
				var price: int = int(float(int(ss.get("worth", 0))) * f)
				var sell_b: Button = _btn("Sell the strip to %s for %s" % [who, _money(price)], func():
					_life_act({"do": "lot_line", "how": "sell_strip", "lot": lid, "feet": feet, "low": low2, "price": price})
					refresh_tab(), ("The land is worth about %s. They may say no." % _money(int(ss["worth"]))) if bool(ss["ok"]) else "Not allowed: %s." % ss["why"])
				sell_b.disabled = not bool(ss["ok"])
				acts.add_child(sell_b)
			var bs: Dictionary = LTLand.strip_plan(ww, nb, width, not low2)
			for f in [1.0, 1.2]:
				var price2: int = int(float(int(bs.get("worth", 0))) * f)
				var buy_b: Button = _btn("Buy %d ft from %s for %s" % [feet, who, _money(price2)], func():
					_life_act({"do": "lot_line", "how": "buy_strip", "lot": lid, "feet": feet, "low": low2, "price": price2})
					refresh_tab(), ("Their land along your %s line. They may say no." % side) if bool(bs["ok"]) else "Not allowed: %s." % bs["why"])
				buy_b.disabled = not bool(bs["ok"])
				acts.add_child(buy_b)
		cb.add_child(acts)


func _lot_owner_name(ww: LTWorld, l: Dictionary) -> String:
	match str(l["owner_kind"]):
		"city":
			return "the city"
		"business":
			var b: Dictionary = ww.biz(int(l["owner_id"]))
			return str(b["name"]) if not b.is_empty() else "a business"
		"sim":
			var o: Dictionary = ww.cit(int(l["owner_id"]))
			return "the %s family" % str(o["last_name"]) if not o.is_empty() else "the owner"
	return "the owner"


## The player's apartment building: pick how many homes, see the building, the
## price and what the bank says. Height follows from the homes, the lot and the law.
func _apt_designer(lot_id: int, homes: int) -> void:
	var ww: LTWorld = w()
	var c: Dictionary = LTLife.me(ww)
	if homes <= 0:
		homes = maxi(4, int(round(float(LTApartments.demand(ww)["total"]) * 0.8)) + 2)
	var pv: Dictionary = LTApartments.player_preview(ww, c, lot_id, homes)
	var outer: VBoxContainer = _life_card_shell()
	outer.add_child(_lbl("Apartments on %s" % LTGeography.lot_label(ww, lot_id), 18, LTPal.ACCENT_TEXT))
	if not bool(pv["ok"]):
		outer.add_child(_lbl(str(pv["message"]), 14))
		outer.add_child(_btn("Close", func(): _life_close_shell()))
		return
	var spec: Dictionary = pv["spec"]
	var f: Dictionary = pv["finance"]
	outer.add_child(_lbl("%d households in town are looking for a place to rent. The bank counts rent only on homes it expects to fill." % int(pv["looking"]), 13, LTPal.SUB))
	var vb: VBoxContainer = _life_scroll(outer)
	var hb: VBoxContainer = _card(vb, "How many homes", "Up to %d on a lot under the zoning law." % int(pv["cap"]))
	var steps: HFlowContainer = HFlowContainer.new()
	for dlt in [-50, -10, -2, 2, 10, 50]:
		var nh: int = clampi(homes + int(dlt), 4, int(pv["cap"]))
		var bb: Button = _btn(("%+d" % int(dlt)), func(): _apt_designer(lot_id, nh))
		bb.disabled = nh == homes
		steps.add_child(bb)
	hb.add_child(_lbl("%d homes" % spec["units"].size(), 16))
	hb.add_child(steps)
	if str(pv["note"]) != "":
		hb.add_child(_lbl(str(pv["note"]), 13, LTPal.SUB))
	var bc: VBoxContainer = _card(vb, "The building", LTApartments.text(spec))
	bc.add_child(_rtl("Why: " + "; ".join(spec["why"])))
	var lines: Array = []
	for pr in LTApartments.price_list(spec):
		lines.append("%s  [color=#1b2433]%s[/color]" % [pr[0], _money(LTMoney.dollars(float(pr[1])))])
	bc.add_child(_rtl("\n".join(lines)))
	bc.add_child(_rtl("Rents %s. About %d months to build once a crew starts." % [LTApartments.rent_range(spec), maxi(1, int(round(float(pv["days"]) / 30.0)))]))
	var mc: VBoxContainer = _card(vb, "Paying for it", "")
	var need: int = int(float(f["price"]) * 1.3)
	var own: int = maxi(int(f["down"]), int(float(need) * float(f["down_share"])))
	if bool(f["ok"]):
		mc.add_child(_rtl("Price about [b]%s[/b], with 30%% held for bids and overruns. The bank would say yes: %s. The bank expects about %d of %d homes to rent, so the rents cover the payment %.2f times. You put in [b]%s[/b]; you have %s." % [_money(int(f["price"])), f["program"], int(f["filled"]), int(f["n"]), float(f["cover"]), _money(own), _money(ww.cash(c))]))
	else:
		mc.add_child(_rtl("Price about [b]%s[/b]. [color=#c62828]The bank would say no: %s.[/color]" % [_money(int(f["price"])), f["why"]]))
	var br: HFlowContainer = HFlowContainer.new()
	br.add_theme_constant_override("h_separation", 8)
	outer.add_child(br)
	var go: Button = _btn("Build it", func():
		var r: Dictionary = _life_act({"do": "build_apts", "lot": lot_id, "homes": homes})
		if bool(r["ok"]):
			_life_close_shell()
			refresh_all())
	go.disabled = not bool(f["ok"]) or ww.cash(c) < own
	br.add_child(go)
	br.add_child(_btn("Close", func(): _life_close_shell()))


func _house_designer(lot_id: int, spec_in: Dictionary) -> void:
	var ww: LTWorld = w()
	var c: Dictionary = LTLife.me(ww)
	if spec_in.is_empty():
		spec_in = _hd.get("spec", {}) if int(_hd.get("lot", -1)) == lot_id else LTLifeC.home_start(ww, c)
	var spec: Dictionary = LTLifeC.clean_home(spec_in)
	_hd = {"lot": lot_id, "spec": spec}
	var outer: VBoxContainer = _life_card_shell()
	outer.add_child(_lbl("A house on %s" % LTGeography.lot_label(ww, lot_id), 18, LTPal.ACCENT_TEXT))
	outer.add_child(_lbl("Start from what your family needs. Add as much as you like: it is your money.", 13, LTPal.SUB))
	var vb: VBoxContainer = _life_scroll(outer)
	var redo: Callable = func(k: String, v):
		var s2: Dictionary = _hd["spec"].duplicate(true)
		s2[k] = v
		_house_designer(lot_id, s2)
	var flip: Callable = func(listk: String, item: String):
		var s3: Dictionary = _hd["spec"].duplicate(true)
		if s3[listk].has(item):
			s3[listk].erase(item)
		else:
			s3[listk].append(item)
		_house_designer(lot_id, s3)
	var gb: VBoxContainer = _card(vb, "The guide", "")
	_guide_lines(gb, LTLifeC.home_guide(ww, c, spec))
	var sb: VBoxContainer = _card(vb, "Layout", LTHomes.text(spec))
	var styles: HFlowContainer = HFlowContainer.new()
	for k in LTHomes.STYLES:
		var kk: String = str(k)
		var b: Button = _btn(str(LTHomes.STYLES[k]["label"]), func(): redo.call("style", kk))
		b.toggle_mode = true
		b.button_pressed = str(spec["style"]) == kk
		styles.add_child(b)
	sb.add_child(styles)
	var counts: GridContainer = _cols(sb, 4)
	for it in [["beds", "Bedrooms", 1, 6], ["full", "Full baths", 1, 5], ["three", "Shower baths", 0, 3], ["half", "Half baths", 0, 2], ["garage", "Garage stalls", 0, 4]]:
		var key: String = str(it[0])
		var v: int = int(spec[key])
		counts.add_child(_lbl("%s: %d" % [it[1], v], 14))
		counts.add_child(_btn("−", func(): redo.call(key, maxi(int(it[2]), v - 1))))
		counts.add_child(_btn("+", func(): redo.call(key, mini(int(it[3]), v + 1))))
		counts.add_child(Control.new())
	var kit: HFlowContainer = HFlowContainer.new()
	kit.add_child(_lbl("Kitchen:", 14))
	for k2 in ["basic", "standard", "chef"]:
		var kk2: String = k2
		var b2: Button = _btn({"basic": "Basic", "standard": "Standard", "chef": "Cook's"}[k2], func(): redo.call("kitchen", kk2))
		b2.toggle_mode = true
		b2.button_pressed = str(spec["kitchen"]) == k2
		kit.add_child(b2)
	sb.add_child(kit)
	var rooms: HFlowContainer = HFlowContainer.new()
	rooms.add_child(_lbl("Rooms:", 14))
	for r in LTLifeC.HOME_ROOMS:
		var rr: String = r
		var b3: Button = _btn(str(LTHomes.ROOM_LABEL[r]), func(): flip.call("rooms", rr))
		b3.toggle_mode = true
		b3.button_pressed = spec["rooms"].has(r)
		rooms.add_child(b3)
	sb.add_child(rooms)
	var extras: HFlowContainer = HFlowContainer.new()
	extras.add_child(_lbl("Also:", 14))
	for e in [["suite", "Main suite"], ["suite_bath", "Main bath"], ["ground_bed", "First floor bedroom"], ["island", "Kitchen island"], ["pantry", "Pantry"], ["basement", "Basement"], ["basement_finished", "Finished basement"], ["workshop", "Workshop"], ["fireplace", "Fireplace"], ["ac", "Central air"], ["solar", "Solar"]]:
		var ek: String = str(e[0])
		var on: bool = bool(spec[ek])
		var b4: Button = _btn(str(e[1]), func(): redo.call(ek, not on))
		b4.toggle_mode = true
		b4.button_pressed = on
		extras.add_child(b4)
	var gk: Button = _btn("Detached garage", func(): redo.call("garage_kind", "attached" if str(spec["garage_kind"]) == "detached" else "detached"))
	gk.toggle_mode = true
	gk.button_pressed = str(spec["garage_kind"]) == "detached"
	extras.add_child(gk)
	sb.add_child(extras)
	var outs: HFlowContainer = HFlowContainer.new()
	outs.add_child(_lbl("Outside:", 14))
	for o in LTLifeC.HOME_OUTSIDE:
		var oo: String = o
		var b5: Button = _btn(_cap(str(LTHomes.OUTSIDE_LABEL[o])), func(): flip.call("outside", oo))
		b5.toggle_mode = true
		b5.button_pressed = spec["outside"].has(o)
		outs.add_child(b5)
	sb.add_child(outs)
	var mats: HFlowContainer = HFlowContainer.new()
	for m in [["siding", ["vinyl", "wood", "brick", "stone"]], ["roof", ["shingle", "metal"]], ["heat", ["furnace", "geothermal", "wood_stove"]]]:
		mats.add_child(_lbl("%s:" % _cap(str(m[0])), 14))
		for opt in m[1]:
			var mk: String = str(m[0])
			var mo: String = str(opt)
			var b6: Button = _btn(_cap(mo.replace("_", " ")), func(): redo.call(mk, mo))
			b6.toggle_mode = true
			b6.button_pressed = str(spec[mk]) == mo
			mats.add_child(b6)
	sb.add_child(mats)
	var pl: VBoxContainer = _card(vb, "The builders' price list", "")
	var lines: Array = []
	for pr in LTHomes.price_list(spec):
		lines.append("%s  [color=#1b2433]%s[/color]" % [pr[0], _money(LTMoney.dollars(float(pr[1])))])
	pl.add_child(_rtl("\n".join(lines)))
	var m2: Dictionary = LTLifeC.home_money(ww, c, lot_id, spec)
	var mm: VBoxContainer = _card(vb, "Paying for it", "")
	mm.add_child(_rtl("House [b]%s[/b], plus %s held back for overruns and %s for permits, survey and hookups. Bids come in around the price list; out of town crews charge more for travel.%s" % [_money(int(m2["cost"])), _money(int(m2["hold"])), _money(int(m2["permits"])), (" The land loan (%s) is paid off first." % _money(int(m2["owe_land"]))) if int(m2["owe_land"]) > 0 else ""]))
	mm.add_child(_rtl("[b]Cash:[/b] %s. You have %s." % [_money(int(m2["cash_way"])), _money(ww.cash(c))]))
	mm.add_child(_rtl("[b]Construction loan[/b] that turns into a 30-year mortgage: %s at %.2f%%, %s a month. You put in %s. %s" % [_money(int(m2["loan"])), float(m2["rate"]) * 100.0, _money(int(m2["payment"])), _money(int(m2["cash_need"])), "The bank would say yes." if bool(m2["loan_ok"]) else "[color=#c62828]The bank would say no: %s.[/color]" % m2["why"]]))
	var br: HFlowContainer = HFlowContainer.new()
	br.add_theme_constant_override("h_separation", 8)
	outer.add_child(br)
	br.add_child(_btn("Build with cash", func():
		var r: Dictionary = _life_act({"do": "build_home", "lot": lot_id, "spec": _hd["spec"], "loan": false})
		if bool(r["ok"]):
			_life_close_shell()
			refresh_all()))
	br.add_child(_btn("Build with a loan", func():
		var r2: Dictionary = _life_act({"do": "build_home", "lot": lot_id, "spec": _hd["spec"], "loan": true})
		if bool(r2["ok"]):
			_life_close_shell()
			refresh_all()))
	br.add_child(_btn("Start over from my needs", func(): _house_designer(lot_id, LTLifeC.home_start(ww, c))))
	br.add_child(_btn("Close", func(): _life_close_shell()))


func _biz_designer(d_in: Dictionary) -> void:
	var ww: LTWorld = w()
	var c: Dictionary = LTLife.me(ww)
	var kinds: Array = LTLifeC.biz_kinds(ww, c)
	if d_in.is_empty():
		d_in = _bd if not _bd.is_empty() else {"type": ""}
	_bd = d_in
	var outer: VBoxContainer = _life_card_shell()
	outer.add_child(_lbl("Plan my own business", 18, LTPal.ACCENT_TEXT))
	outer.add_child(_lbl("Pick what, where and how big. The guide shows what the law and the trade expect; the bank reads the plan the same as anyone's.", 13, LTPal.SUB))
	var vb: VBoxContainer = _life_scroll(outer)
	var kb: VBoxContainer = _card(vb, "What kind", "Your skill is shown beside each. Low skill can work, but the bank wants more cash in.")
	var kf: HFlowContainer = HFlowContainer.new()
	kf.add_theme_constant_override("h_separation", 6)
	if str(_bd.get("type", "")) != "" and not bool(_bd.get("pick", false)):
		for k0 in kinds:
			if str(k0["type"]) == str(_bd["type"]):
				var kl: Label = _lbl("%s. Your %s: %d; most who run one have %d or more. %d in town already." % [k0["label"], k0["skill"], int(k0["mine"]), int(k0["min"]), int(k0["rivals"])], 14)
				kl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				kb.add_child(kl)
		kf.add_child(_btn("Pick another kind", func():
			var d0: Dictionary = _bd.duplicate(true)
			d0["pick"] = true
			_biz_designer(d0)))
		kinds = []
	for k in kinds:
		var kt: String = str(k["type"])
		var b: Button = _btn("%s (%s %d)" % [k["label"], k["skill"], int(k["mine"])], func():
			var nd: Dictionary = LTLifeC.biz_start_draft(ww, c, kt)
			_biz_designer(nd), "%d like it in town already.%s" % [int(k["rivals"]), " Can start from home." if bool(k["home_ok"]) else ""])
		b.toggle_mode = true
		b.button_pressed = str(_bd.get("type", "")) == kt
		kf.add_child(b)
	kb.add_child(kf)
	var bt: String = str(_bd.get("type", ""))
	if bt != "":
		var redo: Callable = func(k2: String, v):
			var d2: Dictionary = _bd.duplicate(true)
			d2[k2] = v
			_biz_designer(d2)
		var sb: VBoxContainer = _card(vb, "Where", "")
		var sites: Array = LTLifeC.biz_sites(ww, c, bt)
		if sites.is_empty():
			sb.add_child(_lbl("No place in the right zoning is free. Buy land, or ask the city to rezone.", 14))
		var sf: HFlowContainer = HFlowContainer.new()
		sf.add_theme_constant_override("h_separation", 6)
		var chosen: bool = str(_bd.get("site", "")) != "" and not bool(_bd.get("pick_site", false))
		var city_n: int = 0
		for s in sites:
			var sl: int = int(s["lot"])
			var ss: String = str(s["site"])
			if chosen and not (int(_bd.get("lot", -1)) == sl and str(_bd.get("site", "")) == ss):
				continue
			if not chosen and ss == "city":
				city_n += 1
				if city_n > 6:
					continue
			var b2: Button = _btn("%s%s" % [s["label"], (", %s a month" % _money(int(s["rent"]))) if int(s["rent"]) > 0 else ""], func():
				var d3: Dictionary = _bd.duplicate(true)
				d3["lot"] = sl
				d3["site"] = ss
				d3["pick_site"] = false
				_biz_designer(d3))
			b2.toggle_mode = true
			b2.button_pressed = int(_bd.get("lot", -1)) == sl and str(_bd.get("site", "")) == ss
			sf.add_child(b2)
		if chosen:
			sf.add_child(_btn("Pick another place", func():
				var d5: Dictionary = _bd.duplicate(true)
				d5["pick_site"] = true
				_biz_designer(d5)))
		sb.add_child(sf)
		var building: bool = ["own", "city"].has(str(_bd.get("site", "")))
		if building:
			var lb: VBoxContainer = _card(vb, "The building", "")
			var sq: int = int(_bd["sqft"])
			var row: HFlowContainer = HFlowContainer.new()
			row.add_child(_lbl("Size: %s sq ft" % LTGeography._thousands(sq), 14))
			for st in [-500, -100, 100, 500]:
				var step: int = st
				row.add_child(_btn("%+d" % step, func(): redo.call("sqft", clampi(sq + step, 300, 40000))))
			row.add_child(_lbl("   Parking: %d" % int(_bd["parking"]), 14))
			var pk: int = int(_bd["parking"])
			row.add_child(_btn("−", func(): redo.call("parking", maxi(0, pk - 2))))
			row.add_child(_btn("+", func(): redo.call("parking", mini(80, pk + 2))))
			lb.add_child(row)
			var styl: HFlowContainer = HFlowContainer.new()
			styl.add_child(_lbl("Look:", 14))
			for so in ["storefront", "brick", "metal"]:
				var soo: String = so
				var b3: Button = _btn({"storefront": "Glass storefront", "brick": "Brick", "metal": "Metal building"}[so], func(): redo.call("style", soo))
				b3.toggle_mode = true
				b3.button_pressed = str(_bd["style"]) == so
				styl.add_child(b3)
			lb.add_child(styl)
			var ff: HFlowContainer = HFlowContainer.new()
			ff.add_child(_lbl("Add:", 14))
			var req: Array = LTBuildings.REQUIRED.get(bt, [])
			for fk in LTBuildings.FEATURE_PRICE:
				if str(fk) == "parking":
					continue
				var fkk: String = str(fk)
				var on: bool = _bd["features"].has(fk) or req.has(fk)
				var b4: Button = _btn("%s %s" % [_cap(str(LTBuildings.FEATURE_LABEL[fk])), _money(LTMoney.dollars(float(LTBuildings.FEATURE_PRICE[fk])))], func():
					var d4: Dictionary = _bd.duplicate(true)
					if d4["features"].has(fkk):
						d4["features"].erase(fkk)
					else:
						d4["features"].append(fkk)
					_biz_designer(d4), "Required by code for this business." if req.has(fk) else "")
				b4.toggle_mode = true
				b4.button_pressed = on
				b4.disabled = req.has(fk)
				ff.add_child(b4)
			lb.add_child(ff)
		var gb: VBoxContainer = _card(vb, "The guide", "")
		_guide_lines(gb, LTLifeC.biz_guide(ww, bt, _bd) if building else LTLifeC.biz_guide(ww, bt, _bd).slice(0, LTBuildings.REQUIRED.get(bt, []).size()))
		if not building and str(_bd.get("site", "")) != "":
			gb.add_child(_lbl("An existing building or your home: you work with what is there.", 13, LTPal.SUB))
		var pv: Dictionary = LTLifeC.biz_preview(ww, c, _bd)
		var mb: VBoxContainer = _card(vb, "The money", "")
		if not bool(pv["ok"]):
			mb.add_child(_lbl(str(pv["message"]), 14))
		else:
			var p: Dictionary = pv["plan"]
			mb.add_child(_rtl("Start up [b]%s[/b]: %s" % [_money(int(p["startup"])), pv["cost_text"]]))
			mb.add_child(_rtl("You would expect about [b]%s[/b] a month once it finds its feet. Paid with %s.%s" % [_money(int(p["est_monthly"])), p["funding"], (" [color=#94600a]The worry: %s.[/color]" % p["doubt"]) if str(p["doubt"]) != "" else ""]))
			if bool(pv["build"]):
				var rl: Array = []
				for rm in pv["bplan"].get("rooms", []):
					rl.append(str(rm.get("name", rm)) if rm is Dictionary else str(rm))
				if not rl.is_empty():
					mb.add_child(_lbl("Rooms: %s" % ", ".join(rl), 13, LTPal.SUB))
	var br: HFlowContainer = HFlowContainer.new()
	br.add_theme_constant_override("h_separation", 8)
	outer.add_child(br)
	if bt != "":
		br.add_child(_btn("Start it", func():
			var pv2: Dictionary = LTLifeC.biz_preview(w(), LTLife.me(w()), _bd)
			if not bool(pv2["ok"]):
				show_toast(str(pv2["message"]))
				return
			_biz_confirm(pv2["plan"], {"do": "plan_biz", "plan": _bd.duplicate(true)}), "See the money, the share you keep and your pay before you sign."))
	br.add_child(_btn("Close", func(): _life_close_shell()))


func _life_my_charity(box: VBoxContainer, ww: LTWorld, c: Dictionary, f: Dictionary) -> void:
	var fid: int = int(f["id"])
	var fb: VBoxContainer = _card(box, "My charity: %s" % f["name"], "%s. In the account %s (%s kept back for bills). Raised %s, given %s." % [_cap(LTFoundations.status_text(f)), _money(ww.ledger.bal(LTFoundations.acct(f))), _money(LTFoundations.RESERVE), _money(int(f["raised"])), _money(int(f["given"]))])
	var fa: Callable = func(a: Dictionary):
		a["do"] = "fdn"
		_life_act(a)
		refresh_tab()
	# board
	LTBoard.ensure(ww, f)
	var bl: Array = []
	for bid in f["board"]:
		var o: Dictionary = ww.cit(int(bid))
		var roles: Array = []
		if int(f.get("chair", -1)) == int(bid):
			roles.append("chair")
		if int(f["treasurer"]) == int(bid):
			roles.append("treasurer")
		if LTBoard.director_id(f) == int(bid):
			roles.append("director")
		var term: int = int(f["terms"].get(str(bid), -1))
		bl.append("%s%s%s" % [ww.full_name(o), (" (" + ", ".join(roles) + ")") if not roles.is_empty() else "", ", term to %s" % LTCalendar.short(term) if term >= 0 else ""])
	fb.add_child(_lbl("Board: %s" % "; ".join(bl), 14))
	fb.add_child(_lbl("The board votes on new members, the officers and the director's pay at its yearly meeting (next about %s). You nominate; the director sits out votes on their own pay and never keeps the books." % LTCalendar.short(int(f["last_meeting"]) + 365), 13, LTPal.SUB))
	var brow: HFlowContainer = HFlowContainer.new()
	brow.add_theme_constant_override("h_separation", 6)
	for bid2 in f["board"]:
		if int(bid2) == int(c["id"]):
			continue
		var b2: int = int(bid2)
		var nm: String = str(ww.cit(b2)["first_name"])
		if int(f["treasurer"]) != b2 and LTBoard.director_id(f) != b2:
			brow.add_child(_btn("%s keeps the books" % nm, func(): fa.call({"what": "treasurer", "cid": b2})))
		brow.add_child(_btn("Move to remove %s" % nm, func(): fa.call({"what": "remove", "cid": b2}), "The board votes. Members weigh how much they trust %s against how much they trust you." % nm))
	if int(f["treasurer"]) != int(c["id"]) and (LTBoard.director_id(f) != int(c["id"]) or f["board"].size() <= 1):
		var me_id: int = int(c["id"])
		brow.add_child(_btn("Keep the books myself", func(): fa.call({"what": "treasurer", "cid": me_id})))
	fb.add_child(brow)
	var irow: HFlowContainer = HFlowContainer.new()
	irow.add_theme_constant_override("h_separation", 6)
	irow.add_child(_lbl("Nominate:", 14))
	var n: int = 0
	# people you know first, then neighbors on your street
	var ask: Array = []
	for k in c["rel"]:
		ask.append(int(k))
	var my_lot: int = int(ww.hh(int(c["household"]))["lot"])
	if my_lot >= 0:
		for o3 in ww.citizens:
			if ww.is_present(o3) and int(o3["household"]) >= 0 and not ask.has(int(o3["id"])):
				var ol: int = int(ww.hh(int(o3["household"]))["lot"])
				if ol >= 0 and int(ww.lot(ol)["street"]) == int(ww.lot(my_lot)["street"]):
					ask.append(int(o3["id"]))
	for k in ask:
		var o2: Dictionary = ww.cit(int(k))
		if n >= 8 or not ww.is_present(o2) or ww.age_years(o2) < 21 or f["board"].has(int(k)) or int(k) == int(c["id"]):
			continue
		n += 1
		var oid: int = int(k)
		irow.add_child(_btn(ww.full_name(o2), func(): fa.call({"what": "invite", "cid": oid}), "They decide whether to serve, then the board votes. People who trust you and care about others say yes more."))
	if n == 0:
		irow.add_child(_lbl("get to know people first", 13, LTPal.SUB))
	fb.add_child(irow)
	# raising money
	var rb: VBoxContainer = _card(box, "Raise money", "One event every 45 days; ask too often and people tire.")
	var erow: HFlowContainer = HFlowContainer.new()
	erow.add_theme_constant_override("h_separation", 6)
	for ek in LTLifeC.EVENTS:
		var e: String = str(ek)
		erow.add_child(_btn(str(LTLifeC.EVENTS[ek]["label"]), func(): fa.call({"what": "event", "event": e}), str(LTLifeC.EVENTS[ek]["text"])))
	erow.add_child(_btn("Apply for a state grant", func(): fa.call({"what": "grant"}), "Once a year; tax exempt charities only. The answer takes two months."))
	if not LTLife.is_mayor(ww):
		erow.add_child(_btn("Ask the city for $2,500", func(): fa.call({"what": "city", "amount": LTMoney.dollars(2500.0)}), "The mayor decides. Twice a year at most."))
	rb.add_child(erow)
	var arow: HFlowContainer = HFlowContainer.new()
	arow.add_theme_constant_override("h_separation", 6)
	arow.add_child(_lbl("Ask a business:", 14))
	var nb: int = 0
	for b in ww.open_businesses():
		if nb >= 10 or ww.day - int(f["biz_gifts"].get(str(b["id"]), -9999)) < 365:
			continue
		nb += 1
		var bid3: int = int(b["id"])
		arow.add_child(_btn(str(b["name"]), func(): fa.call({"what": "ask_biz", "bid": bid3})))
	rb.add_child(arow)
	# giving
	var gb: VBoxContainer = _card(box, "Give", "You choose who gets help. Or set a monthly budget and the fund helps those who need it most.")
	var cases: Array = LTLifeC.fdn_cases(ww, f)
	if cases.is_empty():
		gb.add_child(_lbl("No one needs this kind of help right now.", 14))
	for cs in cases.slice(0, 10):
		var key: String = str(cs["key"])
		var row: HBoxContainer = _row_text(gb, "%s." % cs["text"])
		row.add_child(_btn("Give %s" % (_money(int(cs["amount"])) if int(cs["amount"]) > 0 else "the next step"), func(): fa.call({"what": "give", "key": key}), str(cs["what"])))
	var prow: HFlowContainer = HFlowContainer.new()
	prow.add_theme_constant_override("h_separation", 6)
	prow.add_child(_lbl("Each month: %s" % (_money(int(f.get("policy", 0))) if int(f.get("policy", 0)) > 0 else "by hand only"), 14))
	for amt in [0, 500, 1500, 5000]:
		var cents: int = LTMoney.dollars(float(amt))
		prow.add_child(_btn("By hand" if amt == 0 else "Up to $%s" % LTGeography._thousands(amt), func(): fa.call({"what": "policy", "amount": cents})))
	gb.add_child(prow)
	var lg: Array = []
	var flog: Array = f["log"]
	for i in range(flog.size() - 1, maxi(-1, flog.size() - 8), -1):
		var en = flog[i]
		lg.append("[color=#556274]%s[/color]  %s" % [LTCalendar.short(int(en["day"])), en["text"]] if en is Dictionary else str(en))
	if not lg.is_empty():
		gb.add_child(_rtl("\n".join(lg)))
	gb.add_child(_btn("Close the charity", func(): fa.call({"what": "close"}), "What is left goes to another charity, as the law requires."))


func _life_pay_text(ww: LTWorld, c: Dictionary) -> String:
	if str(c["job"]["kind"]) == "owner":
		var b: Dictionary = ww.biz(int(c["job"]["employer"]))
		if b.has("owner_pay"):
			return "%s a month" % _money(int(b["owner_pay"]))
		return "from profit"
	if int(c["job"]["daily_wage"]) > 0:
		return "%s a day" % _money(int(c["job"]["daily_wage"]))
	var ben: int = LTFinance.benefits_monthly(ww, c)
	return "%s a month benefits" % _money(ben) if ben > 0 else "-"


## Before a business is started: what it costs, who puts the money in, what the
## founder keeps and earns, and whether the household's bills are still covered.
func _biz_confirm(plan: Dictionary, action: Dictionary) -> void:
	var ww: LTWorld = w()
	var c: Dictionary = LTLife.me(ww)
	var f: Dictionary = LTEconomy.funding_preview(ww, c, plan)
	var outer: VBoxContainer = _life_card_shell()
	var cfg: Dictionary = LTEconomy.tcfg(str(plan["type"]))
	outer.add_child(_lbl("Before you sign: %s" % str(cfg.get("display", plan["type"])), 18, LTPal.ACCENT_TEXT))
	var vb: VBoxContainer = _life_scroll(outer)
	var cb: VBoxContainer = _card(vb, "What it costs: %s" % _money(int(f["total"])), str(f["costs_text"]))
	var lines: Array = []
	for ln in f["lines"]:
		lines.append("%s  [b]%s[/b]" % [ln[0], _money(int(ln[1]))])
	cb.add_child(_rtl("Who puts the money in:\n" + "\n".join(lines)))
	if str(f["note"]) != "":
		cb.add_child(_rtl("[color=#94600a]%s.[/color]" % _cap(str(f["note"]))))
	var kb: VBoxContainer = _card(vb, "What you keep", "")
	kb.add_child(_rtl("You would own [b]%d%%[/b] of it.%s" % [int(float(f["share_kept"]) * 100.0), "" if float(f["share_kept"]) >= 0.999 else " The investors get their share of the profit for as long as they own it."]))
	kb.add_child(_rtl("The plan expects the business to clear about [b]%s[/b] a month once it finds its feet. Most owners can pay themselves about [b]%s[/b] a month of that, and nothing in the first months." % [_money(int(f["est_monthly"])), _money(int(f["owner_pay"]))]))
	var hb: VBoxContainer = _card(vb, "Your household", "")
	hb.add_child(_rtl("Bills run about [b]%s[/b] a month. Other income at home: %s.%s" % [_money(int(f["bills"])), _money(int(f["other_income"])), (" You would give up your job (%s a month)." % _money(int(f["job_now"]))) if int(f["job_now"]) > 0 else ""]))
	if bool(f["loses"]):
		hb.add_child(_rtl("[color=#c62828]The plan expects it to lose money.[/color]"))
	elif bool(f["covered"]):
		hb.add_child(_rtl("[color=#1b7a45]Your pay and the household's other income would cover the bills once it is running.[/color]"))
	else:
		hb.add_child(_rtl("[color=#c62828]Your pay and the household's other income would not cover the bills: about %s short a month. Savings would have to carry you.[/color]" % _money(int(f["bills"]) - int(f["owner_pay"]) - int(f["other_income"]))))
	var br: HFlowContainer = HFlowContainer.new()
	br.add_theme_constant_override("h_separation", 8)
	outer.add_child(br)
	br.add_child(_btn("Sign and start it", func():
		var r: Dictionary = _life_act(action)
		if bool(r["ok"]):
			_bd = {}
			_life_close_shell()
			refresh_all()))
	br.add_child(_btn("Not now", func(): _life_close_shell()))
