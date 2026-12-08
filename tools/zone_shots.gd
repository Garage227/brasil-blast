extends Node
## Look and perf check of a mission zone (2026-12-07): a zone job at its start, the street in
## cockpit and chase, a junction, the yard, and an overhead view. Prints draws/primitives per shot.
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1920x1080 res://tools/zone_shots.tscn -- --out=DIR [--job=zona_teste_caca]

var out_dir := "user://zone_shots"
var job := "porto_maua"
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
	await _frames(90)
	await _shot("zone_start_cockpit")
	run.cams.set_mode(CarCameras.Mode.CHASE)
	run.cams.snap()
	if run.zone.zdef.id == "lapa_centro":
		await _lapa()
		get_tree().quit()
		return
	if run.def.landmark == "pedra_do_sal":
		await _pedra()
		get_tree().quit()
		return
	# Saúde: a colonial street up the hill, washing lines and people.
	_place(Vector3(110, 0, -270), Vector3(1, 0, 0))
	await _frames(40)
	await _shot("zone_saude_chase")
	# The quay: cranes and the freighter alongside.
	_place(Vector3(120, 0, 205), Vector3(1, 0, 0))
	await _frames(40)
	await _shot("zone_quay_chase")
	# The A Noite tower at the west end of the quay avenue.
	_place(Vector3(60, 0, 0), Vector3(-1, 0, 0))
	await _frames(40)
	await _shot("zone_maua_chase")
	# The crane drop across the yard's middle aisle.
	_place(Vector3(140, 0, 130), Vector3(1, 0, 0))
	run.zone.drop_stack(run.zone.zdef.marker("y_drop_a"), run.zone.zdef.marker("y_drop_b"))
	await _frames(8)
	await _shot("zone_drop_falling")
	await _frames(80)
	await _shot("zone_drop_landed")
	# Overhead.
	var cam := Camera3D.new()
	cam.far = 5000.0
	add_child(cam)
	cam.position = Vector3(180, 320, 330)
	cam.look_at(Vector3(180, 0, -40))
	cam.make_current()
	run.hud.visible = false
	await _frames(20)
	await _shot("zone_overhead")
	get_tree().quit()


func _lapa() -> void:
	# The Arcos crossing the Rua dos Arcos block, seen from the north-south street.
	_place(Vector3(80, 0, -88), Vector3(0, 0, -1))
	await _frames(40)
	await _shot("lapa_arcos_chase")
	_place(Vector3(160, 0, -150), Vector3(0, 0, 1))
	run.cams.set_mode(CarCameras.Mode.COCKPIT)
	run.cams.snap()
	await _frames(40)
	await _shot("lapa_arcos_cockpit")
	run.cams.set_mode(CarCameras.Mode.CHASE)
	# A colonial street with the bars.
	_place(Vector3(200, 0, -160), Vector3(1, 0, 0))
	await _frames(40)
	await _shot("lapa_rua_chase")
	# The garagem with the Delegacia do Porto crates.
	var cam := Camera3D.new()
	cam.far = 5000.0
	add_child(cam)
	cam.position = Vector3(274, 2.4, -249)
	cam.look_at(Vector3(280, 1.4, -236))
	cam.make_current()
	run.hud.visible = false
	await _frames(20)
	await _shot("lapa_garagem")
	cam.position = Vector3(160, 300, 150)
	cam.look_at(Vector3(160, 0, -120))
	await _frames(20)
	await _shot("lapa_overhead")


## Pedra do Sal (ch1 landmark, 2026-12-08): the rock over the Saúde roofs from the street, then close.
func _pedra() -> void:
	_place(Vector3(270, 0, -120), Vector3(0, 0, -1))
	await _frames(40)
	await _shot("pedra_street_chase")
	run.cams.set_mode(CarCameras.Mode.COCKPIT)
	run.cams.snap()
	await _frames(30)
	await _shot("pedra_street_cockpit")
	var cam := Camera3D.new()
	cam.far = 5000.0
	add_child(cam)
	cam.position = Vector3(300, 38, -170)
	cam.look_at(Vector3(225, 12, -225))
	cam.make_current()
	run.hud.visible = false
	await _frames(20)
	await _shot("pedra_close")


func _place(p: Vector3, face: Vector3) -> void:
	var xf := run.zone.frame_near(p, face)
	run.player.teleport(xf)
	run.player.linear_velocity = Vector3.ZERO
	run.cams.snap()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("shot %s  draws=%d  prims=%dk  fps=%d" % [name, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, Engine.get_frames_per_second()])
