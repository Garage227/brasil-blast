extends Node
## The cold open's last shot: Chico hits the Major's block at the tunnel mouth (Daniel 2026-12-09:
## "end of first level should have a spectacular crash, a crash scene to transition to the next
## cutscene").
##
## Canon it rests on:
## - Story (roteiro 01_abertura, abertura_oficina): "Na boca do túnel, uma viatura sem placa fechou
##   a pista. Ninguém viu o Chico sair do carro." Chico lives and is taken, so the Opala crumples,
##   rolls and burns under the bonnet but the tank never goes and Chico is never thrown.
##   The radio's last word (prologo_chico_r_lose) plays over black: "O motorista vai com a gente."
## - Film reference guide / cutscene review: the tunnel is the wound (Akira); "só motor, sem
##   trilha": the score cuts at the impact and the scene plays on the engine and the fire; hard
##   cut to black, then Madureira in daylight (the next cutscene opens on the same tunnel mouth).
## - Cars never shatter (Daniel 2026-12-07): the crash crumples the nose (CarDeform), tears whole
##   panels off, and throws whole factory parts (Mayhem). Pulp 70s car-chase cinema: the car
##   rides up over the black sedan, barrel-rolls into the tunnel mouth on its roof in a fan of
##   sparks, and the Major's men walk in out of the headlights.
##
## Shots: cockpit (the wall of black cars in the lights) -> the wall, low behind the block, long
## lens, slow -> impact, side tracking, deep slow-mo ramping to speed -> the tumble -> ground
## level on the wreck, the men walking in -> black, the radio line -> the career's first scene.
## Runs in real time (Engine.time_scale is ours while it plays). Preloaded by RunController.

const _MAYHEM := preload("res://combat/mayhem.gd")
const _GPU := preload("res://art/people/people_gpu.gd")

enum { APPROACH, WALL, TUMBLE, AFTER, BLACK, DONE }

const APPROACH_KMH := 125.0
const WALL_AT := 1.15            ## real s of cockpit before the cut to the wall
const AFTER_HOLD := 4.8          ## real s on the wreck before black
const BLACK_HOLD := 3.6          ## real s of black with the radio line

static var _men_mesh: ArrayMesh = null

var run: Node                    ## RunController
var player: BBVehicle
var cam: Camera3D
var block: Array[BBVehicle] = []
var struck: BBVehicle = null
var phase := APPROACH
var real_t := 0.0
var _phase_t := 0.0
var _impact_pos := Vector3.ZERO
var _fwd := Vector3.FORWARD
var _side := Vector3.RIGHT
var _bs := 0.0
var _rng := RandomNumberGenerator.new()
var _men: Array[Dictionary] = []
var _landed := 0
var _was_falling := false
var _still := 0.0
var _spark_t := 0.0
var _overlay: ColorRect
var _caption: Label
var _layer: CanvasLayer
var _cam_pos := Vector3.ZERO
var _roof_done := false

## For tests.
var impacted := false
var rolled := false
var max_air := 0.0


## The block's three men (shotgun, plain clothes): built while the job loads.
static func warm() -> void:
	if _men_mesh == null:
		var sp: Dictionary = PeopleCast.by_name("Homem do Major (gunner)").duplicate()
		if sp.is_empty():
			sp = PeopleCast.by_name("Homem do Major (driver)").duplicate()
		sp.erase("prop")
		sp["name"] = "bloqueio_major"
		_men_mesh = _GPU.mesh(sp, "stand", true, _GPU.CROWD)


