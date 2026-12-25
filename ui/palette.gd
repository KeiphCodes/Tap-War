class_name LTPal
extends RefCounted
## The game's one palette and theme: "Bright Town". White panels and a white bar
## and rail with soft shadows, raised keys you press down, sky blue for what is
## selected, six bright section colors, Nunito for all text, Lucide stroke icons.
## Every screen takes its colors from here; the newspaper and paper documents
## keep their own paper look.

# ---------------------------------------------------------------- the bar and rail
const BAR: Color = Color("ffffff")
const BAR_2: Color = Color("f2f6fb")
const BAR_LINE: Color = Color("e1e7f0")
const BAR_TEXT: Color = Color("1b2433")
const BAR_SUB: Color = Color("556274")
const TOWN: Color = Color("e8532f")

# ---------------------------------------------------------------- panels and cards
const PANEL: Color = Color("ffffff")
const PANEL_LINE: Color = Color("e1e7f0")
const CARD: Color = Color("f2f6fb")
const CARD_LINE: Color = Color("e1e7f0")
const TRACK: Color = Color("e1e7f0")
const TEXT: Color = Color("1b2433")
const SUB: Color = Color("556274")
const MUTED: Color = Color("5f6b7c")

# ---------------------------------------------------------------- keys
const KEY: Color = Color("ffffff")
const KEY_HOVER: Color = Color("f5f9ff")
const KEY_LINE: Color = Color("dbe3ee")
const KEY_LIP: Color = Color("c5d0df")
const KEY_DOWN: Color = Color("eef3f9")
const SEL: Color = Color("1a73e8")
const SEL_HOVER: Color = Color("2b7ff0")
const SEL_LIP: Color = Color("1257b8")
const SEL_TEXT: Color = Color("ffffff")

# ---------------------------------------------------------------- sections
const WORK: Color = Color("2b8cff")
const MONEY: Color = Color("2fb36b")
const HOME: Color = Color("ff6b4a")
const FAMILY: Color = Color("f2588f")
const LAND: Color = Color("14b8a6")
const BUSINESS: Color = Color("ffc23d")

# ---------------------------------------------------------------- meaning, as text (each 4.5:1 or better on white and on cards)
const GOOD: Color = Color("1b7a45")
const BAD: Color = Color("c62828")
const WARN: Color = Color("94600a")
const ACCENT_TEXT: Color = Color("c2410c")
const LINK: Color = Color("1765cc")

## The same colors as BBCode hex, for rich text.
const H_TEXT: String = "#1b2433"
const H_SUB: String = "#556274"
const H_MUTED: String = "#5f6b7c"
const H_GOOD: String = "#1b7a45"
const H_BAD: String = "#c62828"
const H_WARN: String = "#94600a"
const H_LINK: String = "#1765cc"
const H_ACCENT: String = "#c2410c"


## A section color just deep enough that a white icon on it reaches 3:1, the
## contrast icons need. The yellow keeps its dark icon instead.
static func deep(col: Color) -> Color:
	if col.get_luminance() > 0.55:
		return col
	var c: Color = col
	for i in 30:
		var l: float = _lum(c)
		if 1.05 / (l + 0.05) >= 3.0:
			break
		c = c.darkened(0.02)
	return c


static func _lum(c: Color) -> float:
	var f: Callable = func(x: float) -> float: return x / 12.92 if x <= 0.03928 else pow((x + 0.055) / 1.055, 2.4)
	return 0.2126 * float(f.call(c.r)) + 0.7152 * float(f.call(c.g)) + 0.0722 * float(f.call(c.b))


## Text and icons that sit on a section color: dark on the yellow, white on the rest.
static func on(col: Color) -> Color:
	return TEXT if col.get_luminance() > 0.55 else Color.WHITE


static func hex(c: Color) -> String:
	return "#" + c.to_html(false)


# ---------------------------------------------------------------- fonts

static var _fonts: Dictionary = {}


