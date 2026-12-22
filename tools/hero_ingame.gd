extends Control
## Look-dev only (Daniel 2026-12-18: "it must look good in game"): drops the Blender hero body
## (--body=X.glb, same swap as car_lab) into a real ch1 run with the game's own grade, and
## shoots it at gameplay distance: chase cam, cockpit, and from another car ahead and alongside.
## xvfb-run godot --rendering-driver vulkan --resolution 3440x1440 res://tools/hero_ingame.tscn -- --body=X.glb | --opala=X.glb [--paint=blue|copper] --out=DIR [--job=prologo_entrega] [--at=0.3]

var out_dir := "/tmp/hero_ingame"
var body_glb := ""
var opala_glb := ""
var paint := "blue"
var job := "prologo_entrega"
var at := 0.30


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--body="):
			body_glb = a.substr(7)
		elif a.begins_with("--opala="):
			opala_glb = a.substr(8)
		elif a.begins_with("--paint="):
			paint = a.substr(8)
		elif a.begins_with("--job="):
			job = a.substr(6)
		elif a.begins_with("--at="):
			at = float(a.substr(5))
	DirAccess.make_dir_recursive_absolute(out_dir)
	if body_glb != "" or opala_glb != "":
		CarSpecs.geo_trim = true
		GunArt.chamfer = 0.006
		GunArt.fine = true
		CockpitInterior.lookdev = 1
		PixelPaint.plate_px = 14
		CarParts.round_sides = 24
	Game.save_path = "user://save_shots.json"
	Game.reset_new_game()
	# The game's own hero (2026-12-18): the Opala in the paint picked in the garage.
	Game.vanity["hero_coupe"] = {"paint": {"orange": "paint_laranja", "blue": "paint_azul", "copper": "paint_cobre", "copper_metal": "paint_cobre_metal"}.get(paint, "paint_azul")}
	Game.current_job = job
	RunController.force_autoplay = true
	RunController.force_embedded = true
	var gp: GameRoot = load("res://mission/run.tscn").instantiate()
	add_child(gp)
	var rp: RunController = gp.world
	await _frames(2)
	var v: Node3D = rp.player
	var model := v.get_node("Model") as MeshInstance3D
	if body_glb != "":
		load("res://tools/car_lab.gd")._swap_body(model, body_glb)
		(model.material_override as ShaderMaterial).set_shader_parameter("pillar_col", v.body_color)
	if opala_glb != "":
		# The from-scratch Opala (tools/blender/opala): its own shell, cabin and wheels.
		var lab = load("res://tools/car_lab.gd")
		lab.swap_opala(v, opala_glb, paint)
		rp.cams.cockpit_eye.y -= lab.OPALA_EYE_DROP
	var sp: float = rp.district.length * at
	rp.player.teleport(rp.district.frame_at(sp, -1.75, 0.9))
	rp.player.linear_velocity = rp.district.forward_at(sp) * 16.0
	rp.cams.set_mode(CarCameras.Mode.CHASE)
	rp.cams.snap()
	await _frames(70)
	await _shot("g1_chase")
	rp.cams.set_mode(CarCameras.Mode.COCKPIT)
	rp.cams.snap()
	await _frames(20)
	for hn in OS.get_environment("HI_HIDE").split(",", false):     # debug: hide player parts by name
		for n in rp.player.find_children(hn, "Node3D", true, false):
			(n as Node3D).visible = false
	if OS.get_environment("HI_LIST") == "1":            # debug: meshes in the cockpit camera's view
		var cam := get_viewport().get_camera_3d() if rp.get_viewport() == null else rp.get_viewport().get_camera_3d()
		print("cam ", cam.global_position if cam else Vector3.ZERO, " mask ", cam.cull_mask if cam else 0)
		for n in rp.player.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.is_visible_in_tree() and mi.mesh and cam and (mi.layers & cam.cull_mask) != 0:
				var bb := mi.global_transform * mi.get_aabb()
				var lc: Vector3 = rp.player.global_transform.affine_inverse() * bb.get_center()
				print("mesh ", rp.player.get_path_to(mi), " local ", lc, " size ", bb.size, " layers ", mi.layers)
	await _shot("g2_cockpit")
	# Seen from another car: a driver's eye (1.15 m) 14 m ahead in the next lane, then 9 m off
	# the front corner, both looking back at the hero. Car physics paused so it holds still.
	rp.player.freeze = true
	rp.cams.process_mode = Node.PROCESS_MODE_DISABLED     # it re-asserts its own camera each frame
	var other := Camera3D.new()
	other.fov = 68.0
	other.near = 0.05
	rp.add_child(other)                 # the run draws in its own viewport; join its world
	var f: Vector3 = rp.district.forward_at(sp)
	var side := f.cross(Vector3.UP).normalized()
	var c: Vector3 = rp.player.global_position
	for s in [["g3_other_car_14m", 14.0, 3.5], ["g4_other_car_9m_corner", 8.0, 5.0], ["g5_other_car_25m", 25.0, 3.5]]:
		other.global_position = c + f * float(s[1]) + side * float(s[2]) + Vector3.UP * 1.15
		other.look_at(c + Vector3.UP * 0.6, Vector3.UP)
		other.current = true
		other.make_current()
		await _frames(8)
		await _shot(s[0])
	if OS.get_environment("HI_DAMAGE") == "1":
		# Crash look: worn paint, a dent, the bonnet hanging, the driver's door and boot lid gone.
		var dmg := rp.player.get_node_or_null("CarDeform")
		if dmg == null:
			for n in rp.player.get_children():
				if n is CarDeform:
					dmg = n
		CarArt.set_wear(rp.player.get_node("Model"), 0.6)
		if dmg:
			dmg._dent(c + side * 0.9 + Vector3.UP * 0.1 + f * 0.6, -side, 60.0)
			dmg._loosen("bonnet", true)
			dmg._detach("door_l", true)
			dmg._detach("boot", true)
			dmg._rebuild()
		for s in [["g6_damage_corner", 8.0, 5.0], ["g7_damage_side", 0.0, 6.5]]:
			other.global_position = c + f * float(s[1]) + side * float(s[2]) + Vector3.UP * 1.4
			other.look_at(c + Vector3.UP * 0.6, Vector3.UP)
			await _frames(8)
			await _shot(s[0])
		for s in [["g8_damage_left", 2.0, -6.0], ["g9_damage_rear", -9.0, -3.0]]:
			other.global_position = c + f * float(s[1]) + side * float(s[2]) + Vector3.UP * 1.6
			other.look_at(c + Vector3.UP * 0.6, Vector3.UP)
			await _frames(8)
			await _shot(s[0])
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)