func _ready() -> void:
	_rng.randomize()
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = run.player
	cam = run.cams.cine_cam
	_bs = run.goal - 30.0
	for e in run.enemies:
		if is_instance_valid(e) and run.roles.get(e, "") == "block":
			block.append(e)
	_fwd = run.district.forward_at(_bs)
	_fwd.y = 0.0
	_fwd = _fwd.normalized()
	_side = _fwd.cross(Vector3.UP).normalized()
	# The game takes the wheel: no more input, no guns, nobody shoots (Feel.holding).
	if run.driver is PlayerDriver:
		(run.driver as PlayerDriver).suspended = true
	elif run.driver:
		run.driver.process_mode = Node.PROCESS_MODE_DISABLED
	if run.gunner:
		run.gunner.enabled = false
	player.shielded = true
	player.chassis_floor = 8.0
	player.set_meta("no_tank", true)
	for e in run.enemies:
		if is_instance_valid(e) and not e in block and run.ai.has(e):
			# The chasers lift off behind: this is between Chico and the wall.
			(run.ai[e] as AIDriver).hold = true
	if run.hud:
		run.hud.visible = false
	warm()
	_place_men()
	_layer = CanvasLayer.new()
	_layer.layer = 90
	add_child(_layer)
	_overlay = ColorRect.new()
	_overlay.color = Color(0, 0, 0, 0)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_overlay)
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_left = 0.0
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if top else 0.885
		bar.anchor_bottom = 0.115 if top else 1.0
		bar.name = "Bar"
		bar.modulate.a = 0.0
		_layer.add_child(bar)
		bar.create_tween().tween_property(bar, "modulate:a", 1.0, 0.6)
	_caption = Label.new()
	_caption.set_anchors_preset(Control.PRESET_FULL_RECT)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_font_size_override("font_size", 30)
	_caption.add_theme_color_override("font_color", Color(0.93, 0.88, 0.78))
	var f: Font = load("res://art/fonts/CourierPrime-Regular.ttf") if ResourceLoader.exists("res://art/fonts/CourierPrime-Regular.ttf") else null
	if f:
		_caption.add_theme_font_override("font", f)
	_caption.modulate.a = 0.0
	_layer.add_child(_caption)


