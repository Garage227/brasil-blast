class_name UIGlyph
extends Control
## One input prompt, drawn: a key cap, a mouse, or the pad button for the player's controller
## (Xbox colours, PlayStation shapes, Nintendo letters). Follows remapped keys and swaps itself
## when the player changes device.
##   action: an input action ("handbrake", "pause"...), a menu verb ("ui_accept", "ui_cancel",
##   "tab_prev", "tab_next", "subtab_prev", "subtab_next", "ui_alt", "ui_more", "move") or a raw "key:Esc" / "pad:A" / "mouse:L".

var action := "ui_accept":
	set(v):
		action = v
		_refresh()
var size_px := 24:
	set(v):
		size_px = v
		_refresh()
var force := ""   ## "kb" or "pad" to ignore the last device

var _pad := false
var _kb := ""
var _btn := ""

const _PAD_NAMES := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_START: "Start", JOY_BUTTON_BACK: "Back",
	JOY_BUTTON_LEFT_STICK: "LS", JOY_BUTTON_RIGHT_STICK: "RS", JOY_BUTTON_DPAD_UP: "Up", JOY_BUTTON_DPAD_DOWN: "Down",
	JOY_BUTTON_DPAD_LEFT: "Left", JOY_BUTTON_DPAD_RIGHT: "Right", JOY_BUTTON_GUIDE: "Guide", JOY_BUTTON_MISC1: "Share",
	JOY_BUTTON_PADDLE1: "P1", JOY_BUTTON_PADDLE2: "P2", JOY_BUTTON_PADDLE3: "P3", JOY_BUTTON_PADDLE4: "P4", JOY_BUTTON_TOUCHPAD: "Touch"}
## Menu verbs and analogue controls that are not in GameInput.KEYS / BUTTONS: [keyboard, pad].
const VERBS := {
	"ui_accept": ["Enter", "A"], "ui_cancel": ["Esc", "B"], "ui_alt": ["X", "X"], "ui_more": ["Y", "Y"],
	"tab_prev": ["Q", "LB"], "tab_next": ["E", "RB"], "subtab_prev": ["Z", "LT"], "subtab_next": ["C", "RT"], "move": ["Setas", "LS"], "skip": ["Esc", "Start"],
	"accelerate": ["", "RT"], "brake": ["", "LT"], "steer": ["A / D", "LS"], "aim": ["mouse:M", "RS"],
	"weapon_swap": ["Z / V", ""], "pad_radio": ["N", ""], "pad_view": ["R", ""],
	"fire_primary": ["mouse:L", ""], "fire_secondary": ["mouse:R", ""], "fire_heavy": ["", ""],
}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_refresh()


var _rev := -1

func _process(_d: float) -> void:
	var p := _want_pad()
	if p != _pad or _rev != GameInput.binds_rev:
		_refresh()


func _want_pad() -> bool:
	if force == "kb":
		return false
	if force == "pad":
		return true
	return GameInput.using_pad if is_instance_valid(GameInput) else false


func _refresh() -> void:
	_rev = GameInput.binds_rev if is_instance_valid(GameInput) else -1
	_pad = _want_pad()
	_kb = ""
	_btn = ""
	if action.begins_with("key:"):
		_kb = action.substr(4)
	elif action.begins_with("mouse:"):
		_kb = action
	elif action.begins_with("pad:"):
		_btn = action.substr(4)
	else:
		if VERBS.has(action):
			_kb = VERBS[action][0]
			_btn = VERBS[action][1]
		if _kb == "" and GameInput.KEYS.has(action):
			_kb = GameInput.key_name(action)
		if _btn == "" and GameInput.pad_button(action) >= 0:
			_btn = _PAD_NAMES.get(GameInput.pad_button(action), "?")
		if action == "fire_secondary" and not _pad:
			_kb = "mouse:R"
	if action.begins_with("pad:"):
		_pad = true
	elif action.begins_with("key:") or action.begins_with("mouse:"):
		_pad = false
	elif _btn == "":
		_pad = false
	elif _kb == "":
		_pad = true
	_kb = {"Escape": "Esc", "Space": "Espaço", "Shift": "Shift", "Enter": "Enter", "Backspace": "⌫"}.get(_kb, _kb)
	custom_minimum_size = Vector2(_width(), size_px)
	update_minimum_size()
	queue_redraw()


