class_name UIStyle
extends RefCounted
## FAIXA: the game's UI look (approved direction, 2026-12-06).
## Black asphalt panels, the hero car's triple stripe (yellow / orange / red), italic decal titles
## (Racing Sans One) and condensed labels (Saira Condensed). The story layer (DOSSIÊ: typed files,
## stamps, newsprint) lives in UIDossie. Old names (AMBER, ORANGE, TEXT...) are kept so every
## screen picks up the new look without a rewrite.

const BG := Color("0f0f10")
const PANEL := Color("17171a")
const PANEL_HI := Color("26262b")
const LINE := Color("3a3a40")
const YELLOW := Color("f2b705")
const AMBER := YELLOW               ## old name: the accent
const ORANGE := Color("e8601c")
const RED := Color("c8301e")
const BROWN := Color("6b3a1e")
const TEXT := Color("f4efe4")
const INK := Color("111111")        ## text on the yellow stripe
const DIM := Color("a39f97")
const GOOD := Color("b5d65a")
const BAD := Color("ff5a3c")
const STRIPE := [YELLOW, ORANGE, RED]

## Text sizes in the 1280x720 canvas (x1.5 at 1080p, x2 at 1440p). Nothing smaller than MIN.
const MIN := 14
const SCALE := 1.18                 ## Saira Condensed is narrower than the old default font

const FONT_DIR := "res://art/fonts/"
static var _fonts := {}


static func font(name: String) -> Font:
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


## Options > Interface > Texto (1.0 normal, 1.15 grande).
static func text_scale() -> float:
	return clampf(float(Game.settings.get("text_scale", 1.0)), 0.9, 1.3)


static func px(size: int) -> int:
	return maxi(MIN, roundi(size * SCALE * text_scale()))


## The current choice in a row of options: dark plate with a yellow edge and a yellow label.
static func mark_chosen(b: Button) -> void:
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
	return t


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
			fill if on else Color(1, 1, 1, 0.08))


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
		var h := s.y * 0.05
		var y := s.y - h * 1.7
		for i in 3:
			c.draw_colored_polygon(PackedVector2Array([Vector2(-20, y + i * h / 3), Vector2(s.x + 20, y + i * h / 3),
				Vector2(s.x + 20, y + (i + 1) * h / 3 + 0.5), Vector2(-20, y + (i + 1) * h / 3 + 0.5)]), STRIPE[i]))
	c.resized.connect(c.queue_redraw)
	return c