func _place_men() -> void:
	if _men_mesh == null:
		return
	# Three of them in front of the block cars, shotguns on Chico's lights; one in the middle of
	# the road where the Opala is going to land.
	var spots := [[-6.4, 2.8], [0.6, 3.6], [4.6, 2.5]]
	for sp in spots:
		var mi := _GPU.single(_men_mesh, _GPU.clip_data(_men_mesh, "idle", _rng.randf() * 3.0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var pos: Vector3 = run.district.point_at(_bs - float(sp[1]), float(sp[0]))
		run.add_child(mi)
		mi.global_transform = Transform3D(Basis(Vector3.UP, atan2(_fwd.x, _fwd.z)), pos)     # facing the oncoming car
		_men.append({"mi": mi, "pos": pos, "st": "stand", "t": 0.0, "dir": Vector3.ZERO, "lat": float(sp[0])})


func _real(delta: float) -> float:
	return delta / maxf(Engine.time_scale, 0.01)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var rd := _real(delta)
	player.flip_timer = 0.0                # no auto-righting: it stays on its roof
	if phase in [APPROACH, WALL]:
		_drive(delta)
	elif phase == TUMBLE:
		_tumble(rd)


func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var rd := _real(delta)
	real_t += rd
	_phase_t += rd
	_step_men(rd)
	match phase:
		APPROACH:
			if _phase_t >= WALL_AT:
				_go(WALL)
				Engine.time_scale = 0.55
				AudioServer.playback_speed_scale = 0.85
			_check_impact()
		WALL:
			_shot_wall()
			_check_impact()
		TUMBLE:
			_shot_track(rd)
			# Deep slow-mo on the hit, ramping to full speed (a little fast at the end, like the crash cam).
			var k := clampf(_phase_t / 2.6, 0.0, 1.0)
			Engine.time_scale = lerpf(0.2, 1.0, k * k)
			AudioServer.playback_speed_scale = clampf(0.45 + Engine.time_scale * 0.55, 0.5, 1.0)
		AFTER:
			_shot_after(rd)
			if _phase_t > AFTER_HOLD:
				_go(BLACK)
				_cut_to_black()
		BLACK:
			if _phase_t > BLACK_HOLD:
				_go(DONE)
				_finish()


func _go(p: int) -> void:
	phase = p
	_phase_t = 0.0


# ---------------------------------------------------------------- approach and the wall

func _drive(delta: float) -> void:
	# Straight at the middle of the block, flat out.
	var aim: Vector3 = run.district.point_at(_bs, 0.0)
	var local := player.global_transform.affine_inverse() * aim
	var ang := atan2(local.x, -local.z)
	player.steer_input = clampf(ang * 2.2, -1.0, 1.0)
	player.throttle_input = 1.0
	player.brake_input = 0.0
	player.handbrake_input = false
	var hv := player.linear_velocity
	hv.y = 0.0
	var want := APPROACH_KMH / 3.6
	if hv.length() < want:
		player.linear_velocity += -player.global_transform.basis.z * minf(want - hv.length(), 14.0 * delta)


func _check_impact() -> void:
	var best: BBVehicle = null
	var bd := INF
	for e in block:
		if not is_instance_valid(e):
			continue
		var d := e.global_position.distance_to(player.global_position)
		if d < bd:
			bd = d
			best = e
	var ps: float = run.district.offset_of(player.global_position)
	if best != null and (bd < 3.7 or ps > _bs - 1.5):
		_impact(best)


func _impact(hit: BBVehicle) -> void:
	impacted = true
	struck = hit
	_go(TUMBLE)
	var p := player.global_position
	var nose := player.global_transform * Vector3(0, 0, -player.tuning.size.z * 0.5)
	_impact_pos = nose
	var fwd := -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	# The score cuts on the hit: engine, metal and fire from here (film guide: the tunnel is the wound).
	Sfx.music("", -40.0)
	CarRadio.suspend()
	Sfx.at("crash_heavy", nose, 6.0, 0.05)
	Sfx.at("crash_heavy", nose, 2.0, 0.05, 0.0, 0.7)
	Sfx.at("crumple", nose, 4.0, 0.05)
	Sfx.at("impact", nose, 6.0, 0.05)
	Feel.add_trauma(1.0)
	Feel.rumble(1.0, 1.0, 0.8)
	for k in 4:
		Effects.sparks(run, nose + _side * _rng.randf_range(-1.0, 1.0) + Vector3.UP * 0.3, true)
	# The Opala rides up over the black sedan's flank and barrel-rolls: launch it, spin it.
	player.add_collision_exception_with(hit)
	get_tree().create_timer(0.45, true, true, true).timeout.connect(func() -> void:
		if is_instance_valid(player) and is_instance_valid(hit):
			player.remove_collision_exception_with(hit))
	# Forward kept short of the run-up so it comes down at the tunnel mouth, not deep in the dark.
	player.linear_velocity = fwd * 15.0 + Vector3.UP * 8.8 + _side * _rng.randf_range(-1.2, 1.2)
	var roll := 1.0 if _rng.randf() < 0.5 else -1.0
	player.angular_velocity = fwd * (5.6 * roll) + _side * 1.1 + Vector3.UP * _rng.randf_range(-0.6, 0.6)
	if player.deform:
		player.deform.crash(nose, fwd, true)
	_MAYHEM.burst(player, nose, fwd, 2.0)
	# The struck sedan is shoved down the road, spinning, its flank stove in.
	var hp := hit.global_position - fwd * 0.9
	hit.apply_central_impulse(fwd * hit.mass * 9.5 + Vector3.UP * hit.mass * 2.2)
	hit.angular_velocity = Vector3.UP * (4.5 * roll) + fwd * 1.5
	if hit.deform:
		hit.deform.crash(hp, fwd, true)
	_MAYHEM.burst(hit, hp, fwd, 2.0)
	_MAYHEM.throw_driver(hit, fwd * 9.0 + Vector3.UP * 6.0)
	for e in block:
		if is_instance_valid(e) and e != hit and e.global_position.distance_to(p) < 9.0:
			e.apply_central_impulse((e.global_position - p).normalized() * e.mass * 3.0)
			_MAYHEM.burst(e, e.global_position - fwd, fwd, 0.8)
	_MAYHEM.dust(nose, 1.8)
	# The men: the one in the middle is hit, the others throw themselves flat.
	for m in _men:
		var mp: Vector3 = m.pos
		var off := mp - p
		off.y = 0.0
		var lat := off.dot(_side)
		if absf(lat) < 2.4:
			(m.mi as Node3D).visible = false
			m.st = "gone"
			_MAYHEM.throw_person(_men_mesh, mp + Vector3.UP * 0.9, fwd * 16.0 + _side * signf(lat + 0.01) * 3.0 + Vector3.UP * 7.0, true)
		else:
			m.st = "dive"
			m.t = 0.0
			m.dir = _side * signf(lat)
			_GPU.set_clip(m.mi, _GPU.clip_data(_men_mesh, "dive", -0.05))
			(m.mi as Node3D).global_transform = Transform3D(Basis(Vector3.UP, atan2(-float(m.dir.x), -float(m.dir.z))), mp)
	_cam_pos = nose + _side * 9.0 * (1.0 if _clear(nose, _side * 9.0) else -1.0) + Vector3.UP * 1.8 - fwd * 4.0
	cam.current = true
	cam.global_position = _cam_pos
	cam.look_at(player.global_position, Vector3.UP)
	cam.fov = 52.0


func _clear(from: Vector3, off: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.8, from + off + Vector3.UP * 0.8, 1)
	return cam.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# ---------------------------------------------------------------- the tumble

func _tumble(rd: float) -> void:
	player.throttle_input = 0.0
	player.steer_input = 0.0
	player.brake_input = 1.0
	player.handbrake_input = true
	var up := player.global_transform.basis.y
	if up.y < -0.3:
		rolled = true
	var vy := player.linear_velocity.y
	var pos := player.global_position
	var ground: float = run.district.point_at(run.district.offset_of(pos), 0.0).y
	max_air = maxf(max_air, pos.y - ground)
	# Landings: a crunch, a dust burst, more pieces off it; on its roof the roof folds in.
	if vy < -3.5:
		_was_falling = true
	elif _was_falling and vy > -1.0:
		_was_falling = false
		_landed += 1
		Sfx.at("crash_heavy", pos, 3.0 - _landed, 0.1)
		Sfx.at("crumple", pos, 0.0, 0.1)
		Feel.add_trauma(0.6)
		_MAYHEM.dust(pos + Vector3.DOWN * 0.5, 1.5)
		if _landed <= 2:
			_MAYHEM.burst(player, pos + up * 0.6, player.linear_velocity, 1.2)
		if up.y < -0.3 and not _roof_done and player.deform:
			_roof_done = true
			player.deform.roof_sag()
	# In the air it rolls onto its roof (a stunt driver's half-barrel): steer the roll so it comes
	# down upside down, then the roof slides it into the mouth.
	if _landed == 0 and _phase_t > 0.1:
		var axis := up.cross(Vector3.DOWN)
		var ang := acos(clampf(up.dot(Vector3.DOWN), -1.0, 1.0))
		if axis.length() < 0.05:
			axis = _fwd
		var w_roll := axis.normalized() * minf(ang * 3.2, 6.5)
		var w0 := player.angular_velocity
		var keep := Vector3.UP * w0.dot(Vector3.UP) * 0.5
		player.angular_velocity = w0.lerp(w_roll + keep, minf(6.0 * get_physics_process_delta_time(), 0.3))
	# It goes on down the road into the tunnel mouth, not off across the verge.
	var lat_v := player.linear_velocity.dot(_side)
	player.linear_velocity -= _side * lat_v * minf(3.0 * get_physics_process_delta_time(), 0.5)
	# Once it has come down on its roof it stays there: the flat roof slides, it doesn't roll on.
	if _landed >= 1 and up.y < -0.2:
		var w := player.angular_velocity
		var yaw := Vector3.UP * w.dot(Vector3.UP)
		player.angular_velocity = yaw * 0.97 + (w - yaw) * 0.6
		player.linear_velocity *= 1.0 - minf(0.9 * get_physics_process_delta_time(), 0.2)
	# Sliding on its roof or side: a fan of sparks off the steel and a long scrape.
	var hv := player.linear_velocity
	hv.y = 0.0
	_spark_t -= rd
	if up.y < 0.35 and hv.length() > 3.0 and pos.y - ground < 1.6 and _spark_t <= 0.0:
		_spark_t = 0.04
		var contact := pos - up * 0.7
		Effects.sparks(run, contact - hv.normalized() * 0.8, true)
		Sfx.at("scrape", contact, 0.0, 0.1, 0.2)
	if hv.length() < 1.2 and player.angular_velocity.length() < 1.0:
		_still += rd
	else:
		_still = 0.0
	if (_still > 0.5 and _phase_t > 1.6) or _phase_t > 6.5:
		_settle()


func _settle() -> void:
	_go(AFTER)
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0
	# Fire under the bonnet, smoke out of the shell. The tank holds (Chico is still in there).
	var bonnet := Vector3(0, -player.tuning.com_height + 0.85, -player.tuning.size.z * 0.38)
	var fire := Effects.engine_fire()
	fire.position = bonnet
	player.add_child(fire)
	player.add_child(Effects.smoke_column())
	var pos := player.global_position
	# Low on the road on the open side, looking into the tunnel mouth: the wreck in the mouth,
	# the men walk in past the lens out of the block's headlights. Upwind of the smoke column
	# (it drifts +x), so it never fills the lens.
	var back := -_fwd
	_pick_after_cam()
	# Light the wreck: the fire's glow plus a cold spill from the block's headlights behind the lens.
	var spill := SpotLight3D.new()
	spill.light_color = Color(0.80, 0.84, 1.0)
	spill.light_energy = 1.1
	spill.spot_range = 30.0
	spill.spot_angle = 24.0
	player.get_parent().add_child(spill)
	spill.global_position = pos + back * 14.0 + Vector3.UP * 1.0
	spill.look_at(pos, Vector3.UP)
	cam.global_position = _cam_pos
	cam.look_at(pos + Vector3.UP * 0.3, Vector3.UP)
	cam.fov = 42.0
	# The two left standing get up and walk in out of the lights.
	for m in _men:
		if m.st == "gone":
			continue
		m.st = "walk"
		m.t = 0.0
		var mp := (m.mi as Node3D).global_position
		var to := pos + (mp - pos).normalized() * 2.6
		m.pos = mp
		m.to = Vector3(to.x, mp.y, to.z)
		_GPU.set_clip(m.mi, _GPU.clip_data(_men_mesh, "walk", 0.0, 0.85))
		var d: Vector3 = m.to - mp
		(m.mi as Node3D).global_transform = Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), mp)


