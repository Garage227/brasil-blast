extends Node3D
## Full destruction (Daniel 2026-12-09: "our crashes, finishers, takedowns, all destruction should
## have flying parts, people etc, full destruction").
##
## Canon: cars never break into shards (Daniel 2026-12-07). What flies off a car is a whole
## factory part: hubcaps that roll away down the road, door mirrors, chrome trim strips, the
## yellow plate, a headlamp bucket, the tail pipe. Whole stamped panels stay CarDeform's job.
## Pillar 2 (every wreck is a part): the bits off enemy cars are scrap like the panels
## (RunController._update_loose_parts picks them up and hands pooled ones back here).
##
## People: a wrecked car's driver bails out and dives clear, or (at speed, or when the tank goes)
## is thrown out through the open door and lands hard; blasts throw nearby pedestrians and send
## the rest diving (mission/civilians.gd blast()). R-rated is fine (Daniel 2026-12-05): a thrown
## body leaves a dark stain where it lands. Juca, Chico and the named rivals never get thrown.
##
## Perf (locked 60 fps at 3440x1440, Daniel 2026-12-09): everything is pooled and built at load
## (warm()), one node per pool entry, no allocation per crash. Parts are 4 kinds of mesh, shared.
##
## One per run (RunController adds it). No class_name: the .bat launch has no class scan, so
## callers preload this script and use the static API.

const _GPU := preload("res://art/people/people_gpu.gd")

const PARTS := 28                 ## pooled loose parts, whole run
const BODIES := 6                 ## pooled thrown/bailing drivers
const DUSTS := 8                  ## pooled dust puffs
const STAINS := 6
const PART_LIFE := 12.0           ## s on the road before it shrinks away
const BODY_LIFE := 16.0           ## s a thrown body lies before it's cleared
const PART_RATE := 12.0           ## parts per second, all crashes together (a pile-up stays cheap)
const GORE := true                ## dark stain under a thrown body (R-rated, Daniel 2026-12-05)
const SCRAP := {"hubcap": 15, "mirror": 10, "trim": 12, "plate": 6, "lamp": 18, "pipe": 20}
const NAMES := {"hubcap": "calota", "mirror": "retrovisor", "trim": "friso cromado", "plate": "placa",
	"lamp": "farol", "pipe": "cano de descarga"}

static var _inst: Node3D = null
static var _meshes := {}          ## kind -> Mesh
static var _shapes := {}          ## kind -> Shape3D
static var _mats := {}
static var _crowd_specs := {}     ## team -> crowd ArrayMesh warmed for thrown drivers

var _parts: Array[RigidBody3D] = []
var _part_t := PackedFloat32Array()
var _part_i := 0
var _budget := PART_RATE
var _dust: Array[CPUParticles3D] = []
var _dust_i := 0
var _stains: Array[MeshInstance3D] = []
var _stain_i := 0
var _bodies: Array[Dictionary] = []
var _body_i := 0
var _rng := RandomNumberGenerator.new()
var _t := 0.0

## Counters for tests and the feel log.
var parts_thrown := 0
var bodies_thrown := 0
var bailed := 0

enum { OFF, FLY, SLIDE, LIE, DIVE, COWER, RUN }


# =============================================================================
# Static API
# =============================================================================

static func live() -> Node3D:
	return _inst if _inst != null and is_instance_valid(_inst) and _inst.is_inside_tree() else null


## Meshes, shapes, materials and the two enemy driver kinds' crowd meshes (stand pose, with the
## knocked/dive clips). Call while a job loads; everything is cached for the session.
static func warm() -> void:
	_build_kinds()
	for team in [1, 2]:
		_thrown_mesh_for(team, {})


## Loose factory parts off `car` around world point `at`, flung along `dir`. strength ~0.5 (a
## hard knock) .. 1 (a takedown) .. 2 (the tank). Rate-limited across the run.
static func burst(car: Node3D, at: Vector3, dir: Vector3, strength := 1.0) -> void:
	var m := live()
	if m and car and is_instance_valid(car):
		m._burst(car, at, dir, strength)


## A car is finished (wreck, first stage): its driver bails out or is thrown.
static func on_wreck(car: Node3D) -> void:
	var m := live()
	if m and car and is_instance_valid(car):
		m._on_wreck(car)


