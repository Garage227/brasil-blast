extends Node
## Character lab (2026-12-08, "polish and animate the characters"): renders the cast and its
## animation through the game's grade, for before/after boards and regression checks.
##   xvfb-run -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --rendering-method gl_compatibility \
##     --resolution 1600x900 res://tools/people_lab.tscn -- --out=DIR [--only=plates,stage,anim] [--ids=juca,lia]
## plates: studio, each cast member front 3/4, back 3/4 and a head close-up under a hard warm key
## stage:  the real cutscene stage (oficina, street) with the cast idling and talking
## anim:   frames of each animation clip (walk, phone, gestures, dive, drive, gunner, crowd)
## No class_name: loaded as a scene only.

const _ANIM := preload("res://art/people/idle_motion.gd")
const _GPU := preload("res://art/people/people_gpu.gd")
const CH1 := ["juca", "seu_dito", "lia", "chico", "tiao", "ademar", "zeze", "jornaleiro", "major_sousa"]

var out_dir := "user://people_lab"
var only := ""
var ids: PackedStringArray = PackedStringArray(CH1)
var vp: SubViewport
var box: SubViewportContainer
var world: Node3D
var cam: Camera3D
var sun: DirectionalLight3D
var key: SpotLight3D
var env: Environment


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7)
		elif a.begins_with("--ids="):
			ids = a.substr(6).split(",", false)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.save_path = "user://save_people_lab.json"
	Game.reset_new_game()
	if _want("plates"):
		await _plates()
	if _want("anim"):
		await _anim()
	if _want("audit"):
		await _audit()
	if _want("faces"):
		await _faces()
	if only == "portraits":                # opt-in only: it writes the game's portrait files
		await _portraits()
	if _want("orelhao"):
		await _orelhao_shots()
	if _want("gpu"):
		await _gpu()
	if _want("stage"):
		await _stage()
	print("LAB done")
	get_tree().quit()


func _want(k: String) -> bool:
	return only == "" or k in only.split(",")


# ---- studio ---------------------------------------------------------------------------------
func _studio(bg := Color(0.36, 0.34, 0.31)) -> void:
	if box:
		box.queue_free()
		await get_tree().process_frame
	box = SubViewportContainer.new()
	box.stretch = true
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	var gm := ShaderMaterial.new()
	gm.shader = load("res://render/grade.gdshader")
	gm.set_shader_parameter("look", GameRoot.LOOK)
	box.material = gm
	var cl := CanvasLayer.new()
	add_child(cl)
	cl.add_child(box)
	box.size = get_viewport().get_visible_rect().size
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	box.add_child(vp)
	world = Node3D.new()
	vp.add_child(world)
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = bg
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.75)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = Color(0.75, 0.82, 1.0)
	sun.light_energy = 0.45
	sun.rotation_degrees = Vector3(-35, 140, 0)
	world.add_child(sun)
	key = SpotLight3D.new()
	key.light_color = Color(1.0, 0.74, 0.46)
	key.light_energy = 3.5
	key.spot_range = 14.0
	key.spot_angle = 26.0
	key.shadow_enabled = true
	world.add_child(key)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = bg.darkened(0.25)
	fm.roughness = 1.0
	fl.material_override = fm
	world.add_child(fl)
	cam = Camera3D.new()
	world.add_child(cam)
	cam.current = true
	var sd := Vector3(0.45, 0.6, 0.65).normalized()
	RenderingServer.global_shader_parameter_set("bb_sun_dir", sd)
	LoftCar.set_env(self, Color(0.55, 0.62, 0.75), Color(0.85, 0.72, 0.55), Color(0.3, 0.28, 0.25))
	PeopleKit.sun_dir = sd
	await get_tree().process_frame


func _key_at(target: Vector3, from: Vector3) -> void:
	key.look_at_from_position(from, target, Vector3.UP)


func _look(from: Vector3, at: Vector3, mm: float) -> void:
	cam.fov = StoryStage.lens_fov(mm)
	cam.look_at_from_position(from, at, Vector3.UP)


func _snap(name: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)