# ---------------------------------------------------------------- camera

func _shot_wall() -> void:
	# Low behind the block, between two of the black cars, long lens down the road at the lights.
	# Behind the block, just over the black cars' roofs: their roofs and light bars along the bottom
	# of the frame, Chico's lights coming down the empty road at the lens.
	var base: Vector3 = run.district.point_at(_bs + 6.0, 0.9)
	var pos := base + Vector3.UP * 1.6
	if not cam.current:
		cam.current = true
	cam.global_position = pos
	var tgt := player.global_position + Vector3.UP * 0.6
	if tgt.distance_to(pos) > 1.0:
		cam.look_at(tgt, Vector3.UP)
	cam.fov = 30.0


func _shot_track(rd: float) -> void:
	var p := player.global_position
	# Ride alongside, lagging, so the roll and the slide stay in frame.
	var want := p + (_cam_pos - _impact_pos).normalized() * 10.0 + Vector3.UP * 1.6
	want.y = maxf(want.y, p.y + 1.2)
	cam.global_position = cam.global_position.lerp(want, clampf(rd * 2.2, 0.0, 1.0)) + Feel.shake_offset()
	if p.distance_to(cam.global_position) > 0.8:
		cam.look_at(p + Vector3.UP * 0.3, Vector3.UP)
	cam.fov = lerpf(52.0, 46.0, clampf(_phase_t / 3.0, 0.0, 1.0))