## A scared civilian abandons a car that still runs (traffic moods, AI plan phase 2): the driver
## gets out on the kerb side (`kerb` = +1 right, -1 left, 0 = either) and runs. Returns false if
## there is nobody to bail (no driver figure, a bus or truck cab, or the pool is off).
static func bail(car: Node3D, kerb := 0.0) -> bool:
	var m := live()
	var v := car as BBVehicle
	if m == null or v == null or not is_instance_valid(v) or v.model_kind in ["bus", "truck"]:
		return false
	var drv := v.get_node_or_null("Driver") as Node3D
	var mesh := _thrown_mesh_for(v.team, {})
	if drv == null or not drv.visible or mesh == null:
		return false
	var sd := kerb if kerb != 0.0 else (1.0 if m._rng.randf() < 0.5 else -1.0)
	m._bail_out(v, drv, mesh, signf(sd), false)
	return true


## A blast at `pos`: anyone (thrown bodies, bailers, pedestrians) within `r` is thrown.
static func blast(tree: SceneTree, pos: Vector3, r: float) -> void:
	if tree == null or not pos.is_finite():
		return
	for c in tree.get_nodes_in_group("civilians"):
		if c.has_method("blast"):
			c.blast(pos, r)
	for car in tree.get_nodes_in_group("vehicles"):
		if car is BBVehicle and car.has_meta("bed_gunner") and (car as BBVehicle).team != 0:
			var away: Vector3 = (car as Node3D).global_position - pos
			if away.length() < r * 0.7:
				away.y = 0.0
				throw_gunner(car, away.normalized() * 6.0 + Vector3.UP * 7.0)
	var m := live()
	if m:
		m._blast_bodies(pos, r)


## Throw `car`'s driver out now at `vel` (scripted crashes: the cold open's block sedan).
static func throw_driver(car: Node3D, vel: Vector3) -> void:
	var m := live()
	var v := car as BBVehicle
	if m == null or v == null or not is_instance_valid(v):
		return
	var drv := v.get_node_or_null("Driver") as Node3D
	var mesh := _thrown_mesh_for(v.team, {})
	if drv == null or not drv.visible or mesh == null:
		return
	var sd := 1.0 if vel.dot(v.global_transform.basis.x) >= 0.0 else -1.0
	m._shed_door(v, sd, vel * 0.4)
	drv.visible = false
	m._spawn_body(mesh, drv.global_position + v.global_transform.basis.x * sd * 0.6, vel, true, v)


## The gunner standing in a pickup bed goes over the side (2026-12-10, Daniel: "make dude in the
## back of the truck ... fly off when car blow flips etc"): on the wreck blast, on a flip, and
## when a blast lands close. `push` adds to the car's own velocity. Silences the bed gun.
static func throw_gunner(car: Node3D, push: Vector3) -> bool:
	var m := live()
	var v := car as BBVehicle
	if m == null or v == null or not is_instance_valid(v) or not v.has_meta("bed_gunner"):
		return false
	var gn := v.get_meta("bed_gunner") as Node3D
	v.remove_meta("bed_gunner")
	if gn == null or not is_instance_valid(gn) or not gn.visible:
		return false
	var ws: Object = v.get_meta("bed_ws") if v.has_meta("bed_ws") else null
	if ws and is_instance_valid(ws) and ws.has_method("gunner_lost"):
		ws.gunner_lost()
	var at := gn.global_position + Vector3.UP * 1.0
	gn.visible = false
	var mesh := _gunner_mesh()
	if mesh == null:
		return false
	m._spawn_body(mesh, at, v.linear_velocity * 0.9 + push, true, v)
	gunners_thrown += 1
	return true


static var gunners_thrown := 0
static var _gm: ArrayMesh

## The bed gunner's own look with the crowd clips (knocked), built once.
static func _gunner_mesh() -> ArrayMesh:
	if _gm == null:
		var sp: Dictionary = PeopleCast.by_name("Homem do Major (gunner)").duplicate()
		if sp.is_empty():
			return _thrown_mesh_for(1, {})
		sp.erase("prop")
		sp["name"] = "thrown_gunner"
		_gm = _GPU.mesh(sp, "stand", true, _GPU.CROWD)
	return _gm


## Throw a standing person (a crowd-pose mesh with the knocked clip) from `at` at `vel`.
static func throw_person(mesh: ArrayMesh, at: Vector3, vel: Vector3, gore := true) -> void:
	var m := live()
	if m and mesh:
		m._spawn_body(mesh, at, vel, gore, null)


## A pooled part was picked up as scrap.
static func release(rb: RigidBody3D) -> void:
	var m := live()
	if m:
		m._park(m._parts.find(rb))


## A dust puff kicked off the road (crash, landing, slide).
static func dust(pos: Vector3, scale := 1.0) -> void:
	var m := live()
	if m:
		m._puff(pos, scale)


# =============================================================================
# Pools
# =============================================================================

func _enter_tree() -> void:
	_inst = self
	add_to_group("mayhem")


func _exit_tree() -> void:
	if _inst == self:
		_inst = null