func _style() -> String:
	var forced := str(Game.settings.get("pad_glyphs", "auto"))
	return GameInput.pad_style if forced == "auto" else forced


func _width() -> float:
	var s := float(size_px)
	if _pad:
		if _btn in ["A", "B", "X", "Y", "LS", "RS"]:
			return s
		if _btn in ["Up", "Down", "Left", "Right"]:
			return s
		return maxf(s * 1.4, _tw(_pad_label(_btn), s * 0.55) + s * 0.6)
	if _kb.begins_with("mouse:"):
		return s * 0.75
	return maxf(s, _tw(_kb, s * 0.6) + s * 0.55)


func _tw(t: String, fs: float) -> float:
	return UIStyle.font("head").get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs)).x


func _pad_label(b: String) -> String:
	return GameInput.pad(b) if b in ["LB", "RB", "LT", "RT", "Start", "Back"] else b


func _draw() -> void:
	_paint(self)


func _paint(ci: CanvasItem) -> void:
	var s := float(size_px)
	var r := Rect2(Vector2.ZERO, Vector2(_width(), s))
	var f := UIStyle.font("head")
	if not _pad:
		if _kb.begins_with("mouse:"):
			_draw_mouse(ci, r, _kb.substr(6))
			return
		# Key cap: light cap with a darker lip.
		ci.draw_rect(Rect2(r.position + Vector2(0, s * 0.1), r.size), Color(0, 0, 0, 0.55))
		ci.draw_rect(Rect2(r.position, r.size - Vector2(0, s * 0.08)), Color("e9e4d8"))
		ci.draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, r.size.y * 0.7)), Color("f7f3ea"))
		var fs := int(s * 0.6)
		ci.draw_string(f, Vector2(0, s * 0.5 + fs * 0.36), _kb, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, UIStyle.INK)
		return
	var st := _style()
	var c := r.get_center()
	var rad := s * 0.5
	if _btn in ["A", "B", "X", "Y"]:
		ci.draw_circle(c + Vector2(0, s * 0.06), rad, Color(0, 0, 0, 0.55))
		ci.draw_circle(c, rad, Color("1b1b1f"))
		var face := {"A": Color("5cb85c"), "B": Color("e0483a"), "X": Color("3b7dd8"), "Y": Color("f2b705")}
		if st == "playstation":
			var ps := {"A": "cross", "B": "circle", "X": "square", "Y": "triangle"}
			var pc := {"cross": Color("7fa7e8"), "circle": Color("e06a6a"), "square": Color("d88ac8"), "triangle": Color("5cc8a8")}
			var shape: String = ps[_btn]
			ci.draw_arc(c, rad - 1, 0, TAU, 32, pc[shape], 2.0, true)
			var k := rad * 0.45
			match shape:
				"cross":
					ci.draw_line(c - Vector2(k, k), c + Vector2(k, k), pc[shape], 2.5, true)
					ci.draw_line(c + Vector2(-k, k), c + Vector2(k, -k), pc[shape], 2.5, true)
				"circle":
					ci.draw_arc(c, k, 0, TAU, 24, pc[shape], 2.5, true)
				"square":
					ci.draw_rect(Rect2(c - Vector2(k, k) * 0.85, Vector2(k, k) * 1.7), pc[shape], false, 2.5)
				"triangle":
					ci.draw_polyline(PackedVector2Array([c + Vector2(0, -k), c + Vector2(k, k * 0.7), c + Vector2(-k, k * 0.7), c + Vector2(0, -k)]), pc[shape], 2.5, true)
			return
		var letter: String = _btn if st != "nintendo" else GameInput.pad(_btn)
		var col: Color = face[_btn] if st != "nintendo" else Color("e9e4d8")
		ci.draw_arc(c, rad - 1, 0, TAU, 32, col, 2.0, true)
		var fs2 := int(s * 0.62)
		ci.draw_string(f, Vector2(0, c.y + fs2 * 0.36), letter, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs2, col)
		return
	if _btn in ["LS", "RS"]:
		ci.draw_circle(c, rad, Color("1b1b1f"))
		ci.draw_arc(c, rad - 1, 0, TAU, 32, Color("e9e4d8"), 2.0, true)
		ci.draw_circle(c, rad * 0.55, Color("3a3a40"))
		var fs3 := int(s * 0.42)
		var lab: String = _btn.substr(0, 1) if st != "playstation" else ("L3" if _btn == "LS" else "R3")
		ci.draw_string(f, Vector2(0, c.y + fs3 * 0.36), lab, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs3, Color("e9e4d8"))
		return
	if _btn in ["Up", "Down", "Left", "Right"]:
		var w := s * 0.32
		var arm := Color("3a3a40")
		ci.draw_rect(Rect2(c - Vector2(w * 0.5, rad), Vector2(w, s)), arm)
		ci.draw_rect(Rect2(c - Vector2(rad, w * 0.5), Vector2(s, w)), arm)
		var d: Vector2 = {"Up": Vector2(0, -1), "Down": Vector2(0, 1), "Left": Vector2(-1, 0), "Right": Vector2(1, 0)}[_btn]
		ci.draw_rect(Rect2(c + d * rad * 0.55 - Vector2(w, w) * 0.5, Vector2(w, w)), UIStyle.YELLOW)
		return
	# Shoulders, triggers, Start/Back: a rounded plate with the pad's own name.
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("1b1b1f")
	sb.border_color = Color("e9e4d8")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(int(s * 0.3))
	if _btn in ["LT", "RT"]:
		sb.corner_radius_bottom_left = 2
		sb.corner_radius_bottom_right = 2
	ci.draw_style_box(sb, r)
	var fs4 := int(s * 0.52)
	ci.draw_string(f, Vector2(0, c.y + fs4 * 0.36), _pad_label(_btn), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs4, Color("e9e4d8"))


