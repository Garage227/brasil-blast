extends Node
## AI cost probe: district query costs and AIDriver ms per frame (mean/worst) plus zone route time.
## Run: godot --headless --fixed-fps 60 res://tools/ai_bench.tscn -- <job_id>
func _ready() -> void:
	Game.save_path = "user://save_bench.json"
	Game.reset_new_game()
	Game.current_job = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "lapa_arcos"
	var run: Node = (load("res://mission/run_world.tscn") as PackedScene).instantiate()
	run.autoplay = true
	run.embedded = true
	add_child(run)
	for i in 30:
		await get_tree().physics_frame
	var d: District = run.district
	var p: Vector3 = run.player.global_position
	var t0 := Time.get_ticks_usec()
	for i in 1000:
		d.offset_of(p + Vector3(i % 7, 0, i % 5)) if d is District else 0.0
	var t1 := Time.get_ticks_usec()
	for i in 1000:
		d.min_radius(500.0, 590.0)
	var t2 := Time.get_ticks_usec()
	for i in 1000:
		d.point_at(500.0 + i * 0.1, 1.75)
	var t3 := Time.get_ticks_usec()
	for i in 1000:
		d.lateral_of(p, 500.0)
	var t4 := Time.get_ticks_usec()
	print("BENCH len %.0f offset_of %.1f us, min_radius %.1f us, point_at %.1f us, lateral_of %.1f us" % [d.length, (t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (t3 - t2) / 1000.0, (t4 - t3) / 1000.0])
	# A whole frame of AI: time 120 frames.
	AIDriver.take_frame_us()
	var worst := 0
	var sum := 0
	var rsum := 0
	var rworst := 0
	AIDriver.take_route_us()
	for i in 1200:
		await get_tree().physics_frame
		var us := AIDriver.take_frame_us()
		worst = maxi(worst, us)
		sum += us
		var ru := AIDriver.take_route_us()
		rsum += ru
		rworst = maxi(rworst, ru)
	print("BENCH route mean %.2f ms worst %.2f ms" % [rsum / 1200.0 / 1000.0, rworst / 1000.0])
	print("BENCH AI per frame mean %.2f ms worst %.2f ms, drivers %d" % [sum / 1200.0 / 1000.0, worst / 1000.0, get_tree().get_nodes_in_group("vehicles").size()])
	get_tree().quit()