func _ready() -> void:
	_build_kinds()
	_part_t.resize(PARTS)
	for i in PARTS:
		var rb := RigidBody3D.new()
		rb.name = "Part%d" % i
		rb.collision_layer = 4
		rb.collision_mask = 1 | 4
		rb.mass = 4.0
		rb.continuous_cd = false
		var pm := PhysicsMaterial.new()
		pm.friction = 0.7
		pm.bounce = 0.3
		rb.physics_material_override = pm
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		rb.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rb.add_child(mi)
		rb.set_meta("pooled", true)
		add_child(rb)
		_parts.append(rb)
		_park(i)
	for i in DUSTS:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.emitting = false
		p.amount = 7
		p.lifetime = 1.4
		p.explosiveness = 0.9
		p.direction = Vector3.UP
		p.spread = 75.0
		p.initial_velocity_min = 0.8
		p.initial_velocity_max = 2.6
		p.gravity = Vector3(0, 0.4, 0)
		p.damping_min = 1.5
		p.damping_max = 2.5
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.0
		p.scale_amount_curve = Effects._curve([[0.0, 0.5], [1.0, 2.6]])
		p.color_ramp = Effects.ramp([[0.0, Color(0.66, 0.61, 0.54, 0.32)], [0.5, Color(0.70, 0.66, 0.60, 0.16)], [1.0, Color(0.72, 0.68, 0.62, 0.0)]])
		p.mesh = Effects.puff()
		p.material_override = Effects.soft_smoke_mat()
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.position = Vector3(0, -5000, 0)
		add_child(p)
		_dust.append(p)
	for i in STAINS:
		var s := MeshInstance3D.new()
		s.mesh = _meshes.stain
		s.material_override = _mats.stain
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.visible = false
		add_child(s)
		_stains.append(s)
	for i in BODIES:
		var mi := MultiMeshInstance3D.new()
		mi.name = "Body%d" % i
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.visible = false
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mi.multimesh = mm
		add_child(mi)
		_bodies.append({"mi": mi, "st": OFF, "t": 0.0})


func _park(i: int) -> void:
	if i < 0 or i >= _parts.size():
		return
	var rb := _parts[i]
	if rb.is_in_group("loose_parts"):
		rb.remove_from_group("loose_parts")
	rb.freeze = true
	rb.visible = false
	rb.linear_velocity = Vector3.ZERO
	rb.angular_velocity = Vector3.ZERO
	rb.global_position = Vector3(i * 3.0, -5000.0, 0.0)
	_part_t[i] = -1.0


func _physics_process(delta: float) -> void:
	_t += delta
	_budget = minf(PART_RATE, _budget + PART_RATE * delta)
	for i in PARTS:
		var age := _part_t[i]
		if age < 0.0:
			continue
		age += delta
		_part_t[i] = age
		var rb := _parts[i]
		if age > PART_LIFE:
			var mi := rb.get_node("Mesh") as Node3D
			var k := clampf(1.0 - (age - PART_LIFE) / 0.6, 0.0, 1.0)
			mi.scale = Vector3.ONE * maxf(k, 0.01)
			if k <= 0.0:
				mi.scale = Vector3.ONE
				_park(i)
		elif rb.global_position.y < -200.0:
			_park(i)
	for b in _bodies:
		if b.st != OFF:
			_step_body(b, delta)


# =============================================================================
# Parts
# =============================================================================