func _draw_mouse(ci: CanvasItem, r: Rect2, which: String) -> void:
	var s := r.size
	var body := Rect2(Vector2(s.x * 0.05, 0), Vector2(s.x * 0.9, s.y))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("e9e4d8")
	sb.set_corner_radius_all(int(s.x * 0.45))
	ci.draw_style_box(sb, body)
	var mid := body.position.x + body.size.x * 0.5
	ci.draw_line(Vector2(mid, 2), Vector2(mid, s.y * 0.42), Color("1b1b1f"), 1.5)
	ci.draw_line(Vector2(body.position.x + 2, s.y * 0.42), Vector2(body.end.x - 2, s.y * 0.42), Color("1b1b1f"), 1.5)
	var hl := UIStyle.ORANGE
	match which:
		"L":
			ci.draw_rect(Rect2(Vector2(body.position.x + s.x * 0.12, s.y * 0.1), Vector2(mid - body.position.x - s.x * 0.16, s.y * 0.28)), hl)
		"R":
			ci.draw_rect(Rect2(Vector2(mid + s.x * 0.04, s.y * 0.1), Vector2(body.end.x - mid - s.x * 0.16, s.y * 0.28)), hl)
		"M":
			ci.draw_rect(Rect2(Vector2(mid - 2, s.y * 0.12), Vector2(4, s.y * 0.24)), hl)


## Paint a prompt straight onto another canvas item (the run HUD draws its own canvas).
## Returns the glyph's width. pos is in the target's own (untransformed) coordinates.
static var _cache := {}
static func paint(ci: CanvasItem, pos: Vector2, act: String, px: int, xf := Transform2D.IDENTITY) -> float:
	var key := "%s@%d" % [act, px]
	var g: UIGlyph = _cache.get(key)
	if g == null:
		g = UIGlyph.new()
		g.size_px = px
		g.action = act
		_cache[key] = g
	elif g._pad != g._want_pad() or g._rev != GameInput.binds_rev:
		g._refresh()
	ci.draw_set_transform_matrix(xf * Transform2D(0.0, pos))
	g._paint(ci)
	ci.draw_set_transform_matrix(xf)
	return g._width()
