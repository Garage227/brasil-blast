extends Control
## Loading-screen splash art (2026-12-09, Daniel: "loading screens with splash screens: characters, cars and locations").
## Each shot parks a car on a district road at a time of day, stands story cast beside it and frames
## a low hero camera, then saves a JPG into art/splash/. ui/loading_card.gd picks one per job from
## data/splash.json (district, time, car and cast tags written here too).
##
## VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -s "-screen 0 3440x1440x24" godot --resolution 3440x1440 \
##     res://tools/splash_shots.tscn -- --out=DIR [--only=aterro,lapa] [--manifest]
## --manifest also writes data/splash.json from SHOTS. Render on the real (Forward+) renderer so the
## grade, fog and shadows match the game; software Vulkan takes ~1-2 min per shot at 3440x1440.

var out_dir := "res://art/splash"
var only := ""
var write_manifest := false
const FOV_K := 0.78          ## every shot a touch tighter than its listed fov: the car fills the frame
const SHIFT_DEG := 7.0       ## swing the lens left so the car sits right of centre, clear of the dossier card

## name, job (district + lighting), time, route fraction, lane (m), car, car yaw (deg, + = nose right),
## camera [ahead, right, up] and target [ahead, right, up] in metres from the car, fov,
## cast [[id, ahead, right, turn deg (0 = faces the camera)]], caption (PT-BR, place · year).
const SHOTS := [
	{"name": "aterro_ventania_noon", "job": "aterro_intercept", "time": "noon", "frac": 0.16, "lat": 5.25, "car": "hero_coupe", "yaw": 0.0,
		"cam": [7.5, -4.2, 0.9], "at": [-0.4, 0.8, 0.9], "fov": 42.0, "cast": [["juca", 0.6, 2.1, 0.0]],
		"caption": "Aterro do Flamengo · 1974"},
	{"name": "aterro_cometa_dusk", "job": "aterro_pega", "time": "dusk", "frac": 0.10, "lat": 5.25, "car": "cometa_gt", "yaw": 0.0,
		"cam": [6.8, 4.4, 0.7], "at": [-0.6, -0.6, 1.0], "fov": 40.0, "cast": [["tiao", 0.6, -2.1, 0.0]],
		"caption": "Aterro do Flamengo · pôr do sol"},
	{"name": "porto_viuva_night", "job": "aterro_noturno", "time": "night", "frac": 0.30, "lat": 1.75, "car": "viuva_negra", "yaw": 0.0,
		"cam": [7.0, -3.6, 0.6], "at": [-0.4, 0.6, 1.0], "fov": 40.0, "cast": [["major_sousa", 0.4, 2.0, 0.0]],
		"caption": "O Major · Porto de madrugada"},
	{"name": "lapa_ventania_night", "job": "lapa_getaway", "aim": [0.42, 0.0, 11.0], "time": "night", "frac": 0.395, "lat": -1.75, "car": "hero_coupe", "yaw": 0.0, "shift": 1.0,
		"cam": [-7.5, -3.2, 1.0], "at": [10.0, 1.0, 4.5], "fov": 52.0, "cast": [["ademar", -0.6, 2.0, 0.0], ["juca", 0.8, 2.3, 10.0]],
		"caption": "Arcos da Lapa · madrugada"},
	{"name": "lapa_besouro_dusk", "job": "lapa_comprador", "time": "dusk", "frac": 0.22, "lat": 1.75, "car": "besouro_turbo", "yaw": 0.0,
		"cam": [6.2, 3.8, 0.8], "at": [-0.5, -0.5, 1.0], "fov": 42.0, "cast": [["sonia", 0.8, -1.9, 0.0]],
		"caption": "Sônia Faísca · Lapa"},
	{"name": "lapa_bigode_night", "job": "lapa_lista", "time": "night", "frac": 0.35, "lat": 1.75, "car": "perua_brava", "yaw": 0.0,
		"cam": [7.6, -4.0, 1.1], "at": [-0.6, 0.6, 1.0], "fov": 42.0, "cast": [["bigode", 0.6, 2.1, 0.0]],
		"caption": "Bigode · Rua do Riachuelo"},
	{"name": "porto_maua_noon", "job": "porto_maua", "full": true, "time": "noon", "frac": 0.05, "lat": 1.75, "car": "hero_coupe", "yaw": 0.0,
		"cam": [-8.0, -3.6, 1.2], "at": [12.0, 2.0, 4.0], "fov": 52.0, "cast": [["lia", -0.8, 2.0, 0.0]],
		"caption": "Praça Mauá · Porto do Rio"},
	{"name": "porto_cais_dusk", "job": "porto_furgao", "time": "dusk", "frac": 0.30, "lat": 1.75, "car": "perua_brava", "yaw": 0.0,
		"cam": [7.0, 4.0, 0.8], "at": [-0.6, -0.6, 1.0], "fov": 42.0, "cast": [["lia", 0.6, -2.0, 0.0], ["seu_dito", -1.0, -2.4, 10.0]],
		"caption": "Cais do Porto · fim de tarde"},
	{"name": "porto_cais_night", "job": "porto_cais", "time": "night", "frac": 0.55, "lat": 1.75, "car": "hero_coupe", "yaw": 0.0,
		"cam": [7.2, -4.0, 0.8], "at": [-0.4, 0.6, 1.0], "fov": 42.0, "cast": [["juca", 0.5, 2.0, 0.0]],
		"caption": "Zona Portuária · madrugada"},
	{"name": "copa_ventania_noon", "job": "copa_concreto", "time": "noon", "frac": 0.45, "lat": 5.25, "car": "hero_coupe", "yaw": 0.0,
		"cam": [7.8, 4.4, 1.0], "at": [-0.6, -0.6, 1.0], "fov": 44.0, "cast": [["juca", 0.4, -2.0, 0.0], ["lia", -1.3, -2.3, 10.0]],
		"caption": "Avenida Atlântica · Copacabana"},
	{"name": "copa_cometa_night", "job": "aterro_pega_marcao", "time": "night", "frac": 0.55, "lat": 5.25, "car": "cometa_gt", "yaw": 0.0,
		"cam": [7.0, 4.0, 0.7], "at": [-0.6, -0.6, 1.0], "fov": 42.0, "cast": [["marcao", 0.6, -2.0, 0.0]],
		"caption": "Marcão Turbo · Copacabana de madrugada"},
	{"name": "copa_besouro_dusk", "job": "copa_piloto", "time": "dusk", "frac": 0.80, "lat": 5.25, "car": "besouro_turbo", "yaw": 0.0,
		"cam": [6.4, -3.8, 0.8], "at": [-0.6, 0.6, 1.0], "fov": 44.0, "cast": [],
		"caption": "Leme · pôr do sol"},
	{"name": "santa_besouro_dusk", "job": "santa_escolta", "time": "dusk", "frac": 0.50, "lat": 1.75, "car": "besouro_turbo", "yaw": 0.0,
		"cam": [6.4, -3.6, 1.0], "at": [-0.6, 0.6, 1.0], "fov": 44.0, "cast": [["zeze", 0.6, 2.0, 0.0]],
		"caption": "Dona Zezé · Santa Teresa"},
	{"name": "santa_ventania_noon", "job": "santa_corcovado", "time": "noon", "frac": 0.30, "lat": 1.75, "car": "hero_coupe", "yaw": 0.0,
		"cam": [7.0, 4.0, 1.0], "at": [-0.6, -0.6, 1.2], "fov": 44.0, "cast": [["juca", 0.4, -2.0, 0.0]],
		"caption": "Ladeiras de Santa Teresa"},
	{"name": "ponte_viuva_noon", "job": "ponte_comboio", "time": "noon", "frac": 0.45, "lat": 5.25, "car": "viuva_negra", "yaw": 0.0,
		"cam": [8.0, 4.2, 1.0], "at": [-0.6, -0.6, 1.0], "fov": 42.0, "cast": [["major_sousa", 0.4, -2.0, 0.0]],
		"caption": "Ponte Rio-Niterói · em obras"},
	{"name": "ponte_cometa_dusk", "job": "ponte_gaviao", "time": "dusk", "frac": 0.30, "lat": 5.25, "car": "cometa_gt", "yaw": 0.0,
		"cam": [7.0, 4.0, 0.8], "at": [-0.6, -0.6, 1.0], "fov": 42.0, "cast": [["tiao", 0.6, -2.0, 0.0]],
		"caption": "Tião Cromado · sobre a baía"},
	{"name": "madureira_perua_night", "job": "madureira_subida", "time": "night", "frac": 0.40, "lat": 1.75, "car": "perua_brava", "yaw": 0.0,
		"cam": [7.0, -4.0, 0.9], "at": [-0.6, 0.6, 1.0], "fov": 42.0, "cast": [["mestre_surdo", 0.6, 2.0, 0.0]],
		"caption": "Mestre Surdo · subúrbio"},
	{"name": "prologo_chico_night", "job": "prologo_chico", "full": true, "time": "night", "frac": 0.03, "lat": 1.75, "car": "hero_coupe", "yaw": 0.0,
		"cam": [-9.0, -2.4, 1.1], "at": [10.0, 0.4, 2.4], "fov": 50.0, "shift": 3.0, "cast": [["chico", -0.6, 2.0, 0.0]],
		"caption": "Chico · a última noite"},
]


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7)
		elif a == "--manifest":
			write_manifest = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	if write_manifest:
		_manifest()
	Game.save_path = "user://save_shots.json"
	Game.reset_new_game()
	Game.tier = 4
	Game.settings["auto_res"] = false
	Game.settings["render_scale"] = 1.0
	Game.settings["weather"] = false
	for s: Dictionary in SHOTS:
		if only != "" and not Array(only.split(",")).any(func(o): return str(s.name).begins_with(o)):
			continue
		await _at(s)
	get_tree().quit()


