class_name Estrepes
extends Node3D
## A chain of welded caltrops dropped from the rear hopper (Gun Art Bible v1, 2026-12-06).
## Lies across the lane; every tyre that rolls over it loses 85 points, once per strip.
## The car that dropped it is safe for OWNER_SAFE seconds while it drives clear.

const LENGTH := 4.2
const LIFETIME := 40.0
const OWNER_SAFE := 2.5
const TYRE_DAMAGE := 85.0

var owner_vehicle: BBVehicle
var width := LENGTH
var _age := 0.0
var _used := {}


func _ready() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = GunArt.caltrop()
	var n := int(width / 0.22)
	mm.instance_count = n
	var rng := RandomNumberGenerator.new()
	rng.seed = get_instance_id()
	for i in n:
		var x := -width * 0.5 + (i + 0.5) * width / n
		var b := Basis(Vector3.UP, rng.randf() * TAU)
		mm.set_instance_transform(i, Transform3D(b, Vector3(x, 0.0, rng.randf_range(-0.15, 0.15))))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	add_child(mi)
	# The chain and the hazard tags at each end.
	var chain := CarParts.MB.new()
	GunArt.tube(chain, LoftCar.solid(Color(0.12, 0.12, 0.11), PixelPaint.CHROME), Vector3(-width * 0.5, 0.02, 0), Vector3(width * 0.5, 0.02, 0), 0.012, 0.012, 5)
	for e: float in [-1.0, 1.0]:
		GunArt.box(chain, LoftCar.solid(GunArt.HAZARD), Vector3(e * width * 0.5, 0.06, 0), Vector3(0.10, 0.10, 0.10))
	add_child(GunArt.node(chain, "Chain"))


func _physics_process(delta: float) -> void:
	_age += delta
	if _age > LIFETIME:
		queue_free()
		return
	var inv := global_transform.affine_inverse()
	for v in get_tree().get_nodes_in_group("vehicles"):
		var car := v as BBVehicle
		if car == null or car.is_wrecked:
			continue
		if car == owner_vehicle and _age < OWNER_SAFE:
			continue
		if car.global_position.distance_to(global_position) > width + 4.0:
			continue
		for i in car.wheels.size():
			var w = car.wheels[i]
			if not w.grounded or _used.has([car, i]):
				continue
			var l: Vector3 = inv * w.contact
			if absf(l.x) < width * 0.5 and absf(l.z) < 0.45 and absf(l.y) < 0.6:
				_used[[car, i]] = true
				car.hit_tyre(i, TYRE_DAMAGE, w.contact, owner_vehicle if owner_vehicle and is_instance_valid(owner_vehicle) else null)
				Effects.sparks(get_parent(), w.contact, true)
