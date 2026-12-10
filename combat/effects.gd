class_name Effects
extends RefCounted
## Cheap late-90s effects: unshaded flat sprites and low-poly blobs, no textures.
## Everything frees itself. Callers pass a parent in the 3D world.

static var _mats := {}
const _PROPS := preload("res://world/street_props.gd")   ## blasts knock street props over (2026-12-08)
const _MAYHEM := preload("res://combat/mayhem.gd")       ## blasts throw people (2026-12-09)
const _STIM := preload("res://mission/stimuli.gd")


static func glow(col: Color) -> StandardMaterial3D:
	var key := col.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = col
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if col.a < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		_mats[key] = m
	return _mats[key]


static func _free_after(n: Node, seconds: float) -> void:
	if not n.is_inside_tree():
		return
	n.get_tree().create_timer(seconds, false).timeout.connect(n.queue_free)


## A bright streak from a to b that lives for a couple of frames.
static func tracer(parent: Node, a: Vector3, b: Vector3, col := Color(1.0, 0.85, 0.35)) -> void:
	if parent == null or a.distance_to(b) < 0.5:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var len := a.distance_to(b)
	bm.size = Vector3(0.05, 0.05, minf(len, 14.0))
	mi.mesh = bm
	mi.material_override = glow(col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	# Show the segment nearest the muzzle-to-target midpoint, biased toward the target.
	var dir := (b - a).normalized()
	var mid := a + dir * clampf(len * 0.55, 0.0, len - bm.size.z * 0.5)
	mi.global_position = mid
	mi.look_at(mid + dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
	_free_after(mi, 0.045)


static func muzzle_flash(parent: Node3D, local_pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	sm.radial_segments = 6
	sm.rings = 3
	mi.mesh = sm
	mi.material_override = glow(Color(1.0, 0.8, 0.3))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = local_pos
	parent.add_child(mi)
	_free_after(mi, 0.035)


## Small spark burst where a bullet lands. Pooled (2026-12-09, twin barrels doubled the hits):
## a ring of one-shot emitters is reused with restart() instead of a new node + mesh per hit.
const SPARK_POOL := 64
static var _spark_pool: Array = []
static var _spark_i := 0
static var _spark_mesh: BoxMesh


static func sparks(parent: Node, pos: Vector3, metal := true) -> void:
	if parent == null or not parent.is_inside_tree() or not pos.is_finite():
		return
	if _spark_mesh == null:
		_spark_mesh = BoxMesh.new()
		_spark_mesh.size = Vector3.ONE * 0.06
	if _spark_pool.size() < SPARK_POOL:
		_spark_pool.resize(SPARK_POOL)
	_spark_i = (_spark_i + 1) % SPARK_POOL
	var p := _spark_pool[_spark_i] as CPUParticles3D if is_instance_valid(_spark_pool[_spark_i]) else null
	if p == null or not p.is_inside_tree() or p.is_queued_for_deletion():
		p = CPUParticles3D.new()
		p.one_shot = true
		p.amount = 6
		p.lifetime = 0.25
		p.explosiveness = 1.0
		p.direction = Vector3.UP
		p.spread = 70.0
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 7.0
		p.gravity = Vector3(0, -12, 0)
		p.mesh = _spark_mesh
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(p)
		_spark_pool[_spark_i] = p
	p.material_override = glow(Color(1.0, 0.75, 0.3) if metal else Color(0.55, 0.5, 0.42))
	p.global_position = pos
	p.restart()


## Fireball: an expanding low-poly ball plus a flash of orange light.
static func explosion(parent: Node, pos: Vector3, scale := 1.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	ReplayLog.explosion(pos, scale)
	_PROPS.blast_all(parent.get_tree(), pos, 2.5 + 3.5 * scale)
	_MAYHEM.blast(parent.get_tree(), pos, 3.0 + 4.5 * scale)
	_STIM.post("blast", pos, 50.0 + 30.0 * clampf(scale, 0.5, 1.5))
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = pos
	Sfx.at("explosion", pos, 4.0 * clampf(scale, 0.5, 1.5) - 2.0, 0.1)
	# Wreck pass 2 (2026-12-06): banded faceted fireball + ember streaks (was flat glowing balls).
	fireball(root, pos + Vector3.UP * 0.6 * scale, scale)
	embers(root, pos + Vector3.UP * 0.5, scale, int(clampf(16.0 * scale, 8.0, 32.0)))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.2)
	light.light_energy = 8.0
	light.omni_range = 18.0 * scale
	light.position = Vector3.UP * 1.5
	root.add_child(light)
	var lt := root.create_tween()
	lt.tween_property(light, "light_energy", 0.0, 0.7)
	# Metal flakes: small, lit, the colour of burnt steel (the black cubes are gone).
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 10
	p.lifetime = 1.4
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 65.0
	p.initial_velocity_min = 5.0 * scale
	p.initial_velocity_max = 11.0 * scale
	p.angular_velocity_min = -720.0
	p.angular_velocity_max = 720.0
	p.gravity = Vector3(0, -16, 0)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.16, 0.03, 0.11)
	p.mesh = bm
	p.material_override = smoke_mat(false)
	p.color = Color(0.2, 0.18, 0.16)
	root.add_child(p)
	_free_after(root, 2.0)


## A column of smoke that stays on a wreck: thick and black at the car, thinning to grey as it
## climbs and drifts (wreck pass, 2026-12-04: more volume, so a kill reads from a long way off).
static func smoke_column() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Smoke"
	p.amount = 34
	p.lifetime = 5.5
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.0
	p.gravity = Vector3(0.8, 1.6, 0)
	p.angular_velocity_min = -25.0
	p.angular_velocity_max = 25.0
	p.particle_flag_rotate_y = true
	p.scale_amount_min = 1.0
	p.scale_amount_max = 1.8
	p.scale_amount_curve = _curve([[0.0, 0.7], [1.0, 4.0]])
	# Wreck pass 2: lit faceted puffs in bands, black at the car, grey-brown up high.
	p.color_ramp = ramp([[0.0, Color(0.11, 0.10, 0.095, 0.85)], [0.25, Color(0.20, 0.19, 0.18, 0.7)], [0.55, Color(0.34, 0.32, 0.30, 0.45)], [1.0, Color(0.46, 0.44, 0.41, 0.0)]])   # lighter, thinner (2026-12-07)
	p.mesh = puff()
	p.material_override = soft_smoke_mat()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = Vector3(0, 0.9, -0.4)
	return p


## Fire under the bonnet: the first stage of a wreck (the engine goes, the tank follows).
static func engine_fire() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "EngineFire"
	p.amount = 18
	p.lifetime = 0.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.45, 0.05, 0.4)
	p.direction = Vector3.UP
	p.spread = 18.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.8
	p.gravity = Vector3(0, 10.0, 0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 0.75
	p.scale_amount_curve = _curve([[0.0, 1.0], [0.5, 0.85], [1.0, 0.2]])
	p.color_ramp = bands([[0.0, Color(1.0, 0.72, 0.32, 1.0)], [0.15, Color(0.92, 0.38, 0.08, 1.0)], [0.5, Color(0.66, 0.16, 0.05, 0.95)], [0.8, Color(0.13, 0.09, 0.08, 0.7)]])
	p.mesh = blob()
	p.material_override = glow(Color(1, 1, 1, 0.99))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.15)
	light.light_energy = 2.5
	light.omni_range = 9.0
	light.position = Vector3.UP * 0.6
	p.add_child(light)
	return p


## The tank going up: a big fireball, a smoke burst that hangs (lit, faceted)
## and a low boom layered under the explosion.
static func big_explosion(parent: Node, pos: Vector3, scale := 1.6) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	explosion(parent, pos, scale)
	Sfx.at("explosion", pos, 6.0, 0.05, 0.0, 0.55)        # sub layer: the same blast an octave down
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = pos
	# Smoke burst: lit, faceted, rolling up after the fire (wreck pass 2).
	billow(root, pos + Vector3.UP * 1.2 * scale, scale * 0.7, false)
	fireball(root, pos + Vector3.UP * 1.0, scale * 0.6)
	_free_after(root, 3.4)


## Parts that come off in the blast: bonnet, door, a wheel, a bumper. Real bodies that tumble,
## bounce and roll on the road (knockable, like the cones), gone after a few seconds.
static func wreck_debris(parent: Node, car: Node3D, paint: Color, push: Vector3) -> void:
	if parent == null or not parent.is_inside_tree() or car == null:
		return
	var xf := car.global_transform
	var parts := [
		[Vector3(1.4, 0.06, 1.0), Vector3(0, 0.7, -1.4), paint, "box"],
		[Vector3(0.07, 0.8, 1.0), Vector3(0.95, 0.4, 0.0), paint, "box"],
		[Vector3(0.66, 0.24, 0.66), Vector3(-0.8, 0.0, 1.3), Color(0.06, 0.06, 0.06), "wheel"],
		[Vector3(1.6, 0.16, 0.22), Vector3(0, 0.1, 2.2), Color(0.55, 0.55, 0.55), "box"],
	]
	for pd in parts:
		var rb := RigidBody3D.new()
		rb.mass = 18.0
		rb.collision_layer = 4
		rb.collision_mask = 1 | 4
		var shape := CollisionShape3D.new()
		var mi := MeshInstance3D.new()
		if pd[3] == "wheel":
			var cs := CylinderShape3D.new()
			cs.radius = 0.33
			cs.height = 0.24
			shape.shape = cs
			var cm := CylinderMesh.new()
			cm.top_radius = 0.33
			cm.bottom_radius = 0.33
			cm.height = 0.24
			cm.radial_segments = 10
			mi.mesh = cm
			shape.rotation.z = PI * 0.5
			mi.rotation.z = PI * 0.5
		else:
			var bs := BoxShape3D.new()
			bs.size = pd[0]
			shape.shape = bs
			var bm := BoxMesh.new()
			bm.size = pd[0]
			mi.mesh = bm
		mi.material_override = RetroMaterials.solid((pd[2] as Color).darkened(0.25))
		rb.add_child(shape)
		rb.add_child(mi)
		parent.add_child(rb)
		rb.global_position = xf * (pd[1] as Vector3)
		rb.global_basis = xf.basis
		var out := (rb.global_position - xf.origin)
		out.y = 0.0
		out = out.normalized() if out.length() > 0.05 else Vector3.RIGHT
		rb.linear_velocity = (car as RigidBody3D).linear_velocity * 0.7 + Vector3.UP * randf_range(6.0, 10.0) + out * randf_range(3.0, 6.0) + push * 3.0
		rb.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		_free_after(rb, 6.0)


## Crash debris: glass glints and bent metal bits that tumble and bounce off the road.
static func crash_debris(parent: Node, pos: Vector3, dmg: float) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	for k in 2:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.emitting = true
		p.amount = int(clampf(dmg / 3.0, 4.0, 18.0)) if k == 0 else int(clampf(dmg / 5.0, 3.0, 10.0))
		p.lifetime = 0.9 if k == 0 else 1.3
		p.explosiveness = 1.0
		p.direction = Vector3.UP
		p.spread = 80.0
		p.initial_velocity_min = 2.5
		p.initial_velocity_max = 4.0 + dmg * 0.12
		p.angular_velocity_min = -720.0
		p.angular_velocity_max = 720.0
		p.gravity = Vector3(0, -16, 0)
		var bm := BoxMesh.new()
		bm.size = Vector3(0.07, 0.02, 0.07) if k == 0 else Vector3(0.22, 0.05, 0.14)
		p.mesh = bm
		p.material_override = glow(Color(0.75, 0.9, 0.95) if k == 0 else Color(0.32, 0.31, 0.3))
		parent.add_child(p)
		p.global_position = pos + Vector3.UP * 0.4
		_free_after(p, 1.5)


## A bullet into rubber: a dark puff and a few black crumbs instead of metal sparks.
static func tyre_puff(parent: Node, pos: Vector3) -> void:
	if parent == null:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 5
	p.lifetime = 0.35
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -6, 0)
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.08
	p.mesh = bm
	p.material_override = glow(Color(0.08, 0.08, 0.08))
	parent.add_child(p)
	p.global_position = pos
	_free_after(p, 0.7)


