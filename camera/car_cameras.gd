class_name CarCameras
extends Node3D
## Cockpit cam and a chase cam at three distances. C / pad Y cycles forward through
## cockpit -> close -> medium -> far -> cockpit; Shift+C cycles back.
## Chase: trails the car's velocity heading with lag so slides and body roll read on screen.
## Cockpit: driver's eye (left-hand drive), with suspension shake and slight horizon tilt.

@export var vehicle: BBVehicle
@export var chase_distance := 6.2
@export var chase_height := 2.0
@export var chase_look_height := 0.9
@export var chase_fov := 68.0
@export var yaw_lag := 4.5
@export var cockpit_fov := 74.0
@export var cockpit_eye := Vector3(-0.38, 0.74, 0.15)   ## relative to CoM
@export var shake_strength := 0.006

enum Mode { CHASE, COCKPIT }
var mode := Mode.CHASE
## Chase distances, close to far: [distance, height, look height, extra distance at speed].
## 2026-12-07: +0.5 m higher and a lower look point, so the bonnet gun shows over the roof
## (it was hidden behind the greenhouse at speed). Was [[4.6, 2.0, 1.1, 0.9], [5.8, 2.4, ...], [7.2, 2.9, ...]].
const _OPALA := preload("res://art/opala_art.gd")   ## hero Opala cockpit eye (2026-12-18)
## 2026-12-18 launch review Phase 0 (approved): every preset 0.6 m higher and 1.5 m further back,
## and the camera aims a few metres ahead of the car, so the road ahead fills the frame, not the
## car. Was [[4.6, 2.5, 1.0, 0.9], [5.8, 2.9, 1.0, 1.2], [7.2, 3.3, 1.0, 1.6]].
const CHASE_PRESETS := [[6.1, 3.1, 1.0, 0.9], [7.3, 3.5, 1.0, 1.2], [8.7, 3.9, 1.0, 1.6]]
const CHASE_LOOK_AHEAD := 4.0      ## m in front of the car the chase camera aims at
const WALL_MASK := 1               ## world statics; the cam pulls in front of a wall it would sit behind
## Chase view follows the aim: up to this much swing (rad) left/right, and a little tilt.
const ORBIT_MAX := 0.61
var _orbit := Vector2.ZERO
var chase_zoom := 0

var chase_cam: Camera3D
var cockpit_cam: Camera3D
## Mirrors: three views behind the car (centre rear-view, left and right door mirrors). In the
## cockpit they show on the real mirror glass; in chase view the HUD draws them side by side as
## one wide strip. M / right-stick click turns them off. Sized for a 3440x1440 screen (they were
## 240x60 / 112x70 and stair-stepped at native resolution, 2026-12-07); same aspect as before.
const MIRROR_SIZE := Vector2i(960, 240)
const SIDE_SIZE := Vector2i(448, 280)
var mirror_vp: SubViewport
var mirror_cam: Camera3D
var side_vps := {}                 ## "left"/"right" -> SubViewport
var side_cams := {}                ## "left"/"right" -> Camera3D
var mirror_on := true
var _side_y := 0.47
var _yaw := 0.0
var _pos := Vector3.ZERO
var _shake_t := 0.0
## Head turn in the cockpit, written by the gunner so the view follows part of the aim.
var head_yaw := 0.0
var head_pitch := 0.0
var _fov_kick := 0.0
## Crash cam: for a beat (real seconds) the view cuts to a low angle on someone else's crash.
var cine_cam: Camera3D
var _cine_left := 0.0
var _cine_total := 1.0
var _cine_focus: Node3D
var _cine_from := Vector3.ZERO
var _cine_to := Vector3.ZERO
## Full crash cam (takedowns, rolls, blow-ups; Daniel 2026-12-05): the shot follows the victim
## through to the end of the crash (it stops, or it blows up), then blends home. While it plays
## RunController keeps the player's car on autopilot, shielded, with the threats holding fire.
var _cine_full := false
var _cine_crash := false        ## full cam still on the crash (before the blend home)
var _cine_t := 0.0             ## real seconds since the cut
var _cine_off := Vector3.ZERO   ## camera offset from the victim (world), chosen at the cut
var _cine_boom_t := -1.0
var _blend_from_ts := 1.0
const FULL_MIN := 1.6           ## real seconds on the crash at least
const FULL_MAX := 7.0           ## and at most (Daniel 2026-12-06: see the wreck finish, tank and all)
const STILL_KMH := 9.0          ## the wreck counts as settled below this speed...
const STILL_S := 0.45           ## ...held this long (real seconds), with the tank gone if it burns
const FULL_MAX_LIVE := 4.5      ## a car that rolls and drives on gets this long at most
## Real seconds before C can skip the crash cam. Playtest 2026-12-09 ("that takedown didn't even
## run a full scene"): the skip also listened to handbrake and ui_accept, which a player in a fight
## is tapping anyway (Space is the handbrake; pad A fires and is ui_accept), so the scene got
## skipped by accident a third of a second in. Now only the camera button skips, after 1 s.
const SKIP_AFTER := 1.0
var _cine_still := 0.0
var _cine_dip := 0.0            ## real seconds left of the small slow-mo on the tank blast
const FULL_BLEND := 0.7         ## real seconds to glide back into the player's camera
## Crash cam speed (Daniel 2026-12-05): opens in slow motion on the hit, ramps through normal
## speed and ends a little faster than real time, so it's short and lands with full force.
## [real seconds, time scale] keys; the blend home eases from the last back to 1.
const FULL_CURVE := [[0.0, 0.22], [0.45, 0.3], [1.1, 1.0], [1.6, 1.35]]
const FULL_FAST := 1.35


