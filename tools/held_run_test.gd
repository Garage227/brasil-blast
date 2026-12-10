extends Node
## Seamless start check: godot --headless --fixed-fps 60 res://tools/held_run_test.tscn
## Builds the cold open on hold (as under the opening), checks it stays still, swaps it in, checks it plays.
func _ready() -> void:
	await get_tree().process_frame
	Game.save_path = "user://save_held_test.json"
	Game.reset_new_game()
	Game.start_prologue()
	RunController.force_autoplay = true
	var LC: GDScript = load("res://ui/loading_card.gd")
	LC.want_held = "res://mission/run.tscn"
	var t0 := Time.get_ticks_msec()
	LC.build_held(get_tree())
	print("HELD build %d ms" % (Time.get_ticks_msec() - t0))
	var g: Node = LC.held
	var run: RunController = g.world
	var p0: Vector3 = run.player.global_position
	for i in 120:
		await get_tree().process_frame
	print("HELD after 2 s: t=%.2f moved=%.2f m held=%s state=%s visible=%s" % [run.t, run.player.global_position.distance_to(p0), run.held, run.state, (g as CanvasItem).visible])
	var dummy := Node.new()
	get_tree().root.add_child(dummy)
	get_tree().current_scene = dummy          # the menu that the swap frees
	await LC.go_run(get_tree())
	print("SWAP current_scene_is_run=%s" % (get_tree().current_scene == g))
	# Rolling hand-off (2026-12-10): the cold open picks up the chase at speed, chasers on its tail.
	await get_tree().physics_frame
	await get_tree().physics_frame
	var near := run._alive("chaser").filter(func(e): return not run.ai[e].hold)
	var ck: Array = near.map(func(e): return int(e.linear_velocity.length() * 3.6))
	print("ROLLING player=%d km/h gear=%d chasers=%s" % [int(run.player.linear_velocity.length() * 3.6), run.player.gear, ck])
	for i in 60:
		await get_tree().process_frame
	print("ROLLING after 1 s: player=%d km/h head_off=%.3f" % [int(run.player.linear_velocity.length() * 3.6), run.cams._head_off.length()])
	for i in 300:
		await get_tree().process_frame
	print("LIVE after 5 s: t=%.2f moved=%.2f m held=%s state=%s" % [run.t, run.player.global_position.distance_to(p0), run.held, run.state])
	get_tree().quit()
