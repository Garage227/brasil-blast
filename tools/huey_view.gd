extends Node3D
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1280x720 res://tools/huey_view.tscn -- --out=DIR
## Turntable stills of the boss helicopter model, lit like late afternoon.

func _ready() -> void:
	var out := "user://shots"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.62, 0.7)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.5, 0.5, 0.55)
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	add_child(sun)
	var m := Helicopter.build_model()
	add_child(m)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	var views := {"front3q": Vector3(-9, 3, -12), "side": Vector3(-15, 2, 3), "rear3q": Vector3(9, 5, 16), "top": Vector3(0.5, 18, 3)}
	for k in views:
		cam.position = views[k]
		cam.look_at(Vector3(0, 1.2, 3), Vector3.UP if k != "top" else Vector3.FORWARD)
		for i in 4:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out + "/huey_" + k + ".png")
	get_tree().quit()
