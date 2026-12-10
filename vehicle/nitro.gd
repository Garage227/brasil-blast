class_name Nitro
extends Node3D
## Nitro v2 (2026-12-10, Daniel: "kind of useless, really short burst, particles not on the pipes").
## One bottle per car that has one (the player's; pega rivals), a child of the BBVehicle.
##
##   Earn   takedowns and raspões only (feel review P3); the run's CombatDirector pays them in.
##   Light  needs MIN_LIGHT in the bottle. A light after a rest is a TRANCO: KICK_S of extra shove
##          (tuning.nitro_kick x the thrust), a bang out of the pipes, the camera punches in.
##   Burn   tuning.nitro_thrust m/s² along the nose, holding on far past the engine's own top end,
##          so it overtakes, escapes and catches up. A full bottle lasts tuning.nitro_capacity_s.
##   Ram    a burning car hits harder and takes less on its nose (BBVehicle._collision_damage).
##   Heat   a long burn boils it: tuning.nitro_heat_s of burn without a break and the bottle
##          FERVE, the flame dies for BOIL_S and the pipes steam. Short releases cool it, so the
##          skill is pulsing it, not holding the button down.
##
## Parts hook: every number above that a part could change lives on VehicleTuning (nitro_*), so a
## PartDef's mods ({"nitro_thrust": 1.15, "nitro_heat_s_add": 1.0}) apply through Game._apply_mods.
##
## FX: a flame cone, embers and a glow out of every tailpipe tip the car's art registered
## (CarParts.exhaust_tip -> model meta "exhaust_tips"), with a burn loop and kick/cut/boil sounds.

signal lit(kick: bool)
signal stopped(reason: String)       ## "released", "empty", "boiled", "brake", "wreck"
signal dry                           ## asked for it with too little in the bottle

enum { OFF, KICK, BURN, BOILED }

const MIN_LIGHT := 0.10              ## the bottle won't light below this ("só a pinga")
const LIGHT_COST := 0.03             ## every light spends this on top of the burn (no free taps)
const KICK_S := 0.5                  ## the tranco
const RELIGHT_S := 0.7               ## off this long before the next light kicks again
const COOL_S := 3.0                  ## full heat back to cold while off
const BOIL_S := 2.5                  ## locked out after boiling
const RAM_DEALT := 1.5               ## a burning car's ram damage on what it hits (x1.8 in the tranco)
const RAM_TAKEN := 0.7               ## and on its own nose

var vehicle: BBVehicle
var amount := 0.0                    ## 0..1 of the bottle
var heat := 0.0                      ## 0..1; reaching 1 boils it
var want := false                    ## the driver asks for it (set every physics frame)
var state := OFF
var own := false                     ## the player's car: its sounds go on the PlayerCar bus
var _t := 0.0
var _since_off := 9.0
var _need_release := false           ## after a boil or an empty bottle, let go before it lights again
var _was_want := false

var tips := PackedVector3Array()     ## vehicle space
var _flames: Array[MeshInstance3D] = []
var _cores: Array[MeshInstance3D] = []
var _glows: Array[MeshInstance3D] = []    ## a camera-facing disc at the pipe: reads end-on from the chase cam
var _embers: Array[CPUParticles3D] = []
var _steam: Array[CPUParticles3D] = []
var _light: OmniLight3D
var _loop: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()


func burning() -> bool:
	return state == KICK or state == BURN


func kicking() -> bool:
	return state == KICK


func boiled() -> bool:
	return state == BOILED


func capacity_s() -> float:
	return maxf(1.0, vehicle.tuning.nitro_capacity_s) if vehicle and vehicle.tuning else 6.0


func add(frac: float) -> void:
	amount = clampf(amount + frac * (vehicle.tuning.nitro_fill if vehicle and vehicle.tuning else 1.0), 0.0, 1.0)


## m/s² of shove along the nose at this speed (0 when not burning).
func accel(kmh: float) -> float:
	if not burning() or vehicle == null:
		return 0.0
	var t := vehicle.tuning
	var a := t.nitro_thrust * clampf(1.0 - kmh / 300.0, 0.2, 1.0)
	if state == KICK:
		a *= t.nitro_kick * (1.0 - 0.5 * _t / KICK_S)
	return a


## Ram multiplier on damage this car deals while burning.
func ram_dealt() -> float:
	return RAM_DEALT * (1.2 if state == KICK else 1.0) if burning() else 1.0


func _ready() -> void:
	_rng.randomize()
	name = "Nitro"
	_find_tips()
	_build_fx()


func _find_tips() -> void:
	tips = tips_of(vehicle)