static func _build_kinds() -> void:
	if not _meshes.is_empty():
		return
	var chrome := LoftCar.solid(Color(0.80, 0.80, 0.78), PixelPaint.CHROME)
	var dark := LoftCar.solid(Color(0.05, 0.05, 0.05))
	var rust := LoftCar.solid(Color(0.20, 0.14, 0.10))
	var plate := LoftCar.solid(Color(0.92, 0.76, 0.16))        # 1970s particular plate: yellow, black letters
	var ink := LoftCar.solid(Color(0.04, 0.04, 0.04))
	# Hubcap: a chrome dome with a dark centre, lying in the XZ plane (axis +Y).
	var mb := CarParts.MB.new()
	var n := 14
	var r := 0.19
	for i in n:
		var a0 := TAU * float(i) / n
		var a1 := TAU * float(i + 1) / n
		var p0 := Vector3(cos(a0) * r, 0.0, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, 0.0, sin(a1) * r)
		var q0 := Vector3(cos(a0) * r * 0.55, 0.035, sin(a0) * r * 0.55)
		var q1 := Vector3(cos(a1) * r * 0.55, 0.035, sin(a1) * r * 0.55)
		var am := (a0 + a1) * 0.5
		mb.quad(chrome, p0, q0, q1, p1, (Vector3(cos(am), 0.0, sin(am)) * 0.4 + Vector3.UP).normalized())
		mb.tri(dark, Vector3(0, 0.04, 0), q1, q0, Vector3.UP)
		mb.tri(chrome, Vector3(0, -0.004, 0), p1 + Vector3.DOWN * 0.004, p0 + Vector3.DOWN * 0.004, Vector3.DOWN)
	_meshes["hubcap"] = mb.commit()
	var cyl := CylinderShape3D.new()
	cyl.radius = r
	cyl.height = 0.05
	_shapes["hubcap"] = cyl
	# Door mirror: chrome bullet on a stalk.
	mb = CarParts.MB.new()
	CarParts.box(mb, chrome, Vector3(0, 0.03, 0), Vector3(0.13, 0.08, 0.09))
	CarParts.box(mb, chrome, Vector3(-0.07, -0.02, 0), Vector3(0.09, 0.025, 0.025))
	CarParts.box(mb, dark, Vector3(0, 0.03, 0.046), Vector3(0.11, 0.06, 0.004))
	_meshes["mirror"] = mb.commit()
	_shapes["mirror"] = _box_shape(Vector3(0.18, 0.1, 0.1))
	# Chrome trim strip: a long thin moulding off the flank.
	mb = CarParts.MB.new()
	CarParts.box(mb, chrome, Vector3.ZERO, Vector3(1.05, 0.03, 0.025))
	_meshes["trim"] = mb.commit()
	_shapes["trim"] = _box_shape(Vector3(1.05, 0.04, 0.04))
	# Plate: yellow with black characters (blocky glyph bars) on both faces.
	mb = CarParts.MB.new()
	CarParts.box(mb, plate, Vector3.ZERO, Vector3(0.40, 0.13, 0.012))
	for sd in [-1.0, 1.0]:
		for g in 7:
			if g == 3:
				continue
			var x := -0.16 + g * 0.053
			CarParts.box(mb, ink, Vector3(x, 0.0, sd * 0.0075), Vector3(0.03, 0.075, 0.003))
	_meshes["plate"] = mb.commit()
	_shapes["plate"] = _box_shape(Vector3(0.40, 0.13, 0.03))
	# Headlamp bucket: chrome ring, lens face, dark back.
	mb = CarParts.MB.new()
	CarParts.lamp(mb, Vector3.ZERO, 0.09, Color(0.90, 0.90, 0.82))
	CarParts.box(mb, dark, Vector3(0, 0, 0.05), Vector3(0.13, 0.13, 0.07))
	_meshes["lamp"] = mb.commit()
	_shapes["lamp"] = _box_shape(Vector3(0.18, 0.18, 0.12))
	# Tail pipe + silencer: a rusty tube with a fat can on it.
	mb = CarParts.MB.new()
	CarParts.box(mb, rust, Vector3(0, 0, 0), Vector3(0.06, 0.06, 1.25))
	CarParts.box(mb, rust, Vector3(0, 0, 0.2), Vector3(0.18, 0.13, 0.48))
	CarParts.box(mb, dark, Vector3(0, 0, -0.63), Vector3(0.05, 0.05, 0.01))
	_meshes["pipe"] = mb.commit()
	_shapes["pipe"] = _box_shape(Vector3(0.18, 0.13, 1.25))
	# Stain: a flat irregular dark disc (thrown bodies).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var rng := RandomNumberGenerator.new()
	rng.seed = 74
	var ring: Array[Vector3] = []
	for i in 16:
		var a := TAU * i / 16.0
		var rr := 0.5 * rng.randf_range(0.7, 1.15)
		ring.append(Vector3(cos(a) * rr, 0.0, sin(a) * rr * 0.8))
	for i in 16:
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(ring[(i + 1) % 16])
		st.add_vertex(ring[i])
	_meshes["stain"] = st.commit()
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.16, 0.02, 0.02, 0.86)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.roughness = 0.25
	sm.metallic_specular = 0.7
	_mats["stain"] = sm


