class_name UIStyle
extends RefCounted
## LETREIRO: the game's UI look (approved by Daniel 2026-12-18; plan doc Ge73HPqhEhDThefcz9yLtJ).
## Logo, palette and UX flow are kept from Faixa; the shapes are new: tin plates, enamel, paper,
## the bus blind, Dymo tape and Arauto dials (ui/theme/letreiro.gd), painted slab headings (Alfa
## Slab One) and Barlow Condensed for data. No skewed plates, no stripe underlines. The story layer
## (Dossiê: typed files, stamps, newsprint) stays in UIDossie and is always on.
## The F10 style picker (2026-12-08 playtest) is retired: Letreiro is the only style. The old names
## (AMBER, ORANGE, TEXT...) are kept so every screen keeps working without a rewrite.

const STYLES := ["letreiro"]
const STYLE_NAMES := {"letreiro": "Letreiro"}
static var style := "letreiro"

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
	return false


## The story layer (cutscene title cards, news pages, the debrief paper, Extras files) is Dossiê in
## faixa_dossie and dossie, Faixa in faixa.
static func story_dossie() -> bool:
	return true


## Set the style from the settings (Game autoload at boot, Options, F10). Returns true if changed.
static func apply_style(s := "") -> bool:
	s = "letreiro"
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
const SCALE := 1.18                 ## Barlow Condensed is narrower than the old default font
const SCALE_DOSSIE := 0.98          ## Courier Prime is much wider

const FONT_DIR := "res://art/fonts/"
static var _fonts := {}


static func font(name: String) -> Font:
	if style == "dossie":
		name = {"display": "paper", "head": "type_bold", "semi": "type_bold", "body": "type"}.get(name, name)
	if not _fonts.has(name):
		# Letreiro: "display" (big titles) and "slab" are the sign-painter's Alfa Slab One;
		# Racing Sans One ("logo") stays only in the BRASIL BLAST logo, which is kept as it was.
		var file: String = {"display": "AlfaSlabOne-Regular.ttf", "slab": "AlfaSlabOne-Regular.ttf", "logo": "RacingSansOne-Regular.ttf",
			"head": "BarlowCondensed-Bold.ttf", "semi": "BarlowCondensed-SemiBold.ttf", "body": "BarlowCondensed-Medium.ttf",
			"type": "CourierPrime-Regular.ttf", "type_bold": "CourierPrime-Bold.ttf",
			"stamp": "SpecialElite-Regular.ttf", "paper": "AbrilFatface-Regular.ttf"}.get(name, "BarlowCondensed-Medium.ttf")
		var f: Font = load(FONT_DIR + file)
		if f == null:
			f = ThemeDB.fallback_font
		elif f is FontFile:
			# Smooth vector edges at any size (no pixel look at 3440x1440).
			var ff := (f as FontFile).duplicate() as FontFile
			ff.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			ff.hinting = TextServer.HINTING_LIGHT
			ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
			ff.multichannel_signed_distance_field = false
			f = ff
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


