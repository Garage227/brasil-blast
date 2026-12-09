extends RefCounted
## Cars sitting on the road and kicking it up (Daniel 2026-12-09: "stronger shadows under cars,
## especially at night; contact shadows where each tyre meets the road; wheel VFX that show
## especially in cinematics").
##
##  - ground_shadow(): one multiply quad under the body (art/car_shadow.gdshader): a soft AO blob
##    and a near-black print under each tyre. It darkens whatever light lands on the road, so it
##    reads under the sun, in a sodium pool and in the pack's headlights alike (none of those
##    lights cast shadows, for speed). One draw call a car; faded out past 110-160 m.
##  - VehicleFX: a BBVehicle's shadow kept flat on the road under it (it fades as the car lifts
##    off a jump), and per-wheel puffs: tyre smoke when the rubber slides or spins on asphalt,
##    dust off dirt and cobbles, spray in the wet. Emitters are made only when a wheel first
##    needs one, and only within FX_RANGE of the camera.
##  - CineWheels: the same puffs for the cutscene chase cars (ui/cine_rig.gd), which are art,
##    not physics: a light road-dust wake at speed and smoke on the hard lane changes.
## Toned down after the 2026-12-09 playtest ("tyre VFX too strong"): fainter, smaller, later.
## Puffs are soft round billboards (Effects.puff), never shards: cars never shard (canon).
## Loaded by path (no class_name): const CarFX := preload("res://art/car_fx.gd").

const SHADER := preload("res://art/car_shadow.gdshader")
const FX_RANGE := 70.0            ## m from the camera: wheel puffs beyond this are not worth the particles
const SHADOW_RANGE := 160.0       ## the shader has faded the blob out by here

