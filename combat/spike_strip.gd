class_name SpikeStrip
extends Node3D
## Police stinger laid across a lane at a roadblock. Rolling over it shreds the tyres that touch.

const LENGTH := 4.2

var _used := {}


func _ready() -> void:
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(LENGTH, 0.05, 0.35)
	base.mesh = bm
	base.material_override = RetroMaterials.solid(Color(0.15, 0.15, 0.15))
	base.position.y = 0.03
	add_child(base)
	for i in 14:
		var s := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.05, 0.12, 0.05)
		s.mesh = sm
		s.material_override = RetroMaterials.solid(Color(0.75, 0.75, 0.72))
		s.position = Vector3(-LENGTH * 0.5 + 0.15 + i * (LENGTH - 0.3) / 13.0, 0.1, (0.08 if i % 2 == 0 else -0.08))
		add_child(s)
	for e in [-1.0, 1.0]:
		var c := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.25, 0.25, 0.25)
		c.mesh = cm
		c.material_override = RetroMaterials.solid(Color(0.95, 0.75, 0.1))
		c.position = Vector3(e * LENGTH * 0.5, 0.12, 0)
		add_child(c)


func _physics_process(_delta: float) -> void:
	var inv := global_transform.affine_inverse()
	for v in get_tree().get_nodes_in_group("vehicles"):
		var car := v as BBVehicle
		if car == null or car.is_wrecked or car.team == 2:
			continue
		for w in car.wheels:
			if not w.grounded or _used.has([car, w.id]):
				continue
			var l: Vector3 = inv * w.contact
			if absf(l.x) < LENGTH * 0.5 and absf(l.z) < 0.4 and absf(l.y) < 0.6:
				_used[[car, w.id]] = true
				car.damage_part("tyre_" + w.id, 85.0)
				Sfx.at("bullet_hit", w.contact, -2.0, 0.2)
				Effects.sparks(get_parent(), w.contact, true)
				if car.team == 0 and car.has_signal("spiked"):
					car.emit_signal("spiked")
