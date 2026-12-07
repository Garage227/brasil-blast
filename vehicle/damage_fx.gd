class_name DamageFX
extends Node3D
## What damage looks like on a car: bullet holes and scrapes where it was hit, armour plates
## that fly off when a facing is shot through (leaving bare grey metal), and an engine that
## steams, then smokes black, then burns as the engine and chassis go.
## Reads the car's condition, so damage carried over from the last job shows at the start.

const MAX_HOLES := 28

var car: BBVehicle
var _holes: Array[Node3D] = []
var _bare := {}                    ## facing -> true once its plates are gone
var _smoke: CPUParticles3D
var _fire: CPUParticles3D
var _stage := -1
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	car = get_parent() as BBVehicle
	_rng.randomize()
	car.hit_taken.connect(_on_hit)
	car.destroyed.connect(_on_destroyed)
	for f in ["front", "rear", "left", "right"]:
		if car.condition.get("armour_" + f, 100.0) <= 0.0 and car.deform == null:
			_bare_panel(f)
	_update_stage()


func _on_destroyed(_by: Node) -> void:
	_clear_engine()


func _on_hit(amount: float, facing: String, _by: Node) -> void:
	if car.is_wrecked:
		_clear_engine()
		return
	if amount >= 3.0:
		_hole(facing, amount)
	# Cars with real bodywork (CarDeform) show bare facings by losing their parts instead.
	if facing != "top" and car.deform == null and car.condition.get("armour_" + facing, 100.0) <= 0.0 and not _bare.has(facing):
		_bare_panel(facing)
		_fling_plate(facing)
	_update_stage()


## 0 fine, 1 steam (engine < 60), 2 black smoke (engine < 30 or chassis < 45), 3 fire (chassis < 22).
func _update_stage() -> void:
	var eng: float = car.condition.get("engine", 100.0)
	var ch: float = car.condition.get("chassis", 100.0)
	var st := 0
	if eng < 60.0:
		st = 1
	if eng < 30.0 or ch < 45.0:
		st = 2
	if ch < 22.0:
		st = 3
	if st == _stage or car.is_wrecked:
		return
	_stage = st
	_clear_engine()
	if st == 0:
		return
	var t := car.tuning
	var front := Vector3(0.0, -t.com_height + minf(t.size.y, 1.6) * 0.62, -t.size.z * 0.5 + 0.8)
	_smoke = _particles(front, Color(0.70, 0.70, 0.68) if st == 1 else Color(0.10, 0.09, 0.09), 16 if st == 1 else 28,
		1.0 if st == 1 else 1.6, 1.4 if st == 1 else 2.6)
	if st == 3:
		_fire = _particles(front + Vector3(0, 0.05, 0.1), Color(1.0, 0.45, 0.08), 24, 1.1, 0.55, true)
		_fire.spread = 30.0


func _clear_engine() -> void:
	for p in [_smoke, _fire]:
		if p and is_instance_valid(p):
			p.queue_free()
	_smoke = null
	_fire = null


