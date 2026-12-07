extends Control
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 res://tools/feel_shots.tscn -- --out=DIR
## Screenshots for the cockpit feel pass: threat markers, the door mirror popping up, the red edge
## on the side you're hit, the callout over the dashboard, and a glance out of the side window.

var out_dir := "user://shots"


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.save_path = "user://save_shots.json"
	Game.reset_new_game()
	Game.tier = 2
	await _alongside()
	await _glance()
	get_tree().quit()


func _run(job: String) -> GameRoot:
	Game.current_job = job
	RunController.force_autoplay = true
	RunController.force_embedded = true
	var g: GameRoot = load("res://mission/run.tscn").instantiate()
	add_child(g)
	await _frames(3)
	var r: RunController = g.world
	r.cams.set_view(0)
	for e in r.enemies.duplicate():
		r._remove_enemy(e)
	if r.traffic:
		r.traffic.target_count = 2
	r.state = "live"
	r.takeover = false
	r.autoplay_guns = false
	return g


func _pair(r: RunController, s0: float) -> Array:
	var d := r.district
	r.player.teleport(d.frame_at(s0, -1.75, 0.9))
	r.player.linear_velocity = d.forward_at(s0) * 25.0
	var a := r._spawn_enemy("sedan", s0 - 2.0, 1.75, "escort")
	var b := r._spawn_enemy("pickup", s0 - 16.0, -5.25, "escort")
	for e in [a, b]:
		r.ai[e].mode = "cruise"
		r.ai[e].cruise_kmh = 90.0
		e.linear_velocity = d.forward_at(s0) * 25.0
	r.ai[a].lane = 1.75
	r.ai[b].lane = -5.25
	r.driver.process_mode = Node.PROCESS_MODE_DISABLED
	r.player.throttle_input = 0.5
	r.cams.snap()
	return [a, b]


## Cockpit: a sedan alongside on the right (its mirror pops up), a pickup behind on the left
## (edge marker), a hit from the right (red edge), and a takedown callout over the dashboard.
func _alongside() -> void:
	var g := await _run("aterro_fuga")
	var r: RunController = g.world
	var s0 := r.district.offset_of(r.player.global_position) + 60.0
	var cars := await _pair(r, s0)
	await _frames(70)
	r.player.apply_hit(14.0, cars[0].global_position, cars[0])
	r.hud.callout("TAKEDOWN!", "Jogou no muro  +Cr$ 250", true)
	await _frames(10)
	await _shot("70_cockpit_alongside")
	g.queue_free()
	await _frames(3)


## Cockpit: holding the glance key looks out of the left window at the car beside you.
func _glance() -> void:
	var g := await _run("aterro_fuga")
	var r: RunController = g.world
	var s0 := r.district.offset_of(r.player.global_position) + 60.0
	var cars := await _pair(r, s0)
	r.ai[cars[0]].lane = -5.25
	cars[0].teleport(r.district.frame_at(s0 + 1.0, -5.25, 0.9))
	cars[0].linear_velocity = r.district.forward_at(s0) * 25.0
	await _frames(20)
	Input.action_press("look_left")
	await _frames(50)
	await _shot("71_cockpit_glance_left")
	Input.action_release("look_left")
	g.queue_free()
	await _frames(3)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(n + ".png"))
	print("shot ", n)