## A tyre letting go: strips of rubber flung out, a grey puff and a spray of sparks.
static func blowout(parent: Node, pos: Vector3) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	ReplayLog.explosion(pos, 0.2)
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 14
	p.lifetime = 0.9
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 9.0
	p.gravity = Vector3(0, -14, 0)
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	var bm := BoxMesh.new()
	bm.size = Vector3(0.28, 0.04, 0.12)
	p.mesh = bm
	p.material_override = glow(Color(0.06, 0.06, 0.06))
	parent.add_child(p)
	p.global_position = pos
	_free_after(p, 1.2)
	var puff := CPUParticles3D.new()
	puff.one_shot = true
	puff.emitting = true
	puff.amount = 8
	puff.lifetime = 0.8
	puff.explosiveness = 0.9
	puff.direction = Vector3.UP
	puff.spread = 50.0
	puff.initial_velocity_min = 0.8
	puff.initial_velocity_max = 2.0
	puff.gravity = Vector3(0, 0.6, 0)
	var sm := SphereMesh.new()
	sm.radius = 0.3
	sm.height = 0.6
	sm.radial_segments = 6
	sm.rings = 3
	puff.mesh = sm
	puff.scale_amount_min = 1.0
	puff.scale_amount_max = 2.2
	puff.material_override = glow(Color(0.62, 0.62, 0.6, 0.7))
	parent.add_child(puff)
	puff.global_position = pos
	_free_after(puff, 1.1)
	sparks(parent, pos, true)


