class_name SmokeScreen
extends Node3D
## A thick grey wall laid behind a car for a few seconds. Drivers inside it can't see to aim
## and ease off; the cloud is also a wall for line-of-sight checks (SmokeScreen.blocks).

const EMIT_TIME := 4.0
const LIFETIME := 14.0
const RADIUS := 7.0

static var puffs: Array = []             ## [Vector3, expires_ms]

var source: BBVehicle
var emit_mult := 1.0         ## garage Mk III: a longer wall
var _age := 0.0
var _p: CPUParticles3D
var _drop := 0.0


func _ready() -> void:
	_p = CPUParticles3D.new()
	_p.amount = 70
	_p.lifetime = LIFETIME - EMIT_TIME
	_p.local_coords = false
	_p.direction = Vector3.UP
	_p.spread = 70.0
	_p.initial_velocity_min = 0.5
	_p.initial_velocity_max = 2.0
	_p.gravity = Vector3(0, 0.15, 0)
	_p.damping_min = 0.6
	_p.damping_max = 1.0
	_p.scale_amount_min = 2.0
	_p.scale_amount_max = 3.4
	var c := Curve.new()
	c.add_point(Vector2(0, 0.5))
	c.add_point(Vector2(0.3, 1.0))
	c.add_point(Vector2(1, 1.3))
	_p.scale_amount_curve = c
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 1.6
	_p.mesh = bm
	_p.material_override = RetroMaterials.solid(Color(0.72, 0.72, 0.70))
	add_child(_p)


func _physics_process(delta: float) -> void:
	_age += delta
	if source and is_instance_valid(source) and _age < EMIT_TIME * emit_mult:
		var t := source.tuning
		global_position = source.global_transform * Vector3(0, -t.com_height + 0.6, t.size.z * 0.5 + 0.8)
		_drop -= delta
		if _drop <= 0.0:
			_drop = 0.2
			puffs.append([global_position, Time.get_ticks_msec() + int((LIFETIME - _age) * 1000.0)])
	else:
		_p.emitting = false
	if _age > LIFETIME + EMIT_TIME * (emit_mult - 1.0):
		queue_free()


static func _prune() -> void:
	var now := Time.get_ticks_msec()
	puffs = puffs.filter(func(p): return p[1] > now)


## Is this point inside the smoke?
static func inside(pos: Vector3) -> bool:
	_prune()
	for p in puffs:
		if (p[0] as Vector3).distance_to(pos) < RADIUS:
			return true
	return false


## Does the smoke stand between a and b?
static func blocks(a: Vector3, b: Vector3) -> bool:
	_prune()
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.01:
		return false
	for p in puffs:
		var t := clampf((p[0] - a).dot(ab) / l2, 0.0, 1.0)
		if (a + ab * t).distance_to(p[0]) < RADIUS * 0.8:
			return true
	return false