static func full_time_scale(t: float) -> float:
	var c: Array = FULL_CURVE
	if t >= c[c.size() - 1][0]:
		return c[c.size() - 1][1]
	for i in range(1, c.size()):
		if t < c[i][0]:
			var k: float = (t - float(c[i - 1][0])) / (float(c[i][0]) - float(c[i - 1][0]))
			k = k * k * (3.0 - 2.0 * k)
			return lerpf(c[i - 1][1], c[i][1], k)
	return 1.0


func _set_time(ts: float) -> void:
	if not Game.settings.get("cinema", true) or DisplayServer.get_name() == "headless":
		return
	Engine.time_scale = ts
	AudioServer.playback_speed_scale = clampf(0.4 + ts * 0.6, 0.55, 1.08)


## Cockpit head (feel pass, 2026-12-04): the driver's eye sits on a spring, so it leans against
## g-forces and takes knocks from hits, looks a little into corners, glances out of the side
## windows on keys (1 / 3), and turns toward big events (a ram, a shove, a takedown the crash cam
## didn't cut to, a heavy hit and who fired it). All of it is cockpit only.
const HEAD_FREQ := 3.0          ## Hz, the neck spring
const HEAD_ZETA := 0.6           ## 0.45 -> 0.6 (2026-12-10): knocks settle in one swing, no wobble
const HEAD_LEAN := 0.0065       ## metres of lean per m/s² of acceleration
const HEAD_MAX := 0.085
const GLANCE_YAW := 1.25        ## rad, a held glance
const ATTN_MAX := 1.15          ## rad, how far an event can turn the head
var _head_off := Vector3.ZERO
var _head_vel := Vector3.ZERO
var _head_roll := 0.0
var _head_roll_vel := 0.0
var _prev_v := Vector3.ZERO
var _acc_s := Vector3.ZERO
var _glance := 0.0
var _corner_yaw := 0.0
var _att_target: Node3D
var _att_left := 0.0
var _att_total := 1.0
var _att_w := 0.0
var _att_yaw := 0.0


func _on_knock(local_dir: Vector3, strength: float) -> void:
	_head_vel += local_dir * strength * 1.25
	_head_roll_vel += -local_dir.x * strength * 1.8


func _on_attention(target: Node3D, seconds: float) -> void:
	if target == null or not is_instance_valid(target) or target == vehicle:
		return
	_att_target = target
	_att_left = seconds
	_att_total = maxf(seconds, 0.2)


