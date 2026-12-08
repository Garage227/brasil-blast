extends "res://tools/deform_shots.gd"
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility res://tools/seat_shots.tscn -- --out=DIR
## Seats and occupants seen through the glass (playtest 2026-12-08: "Car seat"): the chase
## view through the rear glass, a side look, a traffic car, and the cockpit's seat edges.


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		if a.begins_with("--only="):
			only = a.substr(7)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.save_path = "user://save_shots.json"
	Game.reset_new_game()
	Game.tier = 1
	var g := await _run("aterro_intercept")
	var r: RunController = g.world
	await _frames(5)
	var p: BBVehicle = r.player
	p.freeze = true
	var e := _parked(r, "sedan", r.district.offset_of(p.global_position) + 9.0, 1.75)
	await _frames(10)
	for car in [p, e]:
		var d := car.get_node_or_null("Driver") as MeshInstance3D
		if d:
			print("FIT %s kind=%s pos=%s sc=%.2f dims=%s layers=%d" % [car.name, car.model_kind, d.position, d.scale.x, Occupants._person_dims(d.mesh), d.layers])
	var game_cam := r.get_viewport().get_camera_3d()
	r.cams.process_mode = Node.PROCESS_MODE_DISABLED
	var cam := Camera3D.new()
	cam.cull_mask = game_cam.cull_mask if game_cam else cam.cull_mask
	cam.fov = 50.0
	r.add_child(cam)
	cam.current = true
	var shots := {
		"seat_chase": [Vector3(0, 2.4, 5.2), Vector3(0, 0.9, 0.2), p],
		"seat_rear_close": [Vector3(0, 2.0, 3.4), Vector3(0, 0.8, 0.0), p],
		"seat_side": [Vector3(-3.4, 1.6, 0.0), Vector3(0, 0.8, 0.0), p],
		"seat_top": [Vector3(0.6, 4.2, 1.2), Vector3(0, 0.6, 0.0), p],
		"seat_inside": [Vector3(0.1, 1.05, 1.5), Vector3(-0.3, 0.75, -0.4), p],
		"seat_inside_side": [Vector3(0.75, 1.0, 0.2), Vector3(-0.4, 0.7, 0.2), p],
		"seat_enemy": [Vector3(-2.2, 2.2, 4.4), Vector3(0, 0.8, 0.0), e],
	}
	for n in shots:
		if only != "" and not n in only.split(","):
			continue
		var s: Array = shots[n]
		var car: Node3D = s[2]
		cam.global_position = car.global_transform * (s[0] as Vector3)
		cam.look_at(car.global_transform * (s[1] as Vector3), Vector3.UP)
		cam.make_current()
		await _frames(4)
		await _shot(n)
	# The same views with the body hidden: the cabin pieces and the figure on their own.
	for car: BBVehicle in [p, e]:
		var mdl := car.get_node_or_null("Model") as Node3D
		if mdl:
			mdl.visible = false
	for n in ["seat_rear_close", "seat_side", "seat_enemy"]:
		if only != "" and not (n + "_bare") in only.split(","):
			continue
		var s: Array = shots[n]
		var car: Node3D = s[2]
		cam.global_position = car.global_transform * (s[0] as Vector3)
		cam.look_at(car.global_transform * (s[1] as Vector3), Vector3.UP)
		await _frames(4)
		await _shot(n + "_bare")
	for car: BBVehicle in [p, e]:
		var mdl := car.get_node_or_null("Model") as Node3D
		if mdl:
			mdl.visible = true
	if only == "" or "seat_cockpit" in only.split(","):
		cam.current = false
		r.cams.process_mode = Node.PROCESS_MODE_INHERIT
		r.cams.set_mode(CarCameras.Mode.COCKPIT)
		await _frames(6)
		await _shot("seat_cockpit")
	get_tree().quit()