## The shared pieces. An inner class, so VehicleFX and CineWheels can reach them (GDScript inner
## classes see the outer constants, not its static functions).
class Lib extends RefCounted:
	## --no-carfx on the command line turns it all off (before/after shots, perf A/B).
	static var enabled := not OS.get_cmdline_user_args().has("--no-carfx")
	static var _mats := {}
	static var _meshes := {}
	static var _ramps := {}
	static var _puff_mat: StandardMaterial3D


	## A contact-shadow quad for a car whose body is `model` (CarArt.build), in the car's own frame:
	## x across, z along, y up. axles: front and rear z; track: half track front (x) and rear (y).
	static func ground_shadow(model: MeshInstance3D, axles: Vector2, track: Vector2, tyre_r: float) -> MeshInstance3D:
		var ab := model.transform * model.get_aabb()
		var hx := ab.size.x * 0.5
		var mid := Vector2(ab.position.x + hx, ab.position.z + ab.size.z * 0.5)
		var hz := ab.size.z * 0.5
		var size := Vector2((absf(mid.x) + hx) * 2.0 + 2.6, (absf(mid.y) + hz) * 2.0 + 2.8)   # room for the soft rim to reach zero
		var key := "%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f|%.2f" % [size.x, size.y, hx, hz, mid.y, axles.x, axles.y, track.x, track.y]
		if not _mats.has(key):
			var m := ShaderMaterial.new()
			m.shader = SHADER
			m.render_priority = 6           # over the road's own see-through layers (wet film, paint), under the puffs
			m.set_shader_parameter("size", size)
			m.set_shader_parameter("body_half", Vector2(hx, hz))
			m.set_shader_parameter("body_mid", mid)
			m.set_shader_parameter("tyres", Vector4(track.x, axles.x, track.y, axles.y))
			var tw := clampf(tyre_r * 0.42, 0.11, 0.2)
			m.set_shader_parameter("print_half", Vector2(tw, tyre_r * 0.75))
			_mats[key] = m
			var pm := PlaneMesh.new()
			pm.size = size
			_meshes[key] = pm
		var mi := MeshInstance3D.new()
		mi.name = "GroundShadow"
		mi.mesh = _meshes[key]
		mi.material_override = _mats[key]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.visibility_range_end = SHADOW_RANGE
		return mi


	## The shadow for a CarArt.display() car (cutscenes, the hub, parked cars): its root sits on the
	## road. Under a plain Node3D, so code that takes the root's MeshInstance3D children for wheels
	## (cine_rig) never picks it up.
	static func attach_display(root: Node3D, model: MeshInstance3D, axles: Vector2, track: float, tyre_r: float) -> void:
		if not enabled:
			return
		var holder := Node3D.new()
		holder.name = "GroundFX"
		root.add_child(holder)
		var s := ground_shadow(model, axles, Vector2(track, track), tyre_r)
		s.position = Vector3(0, 0.03, 0)
		holder.add_child(s)


	# ---------------------------------------------------------------- puffs

	## kind: smoke (white-grey tyre smoke), dust (dry tan), spray (wet road), wake (cine road dust)
	static func _ramp(kind: String) -> Gradient:
		if not _ramps.has(kind):
			var c: Color = {"smoke": Color(0.86, 0.86, 0.84), "dust": Color(0.66, 0.58, 0.46),
				"spray": Color(0.78, 0.82, 0.86), "wake": Color(0.62, 0.6, 0.56)}.get(kind, Color(0.8, 0.8, 0.8))
			var a0: float = {"smoke": 0.30, "dust": 0.28, "spray": 0.22, "wake": 0.06}.get(kind, 0.5)
			var g := Gradient.new()
			g.set_color(0, Color(c, 0.0))
			g.set_color(1, Color(c, 0.0))
			g.add_point(0.08, Color(c, a0))
			g.add_point(0.45, Color(c, a0 * 0.6))
			_ramps[kind] = g
		return _ramps[kind]


	## Soft puff page (Effects.soft_smoke_mat) with a faint self-light, so smoke still shows in the
	## dark between sodium pools and glows where a lamp or the headlights catch it.
	static func _mat() -> StandardMaterial3D:
		if _puff_mat == null:
			_puff_mat = Effects.soft_smoke_mat().duplicate() as StandardMaterial3D
			_puff_mat.emission_enabled = true
			_puff_mat.emission = Color(0.05, 0.05, 0.055)
			_puff_mat.render_priority = 7
		return _puff_mat


	static var _grow: Curve


	static func emitter(kind: String) -> CPUParticles3D:
		var p := CPUParticles3D.new()
		p.name = "Puff_" + kind
		p.mesh = Effects.puff()
		p.material_override = _mat()
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.local_coords = false            # puffs stay where the tyre left them: a trail, not a cloud on the car
		p.emitting = false
		p.direction = Vector3(0, 0.6, 1)  # back and up off the tyre (the car's +z is its tail)
		p.spread = 32.0
		p.damping_min = 1.2
		p.damping_max = 2.4
		if _grow == null:
			_grow = Curve.new()
			_grow.add_point(Vector2(0, 0.35))
			_grow.add_point(Vector2(1, 1.0))
		p.scale_amount_curve = _grow
		p.angle_min = -180.0
		p.angle_max = 180.0
		p.color_ramp = _ramp(kind)
		set_kind(p, kind)
		return p


	static func set_kind(p: CPUParticles3D, kind: String) -> void:
		if p.get_meta("kind", "") == kind:
			return
		p.set_meta("kind", kind)
		p.color_ramp = _ramp(kind)
		match kind:
			"smoke":
				p.amount = 16
				p.lifetime = 1.3
				p.gravity = Vector3(0, 0.45, 0)
				p.initial_velocity_min = 0.6
				p.initial_velocity_max = 2.0
				p.scale_amount_min = 0.7
				p.scale_amount_max = 1.4
			"dust":
				p.amount = 12
				p.lifetime = 1.2
				p.gravity = Vector3(0, 0.15, 0)
				p.initial_velocity_min = 0.8
				p.initial_velocity_max = 2.6
				p.scale_amount_min = 0.8
				p.scale_amount_max = 1.3
			"spray":
				p.amount = 14
				p.lifetime = 0.55
				p.gravity = Vector3(0, -7.0, 0)
				p.initial_velocity_min = 2.0
				p.initial_velocity_max = 4.5
				p.scale_amount_min = 0.5
				p.scale_amount_max = 1.0
			"wake":
				p.amount = 24
				p.lifetime = 0.8
				p.gravity = Vector3(0, 0.2, 0)
				p.initial_velocity_min = 0.5
				p.initial_velocity_max = 1.4
				p.scale_amount_min = 1.0
				p.scale_amount_max = 1.9


	static func _cam_pos(n: Node) -> Vector3:
		var vp := n.get_viewport()
		var c := vp.get_camera_3d() if vp else null
		return c.global_position if c else Vector3(INF, INF, INF)


static func ground_shadow(model: MeshInstance3D, axles: Vector2, track: Vector2, tyre_r: float) -> MeshInstance3D:
	return Lib.ground_shadow(model, axles, track, tyre_r)


static func attach_display(root: Node3D, model: MeshInstance3D, axles: Vector2, track: float, tyre_r: float) -> void:
	Lib.attach_display(root, model, axles, track, tyre_r)



# ---------------------------------------------------------------- the game's cars

