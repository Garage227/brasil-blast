extends Node
## Look check for crew wingmen (2026-12-08): Cerco no Cais with Lia. Chase and cockpit shots of the
## crew card, the comm box with her face, the marker over her car, trouble and down states.
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1920x1080 res://tools/crew_shots.tscn -- --out=DIR [--job=porto_cais]

var out_dir := "user://crew_shots"
var job := "porto_cais"
var run: RunController


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--job="):
			job = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.save_path = "user://save_shots.json"
	Game.reset_new_game()
	Game.current_job = job
	run = (load("res://mission/run_world.tscn") as PackedScene).instantiate()
	run.embedded = true
	add_child(run)
	await _frames(120)
	var crew = run.crew
	if crew == null or crew.members.is_empty():
		print("no crew in ", job)
		get_tree().quit(1)
		return
	var m: Dictionary = crew.members[0]
	run.cams.set_mode(CarCameras.Mode.CHASE)
	run.cams.snap()
	crew.bark(m, "hello", true)
	await _frames(30)
	await _shot("crew_01_hello_chase")
	run.cams.set_mode(CarCameras.Mode.COCKPIT)
	run.cams.snap()
	# Put Lia ahead and to the left so the marker shows in the windscreen.
	m.car.teleport(run.player.global_transform.translated_local(Vector3(-4.0, 0.4, -22.0)))
	await _frames(20)
	await _shot("crew_02_marker_cockpit")
	m.state = "trouble"
	m.trouble_t = 10.0
	crew.bark(m, "trouble", true)
	await _frames(20)
	await _shot("crew_03_trouble_cockpit")
	crew._go_down(m)
	m.clear_t = 5.0
	m.grab_t = 3.0
	await _frames(25)
	await _shot("crew_04_down_cockpit")
	run.cams.set_mode(CarCameras.Mode.CHASE)
	run.cams.snap()
	m.car.teleport(run.player.global_transform.translated_local(Vector3(10.0, 0.4, 60.0)))
	await _frames(20)
	await _shot("crew_05_down_offscreen_chase")
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)
