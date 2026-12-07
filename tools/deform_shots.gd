extends Control
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility res://tools/deform_shots.tscn -- --out=DIR
## Bodywork pass screenshots (2026-12-06): dent and part stages side by side, parts flying off a
## wreck, scrap on the road, and the player's own sprung bonnet from the cockpit.

var out_dir := "user://shots"
var only := ""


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
	Game.tier = 2
	for s in ["stages", "debris", "cockpit", "crash", "surface", "wells"]:
		if only == "" or s in only.split(","):
			await call("_" + s)
	get_tree().quit()


func _run(job: String) -> GameRoot:
	Game.current_job = job
	RunController.force_autoplay = true
	RunController.force_embedded = true
	var g: GameRoot = load("res://mission/run.tscn").instantiate()
	add_child(g)
	await _frames(3)
	var r: RunController = g.world
	r.cams.set_mode(CarCameras.Mode.CHASE)
	if OS.get_environment("SHOT_HUD") != "1" and r.hud:
		r.hud.visible = false
	for e in r.enemies.duplicate():
		r._remove_enemy(e)
	if r.traffic:
		r.traffic.target_count = 0
		for c in r.traffic.cars.duplicate():
			r.traffic._remove(c)
	r.state = "live"
	r.takeover = false
	r.autoplay_guns = false
	r.driver.process_mode = Node.PROCESS_MODE_DISABLED
	Feel._cine_next = 1.0e9
	return g


func _parked(r: RunController, kind: String, s: float, lat: float) -> BBVehicle:
	var e := r._spawn_enemy(kind, s, lat, "target")
	r.ai[e].process_mode = Node.PROCESS_MODE_DISABLED
	e.chassis_hp = 1.0e6
	return e


## Hit a car the way a ram would: a crash hit on a facing, at body height.
func _ram(e: BBVehicle, facing: String, amount: float) -> void:
	var t := e.tuning
	var lp := Vector3(randf_range(-0.4, 0.4), -t.com_height + 0.55, 0.0)
	match facing:
		"front": lp.z = -t.size.z * 0.5
		"rear": lp.z = t.size.z * 0.5
		"left": lp = Vector3(-t.size.x * 0.5, lp.y, randf_range(-0.8, 0.8))
		"right": lp = Vector3(t.size.x * 0.5, lp.y, randf_range(-0.8, 0.8))
	e.apply_hit(amount, e.global_transform * lp, null, true)


func _stage(e: BBVehicle, stage: int) -> void:
	match stage:
		1:
			for f in ["front", "front", "left"]:
				_ram(e, f, 22.0)
		2:
			for f in ["front", "rear", "left", "right"]:
				e.condition["armour_" + f] = 20.0
				_ram(e, f, 24.0)
		3:
			e.condition.chassis = 40.0
			for f in ["front", "rear", "left", "right"]:
				e.condition["armour_" + f] = 0.0
				_ram(e, f, 30.0)
			e.blowout(0, null)
			e.deform.lose_wheel(0)


func _cam(r: RunController, at: Vector3, look: Vector3, fov := 55.0) -> Camera3D:
	var c := Camera3D.new()
	c.fov = fov
	c.cull_mask = 0xFFFFF & ~(4 | 8)     # what the chase / crash cams see (no cockpit frame)
	c.far = 9000.0
	r.add_child(c)
	c.global_position = at
	c.look_at(look, Vector3.UP)
	c.current = true
	return c


## Four sedans across the road: fresh, dented, loose, stripped. Front and rear three-quarters.
func _stages() -> void:
	var kinds := ["sedan", "rival", "patrol"]
	if OS.get_environment("SHOT_KINDS") != "":
		kinds = Array(OS.get_environment("SHOT_KINDS").split(","))
	for kind: String in kinds:
		var g := await _run("aterro_intercept")
		var r: RunController = g.world
		var d := r.district
		var s0 := d.offset_of(r.player.global_position) + 140.0
		r.player.teleport(d.frame_at(s0 - 200.0, -1.75, 0.9))
		var cars: Array[BBVehicle] = []
		for i in 4:
			cars.append(_parked(r, kind, s0 + float(i) * 0.01, -5.25 + float(i) * 3.5))
		await _frames(30)
		for i in 4:
			_stage(cars[i], i)
		await _frames(40)
		var mid := d.point_at(s0, 0.0)
		var fwd := d.forward_at(s0)
		var side := fwd.cross(Vector3.UP).normalized()
		_cam(r, mid + fwd * 11.0 + side * 3.0 + Vector3.UP * 2.6, mid + Vector3.UP * 0.6, 50.0)
		await _frames(4)
		await _shot("80_deform_%s_front" % kind)
		_cam(r, mid - fwd * 11.0 - side * 3.0 + Vector3.UP * 2.6, mid + Vector3.UP * 0.6, 50.0)
		await _frames(4)
		await _shot("81_deform_%s_rear" % kind)
		for i in 4:
			if not is_instance_valid(cars[i]):
				continue
			var c := cars[i].global_position
			var cb := cars[i].global_transform.basis
			_cam(r, c - cb.z * 4.6 - cb.x * 3.4 + Vector3.UP * 1.7, c + Vector3.UP * 0.1, 50.0)
			await _frames(3)
			await _shot("82_deform_%s_stage%d" % [kind, i])
			if kind == "sedan":
				_cam(r, c + cb.z * 4.6 + cb.x * 3.4 + Vector3.UP * 1.7, c + Vector3.UP * 0.1, 50.0)
				await _frames(3)
				await _shot("82_deform_%s_stage%d_rear" % [kind, i])
		g.queue_free()
		await _frames(3)