## The open ends of a car's tailpipes in vehicle space (CarAudio's backfire pops use them too).
static func tips_of(v: BBVehicle) -> PackedVector3Array:
	var out := PackedVector3Array()
	var model := v.get_node_or_null("Model") as MeshInstance3D
	if model:
		var mt: PackedVector3Array = model.get_meta("exhaust_tips", PackedVector3Array())
		for p in mt:
			out.append(model.transform * p)
		if out.is_empty() and model.mesh:
			# No pipes modelled (beetles, some saloons): one under the right rear, where the
			# underbody's own tailpipe runs out.
			var bb := model.mesh.get_aabb()
			out.append(model.transform * Vector3(0.38, 0.25, bb.end.z + 0.02))
	if out.is_empty():
		var t := v.tuning
		out.append(Vector3(0.4, -t.com_height + 0.27, t.size.z * 0.5 + 0.05))
	return out


# ---------------------------------------------------------------- state

func _physics_process(delta: float) -> void:
	if vehicle == null or not is_instance_valid(vehicle):
		return
	_since_off += delta
	var t := vehicle.tuning
	var pressed := want and not _was_want
	_was_want = want
	if not want:
		_need_release = false
	match state:
		BOILED:
			_t += delta
			heat = maxf(0.0, heat - delta / COOL_S)
			if _t >= BOIL_S:
				state = OFF
				_since_off = 0.0
		KICK, BURN:
			if vehicle.is_wrecked:
				_stop("wreck")
			elif not want:
				_stop("released")
			elif amount <= 0.0:
				_need_release = true
				_stop("empty")
			else:
				_t += delta
				if state == KICK and _t >= KICK_S:
					state = BURN
				amount = maxf(0.0, amount - delta / capacity_s())
				heat += delta / maxf(0.5, t.nitro_heat_s)
				if heat >= 1.0:
					_boil()
		OFF:
			heat = maxf(0.0, heat - delta / COOL_S)
			if want and not _need_release and not vehicle.is_wrecked:
				if amount >= MIN_LIGHT:
					_light_up()
				elif pressed:
					_need_release = true
					dry.emit()
					Sfx.car_at("nitro_cut", vehicle.global_transform * tips[0], -8.0, 0.1, 0.0, 1.3, own)
	vehicle.boosting = burning()


func _light_up() -> void:
	var kick := _since_off >= RELIGHT_S
	state = KICK if kick else BURN
	_t = 0.0
	amount = maxf(0.0, amount - LIGHT_COST)
	var at := vehicle.global_transform * tips[0]
	if kick:
		Sfx.car_at("nitro_kick", at, 0.0 if own else -3.0, 0.08, 0.0, 1.0, own)
		Sfx.car_at("backfire", at, -2.0, 0.15, 0.0, 1.0, own)
		for p in tips:
			Effects.muzzle_flash(vehicle, p + Vector3(0, 0, 0.12))
	lit.emit(kick)


func _stop(reason: String) -> void:
	state = OFF
	_since_off = 0.0
	if reason != "wreck":
		Sfx.car_at("nitro_cut", vehicle.global_transform * tips[0], -4.0 if own else -7.0, 0.12, 0.0, 1.0, own)
	stopped.emit(reason)


func _boil() -> void:
	heat = 1.0
	state = BOILED
	_t = 0.0
	_need_release = true
	Sfx.car_at("nitro_boil", vehicle.global_transform * tips[0], -1.0 if own else -4.0, 0.06, 0.0, 1.0, own)
	for s in _steam:
		s.restart()
		s.emitting = true
	stopped.emit("boiled")


# ---------------------------------------------------------------- FX

static var _mesh_flame: CylinderMesh
static var _mesh_core: CylinderMesh
static var _mesh_ember: BoxMesh
static var _mesh_puff: SphereMesh
static var _mesh_glow: QuadMesh
static var _mat_glow: StandardMaterial3D
static var _mat := {}


static func _add_mat(col: Color) -> StandardMaterial3D:
	var key := col.to_html()
	if not _mat.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = col
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = false
		_mat[key] = m
	return _mat[key]


