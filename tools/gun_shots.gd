extends Control
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility res://tools/gun_shots.tscn -- --out=DIR [--only=a,b]
## Gun Art Bible v1 (2026-12-06) checks: every weapon on its hardpoint across car layouts and Mk
## levels, the bonnet gun from the cockpit, dropped devices, the enemy bed gun, and the garage
## vanity kit (plates, decals, mascots, aero, charms).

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
	Game.tier = 4
	for s in ["guns", "cockpit", "drops", "vanity", "mounts", "barrels"]:
		if only == "" or s in only.split(","):
			await call("_" + s)
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(n + ".png"))
	print("shot ", n)


func _run(job: String) -> GameRoot:
	Game.current_job = job
	RunController.force_autoplay = true
	RunController.force_embedded = true
	var g: GameRoot = load("res://mission/run.tscn").instantiate()
	add_child(g)
	await _frames(3)
	var r: RunController = g.world
	r.cams.set_mode(CarCameras.Mode.CHASE)
	if r.hud:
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


## A parked player-team car of `car` (Game.CARS id) with `guns` at `levels`, dressed as `look`.
func _car(r: RunController, car: String, at: Transform3D, guns: Array, levels: Dictionary, look := {}) -> BBVehicle:
	Game.weapon_levels = levels
	var info: Dictionary = Game.CARS[car]
	var v := BBVehicle.new()
	Game.current_car = car
	v.tuning = Game.build_tuning()
	v.model_kind = info.model
	v.body_color = info.colour
	v.team = 0
	r.add_child(v)
	v.teleport(at)
	var ws := WeaponSystem.new()
	v.add_child(ws)
	ws.setup(v, guns)
	if not look.is_empty():
		var key := "show_%d" % v.get_instance_id()
		Game.vanity[key] = look
		VanityArt.dress(v, key)
	return v


func _cam(r: RunController, at: Vector3, look: Vector3, fov := 40.0) -> Camera3D:
	var c := Camera3D.new()
	c.fov = fov
	r.add_child(c)
	c.global_position = at
	c.look_at(look, Vector3.UP)
	c.current = true
	return c


func _row(r: RunController, s0: float, cars: Array) -> Array:
	var d := r.district
	var out := []
	for i in cars.size():
		var c: Array = cars[i]
		out.append(_car(r, c[0], d.frame_at(s0, -5.25 + i * 3.6, 0.9), c[1], c[2], c[3] if c.size() > 3 else {}))
	return out


func _guns() -> void:
	var g := await _run("aterro_intercept")
	var r: RunController = g.world
	var d := r.district
	var s0 := d.offset_of(r.player.global_position) + 120.0
	r.player.teleport(d.frame_at(s0 - 200.0, -1.75, 0.9))
	var cars := _row(r, s0, [
		["hero_coupe", ["mg", "rockets", "mines", "oil"], {}],
		["cometa_gt", ["ponto50", "turret", "smoke", "estrepes"], {"ponto50": 3, "turret": 3, "smoke": 2, "estrepes": 2}],
		["viuva_negra", ["mg", "cannon", "mines", "oil", "smoke"], {"mg": 3, "cannon": 3, "mines": 2, "oil": 2}],
		["besouro_turbo", ["mg", "rockets", "mines"], {"mg": 2, "rockets": 2}],
	])
	await _frames(40)
	var fwd := d.forward_at(s0)
	var side := fwd.cross(Vector3.UP).normalized()
	for i in cars.size():
		var v: BBVehicle = cars[i]
		var p := v.global_position
		_cam(r, p - fwd * 5.2 - side * 2.6 + Vector3.UP * 1.9, p + Vector3.UP * 0.35)
		await _frames(4)
		await _shot("g%02d_front_%s" % [i + 1, v.model_kind])
		_cam(r, p + fwd * 5.2 + side * 2.8 + Vector3.UP * 2.0, p + Vector3.UP * 0.35)
		await _frames(4)
		await _shot("g%02d_rear_%s" % [i + 1, v.model_kind])
	# Close on the hood guns, and low on the rear kit.
	for i in [0, 1, 2]:
		var v: BBVehicle = cars[i]
		var cf := -v.global_transform.basis.z
		var cs := v.global_transform.basis.x
		var p := v.global_transform * Vector3(0, 0.2, -1.3)
		_cam(r, p + cf * 1.9 - cs * 1.3 + Vector3.UP * 0.6, p, 38.0)
		await _frames(4)
		await _shot("g%02d_hood_%s" % [i + 5, v.model_kind])
		var rp := v.global_transform * Vector3(0, -0.3, 2.2)
		_cam(r, rp - cf * 2.6 - cs * 1.4 + Vector3.UP * 0.25, rp, 40.0)
		await _frames(4)
		await _shot("g%02d_rearkit_%s" % [i + 5, v.model_kind])
	# The enemy pickup with its bed gun and gunner.
	var e := r._spawn_enemy("pickup", s0 + 25.0, 1.75, "target")
	r.ai[e].process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(20)
	var ep := e.global_position
	_cam(r, ep + fwd * 6.0 - side * 3.5 + Vector3.UP * 2.6, ep + Vector3.UP * 0.8)
	await _frames(4)
	await _shot("g07_pickup_bed_gun")
	g.queue_free()
	await _frames(3)