static func font(kind: String) -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var file: String = {"body": "Nunito-Regular", "semi": "Nunito-SemiBold", "bold": "Nunito-Bold", "head": "Nunito-ExtraBold", "head_bold": "Nunito-Bold"}.get(kind, "Nunito-Regular")
	var f: FontFile = load("res://ui/fonts/%s.woff2" % file)
	if f == null:
		return ThemeDB.fallback_font
	# letters the font lacks (arrows, symbols) come from the engine's own font
	if f.fallbacks.is_empty() and ThemeDB.fallback_font != null:
		f.fallbacks = [ThemeDB.fallback_font]
	_fonts[kind] = f
	return f


# ---------------------------------------------------------------- icons

static var _icons: Dictionary = {}


static func icon(name: String) -> Texture2D:
	if name == "":
		return null
	if _icons.has(name):
		return _icons[name]
	var path: String = "res://ui/icons/%s.svg" % name
	var t: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_icons[name] = t
	return t


## A fitting icon for a button, from the words on it. Every button gets one;
## a plain arrow when nothing fits better.
const ICON_WORDS: Array = [
	["cancel", "x"], ["close", "x"], ["not now", "x"], ["not this", "x"], ["no,", "x"], ["decline", "x"], ["refuse", "x"], ["say no", "x"], ["stop", "x"], ["hide", "eye"],
	["back", "arrow-left"], ["undo", "undo-2"], ["save", "save"], ["load", "folder-open"], ["delete", "trash-2"], ["remove", "eraser"], ["take it down", "trash-2"],
	["lay off", "user-minus"], ["fire", "user-minus"], ["hire", "user-plus"], ["recruit", "users"], ["volunteer", "hand-heart"], ["adopt", "baby"], ["baby", "baby"],
	["donat", "hand-heart"], ["give", "hand-heart"], ["charity", "hand-heart"], ["foundation", "hand-heart"], ["appeal", "send"], ["mail", "send"], ["send", "send"],
	["grant", "award"], ["apply", "file-check"], ["sign", "pencil"], ["edit", "pencil"], ["write", "pencil"], ["draft", "file-text"], ["permit", "file-text"], ["plan", "file-text"], ["contract", "file-text"],
	["vote", "vote"], ["elect", "vote"], ["run for", "flag"], ["campaign", "megaphone"], ["post", "megaphone"], ["advertis", "megaphone"], ["announce", "megaphone"],
	["ask", "message-circle"], ["talk", "message-circle"], ["call", "message-circle"], ["date", "heart"], ["marry", "heart"], ["propose", "heart"], ["family", "heart"], ["friend", "users"],
	["loan", "landmark"], ["borrow", "landmark"], ["mortgage", "landmark"], ["bank", "landmark"], ["refinanc", "landmark"], ["credit", "credit-card"], ["pay", "banknote"], ["salary", "banknote"], ["raise", "trending-up"],
	["budget", "wallet"], ["tax", "receipt"], ["bill", "receipt"], ["invest", "piggy-bank"], ["saving", "piggy-bank"], ["sell", "tag"], ["sale", "tag"], ["price", "tag"], ["buy", "shopping-cart"], ["shop", "store"],
	["business", "store"], ["open a", "store"], ["store", "store"], ["job", "briefcase"], ["work", "briefcase"], ["quit", "log-out"], ["retire", "log-out"], ["school", "graduation-cap"], ["class", "graduation-cap"], ["study", "graduation-cap"], ["degree", "graduation-cap"], ["ged", "graduation-cap"],
	["build", "hammer"], ["repair", "hammer"], ["renovat", "hammer"], ["construct", "hard-hat"], ["bid", "hard-hat"], ["award", "award"], ["contractor", "hard-hat"],
	["house", "house"], ["home", "house"], ["rent", "key"], ["move", "truck"], ["lease", "key"], ["warehouse", "truck"], ["office", "building-2"], ["land", "land-plot"], ["lot", "land-plot"], ["zone", "grid-2x2"], ["road", "route"], ["street", "route"],
	["doctor", "heart-pulse"], ["health", "heart-pulse"], ["hospital", "hospital"], ["clinic", "hospital"], ["police", "siren"], ["court", "gavel"], ["law", "scale"], ["lawyer", "gavel"], ["bail", "gavel"],
	["car", "car"], ["sleep", "bed"], ["church", "church"], ["park", "tree-pine"], ["follow", "crosshair"], ["find", "search"], ["search", "search"], ["look", "eye"], ["see", "eye"], ["show", "eye"], ["view", "eye"], ["open", "door-open"],
	["profile", "user"], ["sound", "volume-2"], ["settings", "settings"], ["help", "circle-help"], ["how", "circle-help"], ["menu", "menu"], ["new", "plus"], ["add", "plus"], ["start", "play"], ["go live", "play"], ["keep going", "play"], ["today", "calendar-clock"],
	["yes", "check"], ["ok", "check"], ["accept", "check"], ["approve", "check"], ["agree", "check"], ["done", "check"], ["confirm", "check"], ["take the", "check"], ["file", "file-check"],
]