func _figure(id: String, pose := "") -> Node3D:
	var spec := PeopleCast.by_id(id)
	if spec.is_empty():
		spec = PeopleCast.by_name(id)
	var p := pose if pose != "" else str(spec.get("pose", "stand"))
	var f := PeopleKit.build(spec, "D", p)
	f.set_meta("cast_id", id)
	return f


static func _tris(n: Node) -> int:
	var t := 0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		for si in m.get_surface_count():
			var arr := m.surface_get_arrays(si)
			var idx = arr[Mesh.ARRAY_INDEX]
			t += ((idx as PackedInt32Array).size() if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return t


func _plates() -> void:
	for id in ids:
		await _studio()
		var a := _figure(id)
		world.add_child(a)
		a.position = Vector3(0.55, 0, 0)
		a.rotation_degrees.y = -28.0
		var b := _figure(id)
		world.add_child(b)
		b.position = Vector3(-0.55, 0, 0.3)
		b.rotation_degrees.y = 150.0
		var spec := PeopleCast.by_id(id)
		var hy := 1.62 * float(spec.get("height", 1.75)) / 1.75
		_key_at(Vector3(0, 1.2, 0), Vector3(-2.6, 3.4, -3.2))
		_look(Vector3(0.0, 1.0, -4.4), Vector3(0.0, 0.9, 0), 50.0)
		print("tris ", id, " ", _tris(a))
		await _snap("plate_%s" % id)
		b.visible = false
		_key_at(Vector3(0.55, hy, 0), Vector3(-1.0, hy + 1.3, -2.0))
		_look(Vector3(0.36, hy - 0.02, -1.45), Vector3(0.55, hy - 0.06, 0), 85.0)
		await _snap("plate_%s_close" % id)


## Front three-quarter heads under a cutscene key (Character Art Bible: hard warm key, chest height).
func _faces() -> void:
	for id in ids:
		await _studio()
		var a := _figure(id)
		world.add_child(a)
		a.rotation_degrees.y = -18.0
		var spec := PeopleCast.by_id(id)
		var hy := 1.60 * float(spec.get("height", 1.75)) / 1.75
		_key_at(Vector3(0, hy, 0), Vector3(-0.9, hy + 0.35, -1.6))
		_look(Vector3(-0.12, hy - 0.04, -1.25), Vector3(0.0, hy - 0.02, 0), 60.0)
		await _snap("face_%s" % id)


## Hub/talking-head portraits (art/portraits/<id>[_mood].png, 480x640): rebaked from the live kit
## so they match the figures in the game. Character Art Bible "In the game": hard warm key from one
## side, camera at chest height looking slightly up, flat backdrop in the character's own colour
## (sampled from the previous portrait so the hub layout keeps its palette).
## Run with --resolution 480x640 --only=portraits --out=res://art/portraits
func _portraits() -> void:
	var names: Array[String] = []
	for f in DirAccess.get_files_at("res://art/portraits"):
		if f.ends_with(".png"):
			names.append(f.get_basename())
	for n in names:
		if not ids.is_empty() and ids != PackedStringArray(CH1) and not (n in ids):
			continue
		var id := n
		var mood := ""
		if n.contains("_") and PeopleCast.by_id(n).is_empty():
			id = n.substr(0, n.rfind("_"))
			mood = n.substr(n.rfind("_") + 1)
		var bg := Color(0.3, 0.3, 0.32)
		var old := Image.load_from_file(ProjectSettings.globalize_path("res://art/portraits/%s.png" % n))
		if old:
			bg = old.get_pixel(4, 4)
		await _studio(bg)
		var spec := PeopleCast.by_id(id)
		if spec.is_empty():
			spec = PeopleCast.by_name(id)
		if mood == "fraco":
			spec = spec.duplicate()
			spec["frown"] = true
			spec["smile"] = false
		var a := PeopleKit.build(spec, "D", "stand")
		world.add_child(a)
		a.rotation_degrees.y = -14.0
		var hy := 1.60 * float(spec.get("height", 1.75)) / 1.75
		_key_at(Vector3(0, hy, 0), Vector3(-1.1, hy + 0.45, -1.3))
		key.light_energy = 4.2
		var tall := 0.06 if str(spec.get("hair", "")) in ["afro", "afro_big"] else 0.0
		_look(Vector3(-0.10, hy - 0.14 + tall, -1.75 - tall * 3.0), Vector3(0.0, hy - 0.08 + tall, 0), 50.0)
		for fl in world.get_children():
			if fl is MeshInstance3D and (fl as MeshInstance3D).mesh is PlaneMesh:
				fl.visible = false          # flat backdrop only: no floor line behind the shoulders
		await _snap(n)


## Fit audit: head and shoulders from four sides, flat light, so clipping and floating parts show.
func _audit() -> void:
	for id in ids:
		var spec := PeopleCast.by_id(id)
		if spec.is_empty():
			spec = PeopleCast.by_name(id)
		var hy := 1.60 * float(spec.get("height", 1.75)) / 1.75
		for ang in [0.0, 60.0, 120.0, 180.0, 270.0]:
			await _studio()
			var a := _figure(id)
			world.add_child(a)
			a.rotation_degrees.y = ang
			_key_at(Vector3(0, hy, 0), Vector3(-0.6, hy + 1.2, -1.8))
			_look(Vector3(0.0, hy + 0.05, -1.5), Vector3(0.0, hy - 0.12, 0), 40.0)
			await _snap("audit_%s_%03d" % [id, int(ang)])


# ---- animation strips -------------------------------------------------------------------------
const CLIPS := [
	["walk", "tiao", 8, 1.1], ["walk", "seu_dito", 8, 1.3], ["walk", "lia", 8, 1.0],
	["talk", "juca", 8, 3.2], ["talk", "tiao", 8, 3.2], ["phone", "juca", 8, 4.0],
	["dive", "jornaleiro", 8, 1.4], ["cower", "Senhora", 6, 2.0], ["cheer", "Black Rio dançarino", 6, 1.6],
	["dance", "Black Rio dançarina", 8, 2.0], ["smoke", "major_sousa", 8, 6.0], ["idle", "ademar", 6, 6.0]]


func _anim() -> void:
	var only_clip := OS.get_environment("BB_CLIP")
	for c in CLIPS:
		if only_clip != "" and not (str(c[0]) in only_clip.split(",")):
			continue
		var clip: String = c[0]
		var who: String = c[1]
		var n: int = c[2]
		var span: float = c[3]
		await _studio(Color(0.40, 0.38, 0.35))
		var f := _figure(who)
		world.add_child(f)
		var m: Node = _ANIM.attach(f)
		if m == null:
			continue
		m.set_process(false)
		m.play(clip, 0.0)
		_key_at(Vector3(0, 1.0, 0), Vector3(-2.5, 3.6, -3.0))
		var side := clip in ["walk", "dive", "cower"]
		if side:
			_look(Vector3(-4.6, 1.0, -0.4), Vector3(0, 0.85, -0.4), 35.0)
		elif clip == "phone":
			_look(Vector3(-0.9, 1.5, -1.9), Vector3(0, 1.4, 0), 35.0)
		else:
			_look(Vector3(-1.4, 1.2, -3.6), Vector3(0, 0.95, 0), 35.0)
		for i in n:
			m.pose_at(span * float(i) / float(n))
			if clip == "walk":
				f.position.z = 0.0
			await _snap("anim_%s_%s_%02d" % [clip, str(who).to_lower().replace(" ", "_"), i])


# ---- the real cutscene stage -----------------------------------------------------------------
func _stage() -> void:
	if box:
		box.queue_free()
	var st := StoryStage.new()
	var cl := CanvasLayer.new()
	add_child(cl)
	cl.add_child(st)
	await get_tree().process_frame
	st.setup({"district": "oficina", "tod": "dusk", "cam": "wide", "cars": "hero_coupe", "people": "seu_dito,juca,lia"})
	for i in 50:
		await get_tree().process_frame
	await _snap("stage_oficina_wide")
	st.set_speaker("seu_dito")
	st.set_speaker("juca")
	for i in 40:
		await get_tree().process_frame
	await _snap("stage_oficina_single_juca")
	st.setup({"district": "aterro", "tod": "dusk", "cam": "low", "at": 640, "cars": "hero_coupe,cometa_gt", "people": "tiao,juca"})
	for i in 50:
		await get_tree().process_frame
	await _snap("stage_aterro_low")
	st.set_speaker("tiao")
	st.set_speaker("juca")
	st.set_speaker("tiao")
	for i in 40:
		await get_tree().process_frame
	await _snap("stage_aterro_single_tiao")
	st.setup({"district": "lapa", "tod": "night", "cam": "wide", "at": 900, "cars": "hero_coupe", "people": "zeze,juca"})
	for i in 50:
		await get_tree().process_frame
	await _snap("stage_lapa_night")


# ---- GPU-skinned crowd and drivers ---------------------------------------------------------------
func _gpu() -> void:
	await _studio(Color(0.40, 0.38, 0.35))
	var names := ["Malandro", "Senhora", "Executivo", "Operário", "Black Rio dançarina", "Jornaleiro"]
	var clips := ["idle", "talk", "smoke", "walk", "dance", "dive", "cower", "cheer", "knocked"]
	var t0 := Time.get_ticks_msec()
	var i := 0
	for ci in clips.size():
		var spec: Dictionary = PeopleCast.by_name(names[ci % names.size()]).duplicate()
		spec.erase("prop")
		var mesh := _GPU.mesh(spec, "stand", true)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = 1
		if mm.use_colors:
			mm.set_instance_color(0, Color.WHITE)
		mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, deg_to_rad(-30.0 if clips[ci] != "dive" else 90.0)), Vector3(-4.0 + ci * 1.0, 0, 0)))
		mm.set_instance_custom_data(0, Color(0, 0, 0, 0) if OS.get_environment("BB_GPU_OFF") != "" else _GPU.clip_data(mesh, clips[ci]))
		if ci == 0:
			print("surfaces ", mesh.get_surface_count(), " aabb ", mesh.get_aabb(), " mat ", mesh.surface_get_material(0))
			var bt: ImageTexture = mesh.get_meta("bones")
			var im := bt.get_image()
			print("bones ", im.get_size(), " fmt ", im.get_format(), " px0 ", im.get_pixel(3, 0), im.get_pixel(4, 0), im.get_pixel(5, 0), " clip ", _GPU.clip_data(mesh, clips[ci]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		world.add_child(mi)
		i += 1
	print("gpu bake ms ", Time.get_ticks_msec() - t0)
	# A driver with the steering strip on a single MeshInstance (instance uniform).
	var dspec: Dictionary = PeopleCast.by_id("juca").duplicate()
	var dm := _GPU.mesh(dspec, "drive", true, _GPU.DRIVER)
	var dmi := _GPU.single(dm)
	world.add_child(dmi)
	dmi.position = Vector3(0.6, 0.5, -3.5)
	dmi.rotation_degrees.y = 180.0
	_key_at(Vector3(0, 1.0, 0), Vector3(-2.5, 5.0, -5.0))
	_look(Vector3(0.6, 2.2, -8.5), Vector3(0.6, 0.8, 0), 40.0)
	for f in 6:
		_GPU.set_clip(dmi, _GPU.strip_data(dm, "drive_steer", float(f) / 5.0 * 8.0))
		for w in 9:
			await get_tree().process_frame
		await _snap("gpu_%02d" % f)


# ---- the orelhão call (props thread's booth + the phone/dial clips) ------------------------------
func _orelhao_shots() -> void:
	if box:
		box.queue_free()
	var st := StoryStage.new()
	var cl := CanvasLayer.new()
	add_child(cl)
	cl.add_child(st)
	await get_tree().process_frame
	for sh in [["orelhao", "orelhao", "juca", "day"], ["orelhao_wide", "orelhao", "lia", "dusk"],
			["orelhao", "orelhao_dial", "tiao", "night"], ["orelhao", "orelhao", "major_sousa", "night"]]:
		st.setup({"district": "lapa", "tod": sh[3], "cam": sh[0], "spot": sh[1], "at": 600, "cars": "hero_coupe", "people": sh[2]})
		for i in 70:
			await get_tree().process_frame
		await _snap("orelhao_%s_%s" % [sh[1], sh[2]])
