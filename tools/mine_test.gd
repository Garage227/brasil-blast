extends Node
## Headless checks for close-range mines (2026-12-09): a car right behind the dropper sets the
## mine off, and bumper to bumper the blast splashes the dropper too.
## Run: godot --headless --fixed-fps 120 res://tools/mine_test.tscn

var run: RunController
var fails := 0


func _ready() -> void:
	Game.save_path = "user://save_minetest.json"
	Game.reset_new_game()
	Game.weapons_owned = ["mines"]
	Game.weapons_fitted = ["mines"]
	# gap (m between bumpers), speed (m/s), expect the dropper to be hurt
	# gap between bumpers (m), speed (m/s), dropper hurt?, drop point behind the bumper (m)
	for c in [[0.3, 25.0, false, 0.15], [1.0, 25.0, false, 0.15], [4.0, 30.0, false, 0.15],
			[10.0, 33.0, false, 0.15], [0.3, 8.0, true, 0.15], [1.0, 6.0, true, 0.15],
			[0.3, 20.0, false, 1.2], [0.5, 0.0, true, 0.15]]:
		await _case(c[0], c[1], c[2], c[3])
	print("MINE_TEST %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))
	get_tree().quit()


func _case(gap: float, speed: float, owner_hurt: bool, drop_back: float) -> void:
	await _start("lapa_getaway")
	var cop: BBVehicle = null
	for e in run.enemies.duplicate():
		if cop == null and run.roles.get(e, "") == "police":
			cop = e
		else:
			run._remove_enemy(e)
	if run.traffic:
		run.traffic.target_count = 0
		for c in run.traffic.cars.duplicate():
			run.traffic._remove(c)
	for n in _all(run):
		if n is AIDriver:
			n.set_physics_process(false)
			n.process_mode = Node.PROCESS_MODE_DISABLED
	run.driver.process_mode = Node.PROCESS_MODE_DISABLED
	run.driver.set_physics_process(false)
	var d := run.district
	var p := run.player
	var s := 400.0
	var lane := -1.75
	p.teleport(d.frame_at(s, lane, 0.9))
	var back := p.tuning.size.z * 0.5 + gap + cop.tuning.size.z * 0.5
	cop.teleport(d.frame_at(s - back, lane, 0.9))
	for i in 30:
		await get_tree().physics_frame
	var fwd := d.forward_at(s)
	for i in 60:
		p.linear_velocity = fwd * speed
		cop.linear_velocity = fwd * speed
		p.steer_input = 0.0
		cop.steer_input = 0.0
		await get_tree().physics_frame
	var ws := run.gunner.weapons
	var rear := p.global_transform * Vector3(0, 0.25, p.tuning.size.z * 0.5 + drop_back)
	ws._drop_mine(rear, 1.0)
	var mine: Node3D = null
	for n in p.get_parent().get_children():
		if n is Mine:
			mine = n
	var under0 := _edge(cop, mine.global_position) if mine else -1.0
	var fused: bool = mine != null and mine.get("fuse_car") != null
	var t := 0.0
	var gone_at := -1.0
	var dp := 0.0
	var dc := 0.0
	while t < 3.0:
		var pre_p := p.health_fraction()
		var pre_c := cop.health_fraction()
		p.throttle_input = 0.6
		cop.throttle_input = 0.6
		await get_tree().physics_frame
		t += 1.0 / 120.0
		if gone_at < 0.0 and (mine == null or not is_instance_valid(mine)):
			gone_at = t
			dp = (pre_p - p.health_fraction()) * 100.0      # the blast frame only
			dc = (pre_c - cop.health_fraction()) * 100.0
	var ok := gone_at >= 0.0 and gone_at < 1.0 and dc > 5.0 and (dp > 1.0 if owner_hurt else dp < 10.0)
	if not ok:
		fails += 1
	print("gap %.1f m @ %.0f m/s drop %.2f m: boom at %s s, fused at drop %s, cop edge %.2f m, cop -%.1f%%, dropper -%.1f%% %s" % [
		gap, speed, drop_back, ("%.2f" % gone_at) if gone_at >= 0.0 else "never", fused, under0, dc, dp, "PASS" if ok else "FAIL"])
	run.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame


func _edge(car: BBVehicle, at: Vector3) -> float:
	var l := car.global_transform.affine_inverse() * at
	return Vector2(maxf(absf(l.x) - car.tuning.size.x * 0.5, 0.0), maxf(absf(l.z) - car.tuning.size.z * 0.5, 0.0)).length()


func _all(n: Node) -> Array:
	var out := [n]
	for c in n.get_children():
		out.append_array(_all(c))
	return out


func _start(job: String) -> void:
	Game.current_job = job
	run = (load("res://mission/run_world.tscn") as PackedScene).instantiate()
	run.autoplay = true
	run.embedded = true
	run.takeover = false
	add_child(run)
	await get_tree().physics_frame