static func _box_shape(s: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = s
	return b


func _take_part() -> int:
	# The oldest free slot, or failing that the oldest live part (recycled).
	var best := -1
	var oldest := -1.0
	for k in PARTS:
		var i := (_part_i + k) % PARTS
		if _part_t[i] < 0.0:
			_part_i = (i + 1) % PARTS
			return i
		if _part_t[i] > oldest:
			oldest = _part_t[i]
			best = i
	return best


func _burst(car: Node3D, at: Vector3, dir: Vector3, strength: float) -> void:
	if not at.is_finite():
		return
	var want := clampi(int(round(strength * 2.0 + _rng.randf_range(-0.4, 0.6))), 1, 6)
	var foe := car is BBVehicle and not Feel.is_player(car) and (car as BBVehicle).team in [1, 2, 3]
	var xf := car.global_transform
	var lp := xf.affine_inverse() * at
	var vel: Vector3 = (car as RigidBody3D).linear_velocity if car is RigidBody3D else Vector3.ZERO
	var d := dir
	d.y = 0.0
	d = d.normalized() if d.length() > 0.05 else Vector3.ZERO
	var kinds: Array[String] = []
	# What comes off depends on where it was hit: hubcaps from the nearest wheels, a mirror and
	# trim off a flank, a plate and a lamp off a nose or tail. The tank throws the pipe.
	var side_hit := absf(lp.x) * 1.4 > absf(lp.z)
	kinds.append("hubcap")
	if side_hit:
		kinds.append_array(["mirror", "trim", "hubcap"] as Array[String])
	else:
		kinds.append_array(["plate", "lamp", "trim"] as Array[String])
	if strength >= 1.8:
		kinds.append_array(["pipe", "hubcap", "trim"] as Array[String])
	var made := 0
	for kind in kinds:
		if made >= want or _budget < 1.0:
			break
		_budget -= 1.0
		var i := _take_part()
		if i < 0:
			break
		var src := at
		var hub_axis := xf.basis.x
		if kind == "hubcap" and car is BBVehicle:
			var w := _nearest_wheel(car as BBVehicle, at)
			if w != null and w.visual:
				src = w.visual.global_position + xf.basis.x * (-0.12 if w.left else 0.12)
				hub_axis = xf.basis.x * (-1.0 if w.left else 1.0)
		elif kind == "pipe":
			src = xf * Vector3(0.4, -0.25, 1.6)
		_launch(i, kind, src, vel, d, strength, hub_axis, foe)
		made += 1
	parts_thrown += made
	if made > 0:
		Sfx.at("clank", at, -6.0 + 3.0 * minf(strength, 2.0), 0.15, 0.06)
	_puff(at + Vector3.DOWN * 0.4, clampf(0.6 + strength * 0.4, 0.6, 1.6))


func _nearest_wheel(car: BBVehicle, at: Vector3) -> BBVehicle.Wheel:
	var best: BBVehicle.Wheel = null
	var bd := INF
	for w in car.wheels:
		if w.lost or w.visual == null or not w.visual.visible:
			continue
		var dd := w.visual.global_position.distance_squared_to(at)
		if dd < bd:
			bd = dd
			best = w
	return best


func _launch(i: int, kind: String, at: Vector3, car_vel: Vector3, dir: Vector3, strength: float, axis: Vector3, foe: bool) -> void:
	var rb := _parts[i]
	var mi := rb.get_node("Mesh") as MeshInstance3D
	var cs := rb.get_node("Shape") as CollisionShape3D
	mi.mesh = _meshes[kind]
	mi.scale = Vector3.ONE
	cs.shape = _shapes[kind]
	rb.mass = {"hubcap": 1.5, "mirror": 1.2, "trim": 1.0, "plate": 0.6, "lamp": 1.6, "pipe": 7.0}.get(kind, 2.0)
	rb.freeze = false
	rb.visible = true
	var side := Vector3(-dir.z, 0.0, dir.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
	var basis := Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU))
	var lin := car_vel * _rng.randf_range(0.55, 0.9) + dir * _rng.randf_range(2.0, 5.0) * strength \
		+ side * _rng.randf_range(0.5, 2.5) + Vector3.UP * _rng.randf_range(2.5, 5.5) * clampf(strength, 0.6, 1.8)
	var ang := Vector3(_rng.randf_range(-14, 14), _rng.randf_range(-14, 14), _rng.randf_range(-14, 14))
	if kind == "hubcap":
		# A hubcap pops off on edge and rolls away down the road, wobbling, before it falls flat.
		var ax := axis.normalized() if axis.length() > 0.1 else Vector3.RIGHT
		var fwd := car_vel
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 1.0 else ax.cross(Vector3.UP).normalized()
		basis = Basis(ax.cross(fwd).normalized(), ax, fwd).orthonormalized()
		lin = car_vel * _rng.randf_range(0.75, 0.95) + ax * _rng.randf_range(2.0, 4.0) + Vector3.UP * _rng.randf_range(0.8, 2.0)
		ang = ax * (lin.length() / 0.19) * (1.0 if _rng.randf() < 0.5 else -1.0) * 0.8
	rb.global_transform = Transform3D(basis.orthonormalized(), at)
	rb.linear_velocity = lin
	rb.angular_velocity = ang
	_part_t[i] = 0.0
	if foe:
		var tier := maxi(1, int(Game.tier))
		rb.set_meta("scrap", int(round(float(SCRAP.get(kind, 10)) * (1.0 + 0.25 * (tier - 1)))))
		rb.set_meta("scrap_name", NAMES.get(kind, "peça"))
		if not rb.is_in_group("loose_parts"):
			rb.add_to_group("loose_parts")
	elif rb.is_in_group("loose_parts"):
		rb.remove_from_group("loose_parts")


