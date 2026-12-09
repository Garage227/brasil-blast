class_name UIStyle
extends RefCounted
## FAIXA: the game's UI look (approved direction, 2026-12-06).
## Black asphalt panels, the hero car's triple stripe (yellow / orange / red), italic decal titles
## (Racing Sans One) and condensed labels (Saira Condensed). The story layer (DOSSIÊ: typed files,
## stamps, newsprint) lives in UIDossie. Old names (AMBER, ORANGE, TEXT...) are kept so every
## screen picks up the new look without a rewrite.
##
## STYLE PICKER (playtest, Daniel 2026-12-08 "UI Style picker, I'll playtest"): Options > Interface
## and F10 switch between three looks from the UI board, so he can choose by playing:
##   faixa_dossie  Faixa system + Dossiê story layer (the board's recommendation, default)
##   faixa         Faixa everywhere, story cards included (no manila files or newspaper)
##   dossie        Dossiê everywhere: brown desk, paper cards, typewriter, stamps, paper HUD slips
## The colours below are static vars so a style swaps the palette; they always hold the colours
## for text and shapes on the screen's ground (asphalt for Faixa, the desk for Dossiê). In Dossiê,
## text inside paper panels is re-inked by _fix_label (see apply_style).

const STYLES := ["faixa_dossie", "faixa", "dossie"]
const STYLE_NAMES := {"faixa_dossie": "Faixa + Dossiê", "faixa": "Faixa", "dossie": "Dossiê"}
static var style := "faixa_dossie"

static var BG := Color("0f0f10")
static var PANEL := Color("17171a")
static var PANEL_HI := Color("26262b")
static var LINE := Color("3a3a40")
static var YELLOW := Color("f2b705")
static var AMBER := Color("f2b705")         ## old name: the accent
static var ORANGE := Color("e8601c")
static var RED := Color("c8301e")
static var BROWN := Color("6b3a1e")
static var TEXT := Color("f4efe4")
static var INK := Color("111111")           ## text on the yellow stripe / on paper
static var DIM := Color("a39f97")
static var GOOD := Color("b5d65a")
static var BAD := Color("ff5a3c")
static var STRIPE: Array = [Color("f2b705"), Color("e8601c"), Color("c8301e")]

## Dossiê inks for text on paper (desk colour -> paper colour, see on_paper).
const P_INK := Color(0.10, 0.09, 0.08)
const P_SOFT := Color(0.30, 0.26, 0.22)
const P_STAMP := Color(0.70, 0.13, 0.10)
const P_ACCENT := Color(0.52, 0.13, 0.09)
const P_GOOD := Color(0.16, 0.42, 0.18)
const P_PAPER := Color(0.92, 0.89, 0.80)
const P_CARD := Color(0.87, 0.82, 0.71)
const P_MANILA := Color(0.84, 0.72, 0.48)


static func is_dossie() -> bool:
	return style == "dossie"


## The story layer (cutscene title cards, news pages, the debrief paper, Extras files) is Dossiê in
## faixa_dossie and dossie, Faixa in faixa.
static func story_dossie() -> bool:
	return style != "faixa"


