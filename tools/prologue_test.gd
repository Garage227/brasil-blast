extends Control
## Cold-open check: Chico's built car, dropped near the tunnel, must hit the unmarked-car
## block in the crash scene (prologue_crash.gd), and end the run; then the career starts broke in the stripped car.
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility res://tools/prologue_test.tscn -- --out=DIR

var out_dir := "user://shots"


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.save_path = "user://save_prologue_test.json"
	Game.reset_new_game()
	Game.start_prologue()
	var ok := true
	ok = _check("loadout", Game.weapons_fitted == ["mg", "mines", "rockets"] and Game.upgrades.engine == 3) and ok
	RunController.force_autoplay = true
	RunController.force_embedded = true
	var gr: GameRoot = load("res://mission/run.tscn").instantiate()
	add_child(gr)
	var run: RunController = gr.world
	run.cams.set_view(2)
	await _frames(3)
	var sp: float = run.goal - 520.0
	run.player.teleport(run.district.frame_at(sp, -1.75, 0.9))
	run.player.linear_velocity = run.district.forward_at(sp) * 30.0
	run.cams.snap()
	var t0 := Time.get_ticks_msec()
	var shot_block := false
	var shots_taken := {}
	var crash_seen := false
	var impacted := false
	var rolled := false
	var max_air := 0.0
	while run.state != "done" and Time.get_ticks_msec() - t0 < 400000:
		# Keep it simple and deterministic: the test drives straight for the tunnel.
		if run.driver is AIDriver:
			run.driver.top_kmh = 120.0
		if run._ambush_block and not shot_block and run.goal - run.district.offset_of(run.player.global_position) < 160.0:
			shot_block = true
			await _shot("66a_prologo_block")
		var pc: Node = run.prologue_crash
		if pc and is_instance_valid(pc) and not shots_taken.has(pc.phase):
			shots_taken[pc.phase] = true
			if pc.phase > 0:
				await _shot("66b_prologo_crash_%d" % pc.phase)
		if pc and is_instance_valid(pc) and pc.phase == 2 and pc._phase_t > 0.5 and not shots_taken.has(20):
			shots_taken[20] = true
			await _shot("66b_prologo_crash_2b")
		if pc and is_instance_valid(pc) and pc.phase == 2 and pc._phase_t > 1.6 and not shots_taken.has(21):
			shots_taken[21] = true
			await _shot("66b_prologo_crash_2c")
		if pc and is_instance_valid(pc) and pc.phase == 3 and pc._phase_t > 3.0 and not shots_taken.has(30):
			shots_taken[30] = true
			await _shot("66b_prologo_crash_3b")
		if pc and is_instance_valid(pc):
			crash_seen = true
			impacted = impacted or pc.impacted
			rolled = rolled or pc.rolled
			max_air = maxf(max_air, pc.max_air)
		await get_tree().process_frame
	print("prologue end: state=%s s=%.0f goal=%.0f wrecked=%s t=%d ms" % [run.state, run.district.offset_of(run.player.global_position), run.goal, run.player.is_wrecked, Time.get_ticks_msec() - t0])
	ok = _check("block spawned", run._ambush_block) and ok
	ok = _check("ambush sprung", run._ambush_sprung) and ok
	print("crash: impacted=%s rolled=%s max_air=%.1f m" % [impacted, rolled, max_air])
	ok = _check("crash scene played", crash_seen and impacted) and ok
	ok = _check("the Opala left the ground", max_air > 1.0) and ok
	ok = _check("Chico's car crumpled, tank held", not run.player.is_wrecked and run.player.has_meta("no_tank")) and ok
	ok = _check("time back to normal", is_equal_approx(Engine.time_scale, 1.0)) and ok
	ok = _check("run ended", run.state == "done") and ok
	gr.queue_free()
	await _frames(2)
	Game.end_prologue()
	ok = _check("career broke", Game.cash == 600 and not Game.prologue) and ok
	ok = _check("stripped car", Game.weapons_fitted == ["mg"] and Game.upgrades.engine == 1 and Game.condition.chassis < 100.0) and ok
	ok = _check("story queued", Game.pending_story.get("title", "") == "Três semanas depois" or "new_career" in Story.queue) and ok
	var h: Control = load("res://ui/hub.tscn").instantiate()
	add_child(h)
	await _frames(40)
	await _shot("66c_prologo_after")
	print("PROLOGUE %s" % ("PASS" if ok else "FAIL"))
	DirAccess.remove_absolute(Game.save_path)
	get_tree().quit()


func _check(what: String, cond: bool) -> bool:
	print("%s %s" % ["PASS" if cond else "FAIL", what])
	return cond


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)
