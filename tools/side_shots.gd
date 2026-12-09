extends Node3D
## Low side views of every CarArt.display() car (the cutscene/stage cars) on a bright ground, so
## floating wheels or a see-through underbody show at once (2026-12-09).
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --resolution 960x400 res://tools/side_shots.tscn -- --out=DIR
## One PNG per kind: side_<kind>.png (camera 0.45 m up, square to the flank) and low_<kind>.png
## (0.25 m up, 3/4 front, looking under the sill).

const KINDS := [["coupe", Color(0.86, 0.40, 0.07)], ["rival", Color(0.85, 0.82, 0.10)], ["cometa", Color(0.70, 0.08, 0.08)],
	["sedan", Color(0.62, 0.78, 0.82)], ["cab", Color(0.95, 0.80, 0.12)], ["wagon", Color(0.82, 0.75, 0.55)],
	["police_sedan", Color(0.06, 0.06, 0.07)], ["beetle", Color(0.16, 0.32, 0.68)], ["besouro", Color(0.35, 0.72, 0.20)], ["besouro_civ", Color(0.22, 0.40, 0.33)],
	["van", Color(0.40, 0.62, 0.80)], ["pickup", Color(0.75, 0.30, 0.10)], ["truck", Color(0.62, 0.20, 0.10)],
	["bus", Color(0.20, 0.38, 0.62)], ["furacao", Color(0.9, 0.9, 0.85)], ["viuva", Color(0.05, 0.05, 0.06)]]
var out_dir := "/tmp/side_shots"
var game := false            ## --game: the gameplay BBVehicle of each traffic kind instead (comparison)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a == "--game":
			game = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.80, 0.86, 0.92)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.82, 0.88)
	e.ambient_light_energy = 0.6
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.85, 0.80, 0.62)      # bright sand: any hole under the body reads
	ground.material_override = gm
	add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 34.0
	add_child(cam)
	cam.make_current()
	for k in KINDS:
		var car: Node3D
		if game:
			var Tr = load("res://mission/traffic.gd")
			var spec: Dictionary = {}
			for tk in Tr.KINDS:
				if Tr.KINDS[tk].model == k[0]:
					spec = Tr.KINDS[tk]
			if spec.is_empty():
				continue
			var v := BBVehicle.new()
			v.tuning = Tr.scaled_tuning(spec)
			v.model_kind = k[0]
			v.body_color = k[1]
			add_child(v)
			v.freeze = true
			v.set_physics_process(false)
			v.global_position = Vector3(0, v.tuning.com_height, 0)
			car = v
		else:
			car = CarArt.display(k[0], k[1])
			add_child(car)
		if OS.get_environment("SHOT_NOUNDER") == "1":
			for n in car.find_children("*", "MeshInstance3D", true, false):
				if String(n.name) in ["Underbody", "GreenhouseCowl"]:
					n.visible = false
		if OS.get_environment("SHOT_LIST") == "1":
			for n in car.find_children("*", "MeshInstance3D", true, false):
				var ab: AABB = (n as MeshInstance3D).get_aabb()
				print("NODE ", k[0], " ", car.get_path_to(n), " ", (n as Node3D).position, " ", ab)
		var big: bool = k[0] in ["bus", "truck"]
		var d := 11.0 if big else 7.0
		cam.global_transform = Transform3D(Basis(), Vector3(d, 0.45, 0.0)).looking_at(Vector3(0, 0.55, 0), Vector3.UP)
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join("side_%s.png" % k[0]))
		cam.global_transform = Transform3D(Basis(), Vector3(d * 0.75, 0.25, -d * 0.5)).looking_at(Vector3(0, 0.35, 0), Vector3.UP)
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join("low_%s.png" % k[0]))
		car.queue_free()
		await get_tree().process_frame
	print("SIDE SHOTS done")
	get_tree().quit()