## Set the style from the settings (Game autoload at boot, Options, F10). Returns true if changed.
static func apply_style(s := "") -> bool:
	if s == "":
		s = str(Game.settings.get("ui_style", "faixa_dossie"))
	if not s in STYLES:
		s = "faixa_dossie"
	var tree := Engine.get_main_loop() as SceneTree
	if tree and not tree.node_added.is_connected(_on_node_added):
		tree.node_added.connect(_on_node_added)
	var changed := s != style
	style = s
	_fonts.clear()
	_panel_tex = null
	if style == "dossie":
		BG = Color(0.17, 0.14, 0.11)
		PANEL = P_PAPER
		PANEL_HI = P_CARD
		LINE = Color(0.46, 0.38, 0.29)
		YELLOW = Color(0.90, 0.76, 0.47)
		ORANGE = Color(0.88, 0.46, 0.30)
		RED = P_STAMP
		BROWN = Color(0.42, 0.25, 0.14)
		TEXT = Color(0.94, 0.90, 0.82)
		INK = P_INK
		DIM = Color(0.75, 0.69, 0.59)
		GOOD = Color(0.62, 0.80, 0.50)
		BAD = Color(0.96, 0.45, 0.36)
		STRIPE = [P_MANILA, Color(0.62, 0.50, 0.32), P_STAMP]
	else:
		BG = Color("0f0f10")
		PANEL = Color("17171a")
		PANEL_HI = Color("26262b")
		LINE = Color("3a3a40")
		YELLOW = Color("f2b705")
		ORANGE = Color("e8601c")
		RED = Color("c8301e")
		BROWN = Color("6b3a1e")
		TEXT = Color("f4efe4")
		INK = Color("111111")
		DIM = Color("a39f97")
		GOOD = Color("b5d65a")
		BAD = Color("ff5a3c")
		STRIPE = [YELLOW, ORANGE, RED]
	AMBER = YELLOW
	return changed


## Open screens take the new look: the title reloads (back on the page it was on), the hub and the
## run HUD rebuild in place (group "restyle"). The debrief and story cards take it the next time
## they open (the debrief settles the run once, so it is never reloaded).
static var reopen_page := ""
static func restyle_screens() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var cs := tree.current_scene
	if cs and cs.scene_file_path.ends_with("main_menu.tscn"):
		tree.reload_current_scene()
		return
	for n in tree.get_nodes_in_group("restyle"):
		if n.has_method("restyle"):
			n.restyle()


## Next style in the list (F10 in playtest), saved.
static func cycle_style() -> String:
	var i := STYLES.find(style)
	var s: String = STYLES[(i + 1) % STYLES.size()]
	Game.settings["ui_style"] = s
	Game.save_settings()
	apply_style(s)
	return s


## A desk colour as it reads on paper (Dossiê): cream -> ink, accents -> stamp red, good -> green ink.
static func on_paper(c: Color) -> Color:
	var a := c.a
	var o := Color(c, 1.0)
	var m := o
	if _near(o, TEXT) or o.get_luminance() > 0.86:
		m = P_INK
	elif _near(o, DIM):
		m = P_SOFT
	elif _near(o, YELLOW):
		m = P_ACCENT
	elif _near(o, ORANGE) or _near(o, RED) or _near(o, BAD):
		m = P_STAMP
	elif _near(o, GOOD):
		m = P_GOOD
	return Color(m, a)


static func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.06


## Dossiê: every Label that lands inside a paper panel gets paper ink (once, after its subtree is
## attached). Faixa styles are untouched.
static func _on_node_added(n: Node) -> void:
	if style == "dossie" and (n is Label or n is RichTextLabel):
		_fix_label.call_deferred(n)


static func _fix_label(n: Node) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree() or n.has_meta("_inked"):
		return
	if not _on_paper_ground(n):
		return
	n.set_meta("_inked", true)
	if n is Label:
		var l := n as Label
		l.add_theme_color_override("font_color", on_paper(l.get_theme_color("font_color")))
		if l.has_theme_color_override("font_outline_color"):
			l.add_theme_constant_override("outline_size", 0)
	elif n is RichTextLabel:
		var r := n as RichTextLabel
		r.add_theme_color_override("default_color", on_paper(r.get_theme_color("default_color")))


## True when the nearest ancestor with a background is light (paper, a card, a manila tab).
static func _on_paper_ground(n: Node) -> bool:
	var p := n.get_parent()
	while p != null and p is Control:
		if p is Button:
			return true
		if p is PanelContainer or p is Panel or p is TabContainer or p is PopupPanel:
			var sb: StyleBox = (p as Control).get_theme_stylebox("panel")
			if sb is StyleBoxFlat:
				var bc := (sb as StyleBoxFlat).bg_color
				if bc.a > 0.4:
					return bc.get_luminance() > 0.45
			elif sb is StyleBoxTexture:
				return true
		p = p.get_parent()
	return false


