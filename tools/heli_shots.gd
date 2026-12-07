extends Control
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 res://tools/heli_shots.tscn -- --out=DIR
## The Gavião boss: approach, the hover window from the cockpit and the chase cam, an overfly,
## then a forced kill: the fall and the burning wreck on the bridge.

var out_dir := "user://shots"


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.save_path = "user://save_shots.json"
	Game.reset_new_game()
	Game.tier = 4
	Game.current_job = "ponte_gaviao"
	RunController.force_autoplay = true
	RunController.force_embedded = true
	var g: GameRoot = load("res://mission/run.tscn").instantiate()
	add_child(g)
	await _frames(3)
	var r: RunController = g.world
	r.autoplay_guns = false
	var h: Helicopter = r.heli
	dbg_run = r
	r.cams.set_view(1)
	await _secs(7.0)
	await _shot("h1_approach_chase")
	# Wait for the hover.
	var waited := 0.0
	while h.move != "hover" and waited < 30.0:
		await _secs(0.5)
		waited += 0.5
	await _secs(2.5)
	r.cams.set_view(0)
	await _frames(20)
	await _shot("h2_hover_cockpit")
	r.cams.set_view(1)
	await _frames(20)
	await _shot("h3_hover_chase")
	waited = 0.0
	while h.move != "overfly" and h.move != "rockets" and waited < 20.0:
		await _secs(0.5)
		waited += 0.5
	await _secs(2.0)
	await _shot("h4_" + h.move)
	h.apply_hit(5000.0, h.global_position, r.player)
	await _secs(1.2)
	await _shot("h5_falling")
	await _secs(3.5)
	await _shot("h6_wreck")
	get_tree().quit()


func _secs(s: float) -> void:
	await _frames(int(s * Engine.physics_ticks_per_second))


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


var dbg_run: RunController

func _shot(n: String) -> void:
	if dbg_run and dbg_run.heli:
		var h := dbg_run.heli
		var l: Vector3 = dbg_run.player.global_transform.affine_inverse() * h.global_position
		print("HELI ", n, " move=", h.move, " local=", l, " d=", l.length(), " hp=", h.hp, " shots=", h.shots_at_player, " hits=", h.hits_on_player)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(n + ".png"))
	print("shot ", n)