func _puff(pos: Vector3, scale: float) -> void:
	if not pos.is_finite() or _dust.is_empty():
		return
	_dust_i = (_dust_i + 1) % _dust.size()
	var p := _dust[_dust_i]
	p.global_position = pos
	p.scale = Vector3.ONE * scale
	p.restart()


# =============================================================================
# People
# =============================================================================

## Crowd-pose mesh (with knocked/dive/cower/walk clips) for the driver of `car`. Major's men and
## the patrol are warmed at load; street drivers borrow a crowd figure already built for the
## district (no build mid-run).
static func _thrown_mesh_for(team: int, _spec: Dictionary) -> ArrayMesh:
	if _crowd_specs.has(team):
		return _crowd_specs[team]
	var m: ArrayMesh = null
	match team:
		1, 3:
			var sp: Dictionary = PeopleCast.by_name("Homem do Major (driver)").duplicate()
			if not sp.is_empty():
				sp.erase("prop")
				sp["name"] = "thrown_major"
				m = _GPU.mesh(sp, "stand", true, _GPU.CROWD)
				_crowd_specs[1] = m
				_crowd_specs[3] = m
		2:
			var sp2: Dictionary = PeopleCast.by_name("Rádio Patrulha cop").duplicate()
			if not sp2.is_empty():
				sp2.erase("prop")
				sp2["name"] = "thrown_cop"
				m = _GPU.mesh(sp2, "stand", true, _GPU.CROWD)
				_crowd_specs[2] = m
		_:
			for k in _GPU._cache:
				var cm := _GPU._cache[k] as ArrayMesh
				if cm and (cm.get_meta("clips", {}) as Dictionary).has("knocked") and str(k).begins_with("crowd_"):
					return cm
	return m


func _on_wreck(car: Node3D) -> void:
	var v := car as BBVehicle
	if v == null or Feel.is_player(v) or v.team == 0:
		return                              # Juca, Chico and the crew are never thrown
	if v.has_meta("bed_gunner"):
		# The tank goes up under him: up and out over the side the blow came from.
		var hd0: Vector3 = v.get("_hit_dir")
		var out := -hd0 if hd0.length() > 0.1 else v.global_transform.basis.x * (1.0 if _rng.randf() < 0.5 else -1.0)
		out.y = 0.0
		throw_gunner(v, out.normalized() * _rng.randf_range(4.0, 7.0) + Vector3.UP * _rng.randf_range(6.0, 9.0))
	if v.model_kind in ["bus", "truck"]:
		return
	var drv := v.get_node_or_null("Driver") as Node3D
	if drv == null or not drv.visible:
		return
	var named := v.has_meta("boss") or str(v.get_meta("driver_id", "")) != ""
	var kmh := v.linear_velocity.length() * 3.6
	var mesh := _thrown_mesh_for(v.team, {})
	if mesh == null:
		return
	# Which door: away from the killing blow (the far side is the one that's still a door).
	var hd: Vector3 = v.get("_hit_dir")
	var right := v.global_transform.basis.x
	var sd := 1.0 if hd.dot(right) <= 0.0 else -1.0
	if hd.length() < 0.1:
		sd = 1.0 if _rng.randf() < 0.5 else -1.0
	if kmh > 45.0 and not named:
		# Thrown out at speed: the door goes and the driver comes out after it.
		_shed_door(v, sd, right * sd * 4.0)
		drv.visible = false
		var vel := v.linear_velocity * 0.85 + right * sd * _rng.randf_range(3.0, 5.5) + Vector3.UP * _rng.randf_range(3.5, 6.0)
		_spawn_body(mesh, drv.global_position + right * sd * 0.6, vel, true, v)
	else:
		# Bails out before the tank goes: door open, a dive clear, then runs for it.
		get_tree().create_timer(_rng.randf_range(0.18, 0.4), false).timeout.connect(_bail_out.bind(v, drv, mesh, sd, true))