## A wreck goes up: real panels and a wheel on the road.
func _debris() -> void:
	var g := await _run("aterro_intercept")
	var r: RunController = g.world
	var d := r.district
	var s0 := d.offset_of(r.player.global_position) + 140.0
	r.player.teleport(d.frame_at(s0 - 200.0, -1.75, 0.9))
	var e := _parked(r, "sedan", s0, 1.75)
	await _frames(20)
	e.chassis_hp = 100.0
	_ram(e, "front", 30.0)
	_ram(e, "left", 30.0)
	e.condition.chassis = 1.0
	e.apply_hit(30.0, e.global_position, r.player, false, true)
	await _frames(70)
	var mid := d.point_at(s0 + 4.0, 0.0)
	var fwd := d.forward_at(s0)
	var side := fwd.cross(Vector3.UP).normalized()
	_cam(r, mid + fwd * 12.0 + side * 6.0 + Vector3.UP * 4.0, mid, 55.0)
	await _frames(3)
	await _shot("83_deform_wreck_debris")
	await _frames(140)
	await _shot("84_deform_debris_settled")
	g.queue_free()
	await _frames(3)


## Your own car with a sprung bonnet, from the cockpit.
func _cockpit() -> void:
	var g := await _run("aterro_intercept")
	var r: RunController = g.world
	var d := r.district
	var s0 := d.offset_of(r.player.global_position) + 60.0
	r.player.teleport(d.frame_at(s0, -1.75, 0.9))
	r.cams.set_mode(CarCameras.Mode.COCKPIT)
	await _frames(10)
	r.player.condition.armour_front = 10.0
	_ram(r.player, "front", 25.0)
	r.player.linear_velocity = d.forward_at(s0) * 22.0
	r.player.throttle_input = 0.6
	await _frames(40)
	await _shot("85_deform_cockpit_bonnet")
	r.player.condition.armour_front = 0.0
	r.player.condition.chassis = 50.0
	_ram(r.player, "front", 25.0)
	await _frames(30)
	await _shot("86_deform_cockpit_engine")
	g.queue_free()
	await _frames(3)


## A takedown wreck at speed, frame by frame: the hit, the engine pop, the tank, the settled wreck.
## SHOT_NIGHT=1 for the night version.
func _crash() -> void:
	var g := await _run("aterro_intercept")
	var r: RunController = g.world
	if OS.get_environment("SHOT_NIGHT") == "1" and r.has_method("set_night"):
		r.call("set_night", true)
	var d := r.district
	var s0 := d.offset_of(r.player.global_position) + 140.0
	r.player.teleport(d.frame_at(s0 - 200.0, -1.75, 0.9))
	var e := _parked(r, "sedan", s0, 1.75)
	await _frames(20)
	e.chassis_hp = 100.0
	var fwd := d.forward_at(s0)
	var side := fwd.cross(Vector3.UP).normalized()
	e.linear_velocity = fwd * 19.0
	await _frames(6)
	_ram(e, "left", 26.0)
	e.set("_hit_dir", side)
	e.linear_velocity += side * 5.0
	e.condition.chassis = 0.0
	e.wreck()
	var times := [0.05, 0.3, 0.75, 1.0, 1.4, 2.2, 3.5, 6.0]
	var t := 0.0
	var k := 0
	var c := _cam(r, e.global_position + fwd * 9.0 - side * 7.0 + Vector3.UP * 2.4, e.global_position, 55.0)
	while k < times.size():
		await get_tree().process_frame
		t += get_process_delta_time()
		if is_instance_valid(e):
			var p := e.global_position
			var cl := 0.6 if t > 4.0 else 1.0
			c.global_position = c.global_position.lerp(p + (fwd * 9.0 - side * 7.0) * cl + Vector3.UP * 2.4, 0.2 if t > 0.1 else 1.0)
			c.look_at(p + Vector3.UP * 0.5, Vector3.UP)
		if t >= times[k]:
			await _shot("87_crash_%02d_%.2fs" % [k, t])
			k += 1
	g.queue_free()
	await _frames(3)