## A spot that sees the wreck: low behind it on the open side first, then higher or to the sides.
## Re-checked while the scene settles (a sliding sedan can park itself in the lens).
func _pick_after_cam() -> void:
	var pos := player.global_position
	# From inside the tunnel looking back out: the burning nose toward the lens, the block's
	# headlights and the lit road behind it, the men walking in as silhouettes. Then from outside.
	var back := -_fwd
	var opts: Array = []
	for h in [0.55, 1.6]:
		for o in [_fwd.rotated(Vector3.UP, 0.38) * 7.5, _fwd.rotated(Vector3.UP, -0.38) * 7.5, _fwd * 8.0,
				back.rotated(Vector3.UP, 0.42) * 8.0, back.rotated(Vector3.UP, -0.42) * 8.0, back * 8.5]:
			opts.append((o as Vector3) + Vector3.UP * h)
	var space := cam.get_world_3d().direct_space_state
	_cam_pos = pos + Vector3(opts[0])
	for o in opts:
		var at: Vector3 = pos + o
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.4, at, 1)
		q.exclude = [player.get_rid()]
		if space.intersect_ray(q).is_empty():
			_cam_pos = at
			break
	cam.global_position = _cam_pos
	cam.look_at(pos + Vector3.UP * 0.3, Vector3.UP)


