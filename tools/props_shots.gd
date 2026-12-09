extends Control
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1720x720 res://tools/props_shots.tscn -- --out=DIR [--only=a,b]
## Street props look check (2026-12-08): each kind up close in the game's own render and grade,
## day and night, and a few frames of things breaking.

var out_dir := "user://props_shots"
var only := ""

## [name, job, tod, kind, skip, cam offset in the prop frame (+X road, +Y up, +Z along), look height, action]
const SHOTS := [
	["a_banca_noon", "aterro_intercept", "noon", "banca", 0, Vector3(5.5, 2.2, 5.0), 1.4, ""],
	["b_orelhao_noon", "aterro_intercept", "noon", "orelhao", 0, Vector3(-2.6, 1.7, 1.6), 1.6, ""],
	["c_orelhao_row_dusk", "aterro_intercept", "dusk", "orelhao", 1, Vector3(-3.5, 1.8, 4.5), 1.5, ""],
	["d_trash_noon", "aterro_intercept", "noon", "bar", 0, Vector3(3.2, 1.6, 3.4), 0.6, ""],
	["e_drum_noon", "aterro_intercept", "noon", "drum", 1, Vector3(2.0, 1.3, 1.6), 0.7, ""],
	["f_hydrant_mail", "aterro_intercept", "noon", "hydrant", 0, Vector3(2.4, 1.2, 2.2), 0.6, ""],
	["g_lamps_night", "lapa_getaway", "night", "lamp", 6, Vector3(4.0, 3.0, 16.0), 5.0, ""],
	["h_lamp_down_night", "lapa_getaway", "night", "lamp", 6, Vector3(4.0, 3.0, 16.0), 2.0, "ram"],
	["i_banca_hit", "aterro_intercept", "noon", "banca", 2, Vector3(9.0, 2.5, -6.0), 1.0, "ram"],
	["j_hydrant_geyser", "aterro_intercept", "dusk", "hydrant", 1, Vector3(6.0, 2.0, 5.0), 1.5, "ram"],
	["k_sign_bench", "aterro_intercept", "noon", "sign", 0, Vector3(3.5, 1.8, 3.5), 1.2, ""],
	["l_mailbox", "aterro_intercept", "noon", "mailbox", 0, Vector3(2.2, 1.4, 1.8), 0.8, ""],
]


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.save_path = "user://save_shots.json"
	Game.reset_new_game()
	Game.tier = 4
	for s: Array in SHOTS:
		if only != "" and not _wanted(str(s[0])):
			continue
		await _at(s)
	get_tree().quit()


func _wanted(n: String) -> bool:
	for p in only.split(","):
		if n.begins_with(p):
			return true
	return false


func _at(s: Array) -> void:
	var job: String = s[1]
	Game.joyride = {}
	var def: Resource = load("res://data/missions/%s.tres" % job)
	var keep: String = def.time_of_day
	def.time_of_day = s[2]
	Game.current_job = job
	RunController.force_autoplay = true
	RunController.force_embedded = true
	var g: GameRoot = load("res://mission/run.tscn").instantiate()
	add_child(g)
	await _frames(3)
	var r: RunController = g.world
	for e in r.enemies.duplicate():
		r._remove_enemy(e)
	if r.traffic:
		r.traffic.target_count = 0
		for c in r.traffic.cars.duplicate():
			r.traffic._remove(c)
	r.state = "live"
	r.takeover = false
	r.autoplay_guns = false
	if r.get("hud"):
		r.hud.visible = false
	r.driver.process_mode = Node.PROCESS_MODE_DISABLED
	var d := r.district
	var sp: Node = d.props
	var idx := -1
	var n := 0
	for i in sp.props.size():
		if sp.props[i].kind == s[3]:
			if n == int(s[4]):
				idx = i
				break
			n += 1
	if idx < 0:
		print("no ", s[3])
		g.queue_free()
		def.time_of_day = keep
		return
	var p: Dictionary = sp.props[idx]
	var xf: Transform3D = p.xf
	# Park the player far away so it never photobombs (unless it is the one doing the hit).
	r.player.teleport(d.frame_at(40.0, 5.25, 0.9))
	var cam := Camera3D.new()
	cam.fov = 50.0
	d.add_child(cam)
	cam.global_position = xf * (s[5] as Vector3)
	cam.look_at(p.pos + Vector3.UP * float(s[6]), Vector3.UP)
	cam.make_current()
	if s[7] == "ram":
		var dir := (-xf.basis.z.normalized() * 0.8 - xf.basis.x.normalized() * 0.6).normalized()
		r.player.teleport(Transform3D(Basis.looking_at(dir, Vector3.UP), p.pos - dir * 8.0 + Vector3.UP * 0.75))
		await _frames(2)
		r.player.linear_velocity = dir * 60.0 / 3.6
		r.player.throttle_input = 0.4
		var t := 0
		while p.alive and t < 120:
			await _frames(1)
			t += 1
		await _frames(30 if s[3] != "lamp" else 140)
		r.player.teleport(d.frame_at(40.0, 5.25, 0.9))
		r.player.linear_velocity = Vector3.ZERO
		await _frames(2 if s[3] != "lamp" else 10)
	else:
		await _frames(30)
	await _shot(str(s[0]))
	g.queue_free()
	def.time_of_day = keep
	await _frames(3)


func _frames(k: int) -> void:
	for i in k:
		await get_tree().physics_frame


func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(nm + ".png"))
	print("shot ", nm)