static func icon_for(text: String) -> String:
	var t: String = text.to_lower().strip_edges()
	if t == "":
		return ""
	for p in ICON_WORDS:
		if t.begins_with(str(p[0])) or t.contains(" " + str(p[0])):
			return str(p[1])
	return "chevron-right"


# ---------------------------------------------------------------- boxes

static func box(bg: Color, radius: int = 12, line: Color = Color(0, 0, 0, 0), pad: int = 12) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	if line.a > 0.0:
		s.border_color = line
		s.set_border_width_all(1)
	s.set_content_margin_all(pad)
	s.anti_aliasing = true
	return s


## A raised key: a 1 px edge and a 3 px lip under it, with a soft shadow. A key
## pressed down loses its lip and drops 3 px, so it reads as pushed in.
static func key(bg: Color, lip: Color, down: bool = false, radius: int = 10, pad_h: int = 12, pad_v: int = 8) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = lip
	s.set_border_width_all(1)
	s.border_width_bottom = 1 if down else 4
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	s.shadow_color = Color(0.1, 0.2, 0.35, 0.08 if down else 0.14)
	s.shadow_size = 2 if down else 5
	s.shadow_offset = Vector2(0, 1 if down else 3)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v + (3 if down else 0)
	s.content_margin_bottom = pad_v + (0 if down else 3)
	if down:
		s.expand_margin_top = -3.0
	return s


## The five looks of a key, plain or selected, for a button's styleboxes.
static func key_set(radius: int = 10, pad_h: int = 12, pad_v: int = 8) -> Dictionary:
	return {
		"normal": key(KEY, KEY_LIP, false, radius, pad_h, pad_v),
		"hover": key(KEY_HOVER, KEY_LIP, false, radius, pad_h, pad_v),
		"pressed": key(SEL, SEL_LIP, true, radius, pad_h, pad_v),
		"hover_pressed": key(SEL_HOVER, SEL_LIP, true, radius, pad_h, pad_v),
		"disabled": key(Color(KEY, 0.55), Color(KEY_LIP, 0.4), false, radius, pad_h, pad_v),
		"focus": StyleBoxEmpty.new(),
	}


## A key that is always the bright one: the main thing to do on a card.
static func primary(b: Button) -> Button:
	var st: Dictionary = key_set()
	st["normal"] = key(SEL, SEL_LIP)
	st["hover"] = key(SEL_HOVER, SEL_LIP)
	for k in st:
		b.add_theme_stylebox_override(k, st[k])
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(k, SEL_TEXT)
	return b


static func style_key(b: Button, radius: int = 10, pad_h: int = 12, pad_v: int = 8) -> void:
	var st: Dictionary = key_set(radius, pad_h, pad_v)
	for k in st:
		b.add_theme_stylebox_override(k, st[k])