var _recheck := 0.0

func _shot_after(rd: float) -> void:
	_recheck -= rd
	if _recheck <= 0.0 and _phase_t < 2.5:
		_recheck = 0.3
		var space := cam.get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, player.global_position + Vector3.UP * 0.4, 1)
		q.exclude = [player.get_rid()]
		if not space.intersect_ray(q).is_empty():
			_pick_after_cam()
	var p := player.global_position
	# A slow push in on the wreck.
	var to := p + Vector3.UP * 0.3
	var pos := cam.global_position
	var d := to - pos
	d.y = 0.0
	if d.length() > 5.0:
		pos += d.normalized() * 0.3 * rd
	cam.global_position = pos
	cam.look_at(to, Vector3.UP)


# ---------------------------------------------------------------- the men

func _step_men(rd: float) -> void:
	for m in _men:
		m.t = float(m.t) + rd * Engine.time_scale
		match str(m.st):
			"dive":
				var k := clampf(float(m.t) / 0.55, 0.0, 1.0)
				var e := 1.0 - pow(1.0 - k, 2.0)
				var base: Vector3 = m.pos
				var pos: Vector3 = base + (m.dir as Vector3) * 2.8 * e + Vector3.UP * sin(k * PI) * 0.4
				var mi: Node3D = m.mi
				mi.global_position = pos
			"walk":
				var mi2: Node3D = m.mi
				var to: Vector3 = m.to
				var dd := to - mi2.global_position
				dd.y = 0.0
				if dd.length() > 0.15:
					mi2.global_position += dd.normalized() * minf(dd.length(), 1.15 * rd)
				else:
					m.st = "stand"
					_GPU.set_clip(m.mi, _GPU.clip_data(_men_mesh, "idle", 0.0))


# ---------------------------------------------------------------- black and out

func _cut_to_black() -> void:
	_overlay.color = Color(0, 0, 0, 1)
	var lines: Array = Story.radio_lines(str(run.def.id), "lose")
	var text := "Rádio PX: Fastback contido. O carro vai pro ferro-velho. O motorista vai com a gente."
	if not lines.is_empty():
		var l: Dictionary = lines[lines.size() - 1]
		text = "%s: %s" % [str(l.get("who", "Rádio PX")), str(l.get("text", ""))]
	_caption.text = text
	var tw := _caption.create_tween()
	tw.tween_interval(0.6)
	tw.tween_property(_caption, "modulate:a", 1.0, 0.5)
	Sfx.ui("radio_squelch", -8.0)


func _finish() -> void:
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0
	if run.has_method("prologue_crash_done"):
		run.prologue_crash_done()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0
	for m in _men:
		if is_instance_valid(m.mi):
			(m.mi as Node).queue_free()