func _head_step(delta: float, vt: Transform3D) -> void:
	var dt := clampf(delta, 0.0005, 1.0 / 30.0)
	var v := vehicle.linear_velocity
	var a := (v - _prev_v) / dt
	_prev_v = v
	_acc_s = _acc_s.lerp(a, clampf(dt * 14.0, 0.0, 1.0))
	var al := vt.basis.inverse() * _acc_s
	var target := Vector3(-al.x, -al.y * 0.4, -al.z) * HEAD_LEAN
	if target.length() > HEAD_MAX:
		target = target.normalized() * HEAD_MAX
	var w := TAU * HEAD_FREQ
	_head_vel += (w * w * (target - _head_off) - 2.0 * HEAD_ZETA * w * _head_vel) * dt
	_head_off += _head_vel * dt
	if _head_off.length() > HEAD_MAX * 1.6:
		_head_off = _head_off.normalized() * HEAD_MAX * 1.6
	_head_roll_vel += (-w * w * _head_roll - 2.0 * HEAD_ZETA * w * _head_roll_vel) * dt
	_head_roll += _head_roll_vel * dt
	_head_roll = clampf(_head_roll, -0.12, 0.12)
	# Look into the corner a little, like a driver does.
	var yr := vehicle.angular_velocity.dot(vt.basis.y)
	_corner_yaw = lerpf(_corner_yaw, clampf(yr * 0.11, -0.16, 0.16), clampf(dt * 4.0, 0.0, 1.0))
	# Glances (held keys).
	var want_g := (GLANCE_YAW if Input.is_action_pressed("look_left") else 0.0) - (GLANCE_YAW if Input.is_action_pressed("look_right") else 0.0)
	_glance = lerpf(_glance, want_g, clampf(dt * 11.0, 0.0, 1.0))
	# Attention: ease toward the event, hold, ease back.
	if _att_left > 0.0 and _att_target != null and is_instance_valid(_att_target):
		_att_left -= delta / maxf(Engine.time_scale, 0.01)
		var d := vt.basis.inverse() * (_att_target.global_position - vt.origin)
		_att_yaw = clampf(atan2(-d.x, -d.z), -ATTN_MAX, ATTN_MAX)
		var k := 1.0 - _att_left / _att_total
		_att_w = lerpf(_att_w, 0.85 if k < 0.75 else 0.0, clampf(dt * 9.0, 0.0, 1.0))
	else:
		_att_target = null
		_att_w = lerpf(_att_w, 0.0, clampf(dt * 6.0, 0.0, 1.0))


func _exit_tree() -> void:
	if Feel.knocked.is_connected(_on_knock):
		Feel.knocked.disconnect(_on_knock)
	if Feel.attention.is_connected(_on_attention):
		Feel.attention.disconnect(_on_attention)


func _ready() -> void:
	Feel.knocked.connect(_on_knock)
	Feel.attention.connect(_on_attention)
	chase_cam = Camera3D.new()
	chase_cam.doppler_tracking = Camera3D.DOPPLER_TRACKING_PHYSICS_STEP
	chase_cam.name = "ChaseCam"
	chase_cam.fov = chase_fov
	chase_cam.far = 9000.0
	chase_cam.cull_mask = 0xFFFFF & ~4 & ~MIRROR_SUN_LAYER        # no cockpit frame
	add_child(chase_cam)
	cockpit_cam = Camera3D.new()
	cockpit_cam.doppler_tracking = Camera3D.DOPPLER_TRACKING_PHYSICS_STEP
	cockpit_cam.name = "CockpitCam"
	cockpit_cam.fov = cockpit_fov
	cockpit_cam.near = 0.05
	cockpit_cam.far = 9000.0
	cockpit_cam.cull_mask = 0xFFFFF & ~(2 | 8) & ~MIRROR_SUN_LAYER   # no greenhouse shell or own outside mirror from inside
	add_child(cockpit_cam)
	chase_cam.current = true
	cine_cam = Camera3D.new()
	cine_cam.name = "CineCam"
	cine_cam.fov = 58.0
	cine_cam.far = 9000.0
	cine_cam.cull_mask = 0xFFFFF & ~(4 | 8) & ~MIRROR_SUN_LAYER
	add_child(cine_cam)
	set_chase_zoom(int(Game.settings.get("chase_zoom", 0)))
	mirror_on = Game.settings.get("mirror", true)
	mirror_cam = _mirror_view("Mirror", MIRROR_SIZE, 26.0, 0.3, 0xFFFFF & ~(2 | 4 | 8))
	mirror_vp = mirror_cam.get_parent()
	for side in ["left", "right"]:
		side_cams[side] = _mirror_view("Mirror_" + side, SIDE_SIZE, 30.0, 0.12, 0xFFFFF & ~(4 | 8))   # own flank yes, cockpit and own mirror head no
		side_vps[side] = side_cams[side].get_parent()
	if vehicle:
		_side_y = -vehicle.tuning.com_height + 0.97
		if vehicle.has_meta("opala"):
			cockpit_eye.y -= _OPALA.EYE_DROP      # the Opala's roof and cowl sit lower (look-dev 2026-12-18)
		var interior := CockpitInterior.new()
		interior.vehicle = vehicle
		interior.mirror_textures = {"centre": mirror_vp.get_texture(), "left": side_vps.left.get_texture(),
			"right": side_vps.right.get_texture()}
		vehicle.add_child(interior)
		LetreiroDash.attach(interior)
		_own_greenhouse.call_deferred()
		snap()