## data/splash.json: what the loading card reads (district comes from the job file).
func _manifest() -> void:
	var rows := []
	for s: Dictionary in SHOTS:
		var def: Resource = load("res://data/missions/%s.tres" % s.job)
		var cast := []
		for c in s.cast:
			cast.append(c[0])
		var d: String = def.district if def.district != "" else "aterro"
		rows.append({"file": "res://art/splash/%s.jpg" % s.name, "district": d, "time": s.time, "car": s.car,
			"cast": cast, "caption": s.caption})
	var f := FileAccess.open("res://data/splash.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(rows, "\t"))
	f.close()
	print("manifest ", rows.size(), " splashes")


func _at(s: Dictionary) -> void:
	var def: Resource = load("res://data/missions/%s.tres" % s.job)
	var keep_t: String = def.time_of_day
	var keep_w: String = def.weather
	def.time_of_day = s.time
	def.weather = "clear"
	Game.joyride = {}
	Game.current_job = s.job
	Game.current_car = s.car
	RunController.force_autoplay = true
	RunController.force_embedded = true
	var g: GameRoot = load("res://mission/run.tscn").instantiate()
	add_child(g)
	await _frames(3)
	var r: RunController = g.world
	for e in r.enemies.duplicate():
		r._remove_enemy(e)
	r.state = "live"
	r.takeover = false
	r.autoplay_guns = false
	if r.get("hud"):
		r.hud.visible = false
	for cl in g.find_children("*", "CanvasLayer", true, false):
		cl.visible = false
	r.driver.process_mode = Node.PROCESS_MODE_DISABLED
	var d: District = r.district
	# "full": the fraction is of the whole district path, as loop_shots' landmark vistas use it.
	var at_s: float = (d.length if s.get("full", false) else d.route_length) * float(s.frac)
	# Clear traffic near the car so the frame is the car, the cast and the place.
	if r.traffic:
		for c in r.traffic.cars.duplicate():
			if c.global_position.distance_to(d.point_at(at_s, 0.0)) < 70.0:
				r.traffic._remove(c)
	var f := d.frame_at(at_s, float(s.lat), 0.9)
	f.basis = f.basis * Basis(Vector3.UP, deg_to_rad(-float(s.yaw)))
	r.player.teleport(f)
	r.player.linear_velocity = Vector3.ZERO
	await _frames(50)
	r.player.freeze = true
	var o: Vector3 = r.player.global_position
	var fwd: Vector3 = -r.player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP)
	var ground := o.y - 0.45
	var local := func(v: Array) -> Vector3:
		return Vector3(o.x, ground, o.z) + fwd * float(v[0]) + right * float(v[1]) + Vector3.UP * float(v[2])
	var eye: Vector3 = local.call(s.cam)
	var people := []
	for c in s.cast:
		var p: Node3D = load("res://art/characters/%s.tscn" % c[0]).instantiate()
		r.add_child(p)
		var pos: Vector3 = local.call([c[1], c[2], 0.0])
		pos.y = _floor_y(r, pos, ground)
		p.global_position = pos
		var face := Vector3(eye.x, pos.y, eye.z)
		p.look_at(face, Vector3.UP)
		p.rotate_y(deg_to_rad(float(c[3])))
		people.append(p)
	r.cams.process_mode = Node.PROCESS_MODE_DISABLED
	var cam := Camera3D.new()
	cam.far = 8000.0
	cam.fov = float(s.fov) * FOV_K
	# The cine camera's mask: no cockpit cabin (layer 4), no own door-mirror head (8), no mirror
	# sun. With every layer on, the player car's cabin pillars and headliner stood up through
	# its roof as a dark frame in every splash (Daniel 2026-12-10).
	cam.cull_mask = 0xFFFFF & ~(4 | 8) & ~CarCameras.MIRROR_SUN_LAYER
	r.add_child(cam)
	var target: Vector3 = local.call(s.at)
	if s.has("aim"):     # a landmark down the road: [route fraction, lateral, height]
		target = d.point_at(d.route_length * float(s.aim[0]), float(s.aim[1])) + Vector3.UP * float(s.aim[2])
		print("aim dist ", eye.distance_to(target))
	cam.look_at_from_position(eye, target)
	cam.rotate_y(deg_to_rad(float(s.get("shift", SHIFT_DEG))))
	cam.make_current()
	await _frames(20)
	await _shot(str(s.name))
	g.queue_free()
	def.time_of_day = keep_t
	def.weather = keep_w
	await _frames(3)


## Stand people on whatever is under them (kerb, pavement), not on the road plane.
func _floor_y(r: Node3D, p: Vector3, fallback: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 4.0)
	var hit := r.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.collider is RigidBody3D:
		return fallback
	return float(hit.position.y)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_jpg(ProjectSettings.globalize_path(out_dir).path_join(n + ".jpg"), 0.9)
	print("shot ", n, " ", img.get_size())
