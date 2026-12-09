extends Control
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1720x720 res://tools/vista_shots.tscn -- --out=DIR [--only=copa,aterro]
## Cityscape check (2026-12-08): landmark, sea and tree reads from the road in every district,
## at the time of day each shot names. Prefix match on --only (comma list).

var out_dir := "user://shots"
var only := ""

## [name, job, fraction of the route, lateral m, turn deg (+ = right), view (0 cockpit, 1 chase), time]
const SHOTS := [
	["copa_a_noon", "aterro_ultima_fuga", 0.12, 5.25, 0.0, 1, "noon"],
	["copa_b_noon", "aterro_ultima_fuga", 0.50, 5.25, 0.0, 1, "noon"],
	["copa_z_air", "aterro_ultima_fuga", 0.50, 5.25, 70.0, 9, "noon"],
	["copa_c_sea", "aterro_ultima_fuga", 0.50, 5.25, 55.0, 0, "noon"],
	["copa_d_dusk", "aterro_ultima_fuga", 0.80, 5.25, 0.0, 1, "dusk"],
	["copa_e_back", "aterro_ultima_fuga", 0.70, 5.25, 180.0, 1, "dusk"],
	["copa_f_night", "aterro_ultima_fuga", 0.45, 5.25, 0.0, 1, "night"],
	["copa_t_tunnel", "aterro_ultima_fuga", 0.02, 5.25, 0.0, 1, "noon"],
	["copa_u_exit", "aterro_ultima_fuga", 0.005, 5.25, 0.0, 0, "noon"],
	["copa_g_leme", "aterro_ultima_fuga", 0.84, 5.25, 0.0, 1, "noon"],
	["copa_h_mirante", "aterro_ultima_fuga", 0.92, 5.25, 0.0, 1, "dusk"],
	["copa_i_curve", "aterro_ultima_fuga", 0.93, 5.25, 150.0, 1, "noon"],
	["niem_a_climb", "ride:niemeyer", 0.18, 5.25, 0.0, 1, "noon"],
	["niem_b_ledge", "ride:niemeyer", 0.35, 5.25, 0.0, 1, "noon"],
	["niem_c_sea", "ride:niemeyer", 0.45, 5.25, 60.0, 0, "dusk"],
	["niem_d_joa", "ride:niemeyer", 0.75, 5.25, 0.0, 1, "noon"],
	["niem_e_back", "ride:niemeyer", 0.55, 5.25, 180.0, 1, "dusk"],
	["niem_f_night", "ride:niemeyer", 0.70, 5.25, 0.0, 1, "night"],
	["niem_g_irmaos", "ride:niemeyer", 0.20, 5.25, -35.0, 1, "noon"],
	["niem_z_air", "ride:niemeyer", 0.40, 5.25, 70.0, 9, "noon"],
	["nit_a_front", "ride:niteroi", 0.20, 5.25, 0.0, 1, "noon"],
	["nit_m_median", "ride:niteroi", 0.10, 1.75, 0.0, 1, "noon"],
	["nit_b_rio", "ride:niteroi", 0.40, 5.25, 70.0, 0, "dusk"],
	["nit_c_rio_noon", "ride:niteroi", 0.30, 5.25, 60.0, 1, "noon"],
	["nit_d_headland", "ride:niteroi", 0.76, 5.25, 0.0, 1, "noon"],
	["nit_e_saucer", "ride:niteroi", 0.82, 5.25, 40.0, 1, "dusk"],
	["nit_f_night", "ride:niteroi", 0.50, 5.25, 50.0, 1, "night"],
	["pro_a_night", "prologo_chico", 0.03, 5.25, 0.0, 1, "night"],
	["pro_b_right", "prologo_chico", 0.03, 5.25, 60.0, 1, "night"],
	["pro_c_noon", "prologo_chico", 0.03, 5.25, 60.0, 1, "noon"],
	["pro_d_cristo", "prologo_chico", 0.03, 1.75, 0.0, 0, "night"],
	["pro_f_cristo", "prologo_chico", 0.20, 1.75, 0.0, 0, "night"],
	["pro_g_cristo", "prologo_chico", 0.35, 1.75, 0.0, 1, "night"],
	# View 8: a long lens from the car to the statue (turn = field of view). View 7: a close
	# orbit of the statue itself (turn = bearing around it), to check the model.
	["pro_h_zoom", "prologo_chico", 0.03, 1.75, 6.0, 8, "night"],
	["pro_i_zoomday", "prologo_chico", 0.03, 1.75, 6.0, 8, "noon"],
	["pro_j_close", "prologo_chico", 0.03, 1.75, 0.0, 7, "night"],
	["pro_k_closeday", "prologo_chico", 0.03, 1.75, 35.0, 7, "noon"],
	["pro_l_peak", "prologo_chico", 0.03, 1.75, 24.0, 8, "dusk"],
	["pro_o_lens", "prologo_chico", 0.10, 1.75, 30.0, 8, "noon"],
	["pro_m_dusk", "prologo_chico", 0.20, 1.75, 0.0, 1, "dusk"],
	["pro_n_noon", "prologo_chico", 0.10, 1.75, 0.0, 1, "noon"],
	["pro_e_walk", "prologo_chico", 0.12, 10.0, 0.0, 1, "noon"],
	["copa_w_walk", "aterro_ultima_fuga", 0.40, 10.0, 0.0, 1, "noon"],
	# Beach and ocean pass (2026-12-09): on the sand looking along the beach, over the surf.
	["copa_s_sand", "aterro_ultima_fuga", 0.45, 30.0, 0.0, 10, "noon"],
	["copa_s_sand_sea", "aterro_ultima_fuga", 0.45, 50.0, 62.0, 10, "noon"],
	["copa_s_surf", "aterro_ultima_fuga", 0.45, 55.0, 20.0, 11, "noon"],
	["copa_s_sand_dusk", "aterro_ultima_fuga", 0.45, 30.0, 0.0, 10, "dusk"],
	["copa_s_surf_dusk", "aterro_ultima_fuga", 0.45, 55.0, 20.0, 11, "dusk"],
	["aterro_a_noon", "aterro_intercept", 0.20, 5.25, 0.0, 1, "noon"],
	["aterro_b_bay", "aterro_intercept", 0.55, 5.25, 60.0, 0, "noon"],
	["aterro_c_back", "aterro_intercept", 0.55, 5.25, 180.0, 1, "dusk"],
	["lapa_a_dusk", "lapa_getaway", 0.30, 5.25, 0.0, 1, "dusk"],
	["porto_a_noon", "porto_maua", 0.30, 5.25, 0.0, 1, "noon"],
	["santa_a_dusk", "santa_escolta", 0.50, 1.75, 0.0, 1, "dusk"],
	["ponte_a_noon", "ponte_comboio", 0.55, 5.25, 0.0, 1, "noon"],
	["ponte_b_back", "ponte_comboio", 0.55, 5.25, 180.0, 1, "dusk"],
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
	if _cur_g:
		_cur_g.queue_free()
	get_tree().quit()


var _cur_g: Node = null      ## the loaded job, kept while the next shot needs the same job and time
var _cur_key := ""
var _cur_def: Resource = null
var _cur_keep := ""


func _wanted(n: String) -> bool:
	for p in only.split(","):
		if n.begins_with(p):
			return true
	return false


func _at(s: Array) -> void:
	var job: String = s[1]
	var key := job + "|" + str(s[6])
	if key != _cur_key:
		if _cur_g:
			_cur_g.queue_free()
			if _cur_def:
				_cur_def.time_of_day = _cur_keep
			await _frames(3)
		var def: Resource = null
		var keep := ""
		if job.begins_with("ride:"):
			Game.start_joyride(job.substr(5), s[6], "clear", false)
		else:
			Game.joyride = {}
			def = load("res://data/missions/%s.tres" % job)
			keep = def.time_of_day
			def.time_of_day = s[6]
			Game.current_job = job
		RunController.force_autoplay = true
		RunController.force_embedded = true
		var g0: GameRoot = load("res://mission/run.tscn").instantiate()
		add_child(g0)
		await _frames(3)
		_cur_g = g0
		_cur_key = key
		_cur_def = def
		_cur_keep = keep
	var g: GameRoot = _cur_g
	var r: RunController = g.world
	for e in r.enemies.duplicate():
		r._remove_enemy(e)
	r.state = "live"
	r.takeover = false
	r.autoplay_guns = false
	if r.get("hud"):
		r.hud.visible = false
	r.driver.process_mode = Node.PROCESS_MODE_DISABLED
	var d := r.district
	var f := d.frame_at(d.route_length * float(s[2]), float(s[3]), 0.9)
	if int(s[5]) < 7:
		f.basis = f.basis * Basis(Vector3.UP, deg_to_rad(-float(s[4])))
	r.player.teleport(f)
	r.player.linear_velocity = Vector3.ZERO
	if int(s[5]) == 9:      # the car frozen 40 m up, nose down: a look over the water
		r.player.freeze = true
		r.player.teleport(Transform3D(f.basis * Basis(Vector3.RIGHT, deg_to_rad(-28.0)), f.origin + Vector3.UP * 40.0))
	r.cams.set_view(0 if int(s[5]) >= 7 else int(s[5]))
	await _frames(40)
	r.cams.snap()
	await _frames(4)
	var lens: Camera3D = null
	if int(s[5]) == 10 or int(s[5]) == 11:
		# 10: standing on the sand (lateral m from the route, turned by s[4] deg from along the
		# route); 11: 22 m over the sand looking down the surf line (beach and ocean pass 2026-12-09).
		lens = Camera3D.new()
		lens.far = 9000.0
		lens.fov = 62.0
		r.cams.process_mode = Node.PROCESS_MODE_DISABLED
		r.add_child(lens)
		var sp := d.route_length * float(s[2])
		var eye := d.point_at(sp, float(s[3]))
		eye.y = 1.7 if int(s[5]) == 10 else 22.0
		var fw := d.forward_at(sp).rotated(Vector3.UP, deg_to_rad(-float(s[4])))
		var look := eye + fw * 50.0
		look.y = eye.y - (0.0 if int(s[5]) == 10 else 14.0)
		lens.look_at_from_position(eye, look)
		lens.make_current()
		await _frames(6)
	elif int(s[5]) == 7 or int(s[5]) == 8:
		var sky := d.find_children("RioSkyline", "", true, false)
		var top: Vector3 = sky[0].get("cristo_top") if sky.size() > 0 else Vector3.ZERO
		var sz: float = sky[0].get("cristo_size") if sky.size() > 0 else 30.0
		lens = Camera3D.new()
		lens.far = 20000.0
		r.cams.process_mode = Node.PROCESS_MODE_DISABLED
		r.add_child(lens)
		if int(s[5]) == 8:
			var eye := f.origin + Vector3.UP * 1.2
			lens.fov = float(s[4])
			lens.look_at_from_position(eye, top + Vector3.UP * sz * (0.5 if s[4] < 10.0 else -4.0))
		else:
			var flat := (f.origin - top)
			flat.y = 0.0
			var dir := flat.normalized().rotated(Vector3.UP, deg_to_rad(float(s[4])))
			lens.fov = 30.0
			lens.look_at_from_position(top + dir * sz * 3.2 + Vector3.UP * sz * 0.2, top + Vector3.UP * sz * 0.45)
		lens.make_current()
		await _frames(6)
	await _shot(str(s[0]))
	if lens:
		lens.queue_free()
		r.cams.process_mode = Node.PROCESS_MODE_INHERIT
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(n + ".png"))
	print("shot ", n)