## Child of a BBVehicle (vehicle.gd adds it): keeps the shadow on the road and runs the puffs.
class VehicleFX extends Node3D:
	var car: BBVehicle
	var shadow: MeshInstance3D
	var _ground_n := Vector3.UP
	var _ground_p := Vector3.ZERO
	var _has_ground := false
	var _puffs := {}                  ## wheel index -> CPUParticles3D
	var _wet := 0.0

	func _ready() -> void:
		name = "GroundFX"
		car = get_parent() as BBVehicle
		if not Lib.enabled:
			set_process(false)
			return
		var t := car.tuning
		var model := car.get_node_or_null("Model") as MeshInstance3D
		if model == null:
			return
		var ahead := t.com_behind_front_axle()
		shadow = Lib.ground_shadow(model, Vector2(-ahead, t.wheelbase - ahead), Vector2(t.track_front * 0.5, t.track_rear * 0.5), t.wheel_radius)
		shadow.top_level = true
		add_child(shadow)
		var w = RenderingServer.global_shader_parameter_get("bb_wet")
		_wet = float(w) if w != null else 0.0

	func _process(_delta: float) -> void:
		if shadow == null or not is_instance_valid(car):
			return
		var xf := car.global_transform
		var cam := Lib._cam_pos(self)
		var near := xf.origin.distance_squared_to(cam) < SHADOW_RANGE * SHADOW_RANGE
		shadow.visible = near
		if not near:
			_stop_puffs()
			return
		_place_shadow(xf)
		if xf.origin.distance_squared_to(cam) < FX_RANGE * FX_RANGE and not car.is_wrecked and not car.freeze:
			_wheel_puffs()
		else:
			_stop_puffs()

	func _place_shadow(xf: Transform3D) -> void:
		var down := -car.tuning.com_height
		if car.freeze:
			# Posed cars (cutscene cockpit car, the garage): the road is where the tyres are drawn.
			shadow.global_transform = Transform3D(xf.basis, xf * Vector3(0, down + 0.03, 0))
			shadow.set_instance_shader_parameter("fade", 1.0)
			return
		var n := Vector3.ZERO
		var p := Vector3.ZERO
		var k := 0
		for w in car.wheels:
			if w.grounded:
				n += w.normal
				p += w.contact
				k += 1
		if k > 0:
			_ground_n = (n / k).normalized()
			_ground_p = p / k
			_has_ground = true
		elif not _has_ground:
			_ground_n = xf.basis.y
			_ground_p = xf * Vector3(0, down, 0)
			_has_ground = true
		var gn := _ground_n
		var h := (xf.origin - _ground_p).dot(gn)
		var at := xf.origin - gn * h + gn * 0.03
		# Lifted off the road (a jump, a roll): the print shrinks into a soft fading blob.
		var lift := maxf(0.0, h - car.tuning.com_height)
		var fade := clampf(1.0 - lift / 3.5, 0.0, 1.0)
		if k == 0:
			fade *= 0.8
		var fwd := xf.basis.z - gn * xf.basis.z.dot(gn)
		if fwd.length_squared() < 0.01:
			fwd = gn.cross(xf.basis.x)
		fwd = fwd.normalized()
		var right := gn.cross(fwd).normalized()
		shadow.global_transform = Transform3D(Basis(right, gn, fwd), at)
		shadow.set_instance_shader_parameter("fade", fade)

	func _wheel_puffs() -> void:
		var v := car.linear_velocity.length()
		for i in car.wheels.size():
			var w: BBVehicle.Wheel = car.wheels[i]
			var kind := ""
			if w.grounded and not w.lost:
				var spin := absf(w.omega * w.radius - car.speed)
				var slide := (absf(w.slip_angle) > 13.0 and v > 4.0) or (absf(w.slip_ratio) > 0.4 and (v > 2.0 or spin > 5.0))
				match w.surface_name:
					"dirt", "grass", "gravel":
						if v > 4.0 or slide:
							kind = "dust"
					"cobble":
						if slide:
							kind = "dust"
					"oil":
						pass
					_:
						if slide:
							kind = "smoke"
						elif _wet > 0.3 and v > 9.0 and not w.front:
							kind = "spray"
			var p: CPUParticles3D = _puffs.get(i)
			if kind == "":
				if p:
					p.emitting = false
				continue
			if p == null:
				p = Lib.emitter(kind)
				add_child(p)
				_puffs[i] = p
			Lib.set_kind(p, kind)
			p.global_transform = Transform3D(car.global_transform.basis, w.contact + w.normal * 0.12)
			p.emitting = true

	func _stop_puffs() -> void:
		for p in _puffs.values():
			(p as CPUParticles3D).emitting = false


# ---------------------------------------------------------------- cutscene chase cars

## The rear-wheel puffs of one cine chase car: a faint dust wake at speed, tyre smoke on the hard
## lane changes. update() each frame with the car's speed (m/s) and lateral accel (m/s²).
class CineWheels extends RefCounted:
	var wake: Array[CPUParticles3D] = []
	var smoke: Array[CPUParticles3D] = []

	func _init(node: Node3D, rear: Array, with_wake := true) -> void:
		for w in rear:
			var wn := w as Node3D
			var a := Lib.emitter("wake")
			var b := Lib.emitter("smoke")
			for p in [a, b]:
				node.add_child(p)
				p.position = Vector3(wn.position.x, 0.12, wn.position.z + 0.15)
			if with_wake:
				wake.append(a)
			else:
				a.queue_free()
			smoke.append(b)

	func update(v: float, alat: float, frozen: bool) -> void:
		for p in wake:
			p.emitting = not frozen and v > 12.0
			p.speed_scale = 0.0 if frozen else 1.0
		var hard := absf(alat) > 2.2 and v > 8.0 and not frozen
		for p in smoke:
			p.emitting = hard
			p.speed_scale = 0.0 if frozen else 1.0