## Only the car this camera rides in hides its cabin shell from the cockpit view; every other car keeps its top half.
func _own_greenhouse() -> void:
	if vehicle and is_instance_valid(vehicle):
		for n in vehicle.find_children("Greenhouse*", "MeshInstance3D", true, false):
			(n as MeshInstance3D).layers = 8 if String(n.name).begins_with("GreenhouseMirror") else 2


func snap() -> void:
	var f := -vehicle.global_transform.basis.z
	_yaw = atan2(-f.x, -f.z)
	_pos = vehicle.global_position + Basis(Vector3.UP, _yaw) * Vector3(0, chase_height, chase_distance)
	_prev_v = vehicle.linear_velocity      # a rolling start must not read as a 130 km/h jolt
	_acc_s = Vector3.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera_toggle"):
		var back := event is InputEventKey and (event as InputEventKey).shift_pressed
		cycle(-1 if back else 1)
	elif event.is_action_pressed("mirror_toggle"):
		mirror_on = not mirror_on
		Game.settings.mirror = mirror_on
		if not mirror_on:
			for vp in [mirror_vp, side_vps.left, side_vps.right]:
				vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


## The camera cycle: 0 cockpit, 1 close chase, 2 medium, 3 far. C / D-pad up change this run's view
## only: the default every job starts in is the Options choice (Daniel 2026-12-07; it starts as
## cockpit). Before, the last cycle overwrote it, so one look at the chase cam made it the default.
func view_index() -> int:
	return 0 if mode == Mode.COCKPIT else 1 + chase_zoom


func set_view(i: int) -> void:
	i = posmod(i, 4)
	if i > 0:
		set_chase_zoom(i - 1)
	set_mode(Mode.COCKPIT if i == 0 else Mode.CHASE)


func cycle(step: int) -> void:
	set_view(view_index() + step)


func set_chase_zoom(z: int) -> void:
	chase_zoom = clampi(z, 0, CHASE_PRESETS.size() - 1)
	var p: Array = CHASE_PRESETS[chase_zoom]
	chase_distance = p[0]
	chase_height = p[1]
	chase_look_height = p[2]


func set_mode(m: Mode) -> void:
	mode = m
	if in_cinematic():
		return
	chase_cam.current = mode == Mode.CHASE
	cockpit_cam.current = mode == Mode.COCKPIT


func in_cinematic() -> bool:
	return _cine_left > 0.0 or _finale


## End-of-job shot: the camera eases out of the player's view to a spot down the road and holds
## there, panning as the car rolls past and pulls up. Waits for a crash cam already playing.
var _finale := false
var _finale_pending := false
var _fin_focus: Node3D
var _fin_t := 0.0
var _fin_pos := Vector3.ZERO
var _fin_from := Transform3D()
var _fin_fov := 70.0
var _fin_spot := Vector3.INF
const FINALE_BLEND := 1.1

func finale(focus: Node3D, spot := Vector3.INF) -> void:
	if focus == null or not is_instance_valid(focus) or _finale:
		return
	_fin_focus = focus
	_fin_spot = spot
	if _cine_left > 0.0:
		_finale_pending = true
	else:
		_start_finale()


func _start_finale() -> void:
	_finale_pending = false
	if _fin_focus == null or not is_instance_valid(_fin_focus) or not _fin_focus.is_inside_tree():
		return
	var p := _fin_focus.global_position
	var vel: Vector3 = _fin_focus.linear_velocity if _fin_focus is RigidBody3D else Vector3.ZERO
	vel.y = 0.0
	var fwd := vel.normalized() if vel.length() > 2.0 else -_fin_focus.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.1 else Vector3.FORWARD
	var right := fwd.cross(Vector3.UP).normalized()
	# Stand where the car will be in about a second, off its shoulder, so it sweeps past the lens.
	var lead := clampf(vel.length() * 1.1, 10.0, 34.0)
	var space := get_world_3d().direct_space_state
	var picks := [fwd * lead + right * 5.5 + Vector3.UP * 1.6, fwd * lead - right * 5.5 + Vector3.UP * 1.6,
		fwd * (lead * 0.6) + right * 4.0 + Vector3.UP * 3.0, -fwd * 9.0 + Vector3.UP * 4.0]
	_fin_pos = p + picks[picks.size() - 1]
	if _fin_spot.is_finite():
		picks.push_front(_fin_spot - p)
	for o in picks:
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.8, p + o, 1)
		if space.intersect_ray(q).is_empty():
			_fin_pos = p + o
			break
	var own := cine_cam if cine_cam.current else current_camera()
	_fin_from = own.global_transform
	_fin_fov = own.fov
	_fin_t = 0.0
	_finale = true
	cine_cam.global_transform = _fin_from
	cine_cam.fov = _fin_fov
	cine_cam.current = true


