class_name Mine
extends Node3D
## A rear-dropped mine. Goes off when any car rolls over it (the owner too, once it has driven
## clear) and hurts every car in the blast, the one that dropped it included.
##
## Close-range rules (Daniel 2026-12-09: "if car is too close sometimes mines dont blow"):
##  - contact is tested against each car's footprint, not only its centre, so a mine under a
##    bumper or a wheel counts;
##  - a car that touches the mine while it is still arming lights the fuse: it goes off the
##    moment it arms, wherever that car has got to (a tailgater no longer rolls over it unharmed);
##  - a mine dropped onto a tailgater's bonnet is put on the road under it and fused at once.
## Blast: every car in the radius is hurt, the dropper too (bumper to bumper its tail takes a
## big share). Falloff by centre distance as before, or by nearest body edge for long vehicles.

const ARM_TIME := 0.2          ## settle on the road (was 0.6 s: a car 1-15 m behind crossed it unarmed)
const OWNER_SAFE := 2.5
const OWNER_CLEAR := 1.5       ## the owner must have got this far off it before it can trigger it
const TRIGGER_RADIUS := 3.2    ## centre distance (kept from the original tuning)
const TRIGGER_MARGIN := 0.6    ## or this close to the car's footprint
const BLAST_RADIUS := 8.0
const SPLASH_MAX := 0.7        ## edge splash: share at the body edge, falling off with distance²
const BLAST_DAMAGE := 95.0
const LIFETIME := 90.0

## A detonation caught a car other than the owner (the HUD says so).
signal mine_hit(car: BBVehicle)

var owner_vehicle: BBVehicle
var damage_mult := 1.0      ## garage Mk III (Arsenal.MK)
var fuse_car: BBVehicle     ## a car that touched it while arming: blows on arm
var _age := 0.0
var _owner_clear := false
var _blink: MeshInstance3D


func _ready() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = GunArt.mine_body()          # Gun Art Bible v1: faceted disc, stencil ring
	add_child(mi)
	_blink = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.07
	_blink.mesh = bm
	_blink.material_override = Effects.glow(Color(1, 0.1, 0.05))
	_blink.position.y = 0.16
	_blink.scale = Vector3.ONE * 1.6
	add_child(_blink)


## Distance (m, horizontal plane of the car) from a world point to the car's footprint box.
## 0 when the point is under the car.
static func edge_distance(car: BBVehicle, world_point: Vector3) -> float:
	var l := car.global_transform.affine_inverse() * world_point
	var hx := car.tuning.size.x * 0.5
	var hz := car.tuning.size.z * 0.5
	var dx := maxf(absf(l.x) - hx, 0.0)
	var dz := maxf(absf(l.z) - hz, 0.0)
	var dy := maxf(absf(l.y) - 2.0, 0.0)      # under the floor or on the roof both count
	return sqrt(dx * dx + dz * dz + dy * dy)


func _touches(car: BBVehicle) -> bool:
	if car.global_position.distance_to(global_position) < TRIGGER_RADIUS:
		return true
	return edge_distance(car, global_position) < TRIGGER_MARGIN


func _physics_process(delta: float) -> void:
	_age += delta
	_blink.visible = fmod(_age, 0.5) < 0.2 and _age > ARM_TIME
	if _age > LIFETIME:
		queue_free()
		return
	if not _owner_clear and (owner_vehicle == null or not is_instance_valid(owner_vehicle)
			or edge_distance(owner_vehicle, global_position) > OWNER_CLEAR):
		_owner_clear = true
	for v in get_tree().get_nodes_in_group("vehicles"):
		var car := v as BBVehicle
		if car == null or car.is_wrecked:
			continue
		if car == owner_vehicle and (_age < OWNER_SAFE or not _owner_clear):
			continue
		if _touches(car):
			if _age >= ARM_TIME:
				detonate()
				return
			if fuse_car == null:
				fuse_car = car
	if fuse_car != null and _age >= ARM_TIME:
		detonate()


func detonate() -> void:
	var pos := global_position
	for v in get_tree().get_nodes_in_group("vehicles"):
		var car := v as BBVehicle
		if car == null or not is_instance_valid(car):
			continue
		# Original falloff from the car's centre (balance unchanged), or splash from its nearest
		# body edge, whichever is bigger: a bus or truck nosed up to the blast still gets it.
		var d := edge_distance(car, pos)
		var dc := car.global_position.distance_to(pos)
		if d >= BLAST_RADIUS and dc >= BLAST_RADIUS:
			continue
		var f := clampf(1.0 - d / BLAST_RADIUS, 0.0, 1.0)
		var k := maxf(clampf(1.0 - dc / BLAST_RADIUS, 0.0, 1.0), SPLASH_MAX * f * f)
		# From underneath: the plates only take a third of it (apply_hit's blast flag).
		car.apply_hit(BLAST_DAMAGE * damage_mult * k, pos, owner_vehicle, false, true)
		for i in car.wheels.size():
			var wd := car.wheel_centre(car.wheels[i]).distance_to(pos)
			if wd < 2.6:
				car.hit_tyre(i, BLAST_DAMAGE * damage_mult * 0.5 * (1.0 - wd / 2.6), pos, owner_vehicle)
		var push := (car.global_position - pos + Vector3.UP * 3.0).normalized()
		car.apply_impulse(push * car.mass * 7.5 * k, Vector3(randf_range(-0.6, 0.6), -0.3, randf_range(-1, 1)))
		# Kill most of its speed too, so a chaser visibly drops back.
		if car != owner_vehicle:
			car.linear_velocity *= 1.0 - 0.45 * k
			mine_hit.emit(car)
	Effects.explosion(get_parent(), pos, 0.9)
	queue_free()