func _cockpit() -> void:
	Game.weapon_levels = {"mg": 3}
	Game.current_car = "hero_coupe"
	Game.weapons_fitted = ["mg", "rockets"]
	Game.weapons_owned = ["mg", "rockets"]
	Game.vanity["hero_coupe"] = {"charm": "charm_dados"}
	var g := await _run("aterro_intercept")
	var r: RunController = g.world
	r.cams.set_mode(CarCameras.Mode.COCKPIT)
	await _frames(30)
	await _shot("c01_cockpit_mg_mk3_dice")
	r.cams.set_mode(CarCameras.Mode.CHASE)
	await _frames(20)
	await _shot("c02_chase_mg_rockets")
	g.queue_free()
	await _frames(3)


## Multi-barrel guns (2026-12-09): every barrel fires its own round, tracer, flash and smoke.
## Parked cars with the twin MG and the twin turret, triggers held, frozen mid-burst.
func _barrels() -> void:
	var g := await _run("aterro_intercept")
	var r: RunController = g.world
	var d := r.district
	var s0 := d.offset_of(r.player.global_position) + 40.0
	r.player.visible = false
	var a := _car(r, "hero_coupe", d.frame_at(s0, -1.75, 0.0), ["mg"], {"mg": 1})
	var b := _car(r, "hero_coupe", d.frame_at(s0 + 14.0, 1.75, 0.0), ["turret"], {"turret": 1})
	await _frames(10)
	var fwd := d.forward_at(s0)
	var side := fwd.cross(Vector3.UP).normalized()
	for v in [a, b]:
		var ws: WeaponSystem = null
		for c in v.get_children():
			if c is WeaponSystem:
				ws = c
		ws.aim_point = v.global_position + fwd * 120.0 + Vector3.UP * 1.0
		ws.fire_primary = true
	await _frames(14)
	var pa := a.global_position
	_cam(r, pa - side * 2.4 + fwd * 0.2 + Vector3.UP * 1.6, pa + fwd * 3.0 + Vector3.UP * 0.6, 50.0)
	await _frames(1)
	get_tree().paused = false
	await _shot("b01_twin_mg_burst")
	var pb := b.global_position
	_cam(r, pb + side * 3.2 + fwd * 1.0 + Vector3.UP * 2.6, pb + fwd * 3.0 + Vector3.UP * 1.2, 50.0)
	await _frames(1)
	await _shot("b02_twin_turret_burst")
	_cam(r, pa - fwd * 5.5 + Vector3.UP * 1.9, pa + fwd * 40.0, 55.0)
	await _frames(1)
	await _shot("b03_twin_tracers_from_behind")
	g.queue_free()
	await _frames(3)


func _drops() -> void:
	var g := await _run("aterro_intercept")
	var r: RunController = g.world
	var d := r.district
	var s0 := d.offset_of(r.player.global_position) + 60.0
	var m := Mine.new()
	r.add_child(m)
	m.global_position = d.point_at(s0, -1.0)
	var c := Estrepes.new()
	r.add_child(c)
	c.global_transform = d.frame_at(s0 + 3.0, -1.75, 0.0)
	var o := OilSlick.new()
	r.add_child(o)
	o.global_transform = d.frame_at(s0 + 9.0, 1.75, 0.0)
	var rk := Rocket.new()
	rk.dir = d.forward_at(s0)
	r.add_child(rk)
	rk.global_position = d.point_at(s0 + 2.0, 1.0) + Vector3.UP * 1.0
	rk.set_physics_process(false)
	await _frames(10)
	var p := d.point_at(s0 + 2.0, 0.0)
	var fwd := d.forward_at(s0)
	var side := fwd.cross(Vector3.UP).normalized()
	_cam(r, p - fwd * 4.0 - side * 2.0 + Vector3.UP * 2.2, p + fwd * 1.5, 45.0)
	await _frames(4)
	await _shot("d01_mine_estrepes_rocket_oil")
	g.queue_free()
	await _frames(3)