## Car surfaces (2026-12-06 notes): the player's car in the chase view at wear 0 / 0.4 / 0.8,
## from behind-above like the chase cam and from the side, plus a sedan. SHOT_WEAR overrides.
func _surface() -> void:
	var g := await _run("aterro_intercept")
	var r: RunController = g.world
	var d := r.district
	var s0 := d.offset_of(r.player.global_position) + 60.0
	r.player.teleport(d.frame_at(s0, -1.75, 0.9))
	r.player.freeze = true
	var e := _parked(r, "sedan", s0 + 0.01, 3.5)
	e.freeze = true
	await _frames(20)
	var wears := [0.0, 0.4, 0.8]
	for w: float in wears:
		for car: BBVehicle in [r.player, e]:
			CarArt.set_wear(car.get_node("Model"), w)
		var p := r.player.global_position
		var b := r.player.global_transform.basis
		_cam(r, p + b.z * 5.2 + Vector3.UP * 2.6, p + Vector3.UP * 0.6 - b.z * 2.0, 60.0)
		await _frames(3)
		await _shot("88_surface_chase_w%02d" % int(w * 10))
		_cam(r, p + b.z * 2.6 - b.x * 3.6 + Vector3.UP * 3.4, p + Vector3.UP * 0.4, 50.0)
		await _frames(3)
		await _shot("88_surface_top_w%02d" % int(w * 10))
		var q := e.global_position
		var eb := e.global_transform.basis
		_cam(r, q - eb.z * 4.2 + eb.x * 3.6 + Vector3.UP * 1.6, q + Vector3.UP * 0.4, 50.0)
		await _frames(3)
		await _shot("88_surface_sedan_w%02d" % int(w * 10))
	g.queue_free()
	await _frames(3)


## Wheel wells (2026-12-07): low close-ups at wheel height like Daniel's reference photo.
func _wells() -> void:
	var g := await _run("aterro_intercept")
	var r: RunController = g.world
	var d := r.district
	var s0 := d.offset_of(r.player.global_position) + 60.0
	r.player.teleport(d.frame_at(s0, -1.75, 0.9))
	r.player.freeze = true
	var e := _parked(r, "sedan", s0 + 0.01, 3.5)
	e.freeze = true
	await _frames(20)
	if OS.get_environment("SHOT_NOWHEEL") == "1":
		for car: BBVehicle in [r.player, e]:
			for w in car.wheels:
				w.visual.visible = false
	if OS.get_environment("SHOT_NOBODY") == "1":
		for car: BBVehicle in [r.player, e]:
			for ch in car.get_children():
				if ch is MeshInstance3D and ch.name != "Underbody":
					ch.visible = false
	var eb := e.global_transform.basis
	var wf := _wheel_pos(e, true, false)
	_cam(r, wf + eb.x * 1.9 - eb.z * 1.2 + Vector3.UP * 0.2, wf + Vector3.UP * 0.12, 42.0)
	await _frames(3)
	await _shot("89_well_sedan_front")
	var wr := _wheel_pos(e, false, false)
	_cam(r, wr + eb.x * 1.9 + eb.z * 1.2 + Vector3.UP * 0.2, wr + Vector3.UP * 0.12, 42.0)
	await _frames(3)
	await _shot("89_well_sedan_rear")
	var b := r.player.global_transform.basis
	var pf := _wheel_pos(r.player, true, true)
	_cam(r, pf - b.x * 1.9 - b.z * 1.2 + Vector3.UP * 0.2, pf + Vector3.UP * 0.12, 42.0)
	await _frames(3)
	await _shot("89_well_coupe_front")
	g.queue_free()
	await _frames(3)


func _wheel_pos(car: BBVehicle, front: bool, left: bool) -> Vector3:
	for w in car.wheels:
		if w.front == front and w.left == left:
			return car.to_global(w.hardpoint) + Vector3.DOWN * 0.15
	return car.global_position


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(n + ".png"))
	print("shot ", n)