# =============================================================================
# Fire and smoke, wreck pass 2 (2026-12-06). The E3 look: faceted low-poly blobs in hard flat
# colour bands (white-hot core, yellow, orange, blood red, soot), never soft sprites. Smoke is
# lit by the sun so it has form; fire is unshaded so it glows. Embers are short bright streaks.
# =============================================================================

static var _blob_mesh: SphereMesh
static var _smoke_mats := {}


static func blob() -> SphereMesh:
	if _blob_mesh == null:
		_blob_mesh = SphereMesh.new()
		_blob_mesh.radius = 0.5
		_blob_mesh.height = 1.0
		_blob_mesh.radial_segments = 6
		_blob_mesh.rings = 3
	return _blob_mesh


## Soft round smoke puff (2026-12-07: the faceted blobs read as coarse octagons at 3440x1440):
## a camera-facing quad with a round, soft-edged, top-lit page. Use with soft_smoke_mat().
static func puff() -> QuadMesh:
	if _puff_mesh == null:
		_puff_mesh = QuadMesh.new()
		_puff_mesh.size = Vector2(1.3, 1.3)
	return _puff_mesh


static var _puff_mesh: QuadMesh
static var _soft_mat: StandardMaterial3D


static func soft_smoke_mat() -> StandardMaterial3D:
	if _soft_mat == null:
		var n := 128
		var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var u := (float(x) + 0.5) / n * 2.0 - 1.0
				var v := (float(y) + 0.5) / n * 2.0 - 1.0
				var d := sqrt(u * u + v * v)
				# Round body with a soft rim, a lighter top-left and a darker underside so the
				# puff reads as a volume, not a flat disc.
				var a := 1.0 - smoothstep(0.1, 1.0, d)
				a = a * a * (1.6 - 0.6 * a)
				var shade := clampf(0.86 - v * 0.22 - u * 0.06 + (1.0 - d) * 0.1, 0.55, 1.0)
				img.set_pixel(x, y, Color(shade, shade, shade, a))
		img.generate_mipmaps()
		var m := StandardMaterial3D.new()
		m.albedo_texture = ImageTexture.create_from_image(img)
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.roughness = 1.0
		m.metallic_specular = 0.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_soft_mat = m
	return _soft_mat