func _build_fx() -> void:
	if _mesh_flame == null:
		# Cones along +y, tip at the top; rotated to point out of the pipe (+z, the car's rear).
		_mesh_flame = CylinderMesh.new()
		_mesh_flame.top_radius = 0.0
		_mesh_flame.bottom_radius = 0.10
		_mesh_flame.height = 1.0
		_mesh_flame.radial_segments = 6
		_mesh_flame.rings = 1
		_mesh_flame.cap_top = false
		_mesh_core = _mesh_flame.duplicate() as CylinderMesh
		_mesh_core.bottom_radius = 0.058
		_mesh_ember = BoxMesh.new()
		_mesh_ember.size = Vector3.ONE * 0.035
		_mesh_glow = QuadMesh.new()
		_mesh_glow.size = Vector2(0.5, 0.5)
		_mat_glow = _add_mat(Color(1.0, 0.55, 0.2, 0.55)).duplicate() as StandardMaterial3D
		_mat_glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		var gt := GradientTexture2D.new()
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(0.5, 0.0)
		gt.width = 32
		gt.height = 32
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		gt.gradient = gr
		_mat_glow.albedo_texture = gt
		_mesh_puff = SphereMesh.new()
		_mesh_puff.radius = 0.12
		_mesh_puff.height = 0.24
		_mesh_puff.radial_segments = 6
		_mesh_puff.rings = 3
	for p in tips:
		var pivot := Node3D.new()
		pivot.position = p
		add_child(pivot)
		for core in [false, true]:
			var mi := MeshInstance3D.new()
			mi.mesh = _mesh_core if core else _mesh_flame
			mi.material_override = _add_mat(Color(0.55, 0.75, 1.0, 0.95) if core else Color(1.0, 0.45, 0.12, 0.8))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.rotation = Vector3(PI * 0.5, 0, 0)       # +y -> +z
			mi.visible = false
			pivot.add_child(mi)
			(_cores if core else _flames).append(mi)
		var gl := MeshInstance3D.new()
		gl.mesh = _mesh_glow
		gl.material_override = _mat_glow
		gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gl.position = Vector3(0, 0, 0.1)
		gl.visible = false
		pivot.add_child(gl)
		_glows.append(gl)
		var em := CPUParticles3D.new()
		em.emitting = false
		em.amount = 10
		em.lifetime = 0.28
		em.local_coords = false
		em.direction = Vector3(0, 0.15, 1)
		em.spread = 14.0
		em.initial_velocity_min = 4.0
		em.initial_velocity_max = 8.0
		em.gravity = Vector3(0, -2.0, 0)
		em.mesh = _mesh_ember
		em.material_override = Effects.glow(Color(1.0, 0.7, 0.3))
		em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		em.position = Vector3(0, 0, 0.08)
		pivot.add_child(em)
		_embers.append(em)
		var st := CPUParticles3D.new()
		st.emitting = false
		st.one_shot = true
		st.amount = 14
		st.lifetime = 1.2
		st.explosiveness = 0.0
		st.local_coords = false
		st.direction = Vector3(0, 1, 0.6)
		st.spread = 25.0
		st.initial_velocity_min = 0.8
		st.initial_velocity_max = 1.8
		st.gravity = Vector3(0, 0.6, 0)
		st.scale_amount_min = 0.8
		st.scale_amount_max = 1.5
		st.mesh = _mesh_puff
		st.material_override = Effects.glow(Color(0.75, 0.75, 0.75, 0.25))
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(st)
		_steam.append(st)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.6, 0.35)
	_light.omni_range = 5.0
	_light.light_energy = 0.0
	_light.visible = false
	_light.shadow_enabled = false
	var c := Vector3.ZERO
	for p in tips:
		c += p
	_light.position = c / tips.size() + Vector3(0, 0.25, 0.6)
	add_child(_light)


func _process(delta: float) -> void:
	if vehicle == null:
		return
	var on := burning()
	var k := 0.0
	if on:
		# Kick: a long lance that settles back to a steady blowtorch; heat thins it toward blue.
		k = 1.0 + (1.0 - _t / KICK_S) * 0.9 if state == KICK else 1.0
	for i in _flames.size():
		var f := _flames[i]
		var c := _cores[i]
		f.visible = on
		c.visible = on
		if on:
			var fl := _rng.randf_range(0.8, 1.2)
			var len_o := 0.95 * k * fl * (1.0 - 0.3 * heat)
			var len_c := 0.55 * k * _rng.randf_range(0.85, 1.15)
			var w := _rng.randf_range(0.9, 1.25) * (1.15 if state == KICK else 1.0)
			f.scale = Vector3(w, len_o, w)
			f.position = Vector3(0, 0, len_o * 0.5)
			c.scale = Vector3(w, len_c, w)
			c.position = Vector3(0, 0, len_c * 0.5)
		_embers[i].emitting = on
		_glows[i].visible = on
		if on:
			_glows[i].scale = Vector3.ONE * k * _rng.randf_range(0.8, 1.15)
	if _light:
		_light.visible = on
		if on:
			_light.light_energy = (1.6 * k) * _rng.randf_range(0.75, 1.15)
	# Burn loop: made on first light, faded in and out after.
	if on and _loop == null:
		_loop = Sfx.emitter(self, "nitro_burn", -40.0, "PlayerCar" if own else "")
		_loop.position = tips[0]
	if _loop:
		var target := (0.0 if own else -3.0) + (3.0 if state == KICK else 0.0) if on else -60.0
		_loop.volume_db = move_toward(_loop.volume_db, target, delta * (120.0 if on else 60.0))
		_loop.pitch_scale = 1.0 + 0.15 * heat + (0.1 if state == KICK else 0.0)
		_loop.stream_paused = _loop.volume_db <= -59.0
