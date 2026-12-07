class_name Mine
extends Node3D
## A rear-dropped mine. Arms after a moment, goes off when any car rolls over it
## (the owner too, once it has driven clear), and damages everything within its blast.

const ARM_TIME := 0.6
const OWNER_SAFE := 2.5
const TRIGGER_RADIUS := 3.2
const BLAST_RADIUS := 8.0
const BLAST_DAMAGE := 95.0
const LIFETIME := 90.0

## A detonation caught a car other than the owner (the HUD says so).
signal mine_hit(car: BBVehicle)

var owner_vehicle: BBVehicle
var damage_mult := 1.0      ## garage Mk III (Arsenal.MK)
var _age := 0.0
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


func _physics_process(delta: float) -> void:
	_age += delta
	_blink.visible = fmod(_age, 0.5) < 0.2 and _age > ARM_TIME
	if _age > LIFETIME:
		queue_free()
		return
	if _age < ARM_TIME:
		return
	for v in get_tree().get_nodes_in_group("vehicles"):
		var car := v as BBVehicle
		if car == null or car.is_wrecked:
			continue
		if car == owner_vehicle and _age < OWNER_SAFE:
			continue
		if car.global_position.distance_to(global_position) < TRIGGER_RADIUS:
			detonate()
			return


func detonate() -> void:
	var pos := global_position
	for v in get_tree().get_nodes_in_group("vehicles"):
		var car := v as BBVehicle
		if car == null:
			continue
		var d := car.global_position.distance_to(pos)
		if d < BLAST_RADIUS:
			var k := 1.0 - d / BLAST_RADIUS
			# From underneath: the plates only take a third of it (apply_hit's blast flag).
			car.apply_hit(BLAST_DAMAGE * damage_mult * k, pos, owner_vehicle, false, true)
			for i in car.wheels.size():
				var wd := car.wheel_centre(car.wheels[i]).distance_to(pos)
				if wd < 2.6:
					car.hit_tyre(i, BLAST_DAMAGE * damage_mult * 0.5 * (1.0 - wd / 2.6), pos, owner_vehicle)
			var push := (car.global_position - pos + Vector3.UP * 3.0).normalized()
			car.apply_impulse(push * car.mass * 7.5 * k, Vector3(randf_range(-0.6, 0.6), -0.3, randf_range(-1, 1)))
			# Kill most of its speed too, so a chaser visibly drops back.
			car.linear_velocity *= 1.0 - 0.45 * k
			if car != owner_vehicle:
				mine_hit.emit(car)
	Effects.explosion(get_parent(), pos, 0.9)
	queue_free()