## Text sizes in canvas units (the canvas is sized by Game.apply_ui_scale: ~960 units tall on 1080p
## and up at Escala 100%). Nothing smaller than MIN.
const MIN := 14
const SCALE := 1.18                 ## Saira Condensed is narrower than the old default font
const SCALE_DOSSIE := 0.98          ## Courier Prime is much wider

const FONT_DIR := "res://art/fonts/"
static var _fonts := {}


static func font(name: String) -> Font:
	if style == "dossie":
		name = {"display": "paper", "head": "type_bold", "semi": "type_bold", "body": "type"}.get(name, name)
	if not _fonts.has(name):
		var file: String = {"display": "RacingSansOne-Regular.ttf", "head": "SairaCondensed-Bold.ttf",
			"semi": "SairaCondensed-SemiBold.ttf", "body": "SairaCondensed-Medium.ttf",
			"type": "CourierPrime-Regular.ttf", "type_bold": "CourierPrime-Bold.ttf",
			"stamp": "SpecialElite-Regular.ttf", "paper": "AbrilFatface-Regular.ttf"}.get(name, "SairaCondensed-Medium.ttf")
		var f: Font = load(FONT_DIR + file)
		if f == null:
			f = ThemeDB.fallback_font
		_fonts[name] = f
	return _fonts[name]


## HUD drawing factor in canvas units. The HUD used to scale itself by canvas height / 720, which
## kept it at the old size whatever the canvas did; since the UI scale pass (2026-12-09) the canvas
## itself carries the scale (Game.apply_ui_scale), so the HUD draws 1:1 and follows Escala da interface.
static func hud_k() -> float:
	return 1.0


## Options > Interface > Texto (1.0 normal, 1.15 grande).
static func text_scale() -> float:
	return clampf(float(Game.settings.get("text_scale", 1.0)), 0.9, 1.3)


static func px(size: int) -> int:
	return maxi(MIN, roundi(size * (SCALE_DOSSIE if style == "dossie" else SCALE) * text_scale()))


## The current choice in a row of options: dark plate with a yellow edge and a yellow label.
static func mark_chosen(b: Button) -> void:
	if style == "dossie":
		b.add_theme_stylebox_override("normal", _box(P_PAPER, P_STAMP, 3, 8))
		b.add_theme_color_override("font_color", P_STAMP)
		return
	b.add_theme_stylebox_override("normal", _box(PANEL_HI, YELLOW, 2, 8, -0.18))
	b.add_theme_color_override("font_color", YELLOW)