func _finale_step(delta: float) -> void:
	_fin_t += delta / maxf(Engine.time_scale, 0.01)
	if _fin_focus == null or not is_instance_valid(_fin_focus):
		return
	var tgt := _fin_focus.global_position + Vector3.UP * 0.6
	var xf := Transform3D(Basis(), _fin_pos)
	if tgt.distance_to(_fin_pos) > 0.5:
		xf = xf.looking_at(tgt, Vector3.UP)
	var k := clampf(_fin_t / FINALE_BLEND, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	cine_cam.global_transform = _fin_from.interpolate_with(xf, k)
	cine_cam.fov = lerpf(_fin_fov, 52.0, k)


const CINE_HOLD := 0.6     ## share of the beat on the crash cam; the rest blends home


## 0 on the crash cam, rising to 1 as it settles back into the player's camera.
func cine_blend() -> float:
	if _finale:
		return 1.0 - clampf(_fin_t / FINALE_BLEND, 0.0, 1.0)
	if _cine_left <= 0.0:
		return 1.0
	var k := 1.0 - _cine_left / _cine_total
	var b := clampf((k - CINE_HOLD) / (1.0 - CINE_HOLD), 0.0, 1.0)
	return b * b * (3.0 - 2.0 * b)


## Cut to a crash cam on `focus` for `seconds` of real time: low and off to one side of it,
## a little ahead, with a clear line to the car; it dollies in while the beat lasts.
func cinematic(focus: Node3D, seconds := 1.0, full := false) -> void:
	if _finale or focus == null or not is_instance_valid(focus) or not focus.is_inside_tree():
		return
	var p := focus.global_position
	var vel: Vector3 = focus.linear_velocity if focus is RigidBody3D else Vector3.ZERO
	vel.y = 0.0
	var fwd := vel.normalized() if vel.length() > 2.0 else -focus.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.1 else Vector3.FORWARD
	var right := fwd.cross(Vector3.UP).normalized()
	# Lead the shot by where the car will be about halfway through the beat.
	var ahead := clampf(vel.length() * 0.18, 2.0, 9.0)
	var space := get_world_3d().direct_space_state
	var picks := [right * 7.5 + fwd * (ahead + 3.0) + Vector3.UP * 1.3, -right * 7.5 + fwd * (ahead + 3.0) + Vector3.UP * 1.3,
		fwd * (ahead + 9.0) + Vector3.UP * 2.2, -fwd * 8.0 + Vector3.UP * 4.5]
	var chosen: Vector3 = p + picks[picks.size() - 1]
	for o in picks:
		var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.8, p + o, 1)
		if space.intersect_ray(q).is_empty():
			chosen = p + o
			break
	_cine_from = chosen
	_cine_to = p + (chosen - p) * 0.75 + Vector3.UP * 0.2
	_cine_focus = focus
	_cine_total = seconds
	_cine_left = seconds
	_cine_full = full
	_cine_crash = full
	_cine_t = 0.0
	_cine_boom_t = -1.0
	_cine_still = 0.0
	_cine_dip = 0.0
	_cine_off = (chosen - p) * 1.15
	cine_cam.global_position = _cine_from
	cine_cam.look_at(p + Vector3.UP * 0.5, Vector3.UP)
	cine_cam.current = true


func _cine_step(delta: float) -> void:
	if _finale:
		_finale_step(delta)
		return
	if _cine_left <= 0.0:
		return
	var real := delta / maxf(Engine.time_scale, 0.01)
	if _cine_crash:
		_full_crash_step(real)
		return
	_cine_left -= real
	if _cine_full:
		_set_time(lerpf(_blend_from_ts, 1.0, clampf(1.0 - _cine_left / FULL_BLEND, 0.0, 1.0)) if _cine_left > 0.0 else 1.0)
	if _cine_left <= 0.0 or _cine_focus == null or not is_instance_valid(_cine_focus):
		if _cine_full:
			_set_time(1.0)
			_cine_full = false
		_cine_left = 0.0
		_cine_focus = null
		if _finale_pending:
			_start_finale()
		else:
			set_mode(mode)
		return
	var k := 1.0 - _cine_left / _cine_total
	# Crash cam for the first 60%: a slow dolly in, framing the victim.
	var dk := clampf(k / CINE_HOLD, 0.0, 1.0)
	var pos := _cine_from.lerp(_cine_to, dk * dk * (3.0 - 2.0 * dk))
	var xf := Transform3D(Basis(), pos)
	var tgt := _cine_focus.global_position + Vector3.UP * 0.5
	if tgt.distance_to(pos) > 0.5:
		xf = xf.looking_at(tgt, Vector3.UP)
	# Then glide from the crash cam into the player's own camera, so control never jumps.
	var b := cine_blend()
	var own := current_camera()
	cine_cam.global_transform = xf.interpolate_with(own.global_transform, b)
	cine_cam.global_position += Feel.shake_offset() * (1.0 - b)
	cine_cam.fov = lerpf(58.0, own.fov, b)