## Smooth colour ramp for smoke (bands() holds each key; smoke should blend).
static func ramp(keys: Array) -> Gradient:
	var g := bands(keys)
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_LINEAR
	return g


## Lit, see-through smoke material: the colour ramp tints it, the sun shades it.
static func smoke_mat(alpha := true) -> StandardMaterial3D:
	if not _smoke_mats.has(alpha):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.albedo_color = Color(1, 1, 1, 0.99 if alpha else 1.0)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if alpha else BaseMaterial3D.TRANSPARENCY_DISABLED
		m.roughness = 1.0
		m.metallic_specular = 0.0
		m.cull_mode = BaseMaterial3D.CULL_BACK
		_smoke_mats[alpha] = m
	return _smoke_mats[alpha]


## Hard colour bands: each key holds until the next (no blending), like a painted texture page.
static func bands(keys: Array) -> Gradient:
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = PackedFloat32Array([])
	g.colors = PackedColorArray([])
	for k in keys:
		g.add_point(float(k[0]), k[1] as Color)
	return g


static func _curve(pts: Array) -> Curve:
	var c := Curve.new()
	c.max_value = 4.0
	for q in pts:
		c.add_point(Vector2(float(q[0]), float(q[1])))
	return c


const FIRE_BANDS := [[0.0, Color(1.0, 0.82, 0.5, 1.0)], [0.05, Color(0.93, 0.38, 0.08, 1.0)], [0.22, Color(0.72, 0.18, 0.05, 1.0)],
	[0.42, Color(0.36, 0.09, 0.04, 0.95)], [0.58, Color(0.12, 0.09, 0.08, 0.9)], [0.8, Color(0.24, 0.21, 0.19, 0.5)]]


