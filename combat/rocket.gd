class_name Rocket
extends Node3D
## An unguided rocket from the roof pod: flies straight and fast with a smoke trail, and
## explodes on the first thing it touches (or at the end of its range) with splash damage.

const SPEED := 95.0
const RANGE := 320.0
const SPLASH := 5.5
const DAMAGE := 70.0

var shooter: BBVehicle
var dir := Vector3.FORWARD
var target: Node3D = null          ## locked (a car or a helicopter): curves toward it at TURN deg/s after a short boost
var exclude: Array[RID] = []
var damage_mult := 1.0       ## bodies the rocket passes through (the helicopter that fired it)
const TURN := 40.0
var _flown := 0.0


func _ready() -> void:
	var body := MeshInstance3D.new()
	body.mesh = GunArt.rocket_round()      # Gun Art Bible v1: finned 8-sided round
	add_child(body)
	var flame := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.16, 0.16, 0.25)
	flame.mesh = fm
	flame.material_override = Effects.glow(Color(1.0, 0.6, 0.15))
	flame.position.z = 0.42
	add_child(flame)
	var trail := CPUParticles3D.new()
	trail.amount = 30
	trail.lifetime = 0.9
	trail.local_coords = false
	trail.direction = Vector3.BACK
	trail.spread = 10.0
	trail.initial_velocity_min = 0.5
	trail.initial_velocity_max = 1.5
	trail.gravity = Vector3(0, 0.4, 0)
	trail.scale_amount_min = 0.4
	trail.scale_amount_max = 0.8
	var tm := BoxMesh.new()
	tm.size = Vector3.ONE * 0.5
	trail.mesh = tm
	trail.material_override = RetroMaterials.solid(Color(0.80, 0.80, 0.78))
	trail.position.z = 0.5
	add_child(trail)
	look_at(global_position + dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)


func _physics_process(delta: float) -> void:
	if target and is_instance_valid(target) and not bool(target.get("is_wrecked")) and _flown > 12.0:
		var want := (target.global_position + Vector3.UP * 0.4 - global_position).normalized()
		var ang := dir.angle_to(want)
		if ang > 0.001:
			dir = dir.slerp(want, minf(1.0, deg_to_rad(TURN) * delta / ang)).normalized()
			look_at(global_position + dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
	var step := SPEED * delta
	var from := global_position
	var to := from + dir * step
	var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 2 | 4)
	var ex: Array[RID] = exclude.duplicate()
	if shooter and is_instance_valid(shooter):
		ex.append(shooter.get_rid())
	q.exclude = ex
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		_explode(hit.position)
		return
	global_position = to
	_flown += step
	dir = (dir + Vector3.DOWN * 0.012 * delta).normalized()
	if _flown > RANGE:
		_explode(global_position)


func _explode(at: Vector3) -> void:
	var world := get_parent()
	Effects.explosion(world, at, 0.8)
	Sfx.at("explosion", at, -2.0, 0.1)
	for v in get_tree().get_nodes_in_group("vehicles"):
		var car := v as BBVehicle
		if car == null or car.is_wrecked:
			continue
		var d := car.global_position.distance_to(at)
		if d > SPLASH + 2.0:
			continue
		var k := clampf(1.0 - maxf(0.0, d - 1.5) / SPLASH, 0.0, 1.0)
		if car != shooter or d < 3.0:
			car.apply_hit(DAMAGE * k * damage_mult, at, shooter, false, true)
			for i in car.wheels.size():
				var wd := car.wheel_centre(car.wheels[i]).distance_to(at)
				if wd < 2.2:
					car.hit_tyre(i, DAMAGE * 0.35 * (1.0 - wd / 2.2), at, shooter)
			var push := (car.global_position - at).normalized() + Vector3.UP * 0.5
			car.apply_impulse(push * car.mass * 3.5 * k, at - car.global_position)
	# The player's rockets splash a helicopter too (a near miss under the skids still counts).
	if shooter:
		for h in get_tree().get_nodes_in_group("helicopters"):
			var heli := h as Helicopter
			var hd := (heli.global_position + Vector3.UP * 1.2).distance_to(at)
			if hd < SPLASH + 3.0:
				heli.apply_hit(DAMAGE * clampf(1.0 - maxf(0.0, hd - 2.5) / SPLASH, 0.0, 1.0), at, shooter, false, true)
	queue_free()