## Full cam, crash part: the camera rides along beside the victim (lagging a little, easing in),
## until the car has stopped or burst, then hands over to the normal blend home.
func _full_crash_step(real: float) -> void:
	_cine_t += real
	var ts := full_time_scale(_cine_t)
	if _cine_dip > 0.0:
		# The tank blast lands in a short slow-mo, then the curve takes over again.
		_cine_dip -= real
		ts = minf(ts, lerpf(1.0, 0.45, clampf(_cine_dip / 0.5, 0.0, 1.0)))
	_set_time(ts)
	var focus := _cine_focus
	var gone := focus == null or not is_instance_valid(focus) or not focus.is_inside_tree()
	var settled := false
	if not gone:
		var body := focus as RigidBody3D
		var sp: float = body.linear_velocity.length() if body else 0.0
		var spin: float = body.angular_velocity.length() if body else 0.0
		var wrecked := bool(focus.get("is_wrecked"))
		var tank := bool(focus.get("tank_done"))
		if tank and _cine_boom_t < 0.0:
			_cine_boom_t = _cine_t
			_cine_dip = 0.5
		# Hold until the crash is over: the car has stopped sliding and tumbling (for a beat),
		# and a burning wreck has had its tank go. Daniel 2026-12-06: no cutting away mid-crash.
		if sp * 3.6 < STILL_KMH and spin < 1.5:
			_cine_still += real
		else:
			_cine_still = 0.0
		var done_burning := not wrecked or tank
		var cap := FULL_MAX if wrecked else FULL_MAX_LIVE
		settled = _cine_t >= cap or _cine_t > FULL_MIN and done_burning and (_cine_still >= STILL_S or (_cine_boom_t >= 0.0 and _cine_t - _cine_boom_t > 3.2))
	var skip := _cine_t > SKIP_AFTER and Input.is_action_just_pressed("camera_toggle")
	if gone or settled or skip or _cine_t >= FULL_MAX:
		_cine_crash = false
		_cine_from = cine_cam.global_position
		_cine_to = _cine_from
		_cine_total = FULL_BLEND / (1.0 - CINE_HOLD)
		_cine_left = FULL_BLEND
		_blend_from_ts = Engine.time_scale
		if skip:
			_cine_left = FULL_BLEND * 0.6
			_cine_total = _cine_left / (1.0 - CINE_HOLD)
		if gone:
			_set_time(1.0)
			_cine_left = 0.0
			_cine_focus = null
			set_mode(mode)
		return
	var p := focus.global_position
	var dolly := lerpf(1.0, 0.75, clampf(_cine_t / 2.5, 0.0, 1.0))
	if _cine_boom_t >= 0.0:
		# The blast throws the car: ease back out so the whole tumble stays in frame.
		dolly = lerpf(dolly, 1.3, clampf((_cine_t - _cine_boom_t) / 0.6, 0.0, 1.0))
	var want := p + _cine_off * dolly
	want.y = maxf(want.y, p.y + 1.0)
	cine_cam.global_position = cine_cam.global_position.lerp(want, clampf(real * 3.5, 0.0, 1.0))
	var tgt := p + Vector3.UP * 0.5
	if tgt.distance_to(cine_cam.global_position) > 0.5:
		cine_cam.look_at(tgt, Vector3.UP)
	cine_cam.global_position += Feel.shake_offset()
	cine_cam.fov = 58.0


## The player's car is being held for a crash cam (RunController's autopilot and shield).
func holding_player() -> bool:
	return _cine_full and _cine_left > 0.0 and (_cine_crash or cine_blend() < 0.4)


func current_camera() -> Camera3D:
	return cockpit_cam if mode == Mode.COCKPIT else chase_cam


func eye_position() -> Vector3:
	return vehicle.global_transform * cockpit_eye


## (The cabin road bed moved to CarAudio's road_roll layer in the audio rebuild, 2026-12-10: the
## old 12 s town-driving bed carried bumps that came round every 12 s.)


