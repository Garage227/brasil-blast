extends CanvasLayer
## AI overlay (AI plan phase 0, dev keys only): F7 in a run shows what every NPC is thinking.
## Above each hostile or crew car: role, mode/tactic(/phase), chassis %, distance, and a line to its
## target. Traffic gets a small tag; pedestrians within 90 m a dot coloured by state
## (white idle, yellow alert, orange diving, red down). Draws nothing and costs nothing when off.
## Added by RunController through a preload (no class_name).

const KEY := KEY_F7
const PED_RANGE := 90.0
const NPC_RANGE := 260.0
## Ped dot colour by civilians.gd state: IDLE ALERT DIVE LIE GETUP DOWN WALK LOOK FLEE COWER GAWK
const PED_COL := [Color(1, 1, 1, 0.7), Color(1, 0.9, 0.2), Color(1, 0.55, 0.1), Color(1, 0.55, 0.1), Color(0.6, 0.9, 1.0), Color(1, 0.15, 0.1),
	Color(0.7, 1, 0.7, 0.7), Color(1, 1, 0.5), Color(1, 0.3, 0.8), Color(0.8, 0.4, 1.0), Color(0.3, 0.8, 1.0)]
const MOOD_COL := {"alert": Color(1, 0.9, 0.3), "panic": Color(1, 0.5, 0.1), "abandon": Color(0.6, 0.6, 1.0), "furious": Color(1, 0.2, 0.2)}
const TEAM_COL := {1: Color(1, 0.35, 0.3), 2: Color(1, 0.6, 0.2), 3: Color(0.75, 0.5, 1.0), 4: Color(0.7, 0.7, 0.7)}

var run: Node
var on := false
var _canvas: Control
var _font: Font
var _k := Vector2.ONE                ## world viewport px -> canvas px


func _ready() -> void:
	name = "AIOverlay"
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_all)
	add_child(_canvas)
	_font = ThemeDB.fallback_font
	visible = false


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY:
		on = not on
		visible = on
		if run and run.get("hud"):
			run.hud.toast("IA na tela: " + ("ligada" if on else "desligada"), 1.2)


func _process(_delta: float) -> void:
	if on:
		_canvas.queue_redraw()


func _draw_all() -> void:
	if run == null or run.get("cams") == null:
		return
	# The world draws in GameRoot's SubViewport; map its pixels onto this layer's canvas.
	var cam := (run.cams as Node).get_viewport().get_camera_3d()
	if cam == null:
		return
	_k = _canvas.get_viewport_rect().size / cam.get_viewport().get_visible_rect().size
	var p: BBVehicle = run.get("player")
	if p == null or not is_instance_valid(p):
		return
	var pp := p.global_position
	var ai: Dictionary = run.get("ai")
	var roles: Dictionary = run.get("roles")
	var fs := 15
	for v in run.get("enemies"):
		if not is_instance_valid(v) or v.global_position.distance_to(pp) > NPC_RANGE:
			continue
		var a = ai.get(v)
		var txt := str(roles.get(v, "?"))
		if a is AIDriver:
			txt += "  %s/%s" % [a.mode, a.tactic]
			if a._tac_phase != "":
				txt += "/" + a._tac_phase
			if a.hold:
				txt += " (parado)"
			var br = run.get("brain")
			if br and br.brains.has(v):
				txt += "  [%s]" % br.describe(v)
		txt += "  %d%%  %dm" % [int(v.condition.get("chassis", 0)), int(v.global_position.distance_to(pp))]
		if v.is_wrecked:
			txt = "X " + txt
		_tag(cam, v, txt, TEAM_COL.get(v.team, Color.WHITE), fs)
		if a is AIDriver and a.target and is_instance_valid(a.target) and not v.is_wrecked:
			_line(cam, v.global_position + Vector3.UP * 1.6, a.target.global_position + Vector3.UP * 1.0, TEAM_COL.get(v.team, Color.WHITE))
	var crew = run.get("crew")
	if crew:
		for m in crew.members:
			var cv: BBVehicle = m.get("car")
			if cv and is_instance_valid(cv):
				var a2 = m.get("ai")
				var t2 := "%s [%s]" % [str(m.get("name", "")), str(m.get("state", ""))]
				if a2 is AIDriver:
					t2 += "  %s/%s" % [a2.mode, a2.tactic]
				_tag(cam, cv, t2, Color(0.35, 0.95, 0.55), fs)
	var tr = run.get("traffic")
	if tr:
		for c in tr.cars:
			if is_instance_valid(c) and c.global_position.distance_to(pp) < 120.0:
				var mood: String = tr.moods.mood_of(c) if tr.get("moods") else ""
				_tag(cam, c, "%s %d %s" % [str(c.get_meta("traffic_kind", "civ")), int(absf(c.speed) * 3.6), mood.to_upper()],
					TEAM_COL[4] if mood == "" else MOOD_COL.get(mood, Color.WHITE), 12)
	var cv2: Node = run.get("civilians")
	if cv2:
		var pos: PackedVector3Array = cv2.get("_pos")
		var st: PackedByteArray = cv2.get("_state")
		for i in pos.size():
			if pos[i].distance_squared_to(pp) > PED_RANGE * PED_RANGE:
				continue
			var w := pos[i] + Vector3.UP * 1.0
			if cam.is_position_behind(w):
				continue
			var sp := cam.unproject_position(w) * _k
			_canvas.draw_circle(sp, 4.0, PED_COL[mini(st[i], PED_COL.size() - 1)])
	var head := "IA (F7)  inimigos %d  tráfego %d  pedestres %d" % [(run.get("enemies") as Array).size(), tr.cars.size() if tr else 0, (cv2.get("_pos") as PackedVector3Array).size() if cv2 else 0]
	var tracer: Node = run.get("ai_trace")
	if tracer and tracer.file_name != "":
		head += "  gravando " + tracer.file_name
	_canvas.draw_string(_font, Vector2(24, 140), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.9))


func _tag(cam: Camera3D, v: Node3D, txt: String, col: Color, fs: int) -> void:
	var w := v.global_position + Vector3.UP * 2.6
	if cam.is_position_behind(w):
		return
	var sp := cam.unproject_position(w) * _k
	var size := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	_canvas.draw_rect(Rect2(sp - Vector2(size.x * 0.5 + 4, size.y), size + Vector2(8, 6)), Color(0, 0, 0, 0.55))
	_canvas.draw_string(_font, sp - Vector2(size.x * 0.5, 4), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _line(cam: Camera3D, a: Vector3, b: Vector3, col: Color) -> void:
	if cam.is_position_behind(a) or cam.is_position_behind(b):
		return
	_canvas.draw_line(cam.unproject_position(a) * _k, cam.unproject_position(b) * _k, Color(col, 0.6), 1.5)