func _vanity() -> void:
	var g := await _run("aterro_intercept")
	var r: RunController = g.world
	var d := r.district
	var s0 := d.offset_of(r.player.global_position) + 120.0
	r.player.teleport(d.frame_at(s0 - 200.0, -1.75, 0.9))
	var cars := _row(r, s0, [
		["hero_coupe", ["mg"], {}, {"plate": "plate_custom", "plate_text": "BB-1972", "decal": "decal_labaredas", "mascot": "mascot_arara",
			"aero_front": "front_queixo", "aero_rear": "rear_asa", "aero_window": "window_persiana", "charm": "charm_bonfim"}],
		["hero_coupe", ["mg"], {}, {"plate": "plate_ss", "decal": "decal_71", "mascot": "mascot_galo", "aero_rear": "rear_pato", "aero_hood": "hood_tomada"}],
		["cometa_gt", ["mg"], {}, {"plate": "plate_tr", "decal": "decal_xadrez", "mascot": "mascot_sereia", "aero_rear": "rear_pato"}],
		["perua_brava", ["mg"], {}, {"plate": "plate_dt", "decal": "decal_oficina", "mascot": "mascot_caveira", "aero_front": "front_queixo"}],
	])
	await _frames(40)
	var fwd := d.forward_at(s0)
	var side := fwd.cross(Vector3.UP).normalized()
	for i in cars.size():
		var v: BBVehicle = cars[i]
		var p := v.global_position
		_cam(r, p - fwd * 5.0 - side * 3.0 + Vector3.UP * 1.6, p + Vector3.UP * 0.3)
		await _frames(4)
		await _shot("v%02d_front" % (i + 1))
		_cam(r, p + fwd * 5.0 - side * 2.8 + Vector3.UP * 1.8, p + Vector3.UP * 0.3)
		await _frames(4)
		await _shot("v%02d_rear" % (i + 1))
	# Close-ups: the checker roof from above, the custom plate, the mascot.
	var v2: BBVehicle = cars[2]
	_cam(r, v2.global_position + Vector3.UP * 5.5 + v2.global_transform.basis.z * 2.0, v2.global_position, 45.0)
	await _frames(4)
	await _shot("v05_checker_top")
	var v0: BBVehicle = cars[0]
	var cf := -v0.global_transform.basis.z
	var rp := v0.global_transform * Vector3(0, -0.2, 2.3)
	_cam(r, rp - cf * 1.6 + Vector3.UP * 0.25, rp, 30.0)
	await _frames(4)
	await _shot("v06_plate_close")
	var np := v0.global_transform * Vector3(0, 0.1, -2.1)
	_cam(r, np + cf * 1.4 + v0.global_transform.basis.x * 0.6 + Vector3.UP * 0.35, np, 30.0)
	await _frames(4)
	await _shot("v07_mascot_close")
	g.queue_free()
	await _frames(3)


## Empty hardpoints (bare hero), the turret ring from above, and bullet impacts on the skin.
func _mounts() -> void:
	var g := await _run("aterro_intercept")
	var r: RunController = g.world
	var d := r.district
	var s0 := d.offset_of(r.player.global_position) + 120.0
	r.player.teleport(d.frame_at(s0 - 200.0, -1.75, 0.9))
	var cars := _row(r, s0, [
		["hero_coupe", [], {}],
		["hero_coupe", ["turret", "mines"], {}],
		["cometa_gt", ["mg"], {}],
	])
	await _frames(30)
	var hit: BBVehicle = cars[2]
	var fx := hit.get_node("DamageFX")
	for i in 24:
		fx._hole(["left", "top", "front", "right"][i % 4], 30.0)
	await _frames(4)
	var fwd := d.forward_at(s0)
	var side := fwd.cross(Vector3.UP).normalized()
	var p: Vector3 = (cars[0] as BBVehicle).global_position
	_cam(r, p - fwd * 4.6 - side * 2.4 + Vector3.UP * 2.2, p + Vector3.UP * 0.4, 40.0)
	await _frames(4)
	await _shot("m01_empty_front")
	_cam(r, p + fwd * 4.6 + side * 2.4 + Vector3.UP * 1.6, p + Vector3.UP * 0.2, 40.0)
	await _frames(4)
	await _shot("m02_empty_rear")
	_cam(r, p + Vector3.UP * 4.5 + fwd * 1.2 - side * 1.0, p + Vector3.UP * 0.8, 40.0)
	await _frames(4)
	await _shot("m03_empty_top")
	p = (cars[1] as BBVehicle).global_position
	_cam(r, p + Vector3.UP * 3.6 + fwd * 1.4 - side * 1.6, p + Vector3.UP * 1.0, 40.0)
	await _frames(4)
	await _shot("m04_turret_ring")
	p = hit.global_position
	_cam(r, p - fwd * 3.4 - side * 2.6 + Vector3.UP * 2.4, p + Vector3.UP * 0.5, 40.0)
	await _frames(4)
	await _shot("m05_impacts")
	g.queue_free()
	await _frames(2)