## Mirrors cost a full scene pass each (Lapa at night: the biggest draw load in chapter 1). They
## take turns: the centre mirror one frame, both side mirrors the next, so each refreshes at half
## the frame rate (60 Hz at 120 fps) and a frame draws one or two mirrors, never three.
const MIRROR_FAR := 320.0
## The sun lights every camera but the mirrors; the mirrors get its shadowless twin (RunController).
const SUN_LAYER := 1 << 19
const MIRROR_SUN_LAYER := 1 << 18
var _mirror_tick := 0


func _stagger_mirrors() -> void:
	if not mirror_on or mirror_vp == null or side_vps.is_empty():
		return
	_mirror_tick += 1
	if _mirror_tick % 2 == 0:
		mirror_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	else:
		side_vps.left.render_target_update_mode = SubViewport.UPDATE_ONCE
		side_vps.right.render_target_update_mode = SubViewport.UPDATE_ONCE


## Further back means walls (story/camera review 2026-12-17: the chase cam had no wall check):
## if a building stands between the car's roof and the camera, the camera comes in front of it.
var _wall_q: PhysicsRayQueryParameters3D
func _wall_pull(cam_p: Vector3) -> Vector3:
	if mode != Mode.CHASE or not is_inside_tree():
		return cam_p
	var from := vehicle.global_position + Vector3.UP * 1.4
	if _wall_q == null:
		_wall_q = PhysicsRayQueryParameters3D.new()
		_wall_q.collision_mask = WALL_MASK
		_wall_q.exclude = [vehicle.get_rid()]
	# Building lines collide only 2.5 m up, so test flat at roof height toward the camera's
	# ground spot: a hit means the camera would stand inside or behind a building.
	var flat := Vector3(cam_p.x, from.y, cam_p.z)
	_wall_q.from = from
	_wall_q.to = flat
	var hit := get_world_3d().direct_space_state.intersect_ray(_wall_q)
	if hit.is_empty() or hit.collider is BBVehicle:
		return cam_p
	var d := from.distance_to(hit.position)
	var p := from + (flat - from).normalized() * maxf(d - 0.5, 1.5)
	return Vector3(p.x, cam_p.y, p.z)


