extends "res://tools/deform_shots.gd"
## godot --headless --fixed-fps 60 res://tools/wheel_test.tscn
## Tyres on the ground (playtest 2026-12-08): for every vehicle kind in traffic and in the
## mission, and for the cutscene stage's parked display cars, the gap between the bottom of each
## wheel mesh and the road under it (collision ray). Positive = floating, negative = sunk.


func _ready() -> void:
	Game.save_path = "user://save_shots.json"
	Game.reset_new_game()
	Game.tier = 1
	var g := await _run("aterro_intercept")
	var r: RunController = g.world
	var p: BBVehicle = r.player
	var s0 := r.district.offset_of(p.global_position)
	var cars: Array = [p]
	var i := 0
	for k in r.traffic.KINDS:
		r.traffic._spawn(s0 + 40.0 + 22.0 * i, false, k, 1.75 if i % 2 == 0 else -1.75)
		i += 1
	for kind in ["sedan", "pickup", "van", "police_sedan"]:
		cars.append(_parked(r, kind, s0 + 40.0 + 22.0 * i, -5.2))
		i += 1
	await _frames(240)
	cars.append_array(r.traffic.cars)
	var space := p.get_world_3d().direct_space_state
	for c in cars:
		if not is_instance_valid(c):
			continue
		var v := c as BBVehicle
		var line := "%-14s" % v.model_kind
		for w in v.wheels:
			var vis := w.visual as Node3D
			var bottom := vis.global_position.y - w.radius
			line += "  %+.3f" % (bottom - _ground(space, vis.global_position, v))
		print("CAR ", line, "  grounded=", v.wheels.map(func(w): return w.grounded))
	# The stage's display cars: wheels at root height r, root on frame_at(s, lat, 0).
	for kind in ["truck", "bus", "sedan", "wagon", "blindado", "coupe", "van"]:
		var d := CarArt.display(kind, Color(0.3, 0.3, 0.3))
		r.add_child(d)
		d.global_transform = r.district.frame_at(s0 + 300.0, -(District.ROAD_HALF - 1.3), 0.0)
		await _frames(2)
		var line := "%-14s" % kind
		for w in d.get_children():
			if w is MeshInstance3D and w.name != "Model":
				var aabb: AABB = (w as MeshInstance3D).get_aabb()
				var bottom := (w as MeshInstance3D).global_position.y - aabb.size.y * 0.5
				line += "  %+.3f" % (bottom - _ground(space, (w as Node3D).global_position, null))
		var body := (d.get_node("Model") as MeshInstance3D)
		print("STAGE ", line, "  body_min_y=%.3f" % body.get_aabb().position.y)
		d.queue_free()
	get_tree().quit()


func _ground(space: PhysicsDirectSpaceState3D, at: Vector3, skip: BBVehicle) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 6.0)
	if skip:
		q.exclude = [skip.get_rid()]
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	return float(hit.position.y) if hit else NAN
