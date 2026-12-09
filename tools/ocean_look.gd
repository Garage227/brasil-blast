extends Node3D
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1280x720 res://tools/ocean_look.tscn -- --out=FILE [--tod=noon|dusk|night] [--cam=surf|top|sand]
## Beach and ocean look-dev (2026-12-09): a straight beach with the real sand, wet band, ocean
## shader and beach life, lit like a job at the given time of day, one shot. Seconds, not minutes.
const _OCEAN := preload("res://world/ocean.gd")

func _ready() -> void:
	var out := "/tmp/ocean_look.png"
	var tod := "noon"
	var cam_kind := "surf"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		elif a.begins_with("--tod="): tod = a.substr(6)
		elif a.begins_with("--cam="): cam_kind = a.substr(6)
	var p: Dictionary = Atmosphere.PRESETS[tod]
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = p.sky_horizon
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = p.sky_top.lerp(p.sky_horizon, 0.5)
	env.ambient_light_energy = p.ambient
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = p.sun_rot
	sun.light_color = p.sun_color
	sun.light_energy = p.sun_energy
	add_child(sun)
	RenderingServer.global_shader_parameter_set("bb_sky", Vector3(p.sky_top.r, p.sky_top.g, p.sky_top.b))
	RenderingServer.global_shader_parameter_set("bb_horizon", Vector3(p.sky_horizon.r, p.sky_horizon.g, p.sky_horizon.b))
	RenderingServer.global_shader_parameter_set("bb_sun_dir", sun.global_transform.basis.z)
	RenderingServer.global_shader_parameter_set("bb_lamp_glow", 2.2 if p.night else 0.0)
	# The beach: x across (sea at +x), z along. Sand 0..64, wet band 64..71, water from 70.
	var kit := CityKit.new(3)
	var shore := 70.0
	for z0 in range(-600, 600, 6):
		var z1 := z0 + 6
		kit.quad("sand", Vector3(0, 0.02, z0), Vector3(0, 0.02, z1), Vector3(shore - 6.5, 0.02, z1), Vector3(shore - 6.5, 0.02, z0))
		kit.quad_uv("wetsand", [Vector3(shore - 6.5, 0.02, z0), Vector3(shore - 6.5, 0.02, z1), Vector3(shore + 0.6, 0.02, z1), Vector3(shore + 0.6, 0.02, z0)],
			[Vector2(z0 / 6.0, 0.0), Vector2(z1 / 6.0, 0.0), Vector2(z1 / 6.0, 1.0), Vector2(z0 / 6.0, 1.0)])
	var holder := Node3D.new()
	add_child(holder)
	kit.finish(holder)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var zs := []
	var z := -3000.0
	while z <= 3000.0:
		zs.append(z)
		z += 10.0 if absf(z) < 700.0 else 60.0
	for i in zs.size() - 1:
		for j in _OCEAN.OUT.size() - 1:
			var o0: float = _OCEAN.OUT[j]
			var o1: float = _OCEAN.OUT[j + 1]
			var za: float = zs[i]
			var zb: float = zs[i + 1]
			for v in [[o0, za], [o0, zb], [o1, zb], [o0, za], [o1, zb], [o1, za]]:
				st.set_uv(Vector2(v[0], v[1]))
				st.add_vertex(Vector3(shore + v[0], 0.04, v[1]))
	var sea := MeshInstance3D.new()
	sea.mesh = st.commit()
	sea.material_override = _OCEAN.material(_OCEAN.ATLANTIC if tod != "bay" else _OCEAN.BAY)
	add_child(sea)
	var cam := Camera3D.new()
	cam.far = 9000.0
	cam.fov = 62.0
	add_child(cam)
	match cam_kind:
		"top":
			cam.look_at_from_position(Vector3(40, 60, -40), Vector3(80, 0, 20))
		"sand":
			cam.look_at_from_position(Vector3(40, 1.7, 0), Vector3(120, 1.0, 60))
		"water":   # a car out on the water (Daniel's screenshot, 2026-12-09)
			cam.look_at_from_position(Vector3(260, 3.2, -20), Vector3(420, 0.0, 60))
		_:
			cam.look_at_from_position(Vector3(40, 22, -70), Vector3(95, 0, 10))
	cam.make_current()
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