func _process(delta: float) -> void:
	_stagger_mirrors()
	if vehicle == null:
		return
	_cine_step(delta)
	var vt := vehicle.global_transform
	var look_back := Input.is_action_pressed("look_back")
	# --- Chase
	var heading := -vt.basis.z
	var vel := vehicle.linear_velocity
	vel.y = 0.0
	if vel.length() > 3.0 and vehicle.speed > 0.0:
		# Blend toward the velocity heading so a slide shows the car's flank.
		heading = heading.lerp(vel.normalized(), 0.35)
	var target_yaw := atan2(-heading.x, -heading.z)
	_yaw = lerp_angle(_yaw, target_yaw, clampf(delta * yaw_lag, 0.0, 1.0))
	# Orbit with the aim (mouse or right stick): the camera swings toward where the guns point and
	# tilts with them, then settles behind the car when the aim drifts home. Option "cam_orbit".
	var want_orbit := Vector2.ZERO
	if Game.settings.get("cam_orbit", true) and not look_back:
		want_orbit = Vector2(clampf(head_yaw * 1.1, -ORBIT_MAX, ORBIT_MAX), clampf(head_pitch, -0.2, 0.2))
	_orbit = _orbit.lerp(want_orbit, clampf(delta * 5.0, 0.0, 1.0))
	var yaw := _yaw + (PI if look_back else 0.0) + _orbit.x
	var spd := clampf(vehicle.linear_velocity.length() / 50.0, 0.0, 1.0)
	var dist := chase_distance + spd * float(CHASE_PRESETS[chase_zoom][3])
	var want := vehicle.global_position + Basis(Vector3.UP, yaw) * Vector3(0, chase_height - _orbit.y * 2.5, dist)
	_pos = _pos.lerp(want, clampf(delta * 8.0, 0.0, 1.0))
	_pos.y = maxf(_pos.y, vehicle.global_position.y + 0.6)
	# Speed sense: the camera sinks and pulls the FOV wide as the needle climbs; trauma shakes it.
	var fast := smoothstep(0.35, 1.0, spd)
	var shake_o := Feel.shake_offset()
	chase_cam.global_position = _wall_pull(_pos + Vector3.DOWN * fast * 0.35 + Basis(Vector3.UP, yaw) * shake_o)
	var ahead := Basis(Vector3.UP, yaw) * Vector3(0, 0, -CHASE_LOOK_AHEAD * (0.0 if look_back else 1.0))
	chase_cam.look_at(vehicle.global_position + ahead + Vector3.UP * (chase_look_height + _orbit.y * 3.0), Vector3.UP)
	chase_cam.rotate_object_local(Vector3.BACK, Feel.shake_roll())
	# Nitro: the FOV opens while it burns and punches wider (and faster) in the tranco.
	var kick: bool = vehicle.nitro != null and vehicle.nitro.kicking()
	var nitro_fov := (13.0 if kick else 8.0) if vehicle.boosting else 0.0
	_fov_kick = lerpf(_fov_kick, clampf(vehicle.g_longitudinal, 0.0, 0.5) * 8.0 + nitro_fov, clampf(delta * (7.0 if kick else 3.0), 0.0, 1.0))
	chase_cam.fov = chase_fov + spd * 8.0 + fast * 6.0 + _fov_kick
	# --- Cockpit
	_shake_t += delta
	var load_var := 0.0
	for w in vehicle.wheels:
		load_var += absf(w.compression - w.prev_compression)
	# Daniel 2026-12-10 "car shakes too much": the weight in the cockpit comes from the sprung head
	# (feel review D1 / pillar 1), not from jitter. Suspension shake capped at 1.2 cm (was unbounded,
	# 2-3 cm over kerbs and cobbles), speed wobble and road buzz cut to a third, and the buzz no
	# longer runs at 97-113 rad/s, which aliased into random frame-to-frame jitter at 60 fps.
	var susp := Vector3(sin(_shake_t * 37.0), sin(_shake_t * 53.0), 0) * load_var * 60.0 * shake_strength
	var shake := susp.limit_length(0.012)
	shake += Vector3(sin(_shake_t * 23.0), cos(_shake_t * 19.0), 0) * spd * 0.0015
	# Road buzz at speed (small) and crash trauma.
	shake += Vector3(sin(_shake_t * 41.0), sin(_shake_t * 47.0), 0) * spd * spd * 0.002
	shake += Feel.shake_offset() * 0.35
	_head_step(delta, vt)
	var eye := vt * (cockpit_eye + shake + _head_off)
	var cb := vt.basis
	if look_back:
		cb = cb * Basis(Vector3.UP, PI)
	# Horizon tilt: counter a fraction of the body roll so the world leans less than the car;
	# the head adds its own lean (tilts with the sideways lurch) and the roll of a knock.
	var roll := asin(clampf(vt.basis.x.y, -1.0, 1.0))
	cb = cb * Basis(Vector3.BACK, roll * 0.35 + Feel.shake_roll() - _head_off.x * 0.6 + _head_roll)
	cockpit_cam.fov = cockpit_fov + spd * 6.0 + _fov_kick * 0.6
	if not look_back:
		var yaw_h := lerpf(head_yaw, _att_yaw, _att_w) + _corner_yaw * (1.0 - absf(_glance) / GLANCE_YAW)
		if absf(_glance) > 0.01:
			yaw_h = lerpf(yaw_h, _glance, absf(_glance) / GLANCE_YAW)
		cb = cb * Basis(Vector3.UP, yaw_h) * Basis(Vector3.RIGHT, head_pitch + _head_off.z * 0.7)
	cockpit_cam.global_transform = Transform3D(cb.orthonormalized(), eye)
	# --- Mirror: from just above the roof, looking back and a touch down.
	var mb := vt.basis * Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, deg_to_rad(-3.0))
	mirror_cam.global_transform = Transform3D(mb.orthonormalized(), vt * Vector3(0.0, 1.05, 0.5))


	# --- Door mirrors: back along each flank, angled a little outward.
	for side in ["left", "right"]:
		var sg := -1.0 if side == "left" else 1.0
		var sb := vt.basis * Basis(Vector3.UP, PI + sg * 0.22) * Basis(Vector3.RIGHT, deg_to_rad(-4.0))
		side_cams[side].global_transform = Transform3D(sb.orthonormalized(), vt * Vector3(sg * 1.07, _side_y, -0.78))


func _mirror_view(n: String, size: Vector2i, fov: float, near: float, mask: int) -> Camera3D:
	var vp := SubViewport.new()
	vp.name = n
	vp.size = size
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED      # _stagger_mirrors() drives it
	vp.positional_shadow_atlas_size = 0                              # no lamp shadows in a mirror
	vp.audio_listener_enable_3d = false
	add_child(vp)
	var cam := Camera3D.new()
	cam.fov = fov
	cam.near = near
	cam.far = MIRROR_FAR
	cam.cull_mask = mask & ~SUN_LAYER
	vp.add_child(cam)
	cam.current = true
	return cam


func side_texture(side: String) -> Texture2D:
	return side_vps[side].get_texture() if mirror_on else null


func mirror_texture() -> Texture2D:
	return mirror_vp.get_texture() if mirror_on else null
