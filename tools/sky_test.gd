extends Node3D
## Renders the painted sky at each time of day, camera pitched up, for look checks.

func _ready() -> void:
	var out := "/tmp/sky"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = Atmosphere.sky_material()
	env.fog_enabled = true
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 70
	add_child(cam)
	cam.rotation_degrees = Vector3(12, 30, 0)
	for tod in Atmosphere.ORDER:
		Atmosphere.apply(env, sun, tod)
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/sky_%s.png" % [out, tod])
	get_tree().quit()
