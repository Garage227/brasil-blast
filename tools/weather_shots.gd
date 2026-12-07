extends Control
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 res://tools/weather_shots.tscn -- --out=DIR [--only=a,b]
## Weather screenshots (2026-12-05): each kind in a few districts and times, chase and cockpit,
## with the AI driving for a few seconds so the spray, puddles and wipers are going.

var out_dir := "user://shots"
var only := ""

const SHOTS := [
	# [name, job, weather, view (0 cockpit, 1 chase), seconds driven]
	["w01_aterro_clear_chase", "aterro_intercept", "clear", 1, 4.0],
	["w02_aterro_overcast_chase", "aterro_intercept", "overcast", 1, 4.0],
	["w03_aterro_rain_chase", "aterro_intercept", "rain", 1, 5.0],
	["w04_aterro_rain_cockpit", "aterro_intercept", "rain", 0, 5.0],
	["w05_lapa_night_rain_cockpit", "lapa_getaway", "rain", 0, 5.0],
	["w06_lapa_night_rain_chase", "lapa_getaway", "rain", 1, 5.0],
	["w07_copa_storm_chase", "copa_reveillon", "storm", 1, 6.0],
	["w08_santa_storm_cockpit", "santa_escolta", "storm", 0, 6.0],
	["w09_porto_dusk_rain_chase", "aterro_pega", "rain", 1, 5.0],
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
	Game.tier = 2
	for s in SHOTS:
		if only != "" and not only.split(",").has(s[0].substr(0, 3)):
			continue
		await _at(s[1], s[2], s[3], s[4], s[0])
	get_tree().quit()


func _at(job: String, weather: String, view: int, secs: float, shot: String) -> void:
	Game.current_job = job
	OS.set_environment("BB_WEATHER", weather)
	RunController.force_autoplay = true
	RunController.force_embedded = true
	var g: GameRoot = load("res://mission/run.tscn").instantiate()
	add_child(g)
	await _frames(3)
	var r: RunController = g.world
	r.state = "live"
	r.countdown = 0.0
	r._hold_all(false)
	r.autoplay_guns = false
	r.cams.set_view(view)
	await _frames(int(secs * 120.0))
	await _shot(shot)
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
