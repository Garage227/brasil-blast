class_name RunHUD
extends CanvasLayer
## First-person run HUD, drawn at full window resolution over the low-res world:
## crosshair (and the hood gun's real aim when its gimbal runs out), enemy markers,
## speed/gear/rpm, armour by facing, weapons and ammo, objective, minimap, radio subtitles,
## heat lights, countdown, end banner, damage flash, and the Esc pause menu.

var run: RunController
var canvas: Control
var pause_panel: Control
var font: Font
var _radio: Array = []           ## [{who, text, life}]
const _TOAST_QUEUE := preload("res://ui/toast_queue.gd")
var toasts := _TOAST_QUEUE.new()   ## one toast at a time (ui/toast_queue.gd)
var _deck := {}                  ## car radio panel: {line1, line2, band, life}
var _banner := {}
var _flash := 0.0
var _map_pts := PackedVector2Array()
var _map_rect := Rect2()
var _hooked := false
var _hitm := 0.0                 ## hit marker time left
var _hitm_col := Color.WHITE
var _hitm_big := false
var _hitm_tyre := false          ## the last hit landed on a tyre: round marker
## Big pulp callout in the middle of the screen: {title, sub, good, life}.
var _callout := {}
const CALLOUT_LIFE := 1.6
## Feel pass (cockpit awareness): which side the last hits came from, and the door mirrors that
## pop up on the HUD when a hostile is alongside or behind on that side.
var _flash_side := {"front": 0.0, "rear": 0.0, "left": 0.0, "right": 0.0}
var _pop := {"left": 0.0, "right": 0.0}
const THREAT_M := 45.0           ## hostiles closer than this get an edge marker when out of view
const POP_M := 22.0              ## a hostile this close beside or behind pops that side's mirror

const WHITE := Color(1, 1, 1)
const SHADOW := Color(0, 0, 0, 0.7)
const AMBER := Color(1.0, 0.72, 0.2)
const RED := Color(0.95, 0.2, 0.12)
const CIVIL := Color(0.35, 0.7, 1.0)     ## civilians: still shootable, but never mistaken for a target


const PAUSE_GRACE_MS := 900
const PAUSE_GRACE_FRAMES := 30
var _born_ms := 0
var _born_frame := 0


## Keys queued while the run loaded arrive in its first frames; mashing goes on a moment longer.
func _in_grace() -> bool:
	return Engine.get_process_frames() - _born_frame < PAUSE_GRACE_FRAMES or Time.get_ticks_msec() - _born_ms < PAUSE_GRACE_MS


func _ready() -> void:
	add_to_group("run_hud")          # F2 bug-report toast (GameInput)
	add_to_group("restyle")          # UI style picker (F10 / Options)
	_born_ms = Time.get_ticks_msec()
	_born_frame = Engine.get_process_frames()
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	font = UIStyle.font("head")
	canvas = Control.new()
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw_hud)
	add_child(canvas)
	_build_pause()
	_sync_perf()
	Game.display_changed.connect(_sync_perf)


var _guide_t := 0.0
var _guide_on := false
var _guide_ang := 0.0                       ## radians, 0 = straight ahead, + = to the right
var _guide_pts: Array[Vector3] = []


## The way to the zone job's goal through the streets, re-planned a few times a second.
func _update_guide(delta: float) -> void:
	_guide_on = false
	if run == null or run.zone == null or run.zone_job == null or run.player == null or run.state != "live":
		return
	var goal: Vector3 = run.zone_job.goal_point
	if goal == Vector3.INF:
		return
	var pp: Vector3 = run.player.global_position
	var fwd: Vector3 = -run.player.global_transform.basis.z
	fwd.y = 0.0
	_guide_t -= delta
	if _guide_t <= 0.0 or _guide_pts.is_empty():
		_guide_t = 0.4
		_guide_pts = run.zone.path_points(pp, fwd, goal)
		_guide_pts[0] = pp
	# Aim at the first corner at least 18 m away (or the goal): far enough to read as a turn.
	var aim := goal
	for i in range(1, _guide_pts.size()):
		if Vector2(_guide_pts[i].x - pp.x, _guide_pts[i].z - pp.z).length() > 18.0:
			aim = _guide_pts[i]
			break
	var to := aim - pp
	to.y = 0.0
	if to.length() < 1.0 or fwd.length() < 0.1:
		return
	_guide_ang = fwd.normalized().signed_angle_to(to.normalized(), Vector3.DOWN)
	_guide_on = true


func _process(delta: float) -> void:
	_perf_tick()
	_update_guide(delta)
	if run == null or run.player == null:
		return
	if not _hooked:
		_hooked = true
		run.player.hit_taken.connect(func(a, f, _b):
			if _flash_side.has(f):
				_flash_side[f] = minf(1.0, _flash_side[f] + a / 14.0)
			else:
				_flash = minf(1.0, _flash + a / 25.0))
		if run.gunner and run.gunner.weapons:
			run.gunner.weapons.hit_confirmed.connect(_on_hit_confirmed)
			run.gunner.weapons.tyre_hit.connect(_on_tyre_hit)
		_map_pts = run.district.polyline_2d(25.0)
		var r := Rect2(_map_pts[0], Vector2.ZERO)
		for p in _map_pts:
			r = r.expand(p)
		_map_rect = r.grow(30.0)
	_flash = maxf(0.0, _flash - delta * 1.6)
	for side in _flash_side:
		_flash_side[side] = maxf(0.0, _flash_side[side] - delta * 1.8)
	_update_pop(delta)
	_hitm = maxf(0.0, _hitm - delta)
	if run and run.player and canvas:
		_update_zones(run.cams.current_camera() if run.cams else null, canvas.size, UIStyle.hud_k())
	if callout_covering() or flair_covering():
		cover_s += delta / maxf(Engine.time_scale, 0.01)
	if not _callout.is_empty():
		_callout.life -= delta / maxf(Engine.time_scale, 0.01)
		if _callout.life <= 0.0:
			_callout = {}
	for r in _radio:
		r.life -= delta
	if _radio.size() > 0 and _radio[0].life <= 0.0:
		_radio.pop_front()
	if not _deck.is_empty():
		_deck.life -= delta
		if _deck.life <= 0.0:
			_deck = {}
	# One toast at a time (launch review Phase 0): only the head of the queue ages; the rest
	# wait their turn, and nothing ages during the countdown.
	toasts.tick(delta, run.state == "countdown")
	for f in _flair:
		f.life -= delta / maxf(Engine.time_scale, 0.01)
	_flair = _flair.filter(func(x): return x.life > 0.0)
	canvas.queue_redraw()


## Hit marker: grey-white X on armour plate, orange on bare chassis, big red X on the kill.
func _on_hit_confirmed(armour: bool, killed: bool) -> void:
	_hitm_tyre = false
	_hitm_big = killed
	_hitm = 0.35 if killed else 0.12
	_hitm_col = RED if killed else (Color(0.85, 0.85, 0.8) if armour else Color(1.0, 0.55, 0.15))


func _on_tyre_hit(blown: bool) -> void:
	_hitm_big = blown
	_hitm_tyre = true
	_hitm = 0.3 if blown else 0.14
	_hitm_col = Color(1.0, 0.85, 0.2) if blown else Color(0.95, 0.95, 0.55)


## Big centre-screen word for a takedown or a critical. A new one replaces the old.
func callout(title: String, sub: String, good := true) -> void:
	_callout = {"title": title, "sub": sub, "good": good, "life": CALLOUT_LIFE}


var _cf := UIStyle.font("display")
## UI style picker: Dossiê draws the HUD as paper slips (ink text, stamps). _paper holds this
## frame's paper rects in screen space so text landing on one is inked instead of shadowed.
var _dz := false
var _paper: Array[Rect2] = []