## A small rounded chip with a colored dot, for the bar's numbers.
static func dot_chip(text: String, dot: Color, on_dark: bool = true) -> PanelContainer:
	var pc: PanelContainer = PanelContainer.new()
	var s: StyleBoxFlat = box(BAR_2, 14, BAR_LINE, 0)
	s.content_margin_left = 10
	s.content_margin_right = 12
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	pc.add_theme_stylebox_override("panel", s)
	var hb: HBoxContainer = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	pc.add_child(hb)
	var d: Panel = Panel.new()
	d.custom_minimum_size = Vector2(9, 9)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	d.add_theme_stylebox_override("panel", box(dot, 5, Color(0, 0, 0, 0), 0))
	hb.add_child(d)
	var l: Label = Label.new()
	l.text = text
	l.name = "Text"
	l.add_theme_font_override("font", font("bold"))
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", BAR_TEXT if on_dark else TEXT)
	hb.add_child(l)
	return pc


# ---------------------------------------------------------------- the theme

static func make_theme() -> Theme:
	var t: Theme = Theme.new()
	t.default_font = font("body")
	t.default_font_size = 17
	# panels and cards
	var panel: StyleBoxFlat = box(PANEL, 14, PANEL_LINE, 12)
	panel.shadow_color = Color(0.1, 0.2, 0.35, 0.16)
	panel.shadow_size = 16
	panel.shadow_offset = Vector2(0, 6)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", box(PANEL, 14, PANEL_LINE, 0))
	# keys, for every kind of button
	var ks: Dictionary = key_set()
	for type in ["Button", "OptionButton", "MenuButton"]:
		for st in ks:
			t.set_stylebox(st, type, ks[st])
		t.set_font(  "font", type, font("semi"))
		t.set_font_size("font_size", type, 17)
		t.set_color("font_color", type, TEXT)
		t.set_color("font_hover_color", type, TEXT)
		t.set_color("font_focus_color", type, TEXT)
		t.set_color("font_pressed_color", type, SEL_TEXT)
		t.set_color("font_hover_pressed_color", type, SEL_TEXT)
		t.set_color("font_disabled_color", type, Color(MUTED, 0.7))
		t.set_color("icon_normal_color", type, TEXT)
		t.set_color("icon_hover_color", type, TEXT)
		t.set_color("icon_focus_color", type, TEXT)
		t.set_color("icon_pressed_color", type, SEL_TEXT)
		t.set_color("icon_hover_pressed_color", type, SEL_TEXT)
		t.set_color("icon_disabled_color", type, Color(MUTED, 0.6))
		t.set_constant("icon_max_width", type, 18)
		t.set_constant("h_separation", type, 7)
	# a check box is ink on paper: no key around it
	var none: StyleBoxEmpty = StyleBoxEmpty.new()
	none.content_margin_left = 4
	none.content_margin_right = 4
	# tall enough to hit with a thumb: the whole row is the target
	none.content_margin_top = 10
	none.content_margin_bottom = 10
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		t.set_stylebox(st, "CheckBox", none)
		t.set_stylebox(st, "CheckButton", none)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(k, "CheckBox", TEXT)
		t.set_color(k, "CheckButton", TEXT)
	t.set_font("font", "CheckBox", font("body"))
	t.set_font_size("font_size", "CheckBox", 17)
	for pair in [["checked", "box_on"], ["unchecked", "box_off"], ["radio_checked", "radio_on"], ["radio_unchecked", "radio_off"], ["checked_disabled", "box_on"], ["unchecked_disabled", "box_off"]]:
		var tex: Texture2D = icon(str(pair[1]))
		if tex != null:
			t.set_icon(str(pair[0]), "CheckBox", tex)
	# text
	t.set_color("font_color", "Label", TEXT)
	t.set_font_size("font_size", "Label", 17)
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_font("normal_font", "RichTextLabel", font("body"))
	t.set_font("bold_font", "RichTextLabel", font("bold"))
	t.set_font_size("normal_font_size", "RichTextLabel", 16)
	t.set_font_size("bold_font_size", "RichTextLabel", 17)
	t.set_color("font_selected_color", "RichTextLabel", TEXT)
	t.set_color("selection_color", "RichTextLabel", Color(SEL, 0.25))
	# fields
	var field: StyleBoxFlat = box(CARD, 9, KEY_LINE, 8)
	field.content_margin_left = 10
	field.content_margin_right = 10
	var field_f: StyleBoxFlat = box(Color("ffffff"), 9, SEL, 8)
	field_f.content_margin_left = 10
	field_f.content_margin_right = 10
	for type in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", type, field)
		t.set_stylebox("focus", type, field_f)
		t.set_stylebox("read_only", type, box(PANEL, 9, CARD_LINE, 8))
		t.set_color("font_color", type, TEXT)
		t.set_color("font_placeholder_color", type, MUTED)
		t.set_color("caret_color", type, TEXT)
		t.set_color("selection_color", type, Color(SEL, 0.25))
		t.set_font_size("font_size", type, 17)
	# menus that drop down
	var pop: StyleBoxFlat = box(CARD, 12, PANEL_LINE, 8)
	pop.shadow_color = Color(0, 0, 0, 0.25)
	pop.shadow_size = 10
	t.set_stylebox("panel", "PopupMenu", pop)
	var pop_h: StyleBoxFlat = box(Color("e8f0fe"), 8, Color(0, 0, 0, 0), 4)
	t.set_stylebox("hover", "PopupMenu", pop_h)
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", TEXT)
	t.set_color("font_disabled_color", "PopupMenu", MUTED)
	t.set_font("font", "PopupMenu", font("semi"))
	t.set_font_size("font_size", "PopupMenu", 20)
	t.set_constant("v_separation", "PopupMenu", 16)
	t.set_stylebox("panel", "PopupPanel", pop)
	# tooltips are small dark slips
	var tip: StyleBoxFlat = box(TEXT, 8, Color(0, 0, 0, 0), 8)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", Color.WHITE)
	t.set_font_size("font_size", "TooltipLabel", 15)
	# bars and lines
	t.set_stylebox("background", "ProgressBar", box(TRACK, 5, Color(0, 0, 0, 0), 0))
	t.set_stylebox("fill", "ProgressBar", box(MONEY, 5, Color(0, 0, 0, 0), 0))
	t.set_color("font_color", "ProgressBar", TEXT)
	var line: StyleBoxLine = StyleBoxLine.new()
	line.color = PANEL_LINE
	line.thickness = 1
	t.set_stylebox("separator", "HSeparator", line)
	t.set_constant("separation", "HSeparator", 10)
	# scroll bars about a finger wide, with a grabber that is easy to hit
	var track: StyleBoxFlat = box(Color("edf1f6"), 8, Color(0, 0, 0, 0), 0)
	track.content_margin_left = 11
	track.content_margin_right = 11
	var grab: StyleBoxFlat = box(KEY_LIP, 8, Color(0, 0, 0, 0), 0)
	grab.content_margin_left = 11
	grab.content_margin_right = 11
	var grab_h: StyleBoxFlat = box(SEL, 8, Color(0, 0, 0, 0), 0)
	grab_h.content_margin_left = 11
	grab_h.content_margin_right = 11
	t.set_stylebox("scroll", "VScrollBar", track)
	t.set_stylebox("scroll_focus", "VScrollBar", track)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab_h)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab_h)
	t.set_font_size("font_size", "TabContainer", 15)
	t.set_stylebox("panel", "TabContainer", StyleBoxEmpty.new())
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	t.set_icon("arrow", "OptionButton", icon("chevron_small"))
	return t


## A heading in Bitter.
static func heading(l: Label, size: int = 20, color: Color = TEXT) -> Label:
	l.add_theme_font_override("font", font("head"))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l