## The driver gets out of `v` on side `sd` and runs for it. `door_off` tears the door away (a
## wreck); a scared driver leaving a sound car (traffic moods) just goes.
func _bail_out(v: BBVehicle, drv: Node3D, mesh: ArrayMesh, sd: float, door_off: bool) -> void:
	if not is_instance_valid(v) or not is_instance_valid(drv) or not drv.visible:
		return
	if door_off:
		_shed_door(v, sd, v.global_transform.basis.x * sd * 2.0)
	drv.visible = false
	var out := v.global_transform.basis.x * sd
	out.y = 0.0
	_spawn_bailer(mesh, drv.global_position + out.normalized() * 0.9, out.normalized(), v)


func _shed_door(v: BBVehicle, sd: float, push: Vector3) -> void:
	if v.deform == null:
		return
	var part := "door_r" if sd > 0.0 else "door_l"
	if v.deform.state.has(part) and int(v.deform.state[part]) < 2:
		v.deform.shed(part, push)


func _take_body() -> Dictionary:
	for k in BODIES:
		var i := (_body_i + k) % BODIES
		if _bodies[i].st == OFF:
			_body_i = (i + 1) % BODIES
			return _bodies[i]
	_body_i = (_body_i + 1) % BODIES
	return _bodies[_body_i]


func _body_mesh(b: Dictionary, mesh: ArrayMesh, clip: String, phase := 0.0, rate := 1.0) -> void:
	var mi: MultiMeshInstance3D = b.mi
	var mm := mi.multimesh
	if mm.mesh != mesh:
		mm.instance_count = 0
		mm.mesh = mesh
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		mm.set_instance_color(0, Color.WHITE)
	mm.set_instance_custom_data(0, _GPU.clip_data(mesh, clip, phase, rate))
	b.mesh = mesh


func _spawn_body(mesh: ArrayMesh, at: Vector3, vel: Vector3, gore: bool, from: Node3D) -> void:
	var b := _take_body()
	_body_mesh(b, mesh, "knocked", 0.0, 0.8)
	var mi: MultiMeshInstance3D = b.mi
	mi.visible = true
	mi.global_position = at + Vector3.DOWN * 0.6
	b.c = at
	b.st = FLY
	b.t = 0.0
	b.vel = vel
	b.spin_axis = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 0.3), _rng.randf_range(-1, 1)).normalized()
	b.spin = _rng.randf_range(7.0, 13.0)
	b.rot = Basis(Vector3.UP, atan2(-vel.x, -vel.z) + PI)
	b.gore = gore and GORE
	b.from = from
	b.stain = null
	bodies_thrown += 1
	Sfx.at("impact", at, -6.0, 0.15, 0.05)


func _spawn_bailer(mesh: ArrayMesh, at: Vector3, out: Vector3, from: Node3D) -> void:
	var b := _take_body()
	_body_mesh(b, mesh, "dive", -0.05)
	var mi: MultiMeshInstance3D = b.mi
	mi.visible = true
	var ground := _ground(at + Vector3.UP * 1.0, 3.0, from)
	b.st = DIVE
	b.t = 0.0
	b.from_pos = Vector3(at.x, ground, at.z)
	b.to_pos = b.from_pos + out * _rng.randf_range(2.6, 3.6)
	b.dir = out
	b.rot = Basis(Vector3.UP, atan2(-out.x, -out.z))
	b.vel = Vector3.ZERO
	b.from = from
	b.gore = false
	b.stain = null
	mi.global_transform = Transform3D(b.rot, b.from_pos)
	bailed += 1