## Letreiro plate: square-cut tin with a rolled (darker) edge and a soft drop, never skewed.
## (skew is kept as a parameter for old callers and ignored.)
static func _box(col: Color, border := Color(0, 0, 0, 0), bw := 0, pad := 8, _skew := 0.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	var solid := col.a > 0.5
	if bw == 0 and solid:
		border = col.darkened(0.38)
		bw = 2
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(4 if solid or bw > 0 else 0)
	sb.corner_detail = 5
	if solid:
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = 3
		sb.shadow_offset = Vector2(1, 2)
	sb.set_content_margin_all(pad)
	sb.content_margin_left = pad + 6
	sb.content_margin_right = pad + 6
	sb.anti_aliasing = true
	return sb


## Panel: pegboard (Eucatex) with a chrome rail along the top edge. The centre is one 24-unit
## tile with a hole, tiled, so the hole grid stays even at any panel size.
static var _panel_tex: Texture2D
static func panel_box(pad := 14) -> StyleBoxTexture:
	if _panel_tex == null:
		var w := 28
		var h := 32
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var board := Color(0.115, 0.098, 0.082, 0.96)
		img.fill(board)
		for y in 6:
			var t := float(y) / 5.0
			var col := Color("d8d5cc").lerp(Color("6f6c66"), t)
			if y == 5:
				col = Color(0.03, 0.03, 0.03)
			for x in w:
				img.set_pixel(x, y, col)
		var hc := Vector2(2 + 12, 6 + 12)
		for y in range(6, h - 2):
			for x in range(2, w - 2):
				var d := Vector2(x + 0.5, y + 0.5).distance_to(hc)
				var cov := clampf(2.6 - d, 0.0, 1.0)
				if cov > 0.0:
					img.set_pixel(x, y, board.lerp(Color(0.035, 0.03, 0.025, 1.0), cov))
		for y in range(6, h):
			for x in [0, 1, w - 2, w - 1]:
				img.set_pixel(x, y, Color(0.06, 0.05, 0.04))
		for x in w:
			img.set_pixel(x, h - 1, Color(0.05, 0.04, 0.035))
			img.set_pixel(x, h - 2, Color(0.07, 0.06, 0.05))
		_panel_tex = ImageTexture.create_from_image(img)
	var sb := StyleBoxTexture.new()
	sb.texture = _panel_tex
	sb.texture_margin_top = 6
	sb.texture_margin_bottom = 2
	sb.texture_margin_left = 2
	sb.texture_margin_right = 2
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	sb.set_content_margin_all(pad)
	sb.content_margin_top = pad + 6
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
	# Letreiro: every tab is a tin plate hanging from a chrome rail; the open one is Amarelo Placa.
	t.set_stylebox("tab_unselected", "TabContainer", _box(Letreiro.MARTELADO, Color(0, 0, 0, 0), 0, 10))
	t.set_stylebox("tab_hovered", "TabContainer", _box(PANEL_HI, Color(0, 0, 0, 0), 0, 10, -0.2))
	t.set_stylebox("tab_focus", "TabContainer", _box(Color(0, 0, 0, 0), ORANGE, 2, 10, -0.2))
	var rail := StyleBoxFlat.new()
	rail.bg_color = Color(0, 0, 0, 0)
	rail.border_color = Letreiro.CROMO.darkened(0.2)
	rail.border_width_top = 4
	rail.content_margin_top = 8
	t.set_stylebox("tabbar_background", "TabContainer", rail)
	t.set_constant("tab_separation", "TabContainer", 6)
	t.set_color("font_selected_color", "TabContainer", INK)
	t.set_color("font_unselected_color", "TabContainer", Color(Letreiro.CREME, 0.8))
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


## Painted title: Alfa Slab One with the sign-painter's ink drop (Letreiro rule 2). No stripe.
static func title(text: String, size := 34, col := TEXT) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font("slab"))
	l.add_theme_font_size_override("font_size", px(int(size * 0.86)))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(Letreiro.TINTA, 0.9))
	var o := maxi(2, int(size * 0.06))
	l.add_theme_constant_override("shadow_offset_x", o)
	l.add_theme_constant_override("shadow_offset_y", o)
	v.add_child(l)
	return v


## Section heading: painted slab caps, ink drop, no underline.
static func heading(text: String, size := 20, col := TEXT) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_font_override("font", font("slab"))
	l.add_theme_font_size_override("font_size", px(int(size * 0.82)))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(Letreiro.TINTA, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	v.add_child(l)
	return v


## Old stripe band: in Letreiro a thin chrome rail (kept for callers that used it as a divider).
static func stripes(width: float, height: float, _slant := -1.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(width, minf(height, 4.0))
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var h := c.size.y
		c.draw_rect(Rect2(0, 0, c.size.x, h), Letreiro.CROMO.darkened(0.3))
		c.draw_rect(Rect2(0, 0, c.size.x, h * 0.45), Letreiro.CROMO.lightened(0.15)))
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
	return BAD if k < 0.3 else (ORANGE if k < 0.55 else (YELLOW if k < 0.8 else TEXT))


static func draw_segments(c: CanvasItem, k: float, col := Color(0, 0, 0, 0), n := 10) -> void:
	var sz: Vector2 = c.size
	var gw := sz.x / n
	var sl := 0.0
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


## Full-screen backdrop for menus: a dark painted wall with faint board seams and a vignette.
static func backdrop() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var s := c.size
		c.draw_rect(Rect2(Vector2.ZERO, s), BG)
		var n := 14
		for i in n:
			var x := s.x * i / n
			c.draw_line(Vector2(x, 0), Vector2(x, s.y), Color(0, 0, 0, 0.25), 2.0)
			c.draw_line(Vector2(x + 2, 0), Vector2(x + 2, s.y), Color(1, 1, 1, 0.018), 1.0)
		for i in 6:
			var t := float(i) / 6.0
			c.draw_rect(Rect2(0, s.y * (1.0 - t * 0.18), s.x, s.y * 0.04), Color(0, 0, 0, 0.05)))
	c.resized.connect(c.queue_redraw)
	return c