static func _box(col: Color, border := Color(0, 0, 0, 0), bw := 0, pad := 8, skew := 0.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(pad)
	sb.content_margin_left = pad + 6
	sb.content_margin_right = pad + 6
	sb.skew = Vector2(skew, 0)
	sb.anti_aliasing = skew != 0.0
	return sb


## Panel: dark plate with the triple stripe along the top edge.
static var _panel_tex: Texture2D
static func panel_box(pad := 14) -> StyleBoxTexture:
	if _panel_tex == null and style == "dossie":
		# Paper in a manila folder: a manila band along the top, a thin brown edge.
		var pimg := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		pimg.fill(P_PAPER)
		for y in 7:
			for x in 32:
				pimg.set_pixel(x, y, P_MANILA)
		for x in 32:
			pimg.set_pixel(x, 7, P_MANILA.darkened(0.25))
			pimg.set_pixel(x, 31, LINE)
		for y in range(0, 32):
			pimg.set_pixel(0, y, LINE)
			pimg.set_pixel(31, y, LINE)
		_panel_tex = ImageTexture.create_from_image(pimg)
	if _panel_tex == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		img.fill(PANEL)
		for y in 9:
			var col: Color = STRIPE[y / 3]
			for x in 32:
				img.set_pixel(x, y, col)
		for x in 32:
			img.set_pixel(x, 31, LINE)
		for y in range(9, 32):
			img.set_pixel(0, y, LINE)
			img.set_pixel(31, y, LINE)
		_panel_tex = ImageTexture.create_from_image(img)
	var sb := StyleBoxTexture.new()
	sb.texture = _panel_tex
	sb.texture_margin_top = 10
	sb.texture_margin_bottom = 2
	sb.texture_margin_left = 2
	sb.texture_margin_right = 2
	sb.set_content_margin_all(pad)
	sb.content_margin_top = pad + 8
	return sb


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font("body")
	t.default_font_size = px(16)
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_stylebox("panel", "Panel", panel_box())
	# Buttons: slanted plates; focus (pad) and hover fill with the stripe yellow.
	t.set_font("font", "Button", font("head"))
	t.set_font_size("font_size", "Button", px(17))
	t.set_stylebox("normal", "Button", _box(PANEL_HI, Color(0, 0, 0, 0), 0, 8, -0.18))
	t.set_stylebox("hover", "Button", _box(YELLOW, Color(0, 0, 0, 0), 0, 8, -0.18))
	t.set_stylebox("pressed", "Button", _box(ORANGE, Color(0, 0, 0, 0), 0, 8, -0.18))
	t.set_stylebox("hover_pressed", "Button", _box(ORANGE, Color(0, 0, 0, 0), 0, 8, -0.18))
	t.set_stylebox("focus", "Button", _box(YELLOW, ORANGE, 0, 8, -0.18))
	t.set_stylebox("disabled", "Button", _box(Color(1, 1, 1, 0.035), Color(0, 0, 0, 0), 0, 8, -0.18))
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", INK)
	t.set_color("font_focus_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_hover_pressed_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", DIM.darkened(0.35))
	for k in ["OptionButton", "CheckBox", "CheckButton", "MenuButton"]:
		t.set_font("font", k, font("semi"))
		t.set_font_size("font_size", k, px(16))
		t.set_stylebox("normal", k, _box(PANEL_HI, LINE, 1, 6))
		t.set_stylebox("hover", k, _box(PANEL_HI, YELLOW, 2, 6))
		t.set_stylebox("pressed", k, _box(PANEL_HI, ORANGE, 2, 6))
		t.set_stylebox("focus", k, _box(Color(0, 0, 0, 0), YELLOW, 3, 6))
		t.set_color("font_color", k, TEXT)
		t.set_color("font_hover_color", k, Color.WHITE)
		t.set_color("font_focus_color", k, Color.WHITE)
	# Tabs: the selected one is a yellow slanted tab, the rest are plain caps.
	t.set_font("font", "TabContainer", font("head"))
	t.set_font_size("font_size", "TabContainer", px(18))
	t.set_stylebox("panel", "TabContainer", panel_box(16))
	t.set_stylebox("tab_selected", "TabContainer", _box(YELLOW, Color(0, 0, 0, 0), 0, 10, -0.2))
	t.set_stylebox("tab_unselected", "TabContainer", _box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 10))
	t.set_stylebox("tab_hovered", "TabContainer", _box(PANEL_HI, Color(0, 0, 0, 0), 0, 10, -0.2))
	t.set_stylebox("tab_focus", "TabContainer", _box(Color(0, 0, 0, 0), ORANGE, 2, 10, -0.2))
	t.set_stylebox("tabbar_background", "TabContainer", StyleBoxEmpty.new())
	t.set_color("font_selected_color", "TabContainer", INK)
	t.set_color("font_unselected_color", "TabContainer", DIM)
	t.set_color("font_hovered_color", "TabContainer", TEXT)
	t.set_constant("side_margin", "TabContainer", 0)
	# Bars, sliders, scrollbars, fields, popups.
	t.set_stylebox("background", "ProgressBar", _box(Color(1, 1, 1, 0.07), Color(0, 0, 0, 0), 0, 0))
	t.set_stylebox("fill", "ProgressBar", _box(YELLOW, Color(0, 0, 0, 0), 0, 0))
	var sl := _box(Color(1, 1, 1, 0.12), Color(0, 0, 0, 0), 0, 0)
	sl.content_margin_top = 3
	sl.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", sl)
	t.set_stylebox("grabber_area", "HSlider", _box(YELLOW, Color(0, 0, 0, 0), 0, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", _box(YELLOW, Color(0, 0, 0, 0), 0, 3))
	for sb_name in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sb_name, _box(Color(1, 1, 1, 0.05), Color(0, 0, 0, 0), 0, 3))
		t.set_stylebox("grabber", sb_name, _box(LINE, Color(0, 0, 0, 0), 0, 3))
		t.set_stylebox("grabber_highlight", sb_name, _box(YELLOW, Color(0, 0, 0, 0), 0, 3))
		t.set_stylebox("grabber_pressed", sb_name, _box(ORANGE, Color(0, 0, 0, 0), 0, 3))
	t.set_stylebox("normal", "LineEdit", _box(Color(0, 0, 0, 0.4), LINE, 1, 6))
	t.set_stylebox("focus", "LineEdit", _box(Color(0, 0, 0, 0), YELLOW, 2, 6))
	t.set_stylebox("panel", "PopupMenu", _box(PANEL, YELLOW, 2, 6))
	t.set_stylebox("hover", "PopupMenu", _box(YELLOW, Color(0, 0, 0, 0), 0, 4))
	t.set_color("font_hover_color", "PopupMenu", INK)
	t.set_font("font", "PopupMenu", font("semi"))
	t.set_font_size("font_size", "PopupMenu", px(16))
	t.set_stylebox("panel", "TooltipPanel", _box(PANEL, YELLOW, 1, 6))
	if style == "dossie":
		_dossie_theme(t)
	return t


## Dossiê over the Faixa theme: index cards for buttons, manila folder tabs, paper panels, ink.
static func _dossie_theme(t: Theme) -> void:
	t.set_color("font_color", "Label", TEXT)
	var card := _box(P_CARD, LINE, 1, 8)
	var hot := _box(P_MANILA, P_STAMP, 2, 8)
	t.set_stylebox("normal", "Button", card)
	t.set_stylebox("hover", "Button", hot)
	t.set_stylebox("pressed", "Button", _box(P_MANILA.darkened(0.12), P_STAMP, 2, 8))
	t.set_stylebox("hover_pressed", "Button", _box(P_MANILA.darkened(0.12), P_STAMP, 2, 8))
	t.set_stylebox("focus", "Button", _box(P_MANILA, P_STAMP, 3, 8))
	t.set_stylebox("disabled", "Button", _box(Color(P_CARD, 0.45), Color(LINE, 0.5), 1, 8))
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", P_INK)
	t.set_color("font_disabled_color", "Button", Color(P_SOFT, 0.6))
	for k in ["OptionButton", "CheckBox", "CheckButton", "MenuButton"]:
		t.set_stylebox("normal", k, _box(P_CARD, LINE, 1, 6))
		t.set_stylebox("hover", k, _box(P_MANILA, P_STAMP, 2, 6))
		t.set_stylebox("pressed", k, _box(P_MANILA, P_STAMP, 2, 6))
		t.set_stylebox("focus", k, _box(Color(0, 0, 0, 0), P_STAMP, 3, 6))
		for c in ["font_color", "font_hover_color", "font_focus_color"]:
			t.set_color(c, k, P_INK)
	t.set_stylebox("tab_selected", "TabContainer", _box(P_MANILA, Color(0, 0, 0, 0), 0, 10))
	t.set_stylebox("tab_unselected", "TabContainer", _box(Color(0.60, 0.50, 0.34), Color(0, 0, 0, 0), 0, 10))
	t.set_stylebox("tab_hovered", "TabContainer", _box(Color(0.72, 0.61, 0.42), Color(0, 0, 0, 0), 0, 10))
	t.set_stylebox("tab_focus", "TabContainer", _box(Color(0, 0, 0, 0), P_STAMP, 2, 10))
	t.set_color("font_selected_color", "TabContainer", P_INK)
	t.set_color("font_unselected_color", "TabContainer", Color(0.22, 0.17, 0.12))
	t.set_color("font_hovered_color", "TabContainer", P_INK)
	t.set_stylebox("fill", "ProgressBar", _box(P_STAMP, Color(0, 0, 0, 0), 0, 0))
	t.set_stylebox("background", "ProgressBar", _box(Color(0, 0, 0, 0.12), Color(0, 0, 0, 0), 0, 0))
	t.set_stylebox("slider", "HSlider", _box(Color(0, 0, 0, 0.25), Color(0, 0, 0, 0), 0, 3))
	t.set_stylebox("grabber_area", "HSlider", _box(P_STAMP, Color(0, 0, 0, 0), 0, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", _box(P_STAMP, Color(0, 0, 0, 0), 0, 3))
	for sb_name in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sb_name, _box(Color(0, 0, 0, 0.10), Color(0, 0, 0, 0), 0, 3))
		t.set_stylebox("grabber", sb_name, _box(Color(0.55, 0.45, 0.32), Color(0, 0, 0, 0), 0, 3))
		t.set_stylebox("grabber_highlight", sb_name, _box(P_STAMP, Color(0, 0, 0, 0), 0, 3))
		t.set_stylebox("grabber_pressed", sb_name, _box(P_STAMP, Color(0, 0, 0, 0), 0, 3))
	t.set_stylebox("normal", "LineEdit", _box(P_PAPER, LINE, 1, 6))
	t.set_color("font_color", "LineEdit", P_INK)
	t.set_stylebox("panel", "PopupMenu", _box(P_PAPER, LINE, 2, 6))
	t.set_stylebox("hover", "PopupMenu", _box(P_MANILA, Color(0, 0, 0, 0), 0, 4))
	t.set_color("font_color", "PopupMenu", P_INK)
	t.set_color("font_hover_color", "PopupMenu", P_INK)
	t.set_stylebox("panel", "TooltipPanel", _box(P_PAPER, LINE, 1, 6))
	t.set_color("font_color", "TooltipLabel", P_INK)


static func label(text: String, size := 16, col := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px(size))
	l.add_theme_color_override("font_color", col)
	# Accent-coloured and big labels are headings: bold condensed.
	if size >= 20 or col == AMBER or col == ORANGE:
		l.add_theme_font_override("font", font("head"))
	return l


static func wrap(text: String, size := 16, col := TEXT, width := 400.0) -> Label:
	var l := label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


## Decal title: italic display face, with a short triple stripe under it.
static func title(text: String, size := 34, col := TEXT) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font("display"))
	l.add_theme_font_size_override("font_size", px(size))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_x", 3)
	l.add_theme_constant_override("shadow_offset_y", 3)
	v.add_child(l)
	var s := stripes(maxf(80.0, size * 5.0), maxf(6.0, size * 0.22))
	v.add_child(s)
	return v


## Section heading: caps, bold, a thin stripe underneath.
static func heading(text: String, size := 20, col := TEXT) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_font_override("font", font("head"))
	l.add_theme_font_size_override("font_size", px(size))
	l.add_theme_color_override("font_color", col)
	v.add_child(l)
	v.add_child(stripes(maxf(60.0, size * 4.0), 4.0))
	return v


## The triple stripe as a slanted band.
static func stripes(width: float, height: float, slant := -1.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(width, height)
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sl := height * 0.6 if slant < 0 else slant
	if style == "dossie":
		# Dossiê: a typed double rule instead of the car's stripe.
		c.draw.connect(func():
			var col := Color(LINE, 0.95)
			var th := maxf(1.0, c.size.y * 0.22)
			c.draw_rect(Rect2(0, 0, c.size.x, th), col)
			c.draw_rect(Rect2(0, c.size.y - th, c.size.x, th), col))
		return c
	c.draw.connect(func():
		var w := c.size.x
		var h := c.size.y / 3.0
		for i in 3:
			var y := i * h
			c.draw_colored_polygon(PackedVector2Array([Vector2(sl, y), Vector2(w, y), Vector2(w - sl * 0.0, y + h + 0.5), Vector2(0, y + h + 0.5)]), STRIPE[i]))
	return c


static func button(text: String, cb: Callable, enabled := true, width := 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = not enabled
	if width > 0.0:
		b.custom_minimum_size.x = width
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, 34)
	b.pressed.connect(func(): Sfx.ui("ui_click", -10.0))
	b.pressed.connect(cb)
	return b


## Segmented slanted meter (0..100). Kept as a ProgressBar so callers can set .value.
static func bar(value: float, width := 120.0) -> ProgressBar:
	var p := ProgressBar.new()
	p.min_value = 0
	p.max_value = 100
	p.value = value
	p.show_percentage = false
	p.custom_minimum_size = Vector2(width, 14)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("fill", StyleBoxEmpty.new())
	p.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	p.draw.connect(func(): draw_segments(p, p.value / 100.0))
	p.value_changed.connect(func(_v): p.queue_redraw())
	return p


static func meter_color(k: float) -> Color:
	if style == "dossie":
		return P_STAMP if k < 0.3 else (Color(0.72, 0.36, 0.14) if k < 0.55 else (Color(0.55, 0.42, 0.10) if k < 0.8 else P_GOOD))
	return BAD if k < 0.3 else (ORANGE if k < 0.55 else (YELLOW if k < 0.8 else GOOD))


static func draw_segments(c: CanvasItem, k: float, col := Color(0, 0, 0, 0), n := 10) -> void:
	var sz: Vector2 = c.size
	var gw := sz.x / n
	var sl := sz.y * 0.4
	var fill := col if col.a > 0 else meter_color(k)
	for i in n:
		var on := (i + 0.5) / n <= k + 0.001
		var x := i * gw
		c.draw_colored_polygon(PackedVector2Array([Vector2(x + sl, 0), Vector2(x + gw - 2, 0), Vector2(x + gw - 2 - sl, sz.y), Vector2(x, sz.y)]),
			fill if on else (Color(0, 0, 0, 0.12) if style == "dossie" else Color(1, 1, 1, 0.08)))


## Row of button prompts: [[action_or_key, "Label"], ...]. Updates when the player switches device.
static func prompts(items: Array, size := 15) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for it in items:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 6)
		var g := UIGlyph.new()
		g.action = it[0]
		g.size_px = px(size) + 6
		pair.add_child(g)
		var l := label(it[1], size, TEXT)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pair.add_child(l)
		h.add_child(pair)
	return h


## Full-screen backdrop for menus: asphalt black with the stripe running along the bottom.
static func backdrop() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var s := c.size
		c.draw_rect(Rect2(Vector2.ZERO, s), BG)
		if style == "dossie":
			# The desk: dark wood with a soft grain, no stripe.
			var n := 26
			for i in n:
				var y := s.y * i / n
				c.draw_rect(Rect2(0, y, s.x, s.y / n * 0.45), Color(0, 0, 0, 0.06 + 0.04 * float(i % 3)))
			return
		var h := s.y * 0.05
		var y := s.y - h * 1.7
		for i in 3:
			c.draw_colored_polygon(PackedVector2Array([Vector2(-20, y + i * h / 3), Vector2(s.x + 20, y + i * h / 3),
				Vector2(s.x + 20, y + (i + 1) * h / 3 + 0.5), Vector2(-20, y + (i + 1) * h / 3 + 0.5)]), STRIPE[i]))
	c.resized.connect(c.queue_redraw)
	return c