func _particles(pos: Vector3, col: Color, n: int, size: float, life: float, glow := false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 18.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.6 if not glow else 1.6
	p.gravity = Vector3(0, 1.2 if not glow else 2.0, 0)
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size
	var c := Curve.new()
	c.add_point(Vector2(0, 0.6 if not glow else 1.0))
	c.add_point(Vector2(1, 2.2 if not glow else 0.1))
	p.scale_amount_curve = c
	# 2026-12-07: the solid box puffs stacked up into a column of black cubes. Smoke now uses the
	# wreck pass's lit faceted blobs with hard colour bands that thin out as they rise.
	p.mesh = Effects.blob()
	p.angular_velocity_min = -30.0
	p.angular_velocity_max = 30.0
	p.particle_flag_rotate_y = true
	if glow:
		p.material_override = Effects.glow(col)
	else:
		# 2026-12-07 (Daniel: still a column of stacked black blobs): smaller puffs, more of them,
		# wider spread and a cross-wind so they billow and drift; charcoal only at the source,
		# warm grey and fading as they rise.
		var c0 := col.lerp(Color(0.16, 0.15, 0.14), 0.5)
		var lit := c0.lightened(0.45)
		p.color_ramp = Effects.ramp([[0.0, Color(c0, 0.8)], [0.25, Color(c0.lerp(lit, 0.4), 0.6)], [0.55, Color(lit, 0.38)], [1.0, Color(lit.lightened(0.1), 0.0)]])
		# Soft round billboards, not faceted blobs (coarse octagons at 3440x1440, 2026-12-07).
		p.mesh = Effects.puff()
		p.material_override = Effects.soft_smoke_mat()
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.amount = n * 2
		p.spread = 38.0
		p.gravity = Vector3(0.9, 0.9, 0.4)
		p.initial_velocity_min = 0.8
		p.initial_velocity_max = 1.8
		p.scale_amount_min = size * 0.25
		p.scale_amount_max = size * 0.55
		var sc := Curve.new()
		sc.add_point(Vector2(0, 0.5))
		sc.add_point(Vector2(1, 3.2))
		p.scale_amount_curve = sc
	p.position = pos
	add_child(p)
	return p


## A bullet impact on the hit facing: a punched hole with a ring of bare steel, laid flat on
## the car's real skin (ray-cast into the body mesh). No hit on the skin = no mark, so nothing
## ever floats off the bodywork (the old version dropped flat boxes on the bounding box, which
## read as black squares on the roof).
func _hole(facing: String, amount: float) -> void:
	var body := GunArt.body_tm(car)
	if body.is_empty():
		return
	var tm: TriangleMesh = body.tm
	var bb: AABB = body.aabb
	var from: Vector3
	var dir: Vector3
	var lo := bb.position
	var hi := bb.end
	var ry := _rng.randf_range(lo.y + (hi.y - lo.y) * 0.25, lo.y + (hi.y - lo.y) * 0.6)
	match facing:
		"left":
			from = Vector3(lo.x - 1.0, ry, _rng.randf_range(lo.z * 0.8, hi.z * 0.8)); dir = Vector3.RIGHT
		"right":
			from = Vector3(hi.x + 1.0, ry, _rng.randf_range(lo.z * 0.8, hi.z * 0.8)); dir = Vector3.LEFT
		"top":
			from = Vector3(_rng.randf_range(lo.x, hi.x) * 0.6, hi.y + 1.0, _rng.randf_range(lo.z, hi.z) * 0.7); dir = Vector3.DOWN
		"front":
			from = Vector3(_rng.randf_range(lo.x, hi.x) * 0.7, ry, lo.z - 1.0); dir = Vector3.BACK
		_:
			from = Vector3(_rng.randf_range(lo.x, hi.x) * 0.7, ry, hi.z + 1.0); dir = Vector3.FORWARD
	var hit := tm.intersect_ray(from, dir)
	if hit.is_empty():
		return
	var n: Vector3 = (hit.normal as Vector3).normalized()
	if n.dot(dir) > 0.0:
		n = -n
	var mi := MeshInstance3D.new()
	mi.mesh = GunArt.impact(clampf(amount * 0.004, 0.025, 0.06))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var up := n
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var fwd := side.cross(up).normalized()
	mi.transform = Transform3D(Basis(side, up, fwd).rotated(up, _rng.randf() * TAU), (hit.position as Vector3) + n * 0.003)
	add_child(mi)
	_holes.append(mi)
	if _holes.size() > MAX_HOLES:
		_holes.pop_front().queue_free()


## Grey bare metal where the armour plates were.
func _bare_panel(facing: String) -> void:
	_bare[facing] = true
	var t := car.tuning
	var h := minf(t.size.y, 1.4) * 0.32
	var y := -t.com_height + 0.35 + h * 0.5
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	match facing:
		"left", "right":
			bm.size = Vector3(0.02, h, t.size.z * 0.62)
			mi.position = Vector3((-1.0 if facing == "left" else 1.0) * (t.size.x * 0.5 + 0.015), y, 0.0)
		_:
			bm.size = Vector3(t.size.x * 0.7, h * 0.8, 0.02)
			mi.position = Vector3(0, y, (-1.0 if facing == "front" else 1.0) * (t.size.z * 0.5 + 0.02))
	mi.mesh = bm
	mi.material_override = RetroMaterials.solid(Color(0.42, 0.42, 0.40))
	add_child(mi)


## The plate itself, spinning off into the road.
func _fling_plate(facing: String) -> void:
	var world := car.get_parent()
	if world == null:
		return
	var t := car.tuning
	var rb := RigidBody3D.new()
	rb.collision_layer = 0
	rb.collision_mask = 1
	rb.mass = 12.0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var sz := Vector3(0.05, 0.45, 1.3) if facing in ["left", "right"] else Vector3(1.1, 0.4, 0.05)
	bs.size = sz
	cs.shape = bs
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = RetroMaterials.solid(car.body_color.darkened(0.15))
	rb.add_child(mi)
	world.add_child(rb)
	var side := {"left": Vector3.LEFT, "right": Vector3.RIGHT, "front": Vector3.FORWARD, "rear": Vector3.BACK, "top": Vector3.UP}.get(facing, Vector3.UP) as Vector3
	var b := car.global_transform.basis
	rb.global_position = car.global_transform * (side * Vector3(t.size.x * 0.55, 0, t.size.z * 0.5) + Vector3(0, 0.1, 0))
	rb.linear_velocity = car.linear_velocity + (b * side) * 5.0 + Vector3.UP * 4.0
	rb.angular_velocity = Vector3(_rng.randf_range(-8, 8), _rng.randf_range(-8, 8), _rng.randf_range(-8, 8))
	Effects.sparks(world, rb.global_position, true)
	Sfx.at("debris", rb.global_position, -6.0, 0.1)
	world.get_tree().create_timer(6.0).timeout.connect(rb.queue_free)