func _draw_callout(vs: Vector2, k: float) -> void:
	if _callout.is_empty():
		return
	var age: float = CALLOUT_LIFE - _callout.life
	var a := clampf(_callout.life / 0.35, 0.0, 1.0)
	# Punch in: starts big and snaps to size in the first tenth of a second.
	var punch := 1.0 + 0.6 * clampf(1.0 - age / 0.12, 0.0, 1.0)
	var col: Color = Color(UIStyle.YELLOW, a) if _callout.good else Color(UIStyle.BAD, a)
	# Feel pass: keep the road and the aim point clear. In the cockpit the callout sits low, over
	# the dashboard; in chase view it sits high, above the horizon. Smaller than before.
	var size := int(44 * k * punch)
	var y := _callout_y(vs, k, size)
	if _dz:
		_stamp(Vector2(vs.x * 0.5, y - size * 0.32), String(_callout.title).to_upper(), size, -6.0,
			Color(UIStyle.P_STAMP.lightened(0.15) if _callout.good else UIStyle.P_STAMP, a))
		var sfs := int(15 * k)
		var stw := font.get_string_size(_callout.sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
		if _callout.sub != "":
			_plate(Rect2((vs.x - stw) * 0.5 - 10 * k, y + 10 * k, stw + 20 * k, 22 * k), Color(0.07, 0.07, 0.08, 0.8 * a), 0)
		_text(Vector2(0, y + 26 * k), _callout.sub, sfs, Color(UIStyle.TEXT, a), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		return
	var sh := Color(0, 0, 0, 0.8 * a)
	for o in [Vector2(4, 4), Vector2(-2, 3), Vector2(3, -2)]:
		canvas.draw_string(_cf, Vector2(0, y) + o * k, _callout.title, HORIZONTAL_ALIGNMENT_CENTER, vs.x, size, sh)
	canvas.draw_string(_cf, Vector2(0, y), _callout.title, HORIZONTAL_ALIGNMENT_CENTER, vs.x, size, col)
	_text(Vector2(0, y + 26 * k), _callout.sub, int(16 * k), Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, vs.x)


## Feel target: no callout over the aim point or the lane ahead. Each frame the HUD works out
## what must stay clear (the crosshair and the road 20-150 m ahead in your lane) and puts the
## callout and flair lines in the first slot that misses both. cover_s counts any time no slot
## was free (FeelLog reads it; the target is 0).
var _zones: Array[Rect2] = []
var cover_s := 0.0
const SLOTS_COCKPIT := [0.70, 0.80, 0.20]
const SLOTS_CHASE := [0.25, 0.20, 0.76]


func _update_zones(cam: Camera3D, vs: Vector2, k: float) -> void:
	_zones.clear()
	# The radio subtitle band: flair lines ("Sucata: ...") were drawn under it (2026-12-07).
	var rb := _radio_rect(vs, k)
	if rb.size.x > 0.0:
		_zones.append(rb.grow(6 * k))
	if cam == null or run.player == null or (run.cams and run.cams.in_cinematic()):
		return
	if run.gunner and run.state != "done":
		var ap: Variant = _project(cam, run.gunner.aim_point)
		if ap != null:
			_zones.append(Rect2((ap as Vector2) - Vector2(40, 40) * k, Vector2(80, 80) * k))
	var d: District = run.district
	if d:
		var s0 := d.offset_of(run.player.global_position)
		var lat := d.lateral_of(run.player.global_position, s0)
		var r := Rect2()
		var any := false
		for ds in [20.0, 45.0, 80.0, 150.0]:
			for dl in [-2.0, 2.0]:
				var pp: Variant = _project(cam, d.point_at(s0 + ds, lat + dl) + Vector3.UP * 0.6)
				if pp == null:
					continue
				var q: Vector2 = pp
				if not Rect2(Vector2.ZERO, vs).has_point(q):
					continue
				r = Rect2(q, Vector2.ZERO) if not any else r.expand(q)
				any = true
		if any:
			_zones.append(r.grow(10 * k))


## Where the radio subtitle box sits (empty Rect2 when nobody is talking).
func _radio_rect(vs: Vector2, k: float) -> Rect2:
	if _radio.is_empty():
		return Rect2()
	var rd: Dictionary = _radio[0]
	var bfs := int(17 * k)
	var bf := UIStyle.font("body")
	var tw := bf.get_string_size(rd.text, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs).x
	var w := minf(vs.x * 0.56, maxf(tw + 40 * k, 360 * k))
	var lines := ceili(tw / (w - 40 * k))
	var bh := (26 + 22 * lines) * k
	return Rect2(Vector2((vs.x - w) * 0.5, vs.y - 168 * k - bh), Vector2(w, bh + 10 * k))


func _band(y: float, h_up: float, h_down: float, vs: Vector2) -> Rect2:
	return Rect2(vs.x * 0.25, y - h_up, vs.x * 0.5, h_up + h_down)


func _slot_free(b: Rect2) -> bool:
	for z in _zones:
		if z.intersects(b):
			return false
	return true


func _callout_y(vs: Vector2, k: float, size: int) -> float:
	var cockpit := run.cams != null and run.cams.mode == CarCameras.Mode.COCKPIT and not run.cams.in_cinematic()
	var slots: Array = SLOTS_COCKPIT if cockpit else SLOTS_CHASE
	for f in slots:
		if _slot_free(_band(vs.y * f, size * 0.85, 34 * k, vs)):
			return vs.y * f
	# All three preferred rows taken (aim point + lane + a radio line at once): walk the screen
	# for any clear row before giving up and covering something (target_test cover 2026-12-08).
	for i in range(2, 18):
		var f := 0.06 + i * 0.05
		if _slot_free(_band(vs.y * f, size * 0.85, 34 * k, vs)):
			return vs.y * f
	return vs.y * slots[0]


func callout_covering() -> bool:
	if _callout.is_empty():
		return false
	var vs := canvas.size
	var k := UIStyle.hud_k()
	return not _slot_free(_band(_callout_y(vs, k, int(44 * k)), 44 * k * 0.85, 34 * k, vs))


func radio(who: String, text: String) -> void:
	_radio.append({"who": who, "text": text, "life": 5.5})
	Sfx.ui("radio_squelch", -8.0)
	Sfx.duck_music(clampf(text.length() * 0.05, 1.5, 4.5))


const FLAIR_LIFE := 1.3
var _flair: Array = []

## A small stunt line under the callout ("TIROU FINO!", "NO FIO DA NAVALHA!"); at most three at once.
func flair(text: String) -> void:
	_flair.append({"text": text, "life": FLAIR_LIFE})
	if _flair.size() > 3:
		_flair.pop_front()


func _flair_y(vs: Vector2, k: float) -> float:
	var cockpit := run.cams != null and run.cams.mode == CarCameras.Mode.COCKPIT
	var slots: Array = [0.78, 0.86, 0.24] if cockpit else [0.33, 0.20, 0.80]
	var h := 26 * k * maxf(1, _flair.size())
	for f in slots:
		if _slot_free(_band(vs.y * f, 22 * k, h, vs)):
			return vs.y * f
	for i in range(2, 18):
		var f := 0.06 + i * 0.05
		if _slot_free(_band(vs.y * f, 22 * k, h, vs)):
			return vs.y * f
	return vs.y * slots[0]


func flair_covering() -> bool:
	if _flair.is_empty():
		return false
	var vs := canvas.size
	var k := UIStyle.hud_k()
	return not _slot_free(_band(_flair_y(vs, k), 22 * k, 26 * k * _flair.size(), vs))


## The car radio's face (core/car_radio.gd): a dark strip with an amber dial and its needle
## at the station, the station or tape on top, the song (or the DJ's line) under it.
func radio_panel(info: Dictionary, life := 4.5) -> void:
	_deck = info.duplicate()
	_deck["life"] = life


func _draw_deck(vs: Vector2, k: float) -> void:
	if _deck.is_empty():
		return
	var a := clampf(_deck.life * 2.0, 0.0, 1.0)
	var w := 360.0 * k
	var h := 62.0 * k
	var box := Rect2(Vector2(vs.x - w - 18 * k, 56 * k), Vector2(w, h))
	canvas.draw_rect(box, Color(0.05, 0.04, 0.03, 0.78 * a))
	canvas.draw_rect(box, Color(0.55, 0.45, 0.30, 0.6 * a), false, maxf(1.0, k))
	var band: String = _deck.get("band", "fm")
	var src: String = _deck.get("source", "")
	# Dial scale: FM 88-108 or AM 530-1600, a needle at the frequency in the station name.
	var sx := box.position.x + 10 * k
	var sw := w - 20 * k
	var sy := box.position.y + 10 * k
	canvas.draw_line(Vector2(sx, sy), Vector2(sx + sw, sy), Color(1.0, 0.65, 0.2, 0.5 * a), maxf(1.0, k))
	for i in 11:
		var x := sx + sw * i / 10.0
		canvas.draw_line(Vector2(x, sy - 3 * k), Vector2(x, sy + 3 * k), Color(1.0, 0.65, 0.2, 0.6 * a), maxf(1.0, k))
	var l1: String = _deck.get("line1", "")
	var f := -1.0
	var m := RegEx.create_from_string("([0-9]+),?([0-9]*) (FM|AM)").search(l1)
	if m:
		var v := float(m.get_string(1) + "." + (m.get_string(2) if m.get_string(2) != "" else "0"))
		f = (v - 88.0) / 20.0 if m.get_string(3) == "FM" else (v - 530.0) / 1070.0
	if f >= 0.0:
		var nx := sx + sw * clampf(f, 0.0, 1.0)
		canvas.draw_line(Vector2(nx, sy - 7 * k), Vector2(nx, sy + 7 * k), Color(1.0, 0.25, 0.15, a), maxf(2.0, 2 * k))
	var tag: String = {"fm": "FM", "am": "AM", "tape": "K7"}.get(band, "")
	if src in ["trilha", "off"]:
		tag = ""
	_text(box.position + Vector2(10 * k, 34 * k), l1, int(16 * k), Color(1.0, 0.72, 0.25, a), HORIZONTAL_ALIGNMENT_LEFT, w - 60 * k)
	if tag != "":
		_text(box.position + Vector2(w - 44 * k, 34 * k), tag, int(14 * k), Color(0.9, 0.9, 0.8, 0.8 * a))
	_text(box.position + Vector2(10 * k, 54 * k), _deck.get("line2", ""), int(13 * k), Color(0.95, 0.93, 0.85, a), HORIZONTAL_ALIGNMENT_LEFT, w - 20 * k)


func toast(text: String, life := 2.8) -> void:
	toasts.push(text, "info", life)


## Longer-lived toast for "how do I use this" lines; with a key it shows once per player.
func hint(text: String, key := "") -> void:
	toasts.push(text, "tutorial", 6.0, key)


func banner(title: String, sub: String, good: bool) -> void:
	_banner = {"title": title, "sub": sub, "good": good}


func _lead_pip(cam: Camera3D, ws: WeaponSystem) -> Variant:
	if cam == null:
		return null
	var v := run.player
	var eye := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var aim_dir := (run.gunner.aim_point - eye).normalized()
	var best: BBVehicle = null
	var best_a := deg_to_rad(10.0)
	for e in run.enemies:
		if not is_instance_valid(e) or e.is_wrecked:
			continue
		var to := e.global_position - eye
		if to.length() > 180.0 or to.length() < 12.0 or to.dot(fwd) <= 0.0:
			continue
		var a := aim_dir.angle_to(to)
		if a < best_a:
			best_a = a
			best = e
	if best == null:
		return null
	var t := best.global_position.distance_to(v.global_position) / ws.primary_speed()
	return _project(cam, best.global_position + (best.linear_velocity - v.linear_velocity) * t + Vector3.UP * 0.3)


func _scale() -> float:
	var gr := get_parent()
	if gr is GameRoot:
		return gr.hud_scale()
	return 1.0


func _project(cam: Camera3D, p: Vector3) -> Variant:
	if cam == null or cam.is_position_behind(p):
		return null
	return cam.unproject_position(p) * _scale()


func _text(pos: Vector2, s: String, size: int, col := WHITE, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	if _dz and _on_paper(pos, size, align, width):
		canvas.draw_string(font, pos, s, align, width, size, UIStyle.on_paper(col))
		return
	canvas.draw_string(font, pos + Vector2(2, 2), s, align, width, size, SHADOW)
	canvas.draw_string(font, pos, s, align, width, size, col)


func _draw_hud() -> void:
	if run == null or run.player == null:
		return
	var vs := canvas.size
	var k := UIStyle.hud_k()
	var v := run.player
	var cam := run.cams.current_camera() if run.cams else null
	_dz = UIStyle.is_dossie()
	_paper.clear()
	# --- Damage flash.
	if _flash > 0.0:
		var c := Color(0.8, 0.05, 0.02, 0.35 * _flash)
		var b := 40.0 * k
		canvas.draw_rect(Rect2(0, 0, vs.x, b), c)
		canvas.draw_rect(Rect2(0, vs.y - b, vs.x, b), c)
		canvas.draw_rect(Rect2(0, 0, b, vs.y), c)
		canvas.draw_rect(Rect2(vs.x - b, 0, b, vs.y), c)
	# Hits by side: a red band on the edge the hit came from (front = top, rear = bottom).
	var bands := {"front": Rect2(0, 0, vs.x, 70 * k), "rear": Rect2(0, vs.y - 70 * k, vs.x, 70 * k),
		"left": Rect2(0, 0, 90 * k, vs.y), "right": Rect2(vs.x - 90 * k, 0, 90 * k, vs.y)}
	for side in _flash_side:
		var fa: float = _flash_side[side]
		if fa > 0.01:
			var rr: Rect2 = bands[side]
			# Two layers: a soft wide band and a hard thin edge, so the side reads at a glance.
			canvas.draw_rect(rr, Color(0.85, 0.06, 0.02, 0.22 * fa))
			var edge := rr
			if side == "left": edge.size.x = 16 * k
			elif side == "right": edge = Rect2(vs.x - 16 * k, 0, 16 * k, vs.y)
			elif side == "front": edge.size.y = 12 * k
			else: edge = Rect2(0, vs.y - 12 * k, vs.x, 12 * k)
			canvas.draw_rect(edge, Color(1.0, 0.12, 0.05, 0.75 * fa))
	# --- Crash cam: letterbox bars, the callout, nothing else.
	if run.cams and run.cams.in_cinematic() and run.cams.cine_blend() < 0.5:
		var bar := vs.y * 0.11 * (1.0 - run.cams.cine_blend() * 2.0)
		canvas.draw_rect(Rect2(0, 0, vs.x, bar), Color(0, 0, 0, 0.92))
		canvas.draw_rect(Rect2(0, vs.y - bar, vs.x, bar), Color(0, 0, 0, 0.92))
		_draw_callout(vs, k)
		return
	_tags.clear()
	# --- Enemy markers: a small chevron over the roof, kept light so the car itself reads.
	# Health bar only once it's been hit; distance only for far targets; fades up close.
	for e in run.enemies:
		if not is_instance_valid(e) or e.is_wrecked:
			continue
		var d := e.global_position.distance_to(v.global_position)
		if d > 300.0:
			continue
		var sp: Variant = _project(cam, e.global_position + Vector3.UP * 2.4)
		if sp == null:
			continue
		var role: String = run.roles.get(e, "")
		var col: Color = _enemy_col(e)
		col.a = clampf(remap(d, 12.0, 45.0, 0.6, 0.95), 0.6, 0.95)
		var s := maxf(2.0, 4.5 * k)
		var p: Vector2 = sp
		if not p.is_finite() or p.x < -100 or p.y < -100 or p.x > vs.x + 100 or p.y > vs.y + 100:
			continue
		_poly(PackedVector2Array([p + Vector2(-s, -s), p + Vector2(s, -s), p + Vector2(0, s * 0.6)]), col)
		var hf := e.health_fraction()
		if role != "rival" and hf < 0.995:
			var w := 26.0 * k
			canvas.draw_rect(Rect2(p + Vector2(-w * 0.5, -s - 6 * k), Vector2(w, 3 * k)), Color(0, 0, 0, 0.45 * col.a / 0.85))
			canvas.draw_rect(Rect2(p + Vector2(-w * 0.5, -s - 6 * k), Vector2(w * hf, 3 * k)), col)
		if (role == "target" and d > 25.0) or (role in ["rival", "racer"] and d > 40.0) or (role in ["escort", "hunter", "police"] and d > 60.0):
			_tags.append({"p": p - Vector2(0, s + 8 * k), "role": role, "d": d, "col": col})
	_draw_tags(vs, k)
	# The car you escort: green chevron and its health, always.
	if run.ally and is_instance_valid(run.ally) and not run.ally.is_wrecked:
		var ap2: Variant = _project(cam, run.ally.global_position + Vector3.UP * 2.4)
		if ap2 != null:
			var p2: Vector2 = ap2
			var s2 := maxf(2.0, 5.0 * k)
			var gcol := Color(0.4, 0.95, 0.45)
			_poly(PackedVector2Array([p2 + Vector2(-s2, -s2), p2 + Vector2(s2, -s2), p2 + Vector2(0, s2 * 0.6)]), gcol)
			var w2 := 30.0 * k
			canvas.draw_rect(Rect2(p2 + Vector2(-w2 * 0.5, -s2 - 7 * k), Vector2(w2, 3 * k)), Color(0, 0, 0, 0.5))
			canvas.draw_rect(Rect2(p2 + Vector2(-w2 * 0.5, -s2 - 7 * k), Vector2(w2 * run.ally.health_fraction(), 3 * k)), gcol)
	# Civilians close by get a faint blue tick so they don't read as enemies.
	if run.traffic:
		for c in run.traffic.cars:
			if not is_instance_valid(c) or c.is_wrecked:
				continue
			var dc := c.global_position.distance_to(v.global_position)
			var fury := _furious(c)
			if dc > (160.0 if fury else 70.0):
				continue
			var cp: Variant = _project(cam, c.global_position + Vector3.UP * (c.tuning.size.y + 0.6))
			if cp == null or not (cp as Vector2).is_finite():
				continue
			if fury:
				# A driver who turned on you: a pulsing red-orange chevron with a "!" over the roof.
				var fp: Vector2 = (cp as Vector2) + Vector2(0, -8 * k)
				var fs := maxf(3.0, 6.0 * k)
				var fc := FURY_COL
				fc.a = 0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.015)
				_poly(PackedVector2Array([fp + Vector2(-fs, -fs), fp + Vector2(fs, -fs), fp + Vector2(0, fs * 0.6)]), fc)
				_text(fp + Vector2(-fs, -fs * 3.4), "!", int(16 * k), fc, HORIZONTAL_ALIGNMENT_CENTER, fs * 2.0)
				continue
			var cc := CIVIL
			cc.a = clampf(remap(dc, 10.0, 40.0, 0.2, 0.55), 0.2, 0.55)
			var r := maxf(2.0, 3.0 * k)
			canvas.draw_rect(Rect2((cp as Vector2) - Vector2(r, r), Vector2(r, r) * 2.0), cc, false, maxf(1.0, 1.5 * k))
	# --- Mirrors. Chase view: one wide strip at the top, left door | rear-view | right door.
	# Cockpit: nothing here, the real mirrors in the car are live.
	var obj_y := 34.0 * k
	var mtex: Texture2D = run.cams.mirror_texture() if run.cams else null
	if mtex and run.cams.mode == CarCameras.Mode.CHASE:
		var mh := 66.0 * k
		var cw := mh * float(CarCameras.MIRROR_SIZE.x) / float(CarCameras.MIRROR_SIZE.y)
		var sw := mh * float(CarCameras.SIDE_SIZE.x) / float(CarCameras.SIDE_SIZE.y)
		var gap := 6.0 * k
		var total := cw + sw * 2.0 + gap * 2.0
		var x0 := (vs.x - total) * 0.5
		var y0 := 8.0 * k
		canvas.draw_rect(Rect2(Vector2(x0, y0) - Vector2(6, 5) * k, Vector2(total, mh) + Vector2(12, 10) * k), Color(0.05, 0.05, 0.05, 0.95))
		_mirror_panel(run.cams.side_texture("left"), run.cams.side_cams.left, CarCameras.SIDE_SIZE, Rect2(x0, y0, sw, mh), k)
		_mirror_panel(mtex, run.cams.mirror_cam, CarCameras.MIRROR_SIZE, Rect2(x0 + sw + gap, y0, cw, mh), k)
		_mirror_panel(run.cams.side_texture("right"), run.cams.side_cams.right, CarCameras.SIDE_SIZE, Rect2(x0 + sw + cw + gap * 2.0, y0, sw, mh), k)
		canvas.draw_rect(Rect2(Vector2(x0, y0) - Vector2(6, 5) * k, Vector2(total, mh) + Vector2(12, 10) * k), Color(0.6, 0.6, 0.58), false, 2.0 * k)
		obj_y = y0 + mh + 30 * k
	# --- Feel pass: hostiles out of view get a marker on the screen edge, and in the cockpit the
	# door mirror on that side pops up when one is alongside or behind.
	_draw_threats(cam, vs, k)
	_draw_ally(cam, vs, k)
	if run.cams and run.cams.mode == CarCameras.Mode.COCKPIT:
		_draw_pop_mirrors(vs, k)
	# --- Crosshair.
	if run.gunner and run.gunner.weapons and run.state != "done":
		var ws := run.gunner.weapons
		var ap: Variant = _project(cam, run.gunner.aim_point)
		if ap != null:
			var p: Vector2 = ap
			var hv: BBVehicle = WeaponSystem.vehicle_of(run.gunner.aim_hit)
			var col := WHITE
			if hv != null and not hv.is_wrecked:
				col = CIVIL if hv.team == 4 else RED
			var g := 5.0 * k
			var l := 12.0 * k
			for dir in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				canvas.draw_line(p + dir * g + Vector2(1, 1), p + dir * (g + l) + Vector2(1, 1), SHADOW, 3.0 * k)
				canvas.draw_line(p + dir * g, p + dir * (g + l), col, 2.0 * k)
			if _hitm > 0.0 and _hitm_tyre:
				canvas.draw_arc(p, (13.0 if _hitm_big else 9.0) * k, 0, TAU, 16, _hitm_col, (3.0 if _hitm_big else 2.0) * k)
			elif _hitm > 0.0:
				var a0 := (9.0 if _hitm_big else 6.0) * k
				var a1 := (20.0 if _hitm_big else 12.0) * k
				for dd in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
					var n: Vector2 = dd.normalized()
					canvas.draw_line(p + n * a0, p + n * a1, _hitm_col, (3.0 if _hitm_big else 2.0) * k)
			# Lead pip: where to put the crosshair to hit the enemy nearest to it.
			var lp: Variant = _lead_pip(cam, ws)
			if lp != null:
				var q: Vector2 = lp
				var r := 5.0 * k
				canvas.draw_polyline(PackedVector2Array([q + Vector2(0, -r), q + Vector2(r, 0), q + Vector2(0, r), q + Vector2(-r, 0), q + Vector2(0, -r)]), Color(1, 0.9, 0.4, 0.9), 1.5 * k)
			# Rocket lock bracket.
			if ws.lock_target and is_instance_valid(ws.lock_target) and ws.heavy_sel == "rockets":
				var lt: Variant = _project(cam, ws.lock_target.global_position + Vector3.UP * 0.6)
				if lt != null:
					var c: Vector2 = lt
					var b := 16.0 * k
					for sx in [-1.0, 1.0]:
						for sy in [-1.0, 1.0]:
							var corner := c + Vector2(sx * b, sy * b)
							canvas.draw_line(corner, corner - Vector2(sx * b * 0.45, 0), RED, 2.0 * k)
							canvas.draw_line(corner, corner - Vector2(0, sy * b * 0.45), RED, 2.0 * k)
			if ws.has("mg"):
				var gp: Variant = _project(cam, ws.gimbal_point)
				if gp != null and (gp as Vector2).distance_to(p) > 8.0 * k:
					canvas.draw_arc(gp, 6.0 * k, 0, TAU, 12, AMBER, 2.0 * k)
	# --- From here on the HUD lives in the HUD frame: 16:9 (default), 21:9 or the full width,
	# centred, so on an ultrawide the corners stay where the eye already is.
	var fr := _frame(vs)
	_xf = Transform2D(0.0, Vector2(fr.position.x, 0.0))
	canvas.draw_set_transform_matrix(_xf)
	vs = fr.size
	# --- Objective: a slanted plate at the top with the stripe under it; the sub-line under that.
	var hf := UIStyle.font("head")
	var ofs := int(20 * k)
	var otw := hf.get_string_size(run.objective, HORIZONTAL_ALIGNMENT_LEFT, -1, ofs).x
	var ow := maxf(otw + 70 * k, 300 * k)
	var orr := Rect2((vs.x - ow) * 0.5, obj_y - 24 * k, ow, 34 * k)
	if run.objective != "":
		_plate(orr, Color(0.07, 0.07, 0.08, 0.82), 10 * k)
		_stripe_band(orr.position.x - 2 * k, orr.end.x + 2 * k, orr.end.y, 2.2 * k)
		_text(Vector2(0, orr.position.y + 24 * k), run.objective.to_upper(), ofs, UIStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	if run.objective_sub != "":
		var sfs := int(16 * k)
		var stw := hf.get_string_size(run.objective_sub.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
		var sr := Rect2((vs.x - stw - 40 * k) * 0.5, orr.end.y + 10 * k, stw + 40 * k, 24 * k)
		_plate(sr, Color(0.07, 0.07, 0.08, 0.75), 8 * k)
		_text(Vector2(0, sr.position.y + 18 * k), run.objective_sub.to_upper(), sfs, UIStyle.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	# Guide arrow on zone jobs (Ch1 polish phase 3): which way to turn for the next objective,
	# along the streets, not as the crow flies. A badge left of the objective plate.
	if _guide_on and run.objective != "":
		var gc := Vector2(orr.position.x - 30 * k, orr.get_center().y)
		canvas.draw_circle(gc, 21 * k, Color(0.07, 0.07, 0.08, 0.85))
		canvas.draw_arc(gc, 21 * k, 0.0, TAU, 32, UIStyle.GOOD, 2.0 * k)
		var d := Vector2(sin(_guide_ang), -cos(_guide_ang))
		var sd := Vector2(-d.y, d.x)
		canvas.draw_colored_polygon(PackedVector2Array([gc + d * 15 * k, gc - d * 9 * k + sd * 11 * k, gc - d * 4 * k, gc - d * 9 * k - sd * 11 * k]), UIStyle.GOOD)
	# Mini-boss bar under the objective.
	var by := obj_y + 56 * k
	for e in run.enemies:
		if e.has_meta("boss") and not e.is_wrecked:
			var bw := 360.0 * k
			var bx := (vs.x - bw) * 0.5
			_text(Vector2(0, by), str(e.get_meta("boss")).to_upper(), int(14 * k), UIStyle.ORANGE, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
			_plate(Rect2(bx, by + 8 * k, bw, 10 * k), Color(0, 0, 0, 0.6), 4 * k)
			_plate(Rect2(bx, by + 8 * k, bw * e.health_fraction(), 10 * k), UIStyle.RED, 4 * k)
			by += 40 * k
	# --- Speed, gear, rpm and nitro. Chase: the round dial; cockpit: a small readout, the car's
	# own gauges do the rest.
	if run.cams and run.cams.mode == CarCameras.Mode.COCKPIT:
		_draw_speed_compact(Vector2(vs.x - 40 * k, vs.y - 34 * k), k, v)
	else:
		_draw_speed_dial(Vector2(vs.x - 120 * k, vs.y - 104 * k), k, v)
	# --- Flair: small stunt lines (raspão, drift, voo) under the big callout.
	var fy := _flair_y(vs, k)
	for f in _flair:
		var fa := clampf(float(f.life) / 0.3, 0.0, 1.0)
		var rise: float = (FLAIR_LIFE - float(f.life)) * 18.0 * k
		_text(Vector2(0, fy - rise), str(f.text).to_upper(), int(22 * k), Color(UIStyle.YELLOW, fa), HORIZONTAL_ALIGNMENT_CENTER, vs.x)
		fy += 26 * k
	# --- Armour diagram on its plate, bottom left.
	var ap0 := Vector2(30 * k, vs.y - 150 * k)
	_plate(Rect2(ap0 - Vector2(20 * k, 26 * k), Vector2(220 * k, 140 * k)), Color(0.07, 0.07, 0.08, 0.72), 10 * k)
	_draw_armour(ap0, k)
	# --- Weapons: one plate each, right of the armour. Primary guns are yellow; the armed rear
	# device / heavy weapon is bright; the rest dim. The pad button or key sits at the end.
	if run.gunner and run.gunner.weapons:
		var wsys := run.gunner.weapons
		var wh := 26.0 * k
		var ww := 230.0 * k
		var wx := 236.0 * k
		var y := vs.y - 24 * k - (wh + 5 * k) * wsys.weapons.size()
		for id in wsys.weapons:
			var spec: Dictionary = WeaponSystem.SPECS[id]
			var am: int = wsys.ammo(id)
			var rear: bool = id in WeaponSystem.REAR
			var heavy: bool = id in WeaponSystem.HEAVY
			var armed: bool = not (rear or heavy) or id == wsys.rear_sel or id == wsys.heavy_sel
			var primary := not (rear or heavy)
			var r := Rect2(wx, y, ww, wh)
			var bg := UIStyle.YELLOW if primary and am != 0 else (Color(0.15, 0.15, 0.17, 0.88) if armed else Color(0.07, 0.07, 0.08, 0.6))
			_plate(r, bg, 8 * k)
			if armed and not primary:
				_plate(Rect2(wx, y, 5 * k, wh), UIStyle.YELLOW, 2 * k)
			var tc: Color = UIStyle.INK if primary and am != 0 else (UIStyle.TEXT if armed and am != 0 else UIStyle.DIM)
			var wfs := int(16 * k)
			_text_flat(Vector2(wx + 14 * k, y + wh * 0.5 + wfs * 0.36), String(spec.name).to_upper(), wfs, tc)
			var amt := "∞" if am < 0 else (str(am) if primary else "×%d" % am)
			_text_flat(Vector2(wx, y + wh * 0.5 + wfs * 0.36), amt, wfs, tc, HORIZONTAL_ALIGNMENT_RIGHT, ww - 52 * k)
			var act := "fire_secondary" if rear else ("fire_heavy" if heavy else "fire_primary")
			UIGlyph.paint(canvas, Vector2(wx + ww - 40 * k, y + 3 * k), act, int(wh - 6 * k), _xf)
			y += wh + 5 * k
	elif run.def and not run.def.weapons_allowed:
		var nr := Rect2(236 * k, vs.y - 60 * k, 230 * k, 26 * k)
		_plate(nr, Color(0.07, 0.07, 0.08, 0.72), 8 * k)
		_text_flat(nr.position + Vector2(14 * k, 19 * k), ("Sem armas: no muque" if run.def.type == "pancadaria" else "Sem armas: é pega").to_upper(), int(15 * k), UIStyle.DIM)
	# --- Heat: three police lights on a plate, top right.
	if run.def and run.def.type == "getaway":
		var hp := Vector2(vs.x - 220 * k, 22 * k)
		_plate(Rect2(hp, Vector2(196 * k, 30 * k)), Color(0.07, 0.07, 0.08, 0.78), 8 * k)
		_text_flat(hp + Vector2(14 * k, 22 * k), "CALOR", int(15 * k), UIStyle.TEXT)
		for i in 3:
			var on := i < run.heat
			var c := (Color(0.95, 0.15, 0.1) if i % 2 == 0 else Color(0.2, 0.4, 1.0)) if on else Color(0.25, 0.25, 0.28, 0.7)
			if on and fmod(Time.get_ticks_msec() / 250.0 + i, 2.0) < 1.0:
				c = c.lightened(0.4)
			_plate(Rect2(hp + Vector2(80 * k + i * 36 * k, 7 * k), Vector2(30 * k, 16 * k)), c, 5 * k)
	# --- Minimap on a slanted plate, top left.
	_draw_map(Rect2(26 * k, 20 * k, 150 * k, 150 * k), k)
	# --- Radio subtitles: speaker in yellow caps over the line, on a dark band above the weapons.
	if _radio.size() > 0:
		var rd: Dictionary = _radio[0]
		var bfs := int(17 * k)
		var bf := UIStyle.font("body")
		var box := _radio_rect(vs, k)
		var w := box.size.x
		if _dz:
			_plate(box, Color(0.05, 0.05, 0.06, 0.78), 0)
		else:
			canvas.draw_rect(box, Color(0.05, 0.05, 0.06, 0.78))
		canvas.draw_string(hf, box.position + Vector2(20 * k, 20 * k), String(rd.who).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), UIStyle.P_STAMP if _dz else UIStyle.YELLOW)
		canvas.draw_multiline_string(bf, box.position + Vector2(20 * k, 42 * k), rd.text, HORIZONTAL_ALIGNMENT_LEFT, w - 40 * k, bfs, -1, UIStyle.P_INK if _dz else UIStyle.TEXT)
	# --- Toasts: right side, yellow caps.
	var ty := vs.y * 0.36
	for tt in ([toasts.current()] if toasts.size() > 0 else []):
		var ta := clampf(tt.life, 0.0, 1.0)
		var tfs := int(16 * k)
		var tw := font.get_string_size(tt.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x + 24 * k
		_plate(Rect2(vs.x - 30 * k - tw, ty - 17 * k, tw, 23 * k), Color(0.06, 0.06, 0.07, 0.72 * ta), 6 * k)
		_text_flat(Vector2(vs.x - 30 * k - tw, ty), tt.text, tfs, Color(UIStyle.YELLOW, ta), HORIZONTAL_ALIGNMENT_CENTER, tw)
		ty += 27 * k
	_draw_callout(vs, k)
	_draw_deck(vs, k)
	# --- Countdown and banner.
	if run.state == "countdown":
		var n := ceili(run.countdown - 0.5)
		var df := UIStyle.font("display")
		var cs := int(84 * k)
		var ct := str(n) if n > 0 else "VAI!"
		var cockpit := run.cams != null and run.cams.mode == CarCameras.Mode.COCKPIT
		var cy := _TOAST_QUEUE.callout_y(vs, cockpit)
		canvas.draw_string(df, Vector2(4 * k, cy + 4 * k), ct, HORIZONTAL_ALIGNMENT_CENTER, vs.x, cs, Color(0, 0, 0, 0.7))
		canvas.draw_string(df, Vector2(0, cy), ct, HORIZONTAL_ALIGNMENT_CENTER, vs.x, cs, UIStyle.YELLOW if n > 0 else UIStyle.TEXT)
	if not _banner.is_empty():
		var bt := vs.y * 0.38
		var df2 := UIStyle.font("display")
		if _dz:
			_plate(Rect2(vs.x * 0.18, bt, vs.x * 0.64, 118 * k), Color(0.05, 0.05, 0.06, 0.9), 0)
			_stamp(Vector2(vs.x * 0.5, bt + 46 * k), String(_banner.title).to_upper(), int(46 * k), -3.0, UIStyle.P_GOOD if _banner.good else UIStyle.P_STAMP)
		else:
			canvas.draw_rect(Rect2(-fr.position.x, bt, fr.position.x * 2 + vs.x, 118 * k), Color(0.05, 0.05, 0.06, 0.82))
			_stripe_band(-fr.position.x, fr.position.x + vs.x, bt + 118 * k, 3 * k)
			canvas.draw_string(df2, Vector2(0, bt + 64 * k), String(_banner.title).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, vs.x, int(54 * k), UIStyle.YELLOW if _banner.good else UIStyle.BAD)
		_text(Vector2(0, bt + 98 * k), _banner.sub, int(18 * k), UIStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
	_xf = Transform2D.IDENTITY


var _xf := Transform2D.IDENTITY
var _tags: Array = []
const ROLE_NAMES := {"target": "ALVO", "escort": "ESCOLTA", "hunter": "CAÇADOR", "police": "POLÍCIA", "rival": "RIVAL",
	"racer": "RIVAL", "brawler": "BRIGÃO"}


## Name + distance tags over far hostiles (nearest first, at most four). A tag that would cover
## one already placed moves up above it, so a convoy reads as a stack, not a smear.
func _draw_tags(vs: Vector2, k: float) -> void:
	# Far markers bunch up near the vanishing point, right over the road. Tags that sit
	# close together merge into one small chip ("ALVO 130 m +2", the nearest one leads),
	# chips are one line, far ones smaller, and they never stack up the screen.
	_tags.sort_custom(func(a, b): return a.d < b.d)
	var groups: Array[Dictionary] = []
	for t in _tags:
		var hit := false
		for g in groups:
			if absf(g.p.x - t.p.x) < 110.0 * k and absf(g.p.y - t.p.y) < 60.0 * k:
				g.n += 1
				hit = true
				break
		if not hit and groups.size() < 3:
			groups.append({"p": t.p, "role": t.role, "d": t.d, "col": t.col, "n": 1})
	var placed: Array[Rect2] = []
	for g in groups:
		var far: bool = g.d > 120.0
		var fs := int((11.0 if far else 13.0) * k)
		var txt := "%s %d m" % [ROLE_NAMES.get(g.role, ""), int(g.d)]
		if g.n > 1:
			txt += "  +%d" % (g.n - 1)
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 12.0 * k
		var h := fs + 7.0 * k
		var r := Rect2(g.p - Vector2(w * 0.5, h), Vector2(w, h))
		# Another chip there already: slide sideways, never upwards.
		var guard := 0
		while guard < 4 and placed.any(func(q: Rect2): return q.grow(2 * k).intersects(r)):
			r.position.x += (w + 4.0 * k) * (1.0 if guard % 2 == 0 else -2.0)
			guard += 1
		placed.append(r)
		var a: float = g.col.a * (0.8 if far else 1.0)
		var paper := _dz
		canvas.draw_rect(r, Color(UIStyle.P_PAPER, 0.88 * a) if paper else Color(0.06, 0.06, 0.07, 0.8 * a))
		canvas.draw_rect(Rect2(r.position, Vector2((3.0 if paper else 2.0) * k, r.size.y)), Color(g.col, a))
		canvas.draw_string(font, r.position + Vector2(2.0 * k, fs + 2.0 * k), txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 2.0 * k, fs, Color(UIStyle.P_INK if paper else UIStyle.TEXT, maxf(a, 0.92)))


## The HUD frame for the "hud_width" setting: 16:9 / 21:9 centred, or the whole screen.
func _frame(vs: Vector2) -> Rect2:
	var mode := str(Game.settings.get("hud_width", "16:9"))
	var ar := 16.0 / 9.0 if mode == "16:9" else (21.0 / 9.0 if mode == "21:9" else 99.0)
	var w := minf(vs.x, vs.y * ar)
	return Rect2((vs.x - w) * 0.5, 0.0, w, vs.y)


## A Faixa plate: a parallelogram leaning right (the decal slant).
func _plate(r: Rect2, col: Color, slant: float) -> void:
	if r.size.x <= 0.0:
		return
	var k := UIStyle.hud_k()
	var light := UIStyle._near(Color(col, 1.0), UIStyle.YELLOW)
	if _dz and col.a > 0.3 and r.size.y > 14.0 * k and (light or col.get_luminance() < 0.15):
		# Dossiê: dark plates become paper slips, manila ones file cards with a stamp rule.
		canvas.draw_rect(Rect2(r.position + Vector2(2, 3) * k, r.size), Color(0, 0, 0, 0.35 * col.a))
		canvas.draw_rect(r, Color(UIStyle.P_MANILA if light else UIStyle.P_PAPER, clampf(col.a + 0.15, 0.55, 0.96)))
		canvas.draw_rect(r, Color(UIStyle.P_STAMP if light else UIStyle.P_SOFT, 0.7 * col.a), false, (2.0 if light else 1.0) * k)
		_paper.append(_xf * r)
		return
	_poly(PackedVector2Array([r.position + Vector2(slant, 0), Vector2(r.end.x, r.position.y),
		r.end - Vector2(slant, 0), Vector2(r.position.x, r.end.y)]), col)


## The hero's triple stripe as a thin band (yellow, orange, red) from x0 to x1 at y.
func _stripe_band(x0: float, x1: float, y: float, h: float) -> void:
	if _dz:
		return
	for i in 3:
		canvas.draw_rect(Rect2(x0, y + i * h, x1 - x0, h), UIStyle.STRIPE[i])


## Text with no drop shadow (on plates).
func _text_flat(pos: Vector2, s: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	if _dz and _on_paper(pos, size, align, width):
		col = UIStyle.on_paper(col)
	canvas.draw_string(font, pos, s, align, width, size, col)


## Is this text's anchor on one of this frame's paper slips? (Dossiê ink vs shadowed text.)
func _on_paper(pos: Vector2, size: int, align: int, width: float) -> bool:
	var q := pos + Vector2(0, -size * 0.35)
	if align == HORIZONTAL_ALIGNMENT_CENTER and width > 0.0:
		q.x += width * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT and width > 0.0:
		q.x += width - 4.0
	q = _xf * q
	for r in _paper:
		if r.has_point(q):
			return true
	return false


## A rubber stamp in the HUD frame (UIDossie.stamp resets the canvas transform; this keeps _xf).
func _stamp(centre: Vector2, text: String, fs: int, angle_deg: float, col: Color) -> void:
	var f := UIStyle.font("stamp")
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var r := Rect2(Vector2(-tw * 0.5 - fs * 0.4, -fs * 0.75), Vector2(tw + fs * 0.8, fs * 1.25))
	canvas.draw_set_transform_matrix(_xf * Transform2D(deg_to_rad(angle_deg), centre))
	canvas.draw_rect(r, Color(UIStyle.P_PAPER, 0.55 * col.a))
	canvas.draw_rect(r, col, false, maxf(2.0, fs * 0.07))
	canvas.draw_rect(r.grow(-fs * 0.12), col, false, maxf(1.0, fs * 0.035))
	canvas.draw_string(f, Vector2(-tw * 0.5, fs * 0.32), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	canvas.draw_set_transform_matrix(_xf)


func _gear_text(v: BBVehicle) -> String:
	return "R" if v.gear == -1 else ("N" if v.gear == 0 else "%dª" % v.gear)


## Nitro as slanted segments; pulses when full, glows orange while burning. Under it, the heat
## line (nitro v2): it climbs while the bottle burns, goes red near the boil, and FERVEU blinks
## while it's locked out.
func _draw_nitro(o: Vector2, w: float, h: float, k: float, v: BBVehicle) -> void:
	if run.director == null:
		return
	var nf := clampf(run.director.nitro, 0.0, 1.0)
	var b: Nitro = v.nitro
	var heat := b.heat if b else 0.0
	var boiled := b != null and b.boiled()
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
	var col := UIStyle.YELLOW
	if boiled:
		col = RED.lerp(UIStyle.DIM, pulse)
	elif v.boosting:
		col = UIStyle.ORANGE.lerp(UIStyle.TEXT, pulse * 0.5)
	elif nf >= 0.999:
		col = col.lerp(UIStyle.TEXT, pulse * 0.6)
	elif nf < Nitro.MIN_LIGHT:
		col = UIStyle.DIM
	var n := 10
	var gap := 3.0 * k
	var sw := (w - gap * (n - 1)) / n
	for i in n:
		var on := nf >= (i + 0.5) / n
		_plate(Rect2(o.x + i * (sw + gap), o.y, sw, h), col if on else Color(1, 1, 1, 0.14), h * 0.35)
	if heat > 0.02:
		var hc := UIStyle.ORANGE.lerp(RED, smoothstep(0.55, 0.85, heat))
		if heat > 0.8 and not boiled:
			hc = hc.lerp(UIStyle.TEXT, pulse * 0.6)
		_plate(Rect2(o.x, o.y + h + 3.0 * k, w * clampf(heat, 0.0, 1.0), 3.0 * k), hc, 0)
	var label := "FERVEU" if boiled else "NITRO"
	_text_flat(o + Vector2(0, -6 * k), label, int(13 * k), RED if boiled else (UIStyle.TEXT if nf > 0.05 else UIStyle.DIM))
	if nf > 0.05:
		UIGlyph.paint(canvas, o + Vector2(52 * k, -22 * k), "boost", int(18 * k), _xf)


func _draw_speed_compact(br: Vector2, k: float, v: BBVehicle) -> void:
	var df := UIStyle.font("display")
	var sp := "%d" % absi(int(v.kmh()))
	var fs := int(44 * k)
	var tw := df.get_string_size(sp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x0 := br.x - 70 * k - tw
	if _dz:
		var pr := Rect2(x0 - 14 * k, br.y - fs * 0.85, br.x - x0 + 18 * k, fs * 1.1)
		_plate(pr, Color(0.07, 0.07, 0.08, 0.8), 0)
		canvas.draw_string(df, Vector2(x0, br.y), sp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIStyle.P_INK)
		_text_flat(Vector2(br.x - 58 * k, br.y), _gear_text(v), int(26 * k), UIStyle.P_STAMP)
		_draw_nitro(Vector2(br.x - 230 * k, br.y - 62 * k), 200 * k, 10 * k, k, v)
		return
	canvas.draw_string(df, Vector2(x0 + 3 * k, br.y + 3 * k), sp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.7))
	canvas.draw_string(df, Vector2(x0, br.y), sp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIStyle.TEXT)
	_text(Vector2(br.x - 58 * k, br.y), _gear_text(v), int(26 * k), UIStyle.YELLOW)
	_draw_nitro(Vector2(br.x - 230 * k, br.y - 62 * k), 200 * k, 10 * k, k, v)


func _draw_speed_dial(c: Vector2, k: float, v: BBVehicle) -> void:
	var r := 76.0 * k
	if _dz:
		canvas.draw_circle(c + Vector2(2, 3) * k, r, Color(0, 0, 0, 0.35))
		canvas.draw_circle(c, r, Color(UIStyle.P_PAPER, 0.94))
		canvas.draw_arc(c, r - 4 * k, 0, TAU, 48, Color(UIStyle.P_SOFT, 0.7), 1.0 * k)
	else:
		canvas.draw_circle(c, r, Color(0.07, 0.07, 0.08, 0.85))
	# Rev arc: segments from 7 o'clock round to 2 o'clock; red past 92%.
	var rpm_f := clampf(v.engine_rpm / v.tuning.redline_rpm, 0.0, 1.0)
	var n := 18
	var a0 := deg_to_rad(140.0)
	var span := deg_to_rad(250.0)
	for i in n:
		var t0 := float(i) / n
		var on := rpm_f >= t0 + 0.5 / n
		var col: Color = (UIStyle.RED if t0 > 0.85 else UIStyle.YELLOW) if on else Color(1, 1, 1, 0.12)
		var aa := a0 + span * t0
		var ab := aa + span / n * 0.72
		canvas.draw_arc(c, r + 10 * k, aa, ab, 4, col, 10 * k)
	var df := UIStyle.font("display")
	var sp := "%d" % absi(int(v.kmh()))
	var fs := int(48 * k)
	canvas.draw_string(df, Vector2(c.x - r, c.y + 14 * k), sp, HORIZONTAL_ALIGNMENT_CENTER, r * 2, fs, UIStyle.P_INK if _dz else UIStyle.TEXT)
	canvas.draw_string(font, Vector2(c.x - r, c.y + 38 * k), "KM/H", HORIZONTAL_ALIGNMENT_CENTER, r * 2, int(13 * k), UIStyle.P_SOFT if _dz else UIStyle.DIM)
	var df2 := UIStyle.font("display")
	canvas.draw_string(df2, Vector2(c.x - r, c.y - 30 * k), _gear_text(v), HORIZONTAL_ALIGNMENT_CENTER, r * 2, int(24 * k), UIStyle.P_STAMP if _dz else UIStyle.YELLOW)
	_draw_nitro(Vector2(c.x - r - 160 * k, c.y + r - 4 * k), 140 * k, 10 * k, k, v)


## One mirror pane: the view flipped left-right, plus a chevron over each enemy in it so a
## chaser reads at night too.
func _mirror_panel(tex: Texture2D, mc: Camera3D, size: Vector2i, r: Rect2, k: float) -> void:
	if tex == null:
		return
	canvas.draw_set_transform(Vector2(r.position.x + r.size.x, r.position.y), 0.0, Vector2(-1, 1))
	canvas.draw_texture_rect(tex, Rect2(Vector2.ZERO, r.size), false)
	canvas.draw_set_transform(Vector2.ZERO)
	var msz := Vector2(size)
	for e in run.enemies:
		if not is_instance_valid(e) or e.is_wrecked:
			continue
		var ep := e.global_position + Vector3.UP * 1.2
		if mc.is_position_behind(ep) or ep.distance_to(run.player.global_position) > 250.0:
			continue
		var uv := mc.unproject_position(ep) / msz
		if not uv.is_finite() or uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
			continue
		var q := r.position + Vector2((1.0 - uv.x) * r.size.x, uv.y * r.size.y)
		var ecol: Color = _enemy_col(e)
		var cs := 4.0 * k
		_poly(PackedVector2Array([q + Vector2(-cs, -cs * 2.2), q + Vector2(cs, -cs * 2.2), q + Vector2(0, -cs * 0.8)]), ecol)


func _armour_col(f: float) -> Color:
	if f <= 0.0:
		return Color(0.25, 0.25, 0.25)
	return Color(0.9, 0.15, 0.1).lerp(Color(0.3, 0.9, 0.3), clampf(f / 100.0, 0.0, 1.0))


func _draw_armour(o: Vector2, k: float) -> void:
	var c: Dictionary = run.player.condition
	var w := 54.0 * k
	var h := 100.0 * k
	var t := 7.0 * k
	_text_flat(o + Vector2(0, -8 * k), "BLINDAGEM", int(12 * k), UIStyle.DIM)
	canvas.draw_rect(Rect2(o + Vector2(t, t), Vector2(w - 2 * t, h - 2 * t)), Color(0, 0, 0, 0.5))
	canvas.draw_rect(Rect2(o, Vector2(w, t)), _armour_col(c.armour_front))
	canvas.draw_rect(Rect2(o + Vector2(0, h - t), Vector2(w, t)), _armour_col(c.armour_rear))
	canvas.draw_rect(Rect2(o + Vector2(0, t), Vector2(t, h - 2 * t)), _armour_col(c.armour_left))
	canvas.draw_rect(Rect2(o + Vector2(w - t, t), Vector2(t, h - 2 * t)), _armour_col(c.armour_right))
	canvas.draw_rect(Rect2(o + Vector2(w * 0.3, h * 0.3), Vector2(w * 0.4, h * 0.3)), _armour_col(c.armour_top))
	# Tyres at the four corners: green to red, blinking red on the rim.
	var tw := 9.0 * k
	var th := 17.0 * k
	for id in BBVehicle.WHEEL_IDS:
		var tc: float = c["tyre_" + id]
		var tx: float = o.x - tw - 3.0 * k if id.ends_with("l") else o.x + w + 3.0 * k
		var ty: float = o.y + 8.0 * k if id.begins_with("f") else o.y + h - th - 8.0 * k
		var tcol := _armour_col(maxf(tc, 1.0))
		if tc <= 0.0:
			tcol = RED if fmod(Time.get_ticks_msec() / 200.0, 2.0) < 1.0 else Color(0.3, 0.05, 0.05)
		elif tc < Tyres.LEAK:
			tcol = Color(1.0, 0.55, 0.15)
		canvas.draw_rect(Rect2(tx, ty, tw, th), Color(0.05, 0.05, 0.05, 0.85))
		canvas.draw_rect(Rect2(tx + 1.5 * k, ty + 1.5 * k, tw - 3 * k, th - 3 * k), tcol)
	# Chassis and key components.
	var x := o.x + w + 18 * k
	var rows := [["Chassi", c.chassis], ["Motor", c.engine], ["Freios", c.brakes],
		["Pneus", minf(minf(c.tyre_fl, c.tyre_fr), minf(c.tyre_rl, c.tyre_rr))]]
	var y := o.y + 10 * k
	for r in rows:
		_text(Vector2(x, y), r[0], int(12 * k), WHITE)
		canvas.draw_rect(Rect2(Vector2(x + 52 * k, y - 9 * k), Vector2(60 * k, 7 * k)), Color(0, 0, 0, 0.6))
		canvas.draw_rect(Rect2(Vector2(x + 52 * k, y - 9 * k), Vector2(60 * k * r[1] / 100.0, 7 * k)), _armour_col(r[1]))
		y += 22 * k


func _draw_map(rect: Rect2, k: float) -> void:
	if _map_pts.size() < 2:
		return
	_plate(rect.grow(6 * k), Color(0.07, 0.07, 0.08, 0.78), 14 * k)
	var sc := minf(rect.size.x / _map_rect.size.x, rect.size.y / _map_rect.size.y)
	var off := rect.position + (rect.size - _map_rect.size * sc) * 0.5
	var to := func(p: Vector2) -> Vector2: return off + (p - _map_rect.position) * sc
	var pl := PackedVector2Array()
	for p in _map_pts:
		pl.append(to.call(p))
	if run.get("zone") != null:
		# Mission zone (2026-12-07): every street, and the current objective. Radar spec for the UI thread.
		var seg: PackedVector2Array = run.zone.map_segments()
		var sp := PackedVector2Array()
		for p in seg:
			sp.append(to.call(p))
		canvas.draw_multiline(sp, Color(0, 0, 0, 0.25 if _dz else 0.6), 5.0 * k)
		canvas.draw_multiline(sp, UIStyle.P_SOFT if _dz else UIStyle.YELLOW, 2.5 * k)
		var zg: Vector3 = run.zone_job.goal_point if run.zone_job else Vector3.INF
		if _guide_on and _guide_pts.size() >= 2:
			var gl := PackedVector2Array()
			for q in _guide_pts:
				gl.append(to.call(Vector2(q.x, q.z)))
			canvas.draw_polyline(gl, Color(0, 0, 0, 0.7), 5.0 * k)
			canvas.draw_polyline(gl, UIStyle.GOOD, 2.5 * k)
		if zg != Vector3.INF:
			canvas.draw_circle(to.call(Vector2(zg.x, zg.z)), 5.5 * k, UIStyle.GOOD)
	else:
		canvas.draw_polyline(pl, Color(0, 0, 0, 0.25 if _dz else 0.6), 6.0 * k)
		canvas.draw_polyline(pl, UIStyle.P_STAMP if _dz else UIStyle.YELLOW, 3.0 * k)
		var gp := run.district.point_at(run.goal)
		canvas.draw_circle(to.call(Vector2(gp.x, gp.z)), 4.5 * k, UIStyle.GOOD)
	for e in run.enemies:
		if is_instance_valid(e) and not e.is_wrecked:
			var col: Color = _enemy_col(e)
			canvas.draw_circle(to.call(Vector2(e.global_position.x, e.global_position.z)), 3.5 * k, col)
	_draw_patrol_cones(to, sc)
	var pp := run.player.global_position
	var pc: Vector2 = to.call(Vector2(pp.x, pp.z))
	canvas.draw_circle(pc, 6.0 * k, UIStyle.INK)
	canvas.draw_circle(pc, 4.5 * k, UIStyle.ORANGE)


## A quiet rádio-patrulha's sight on the map (launch review, telegraphed patrol): a soft wedge
## ahead of its dot, gone once it has seen you. `to` maps world x/z to map pixels, `sc` px per m.
## Kept in its own function so the Letreiro map (Guia de Ruas) can call it as it is.
func _draw_patrol_cones(to: Callable, sc: float) -> void:
	if run.zone_job == null or not run.zone_job.has_method("patrol_cones"):
		return
	for c in run.zone_job.patrol_cones():
		var o: Vector2 = to.call(Vector2(c.pos.x, c.pos.z))
		var f: Vector2 = c.fwd
		var r: float = float(c.range) * sc
		var pts := PackedVector2Array([o])
		for i in 9:
			var a: float = lerpf(-float(c.half), float(c.half), i / 8.0)
			pts.append(o + f.rotated(a) * r)
		canvas.draw_colored_polygon(pts, Color(0.35, 0.55, 1.0, 0.28))
		canvas.draw_polyline(pts + PackedVector2Array([o]), Color(0.55, 0.70, 1.0, 0.6), 1.5)


# ---------------------------------------------------------------- pause

## UI style picker (F10 / Options): the HUD reads UIStyle every frame; fonts and the pause card
## are rebuilt here (the card only while it is closed).
func restyle() -> void:
	font = UIStyle.font("head")
	_cf = UIStyle.font("display")
	if pause_panel and is_instance_valid(pause_panel) and not pause_panel.visible:
		pause_panel.queue_free()
		_build_pause()


func _build_pause() -> void:
	# Full-screen dim so the menu reads over a busy cockpit, a Faixa card in the middle, and pages
	# that swap in place of the buttons: Options (same OptionsPanel as the hub) and the confirm
	# for leaving to the main menu.
	pause_panel = Control.new()
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_panel.visible = false
	pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_panel.theme = UIStyle.theme()
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.018, 0.015, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_panel.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_panel.add_child(center)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIStyle.panel_box(30))
	center.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)
	vb.add_child(UIStyle.title("PAUSA", 34))
	# run.def, not load_id(Game.current_job): a joy ride's id (passeio_*) has no .tres on disk.
	var def: MissionDef = run.def if run and run.def else null
	if def:
		vb.add_child(UIStyle.label(def.title, 18, UIStyle.DIM))
	_pause_main = VBoxContainer.new()
	_pause_main.add_theme_constant_override("separation", 10)
	vb.add_child(_pause_main)
	for b in [["Continuar", _resume], ["Opções", _pause_options.bind(true)], ["Recomeçar o trampo", _pause_confirm_menu.bind(true, "restart")],
			["Abandonar o trampo", _pause_confirm_menu.bind(true, "abandon")], ["Menu principal", _pause_confirm_menu.bind(true, "menu")]]:
		var btn := UIStyle.button(b[0], b[1], true, 420.0)
		btn.custom_minimum_size.y = 38
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_pause_main.add_child(btn)
	# Controls, as real key caps / pad buttons for the device in use.
	var ctl := GridContainer.new()
	ctl.columns = 2
	ctl.add_theme_constant_override("h_separation", 28)
	ctl.add_theme_constant_override("v_separation", 6)
	_pause_main.add_child(HSeparator.new())
	for row in [[["accelerate", "Acelera"], ["brake", "Freia / ré"]], [["steer", "Esterça"], ["handbrake", "Freio de mão"]],
			[["fire_primary", "Atira"], ["fire_secondary", "Traseira"]], [["fire_heavy", "Pesada"], ["boost", "Nitro"]],
			[["weapon_swap", "Troca de arma"], ["mirror_toggle", "Retrovisor"]],
			[["camera_toggle", "Câmera"], ["look_back", "Olha pra trás"]], [["look_left", "Olha à esquerda"], ["look_right", "Olha à direita"]]]:
		for it in row:
			ctl.add_child(UIStyle.prompts([it], 14))
	_pause_main.add_child(ctl)
	_pause_opts = VBoxContainer.new()
	_pause_opts.visible = false
	_pause_opts.add_theme_constant_override("separation", 10)
	vb.add_child(_pause_opts)
	_pause_menu = VBoxContainer.new()
	_pause_menu.visible = false
	_pause_menu.add_theme_constant_override("separation", 12)
	vb.add_child(_pause_menu)
	_confirm_text = UIStyle.wrap("", 17, UIStyle.TEXT, 420)
	_pause_menu.add_child(_confirm_text)
	_confirm_yes = UIStyle.button("Sim", _confirm_go, true, 420.0)
	_confirm_yes.custom_minimum_size.y = 38
	_pause_menu.add_child(_confirm_yes)
	var no := UIStyle.button("Não, continuar aqui", _pause_confirm_menu.bind(false), true, 420.0)
	no.custom_minimum_size.y = 38
	_pause_menu.add_child(no)
	vb.add_child(UIStyle.prompts([["ui_accept", "Escolher"], ["ui_cancel", "Voltar"]], 14))
	add_child(pause_panel)


var _pause_menu: VBoxContainer
var _confirm_text: Label
var _confirm_yes: Button
var _confirm_kind := "menu"

## Every way out of a run asks once (an Esc mashed through the story beats used to land on the
## pause at t=0, and one more key ended the job: Daniel's PC, 2026-12-06/07, three 0.0-0.3 s runs).
const CONFIRM := {
	"menu": ["Voltar ao menu principal? O trampo em andamento é perdido: nada é pago, e o carro fica como estava antes de sair.", "Sim, voltar ao menu"],
	"restart": ["Recomeçar do início? O carro volta como estava antes de sair.", "Sim, recomeçar"],
	"abandon": ["Largar o trampo? Conta como trampo perdido, e o dia passa.", "Sim, largar o trampo"],
}


func _confirm_go() -> void:
	match _confirm_kind:
		"restart":
			_restart()
		"abandon":
			_abandon()
		_:
			_to_main_menu()


func _pause_confirm_menu(on: bool, kind := "menu") -> void:
	if on and CONFIRM.has(kind):
		_confirm_kind = kind
		_confirm_text.text = CONFIRM[kind][0]
		_confirm_yes.text = CONFIRM[kind][1]
	_pause_main.visible = not on
	_pause_opts.visible = false
	_pause_menu.visible = on
	var first: Control = (_pause_menu if on else _pause_main).get_child(2 if on else 0)   # confirm pages open on "no"
	first.grab_focus.call_deferred()


func _to_main_menu() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://ui/main_menu.tscn")


var _pause_main: VBoxContainer
var _pause_opts: VBoxContainer


func _pause_options(on: bool) -> void:
	_pause_main.visible = not on
	_pause_opts.visible = on
	if _pause_menu:
		_pause_menu.visible = false
	for c in _pause_opts.get_children():
		c.queue_free()
	if on:
		var sc := ScrollContainer.new()
		sc.custom_minimum_size = Vector2(minf(980.0, canvas.size.x * 0.8), minf(640.0, canvas.size.y * 0.72))
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_pause_opts.add_child(sc)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(col)
		var op := OptionsPanel.new()
		if Game.in_career() and not Game.prologue:
			col.add_child(preload("res://ui/campaign_panel.gd").new())      # campaign options can change mid-job (Daniel 2026-12-07)
			col.add_child(HSeparator.new())
			op.career = true
		col.add_child(op)
		_pause_opts.add_child(UIStyle.button("Voltar", _pause_options.bind(false), true, 380.0))


## F3 in a run: frame rate, frame time, draw calls and triangles, top right, for the playtest perf check.
var _perf: Label


func _perf_tick() -> void:
	if _perf == null or not _perf.visible:
		return
	var fps := Engine.get_frames_per_second()
	_perf.text = "%d fps  %.1f ms  ·  %d draws  ·  %dk tris  ·  %dx%d" % [fps, 1000.0 / maxf(1.0, float(fps)),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
		get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y]


func _input(event: InputEvent) -> void:
	# F3 (or the Options toggle): the perf readout. Read in _input with the raw key too, so a
	# focused menu or the editor's game tab can't swallow it.
	var f3: bool = event.is_action_pressed("telemetry_toggle") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3)
	if f3:
		Game.settings["show_perf"] = not bool(Game.settings.get("show_perf", false))
		Game.save_settings()
		_sync_perf()
		get_viewport().set_input_as_handled()


func _sync_perf() -> void:
	var on := bool(Game.settings.get("show_perf", false))
	if _perf == null and on:
		_perf = UIStyle.label("", 15, UIStyle.YELLOW)
		_perf.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		_perf.offset_left = -640.0
		_perf.offset_top = 128.0          # under the radio/tape box (56-118 at k=1)
		_perf.offset_right = -24.0
		_perf.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_perf.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_perf.add_theme_constant_override("outline_size", 5)
		_perf.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_perf)
	if _perf:
		_perf.visible = on


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused and pause_panel.visible and event.is_action_pressed("ui_cancel") and not event.is_action_pressed("pause"):
		# Pad B / Backspace: back out of a page, or close the pause from its first page.
		if _pause_main.visible:
			_resume()
		else:
			_pause_options(false)
			_pause_confirm_menu(false)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") and run and run.state != "done" and _in_grace() and not get_tree().paused:
		get_viewport().set_input_as_handled()     # a skip key still in flight from the story beats
		return
	if event.is_action_pressed("pause") and run and run.state != "done":
		if get_tree().paused and pause_panel.visible and not _pause_main.visible:
			_pause_options(false)
			_pause_confirm_menu(false)
		elif get_tree().paused:
			_resume()
		else:
			open_pause()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and not get_tree().paused and not run.autoplay:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func open_pause() -> void:
	get_tree().paused = true
	pause_panel.visible = true
	_pause_options(false)
	_pause_confirm_menu(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Start the job over from the line: nothing is settled, the car is as it was before the run.
func _restart() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


func _resume() -> void:
	get_tree().paused = false
	pause_panel.visible = false
	_pause_options(false)
	if not run.autoplay:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _abandon() -> void:
	pause_panel.visible = false
	run.abandon()


## Enemies are always red-coded (Daniel, playtest 2026-12-10): the job's target and racers in
## the bright red, every other hostile in a deeper red. Only a car that left the fight (surrender,
## desertion) greys out, and crew on the player's side are green.
const HOSTILE := Color(0.82, 0.10, 0.08)
const OUT_COL := Color(0.62, 0.62, 0.6)
const FURY_COL := Color(1.0, 0.25, 0.08)   ## a civilian driver who turned on the player


func _enemy_col(e: Node) -> Color:
	if e is BBVehicle and run.player and (e as BBVehicle).team == run.player.team:
		return ALLY_COL
	if e.has_meta("surrendered") or e.has_meta("deserted"):
		return OUT_COL
	return RED if String(run.roles.get(e, "")) in ["target", "racer", "boss"] else HOSTILE



func _furious(c: BBVehicle) -> bool:
	return run.traffic != null and run.traffic.get("moods") != null and run.traffic.moods.mood_of(c) == "furious"


func _hostile(e: BBVehicle) -> bool:
	return is_instance_valid(e) and not e.is_wrecked and e.team != run.player.team and e.team != 4


## Edge markers: a chevron on an ellipse round the screen at the hostile's bearing, bigger and
## brighter as it closes, pulsing when it is coming at you or is right beside you.
func _draw_threats(cam: Camera3D, vs: Vector2, k: float) -> void:
	if cam == null or run.state == "done":
		return
	var ct := cam.global_transform
	var inv := ct.basis.inverse()
	var cockpit := run.cams.mode == CarCameras.Mode.COCKPIT
	# In the cockpit the pillars and doors hide a lot: anything past ~30° off the view counts.
	var cone := 0.52 if cockpit else deg_to_rad(cam.fov * 0.5) * 1.15
	var c := vs * 0.5
	var pv := run.player.linear_velocity
	var list: Array = run.enemies.duplicate()
	if run.traffic:
		for tc in run.traffic.cars:
			if is_instance_valid(tc) and not tc.is_wrecked and _furious(tc):
				list.append(tc)
	for o in list:
		if not is_instance_valid(o):
			continue
		var e: BBVehicle = o
		if e.is_wrecked or not (_hostile(e) or _furious(e)):
			continue
		var to := e.global_position - run.player.global_position
		var d := to.length()
		if d > THREAT_M:
			continue
		var l := inv * (e.global_position - ct.origin)
		var b := atan2(l.x, -l.z)                   # 0 ahead, + right, ±PI behind
		if absf(b) < cone and l.z < 0.0:
			continue
		var closing := -(e.linear_velocity - pv).dot(to.normalized())
		var near := clampf(remap(d, THREAT_M, 6.0, 0.0, 1.0), 0.0, 1.0)
		var hot := closing > 4.0 or d < 10.0
		var pulse := 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.02) if hot else 1.0
		var col: Color = FURY_COL if e.team == 4 else _enemy_col(e)
		col.a = lerpf(0.45, 0.95, near) * pulse
		var dir := Vector2(sin(b), -cos(b))
		var p := c + Vector2(dir.x * vs.x * 0.46, dir.y * vs.y * 0.43)
		var sz := lerpf(9.0, 20.0, near) * k
		var side := Vector2(-dir.y, dir.x)
		_poly(PackedVector2Array([p + dir * sz, p - dir * sz * 0.4 + side * sz * 0.9, p - dir * sz * 0.4 - side * sz * 0.9]), col)
		if near > 0.6:
			canvas.draw_polyline(PackedVector2Array([p + dir * sz * 1.5 + side * sz * 0.9, p + dir * sz * 2.1, p + dir * sz * 1.5 - side * sz * 0.9]), col, 2.5 * k)


## Escort jobs: the car you protect always shows. On screen, a green diamond over its roof with
## its name and distance; off screen, a green chevron on the edge at its bearing.
const ALLY_COL := Color(0.30, 0.95, 0.40)


func _draw_ally(cam: Camera3D, vs: Vector2, k: float) -> void:
	if cam == null or run.state == "done" or run.ally == null or not is_instance_valid(run.ally) or run.ally.is_wrecked:
		return
	var top := run.ally.global_position + Vector3.UP * 3.0
	var d := run.ally.global_position.distance_to(run.player.global_position)
	var nm := str(run.def.ally.get("tag", "ESCOLTA")).to_upper()
	if not cam.is_position_behind(top):
		var p := cam.unproject_position(top) * (vs / cam.get_viewport().get_visible_rect().size)
		if Rect2(Vector2.ZERO, vs).grow(-20.0 * k).has_point(p):
			var sz := 10.0 * k
			var bob := sin(Time.get_ticks_msec() * 0.006) * 3.0 * k
			p.y += bob
			_poly(PackedVector2Array([p + Vector2(0, -sz), p + Vector2(sz * 0.8, 0), p + Vector2(0, sz), p + Vector2(-sz * 0.8, 0)]), ALLY_COL)
			var txt := "%s  %d m" % [nm, int(d)]
			var fs := int(14 * k)
			var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 16 * k
			var tr := Rect2(p + Vector2(-w * 0.5, -sz - 26 * k), Vector2(w, 20 * k))
			canvas.draw_rect(tr, Color(0.06, 0.06, 0.07, 0.8))
			canvas.draw_rect(Rect2(tr.position, Vector2(w, 3 * k)), ALLY_COL)
			canvas.draw_string(font, tr.position + Vector2(0, 16 * k), txt, HORIZONTAL_ALIGNMENT_CENTER, w, fs, UIStyle.TEXT)
			return
	var l := cam.global_transform.basis.inverse() * (run.ally.global_position - cam.global_transform.origin)
	var b := atan2(l.x, -l.z)
	var dir := Vector2(sin(b), -cos(b))
	var p2 := vs * 0.5 + Vector2(dir.x * vs.x * 0.46, dir.y * vs.y * 0.43)
	var s2 := 16.0 * k
	var side := Vector2(-dir.y, dir.x)
	_poly(PackedVector2Array([p2 + dir * s2, p2 - dir * s2 * 0.4 + side * s2 * 0.9, p2 - dir * s2 * 0.4 - side * s2 * 0.9]), ALLY_COL)
	var t2 := "%s %d m" % [nm, int(d)]
	var w2 := font.get_string_size(t2, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k)).x + 14 * k
	var tr2 := Rect2(p2 - dir * s2 * 2.2 - Vector2(w2 * 0.5, 10 * k), Vector2(w2, 20 * k))
	canvas.draw_rect(tr2, Color(0.06, 0.06, 0.07, 0.8))
	canvas.draw_rect(Rect2(tr2.position, Vector2(w2, 3 * k)), ALLY_COL)
	canvas.draw_string(font, tr2.position + Vector2(0, 15 * k), t2, HORIZONTAL_ALIGNMENT_CENTER, w2, int(13 * k), UIStyle.TEXT)


func _update_pop(delta: float) -> void:
	if run == null or run.player == null or not is_instance_valid(run.player):
		return
	var inv := run.player.global_transform.affine_inverse()
	var want := {"left": 0.0, "right": 0.0}
	for e in run.enemies:
		if not _hostile(e):
			continue
		var l := inv * e.global_position
		if l.length() > POP_M or l.z < -2.5 or absf(l.x) < 1.2:
			continue
		want["left" if l.x < 0.0 else "right"] = 1.0
	for side in _pop:
		_pop[side] = move_toward(_pop[side], want[side], delta * (5.0 if want[side] > 0.0 else 1.5))


func _draw_pop_mirrors(vs: Vector2, k: float) -> void:
	if run.cams.mirror_texture() == null:
		return
	for side in _pop:
		var a: float = _pop[side]
		if a < 0.02:
			continue
		var e := a * a * (3.0 - 2.0 * a)
		var w := 200.0 * k * lerpf(0.6, 1.0, e)
		var h := w * float(CarCameras.SIDE_SIZE.y) / float(CarCameras.SIDE_SIZE.x)
		var x := 18.0 * k if side == "left" else vs.x - 18.0 * k - w
		var r := Rect2(x, vs.y * 0.45, w, h)
		canvas.draw_rect(r.grow(5 * k), Color(0.05, 0.05, 0.05, 0.9 * e))
		_mirror_panel(run.cams.side_texture(side), run.cams.side_cams[side], CarCameras.SIDE_SIZE, r, k)
		canvas.draw_rect(r.grow(5 * k), Color(1.0, 0.55, 0.2, e), false, 2.0 * k)


## draw_colored_polygon with a guard: skips points that are not finite, far off
## screen, or a shape with no area (Godot logs "triangulation failed" for those).
func _poly(pts: PackedVector2Array, col: Color) -> void:
	if pts.size() < 3:
		return
	var area := 0.0
	for i in pts.size():
		var a: Vector2 = pts[i]
		if not a.is_finite() or absf(a.x) > 1e5 or absf(a.y) > 1e5:
			return
		var b: Vector2 = pts[(i + 1) % pts.size()]
		area += a.x * b.y - b.x * a.y
	if absf(area) < 0.5:
		return
	canvas.draw_colored_polygon(pts, col)
