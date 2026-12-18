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
	CarSpecs.geo_trim = true
	GunArt.chamfer = 0.006
	GunArt.fine = true
	CockpitInterior.lookdev = 1
	PixelPaint.plate_px = 14
	CarParts.round_sides = 24
	Game.save_path = "user://save_shots.json"
	Game.reset_new_game()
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
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)