## A fireball: faceted blobs that burst out, slow, climb and burn down through the bands to soot.
static func fireball(parent: Node, pos: Vector3, scale := 1.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = int(clampf(18.0 * scale, 10.0, 36.0))
	p.lifetime = 0.8 + 0.25 * scale
	p.explosiveness = 0.92
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.45 * scale
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = 2.5 * scale
	p.initial_velocity_max = 7.5 * scale
	p.damping_min = 5.0
	p.damping_max = 9.0
	p.gravity = Vector3(0, 3.0, 0)
	p.angular_velocity_min = -90.0
	p.angular_velocity_max = 90.0
	p.particle_flag_rotate_y = true
	p.scale_amount_min = 0.55 * scale
	p.scale_amount_max = 1.0 * scale
	p.scale_amount_curve = _curve([[0.0, 0.6], [0.25, 1.6], [0.7, 1.9], [1.0, 1.2]])
	p.color_ramp = bands(FIRE_BANDS)
	p.mesh = blob()
	p.material_override = glow(Color(1, 1, 1, 0.99))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	return p


## Short bright streaks thrown out of a blast, falling and dying orange.
static func embers(parent: Node, pos: Vector3, scale := 1.0, n := 24) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = n
	p.lifetime = 1.4
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 85.0
	p.initial_velocity_min = 5.0 * scale
	p.initial_velocity_max = 13.0 * scale
	p.gravity = Vector3(0, -9.0, 0)
	p.damping_min = 0.5
	p.damping_max = 1.5
	p.particle_flag_align_y = true
	var bm := BoxMesh.new()
	bm.size = Vector3(0.035, 0.32, 0.035)
	p.mesh = bm
	p.color_ramp = bands([[0.0, Color(1.0, 0.92, 0.6)], [0.35, Color(1.0, 0.6, 0.18)], [0.75, Color(0.75, 0.22, 0.06)]])
	p.material_override = glow(Color(1, 1, 1, 1))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	_free_after(p, 1.6)


## A rolling billow of lit smoke that hangs after a blast.
static func billow(parent: Node, pos: Vector3, scale := 1.0, dark := true) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = int(clampf(10.0 * scale, 6.0, 18.0))
	p.lifetime = 3.0
	p.explosiveness = 0.75
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.9 * scale
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = 1.5 * scale
	p.initial_velocity_max = 4.0 * scale
	p.damping_min = 1.5
	p.damping_max = 2.5
	p.gravity = Vector3(0.6, 1.2, 0)
	p.angular_velocity_min = -30.0
	p.angular_velocity_max = 30.0
	p.particle_flag_rotate_y = true
	p.scale_amount_min = 1.3 * scale
	p.scale_amount_max = 2.2 * scale
	p.scale_amount_curve = _curve([[0.0, 0.4], [0.3, 1.4], [1.0, 2.6]])
	var c0 := Color(0.11, 0.10, 0.10, 0.92) if dark else Color(0.36, 0.33, 0.30, 0.8)
	p.color_ramp = ramp([[0.0, c0], [0.45, Color(c0.r * 1.6, c0.g * 1.6, c0.b * 1.55, 0.7)], [1.0, Color(0.42, 0.40, 0.38, 0.0)]])
	p.mesh = puff()
	p.material_override = soft_smoke_mat()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	_free_after(p, 3.4)


## Glass bursting out of a crumpled car: pale chips that flash and skitter, carried with the car.
static func glass_burst(parent: Node, pos: Vector3, vel := Vector3.ZERO) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 26
	p.lifetime = 1.1
	p.explosiveness = 1.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.7, 0.25, 1.2)
	p.direction = (vel * 0.05 + Vector3.UP).normalized()
	p.spread = 70.0
	p.initial_velocity_min = 2.0 + vel.length() * 0.45
	p.initial_velocity_max = 4.5 + vel.length() * 0.7
	p.gravity = Vector3(0, -16, 0)
	p.angular_velocity_min = -900.0
	p.angular_velocity_max = 900.0
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, 0.012, 0.05)
	p.mesh = bm
	p.color_ramp = bands([[0.0, Color(0.92, 0.98, 1.0)], [0.2, Color(0.62, 0.74, 0.78)], [0.6, Color(0.45, 0.52, 0.55)]])
	p.material_override = glow(Color(1, 1, 1, 1))
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	_free_after(p, 1.3)


