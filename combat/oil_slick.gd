class_name OilSlick
extends Node3D
## A puddle of oil poured from the rear. Any car whose wheels cross it loses most of its grip
## for a moment (BBVehicle.oil_until_ms), the owner included once it has driven clear.

const SIZE := Vector2(4.4, 8.0)          ## width, length (m)
const LIFETIME := 45.0
const GRIP := 0.28

var owner_vehicle: BBVehicle
var _age := 0.0


func _ready() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = SIZE
	mi.mesh = pm
	mi.material_override = RetroMaterials.solid(Color(0.03, 0.03, 0.04))
	mi.position.y = 0.025
	add_child(mi)
	# A few blobs at the edge so it reads as a spill, not a rectangle.
	for i in 6:
		var b := MeshInstance3D.new()
		var bp := PlaneMesh.new()
		bp.size = Vector2(randf_range(1.0, 2.2), randf_range(1.0, 2.2))
		b.mesh = bp
		b.material_override = mi.material_override
		b.position = Vector3(randf_range(-1, 1) * SIZE.x * 0.55, 0.026, randf_range(-1, 1) * SIZE.y * 0.5)
		add_child(b)
	# A sheen strip that catches the light.
	var s := MeshInstance3D.new()
	var sp := PlaneMesh.new()
	sp.size = Vector2(SIZE.x * 0.5, 0.25)
	s.mesh = sp
	s.material_override = RetroMaterials.solid(Color(0.25, 0.22, 0.35))
	s.position = Vector3(0.4, 0.03, -1.0)
	add_child(s)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age > LIFETIME:
		queue_free()
		return
	var inv := global_transform.affine_inverse()
	var now := Time.get_ticks_msec()
	for v in get_tree().get_nodes_in_group("vehicles"):
		var car := v as BBVehicle
		if car == null or car.is_wrecked:
			continue
		if car == owner_vehicle and _age < 2.5:
			continue
		var l: Vector3 = inv * car.global_position
		if absf(l.x) < SIZE.x * 0.5 + 0.6 and absf(l.z) < SIZE.y * 0.5 + 1.5 and absf(l.y) < 2.0:
			car.oil_until_ms = now + 900
