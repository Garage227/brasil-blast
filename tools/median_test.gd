extends Node
## Hotfix check (2026-12-07): driving into a centre median is a scrape or a ride-over, never a dead stop.
## Run: godot --headless --fixed-fps 120 res://tools/median_test.tscn

var run: RunController
var fails := 0


func _ready() -> void:
	Game.save_path = "user://save_mediantest.json"
	Game.reset_new_game()
	for job in ["aterro_intercept", "lapa_arcos"]:
		await _job(job)
	print("MEDIAN TEST %s (%d fails)" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit()


func _start(job: String) -> void:
	Game.current_job = job
	run = (load("res://mission/run_world.tscn") as PackedScene).instantiate()
	run.autoplay = true
	run.embedded = true
	run.takeover = false
	add_child(run)
	await get_tree().physics_frame
	await get_tree().physics_frame
	for e in run.enemies.duplicate():
		run._remove_enemy(e)
	if run.traffic:
		run.traffic.target_count = 0
		for c in run.traffic.cars.duplicate():
			run.traffic._remove(c)
	run.driver.process_mode = Node.PROCESS_MODE_DISABLED
	run.autoplay_guns = false
	run.state = "live"


func _job(job: String) -> void:
	await _start(job)
	var d: District = run.district
	# The kerbed sections: medians entries with no third value (branch lead-ins carry a half-width).
	var ms := d.medians.filter(func(m): return m.size() < 3)
	if ms.is_empty():
		print("  %s: no medians" % job)
		run.queue_free()
		return
	var m: Array = ms[0]
	var s_a: float = m[0] + 15.0     # kerb start
	var s_b: float = m[1] - 5.0      # kerb end
	var cases := []
	if s_b - s_a > 60.0:
		for ang in [6.0, 12.0, 25.0, 45.0]:
			cases.append(["side %d°" % int(ang), s_a + 25.0, -3.2, ang, 25.0])
	cases.append(["nose on", s_a - 25.0, 0.0, 0.0, 25.0])
	cases.append(["nose 10° off", s_a - 25.0, -0.8, 3.0, 25.0])
	if not d.branches.is_empty():
		var b0: float = d.branches[0][0]
		cases.append(["branch nose", b0 - 12.0, -0.5, 0.0, 20.0])
	for c in cases:
		var v: BBVehicle = run.player
		var xf := d.frame_at(c[1], c[2], 0.75)
		xf.basis = xf.basis.rotated(Vector3.UP, -deg_to_rad(c[3]))
		v.teleport(xf)
		await get_tree().physics_frame
		v.linear_velocity = -xf.basis.z * c[4]
		v.throttle_input = 0.4
		v.brake_input = 0.0
		v.steer_input = 0.0
		var v0: float = c[4]
		var vmin := v0
		var max_dec := 0.0
		var prev := v0
		var max_climb := 0.0
		var y0 := v.global_position.y
		var crossed := false
		for i in (60 if c[0] == "branch nose" else 120):      # 1.0 s, or until the car is clear across (then the far wall is not our business)
			await get_tree().physics_frame
			var lat := d.lateral_of(v.global_position, d.offset_of(v.global_position))
			if lat > 2.5:
				crossed = true
				break
			var sp := v.linear_velocity.length()
			vmin = minf(vmin, sp)
			max_dec = maxf(max_dec, (prev - sp) * 120.0)
			max_climb = maxf(max_climb, v.global_position.y - y0)
			prev = sp
		var keep := vmin / v0
		var ok: bool = keep > 0.75 and max_dec < 60.0
		print("  %-18s %-14s %s  keeps %3d%%  peak decel %5.1f m/s²  climb %.2f m%s" % [job, c[0], "PASS" if ok else "FAIL", int(keep * 100), max_dec, max_climb, "  (crossed over)" if crossed else ""])
		if not ok:
			fails += 1
	run.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
