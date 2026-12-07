extends Node3D
## Every body side by side for art review: one 3/4 front and one 3/4 rear per car, tiled into
## a single sheet.  xvfb-run godot --rendering-driver opengl3 res://tools/car_gallery.tscn -- --out=DIR

const CARS := [
	["coupe", Color(0.86, 0.40, 0.07), Vector2(-1.20, 1.47)],
	["rival", Color(0.85, 0.82, 0.10), Vector2(-1.20, 1.47)],
	["sedan", Color(0.62, 0.78, 0.82), Vector2(-1.25, 1.45)],
	["cab", Color(0.95, 0.80, 0.12), Vector2(-1.25, 1.45)],
	["wagon", Color(0.82, 0.75, 0.55), Vector2(-1.25, 1.55)],
	["police_sedan", Color(0.06, 0.06, 0.07), Vector2(-1.25, 1.45)],
	["beetle", Color(0.16, 0.32, 0.68), Vector2(-1.15, 1.25)],
	["besouro", Color(0.35, 0.72, 0.20), Vector2(-1.15, 1.25)],
	["van", Color(0.40, 0.62, 0.80), Vector2(-1.20, 1.20)],
	["pickup", Color(0.75, 0.30, 0.10), Vector2(-1.40, 1.50)],
	["besouro_civ", Color(0.22, 0.40, 0.33), Vector2(-1.15, 1.25)],
	["truck", Color(0.62, 0.20, 0.10), Vector2(-2.3, 1.9)],
	["truck", Color(0.26, 0.29, 0.25), Vector2(-2.3, 1.9)],
	["bus", Color(0.20, 0.38, 0.62), Vector2(-2.7, 2.8)],
]
const W := 480
const H := 300
var out_dir := "user://"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.62, 0.68)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.78, 0.85)
	e.ambient_light_energy = 0.55
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	floor.mesh = pm
	floor.material_override = RetroMaterials.solid(Color(0.24, 0.24, 0.25))
	add_child(floor)
	var cam := Camera3D.new()
	cam.fov = 34.0
	add_child(cam)
	cam.current = true
	get_viewport().size = Vector2i(W, H)
	var sheet := Image.create(W * 4, H * ((CARS.size() + 1) / 2), false, Image.FORMAT_RGBA8)
	var i := 0
	for c in CARS:
		var root := CarArt.display(c[0], c[1])
		add_child(root)
		var big: bool = c[0] in ["truck", "bus"]
		var zoom := 2.1 if c[0] == "bus" else (1.6 if big else 1.0)
		for view in 2:
			var eye := Vector3(-4.6, 1.9, -5.6) if view == 0 else Vector3(4.4, 2.1, 5.4)
			cam.look_at_from_position(eye * zoom, Vector3(0, 0.75 * zoom, 0))
			for f in 4:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.resize(W, H)
			sheet.blit_rect(img, Rect2i(0, 0, W, H), Vector2i((i % 2) * W * 2 + view * W, (i / 2) * H))
		root.queue_free()
		await get_tree().process_frame
		i += 1
	sheet.save_png(out_dir.path_join("car_sheet.png"))
	print("sheet saved")
	get_tree().quit()