func _ground(from: Vector3, depth: float, exclude: Node3D = null) -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * depth, 1)
	if exclude is CollisionObject3D:
		q.exclude = [(exclude as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(q)
	return (hit.position as Vector3).y if not hit.is_empty() else from.y - depth * 0.6


func _step_body(b: Dictionary, delta: float) -> void:
	var mi: MultiMeshInstance3D = b.mi
	b.t = float(b.t) + delta
	match int(b.st):
		FLY:
			var v: Vector3 = b.vel
			v.y -= 16.0 * delta
			var p: Vector3 = b.c                              # the body's middle (tumbles about it)
			var np := p + v * delta
			var space := get_world_3d().direct_space_state
			var q := PhysicsRayQueryParameters3D.create(p, np + Vector3.DOWN * 0.35, 1)
			var src: Node3D = b.from
			if float(b.t) < 0.35 and src is CollisionObject3D and is_instance_valid(src):
				q.exclude = [(src as CollisionObject3D).get_rid()]
			var hit := space.intersect_ray(q)
			b.rot = (Basis(b.spin_axis, float(b.spin) * delta) * (b.rot as Basis)).orthonormalized()
			if not hit.is_empty():
				var n: Vector3 = hit.normal
				var hp: Vector3 = hit.position
				if n.y < 0.55:
					# A wall or a car side: bounce off it, lose most of the speed.
					v = v.bounce(n) * 0.3
					np = hp + n * 0.3
				else:
					var down := -v.y
					Sfx.at("impact", hp, linear_to_db(clampf(down / 10.0, 0.2, 1.0)) - 4.0, 0.2, 0.04)
					_puff(hp + Vector3.UP * 0.1, 0.7)
					if down > 6.0 and float(b.t) < 2.5:
						# A hard landing bounces once, tumbling.
						v.y = down * 0.32
						v.x *= 0.6
						v.z *= 0.6
						np = hp + Vector3.UP * 0.62
						b.spin = float(b.spin) * 0.6
					else:
						b.st = SLIDE
						b.t = 0.0
						var flat := v
						flat.y = 0.0
						b.vel = flat * 0.55
						var yaw := atan2(-flat.x, -flat.z) if flat.length() > 0.3 else 0.0
						b.rot = Basis(Vector3.UP, yaw + PI)       # thrown backwards: feet trail
						mi.global_transform = Transform3D(b.rot, hp)
						# The clip lies them down from here (late in "knocked").
						_body_mesh(b, b.mesh, "knocked", 0.75, 1.0)
						return
			b.vel = v
			b.c = np
			mi.global_transform = Transform3D(b.rot, np - (b.rot as Basis) * Vector3.UP * 0.6)
			if float(b.t) > 6.0:
				b.st = LIE
		SLIDE:
			var v2: Vector3 = b.vel
			v2 = v2.move_toward(Vector3.ZERO, 14.0 * delta)
			b.vel = v2
			mi.global_position += v2 * delta
			if v2.length() < 0.05:
				b.st = LIE
				b.t = 0.0
				if b.gore:
					_stain_at(b, mi.global_position)
		LIE:
			var s: MeshInstance3D = b.get("stain")
			if s and is_instance_valid(s) and s.visible:
				s.scale = s.scale.lerp(Vector3.ONE * 1.25, clampf(delta * 0.4, 0.0, 1.0))
			if float(b.t) > BODY_LIFE:
				_retire(b)
		DIVE:
			var k := clampf(float(b.t) / 0.55, 0.0, 1.0)
			var e := 1.0 - pow(1.0 - k, 2.0)
			var pos: Vector3 = (b.from_pos as Vector3).lerp(b.to_pos, e)
			pos.y += sin(k * PI) * 0.45
			mi.global_transform = Transform3D(b.rot, pos)
			if float(b.t) > 2.6:
				b.st = RUN
				b.t = 0.0
				_body_mesh(b, b.mesh, "walk", 0.0, 2.1)
		RUN:
			# Away from the burning car, flat out, then gone round the corner (fades at the end).
			var dir: Vector3 = b.dir
			mi.global_position += dir * 4.6 * delta
			if float(b.t) > 7.0:
				_retire(b)
		COWER:
			if float(b.t) > 1.2:
				b.st = RUN
				b.t = 0.0
				_body_mesh(b, b.mesh, "walk", 0.0, 2.1)


func _stain_at(b: Dictionary, at: Vector3) -> void:
	if _stains.is_empty():
		return
	_stain_i = (_stain_i + 1) % _stains.size()
	var s := _stains[_stain_i]
	s.visible = true
	s.scale = Vector3.ONE * 0.3
	s.global_position = at + Vector3.UP * 0.025
	s.rotation.y = _rng.randf() * TAU
	b.stain = s


func _retire(b: Dictionary) -> void:
	b.st = OFF
	(b.mi as MultiMeshInstance3D).visible = false
	var s: MeshInstance3D = b.get("stain")
	if s and is_instance_valid(s):
		s.visible = false
	b.stain = null


func _blast_bodies(pos: Vector3, r: float) -> void:
	for b in _bodies:
		if int(b.st) in [OFF, FLY]:
			continue
		var mi: MultiMeshInstance3D = b.mi
		var rel := mi.global_position - pos
		var d := rel.length()
		if d > r:
			continue
		rel.y = 0.0
		var out := rel.normalized() if rel.length() > 0.1 else Vector3.RIGHT
		var k := 1.0 - d / r
		b.st = FLY
		b.t = 0.0
		b.c = mi.global_position + Vector3.UP * 0.6
		b.vel = out * (4.0 + 7.0 * k) + Vector3.UP * (3.5 + 5.0 * k)
		b.spin_axis = out.cross(Vector3.UP).normalized()
		b.spin = 6.0 + 6.0 * k
		b.gore = GORE
		b.rot = mi.global_transform.basis.orthonormalized()
		b.from = null
		_body_mesh(b, b.mesh, "knocked", 0.0, 0.8)
		var s: MeshInstance3D = b.get("stain")
		if s and is_instance_valid(s):
			s.visible = false
		b.stain = null