## The burning shell after the tank: big flames through the cabin that die down over ~9 s, with
## embers, a crackle, and a flicker of light. Child of the wreck.
static func wreck_fire() -> Node3D:
	var root := Node3D.new()
	root.name = "WreckFire"
	root.position = Vector3(0, 0.6, 0)
	var p := CPUParticles3D.new()
	p.amount = 22
	p.lifetime = 0.7
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.6, 0.15, 1.3)
	p.direction = Vector3.UP
	p.spread = 15.0
	# Velocity comes from world-up "gravity", so flames rise whichever way up the wreck lies.
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.8
	p.gravity = Vector3(0, 9.0, 0)
	p.scale_amount_min = 0.55
	p.scale_amount_max = 1.0
	p.scale_amount_curve = _curve([[0.0, 1.0], [0.6, 0.8], [1.0, 0.25]])
	p.color_ramp = bands([[0.0, Color(1.0, 0.7, 0.3, 1.0)], [0.12, Color(0.92, 0.36, 0.08, 1.0)], [0.45, Color(0.66, 0.16, 0.05, 0.95)], [0.75, Color(0.13, 0.09, 0.08, 0.75)]])
	p.mesh = blob()
	p.material_override = glow(Color(1, 1, 1, 0.99))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = true
	root.add_child(p)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.5, 0.16)
	light.light_energy = 3.0
	light.omni_range = 10.0
	light.position = Vector3.UP * 0.8
	root.add_child(light)
	var crackle := AudioStreamPlayer3D.new()
	crackle.stream = Sfx.stream("fire_crackle")
	crackle.volume_db = -4.0
	crackle.unit_size = 6.0
	crackle.max_distance = 70.0
	crackle.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	root.add_child(crackle)
	root.ready.connect(func() -> void:
		crackle.play()
		var tw := root.create_tween()
		tw.tween_interval(5.0)
		tw.tween_property(p, "scale", Vector3.ONE * 0.35, 4.0)
		tw.parallel().tween_property(light, "light_energy", 0.3, 4.0)
		tw.parallel().tween_property(crackle, "volume_db", -30.0, 4.0)
		tw.tween_callback(func() -> void:
			p.emitting = false
			crackle.stop()))
	return root
