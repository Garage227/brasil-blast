extends Node3D
## Car lab (2026-12-17): the review bench for the car clean-up passes, one car at a time.
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --resolution 1600x900 res://tools/car_lab.tscn -- --car=hero_coupe --out=DIR
##   ... -- --glb=DIR [--kinds=coupe,police_sedan]   export each kind's display car to DIR/<kind>.glb
##     (body, cabin, trim, ends, underbody as named nodes) for tools/blender/car_check.py
## Shots of a Game.CARS car as the game builds it (BBVehicle, its default guns, the cockpit
## interior), on a neutral studio floor under one sun, so the shape reads without the grade:
##   v1 3/4 front, v2 3/4 rear, v3 side, v4 front, v5 rear, v6 top, v7 nose close (lamps and
##   grille), v8 bonnet gun close, v9 cockpit from the driver's eye, v10 low 3/4 into the well.

const KINDS := ["coupe", "rival", "cometa", "furacao", "viuva", "sedan", "cab", "wagon", "police_sedan",
	"beetle", "besouro", "besouro_civ", "van", "pickup", "truck", "bus"]

var out_dir := "/tmp/car_lab"
var car_id := "hero_coupe"
var guns: Array = ["mg", "rockets"]
var glb_dir := ""
var kinds: Array = KINDS
var body_glb := ""          ## --body=PATH.glb: swap in a Blender body (Body + Greenhouse meshes) for look-dev
var opala_glb := ""         ## --opala=PATH.glb: the from-scratch hero (tools/blender/opala), look-dev only
var paint := "blue"         ## --paint=blue|copper: its paint and trim set
var flat := -1              ## --flat=0|1: the paint shader's look_flat (1 = one normal per triangle)
var cam: Camera3D


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--car="):
			car_id = a.substr(6)
		elif a.begins_with("--guns="):
			guns = Array(a.substr(7).split(",", false))
		elif a.begins_with("--glb="):
			glb_dir = a.substr(6)
		elif a.begins_with("--body="):
			body_glb = a.substr(7)
		elif a.begins_with("--nose="):
			CarParts.nose_style = a.substr(7)
		elif a.begins_with("--opala="):
			opala_glb = a.substr(8)
		elif a.begins_with("--paint="):
			paint = a.substr(8)
		elif a.begins_with("--flat="):
			flat = int(a.substr(7))
		elif a.begins_with("--kinds="):
			kinds = Array(a.substr(8).split(",", false))
	_studio()
	if opala_glb != "":
		CockpitInterior.lookdev = 1         # markers, dials and the two-spoke wheel; shell hidden
		GunArt.chamfer = 0.006
		GunArt.fine = true
		CarParts.round_sides = 24
	if body_glb != "":
		CarSpecs.geo_trim = true
		GunArt.chamfer = 0.006
		CockpitInterior.lookdev = 2
		PixelPaint.plate_px = 14
		if flat == 0:
			CockpitInterior.lookdev = 1
			CarParts.round_sides = 24
			GunArt.fine = true
	if glb_dir != "":
		await _export_glbs()
	else:
		DirAccess.make_dir_recursive_absolute(out_dir)
		await _views()
	get_tree().quit()


func _studio() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.66, 0.70)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.80, 0.82, 0.88)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -38, 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = OS.get_environment("LAB_NOSHADOW") != "1"
	sun.directional_shadow_max_distance = 16.0     # studio: tight cascades, no shadow stair-steps on the seats
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.42, 0.42, 0.43)
	gm.roughness = 0.95
	ground.material_override = gm
	add_child(ground)
	cam = Camera3D.new()
	cam.fov = 30.0
	cam.near = 0.02
	add_child(cam)
	cam.make_current()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(n: String) -> void:
	var only := OS.get_environment("LAB_VIEWS")          # debug: comma list of shots to keep
	if only != "" and not (n in only.split(",", false)):
		return
	await _frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(n + ".png"))
	print("shot ", n)


func _look(eye: Vector3, at: Vector3, fov := 30.0) -> void:
	cam.fov = fov
	cam.global_transform = Transform3D(Basis(), eye).looking_at(at, Vector3.UP)


## The car as the game builds it: tuning, model, underbody, occupants, guns, cockpit.
func _views() -> void:
	Game.reset_new_game()
	var info: Dictionary = Game.CARS[car_id]
	Game.current_car = car_id
	var v := BBVehicle.new()
	v.tuning = Game.build_tuning()
	v.model_kind = info.model
	v.body_color = info.colour
	v.team = 0
	add_child(v)
	v.freeze = true
	v.set_physics_process(false)
	v.global_position = Vector3(0, v.tuning.com_height, 0)
	# Physics is off here, so set each wheel to its static sag (as on the road at rest); left at
	# zero compression the visuals hang at full droop and the tyres sink into the floor.
	for w in v.wheels:
		var len_rest: float = w.hardpoint.y - (v.tuning.wheel_radius - v.tuning.com_height)
		w.compression = v.tuning.rest_length - len_rest
		w.visual_len = len_rest
	var ws := WeaponSystem.new()
	v.add_child(ws)
	ws.setup(v, guns)
	var interior := CockpitInterior.new()
	interior.vehicle = v
	v.add_child(interior)
	if body_glb != "":
		CarSpecs.geo_trim = true
		_swap_body(v.get_node("Model") as MeshInstance3D, body_glb)
		((v.get_node("Model") as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("pillar_col", v.body_color)
	if opala_glb != "":
		swap_opala(v, opala_glb, paint)
	if flat >= 0 and opala_glb == "":
		var mm := (v.get_node("Model") as MeshInstance3D).material_override as ShaderMaterial
		mm.set_shader_parameter("look_flat", float(flat))
	if OS.get_environment("LAB_NOPASS") == "1":
		((v.get_node("Model") as MeshInstance3D).material_override as ShaderMaterial).next_pass = null
	if OS.get_environment("LAB_NOGLASS") == "1":
		var gm := (v.get_node("Model") as MeshInstance3D).material_override as ShaderMaterial
		gm.next_pass = null
		gm.set_shader_parameter("glass_cut", 0.0)
	if OS.get_environment("LAB_LIST") == "1":                       # debug: every visible mesh
		for n in v.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.is_visible_in_tree() and mi.mesh:
				var bb := mi.global_transform * mi.get_aabb()
				print("mesh ", v.get_path_to(mi), " centre ", bb.get_center(), " size ", bb.size, " layers ", mi.layers)
	for hn in OS.get_environment("LAB_HIDE").split(",", false):     # debug: hide nodes by name
		for n in v.find_children(hn, "Node3D", true, false):
			(n as Node3D).visible = false
	cam.cull_mask = 0xFFFFF & ~4          # exterior views: no cockpit, as the chase camera
	await _frames(6)
	var h := 0.55
	var c := Vector3(0, h, 0.1)
	_look(Vector3(-5.6, 2.0, -6.6), c)
	await _shot("v01_front34")
	_look(Vector3(5.4, 2.1, 6.8), c)
	await _shot("v02_rear34")
	_look(Vector3(-9.5, 0.75, 0.1), c)
	await _shot("v03_side")
	_look(Vector3(0, 0.9, -9.0), c)
	await _shot("v04_front")
	_look(Vector3(0, 1.0, 9.0), c)
	await _shot("v05_rear")
	_look(Vector3(0.001, 11.0, 0.1), Vector3(0, 0, 0.1))
	await _shot("v06_top")
	var nose := v.global_transform * Vector3(0, -v.tuning.com_height + 0.6, -2.3)
	_look(nose + Vector3(-1.4, 0.35, -1.9), nose, 34.0)
	await _shot("v07_nose")
	var hood := v.global_transform * Vector3(0, -v.tuning.com_height + 1.0, -1.2)
	_look(hood + Vector3(-1.3, 0.55, -1.7), hood, 34.0)
	await _shot("v08_hood_gun")
	# Driver's eye, the own cabin shell hidden as in the game (layer 2 off, interior layer 4 on).
	for n in v.find_children("Greenhouse*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).layers = 8 if String(n.name).begins_with("GreenhouseMirror") else 2
	var cc := CarCameras.new()
	var eye_l: Vector3 = cc.cockpit_eye
	cc.free()
	if opala_glb != "":
		eye_l.y -= OPALA_EYE_DROP
	var eye := v.global_transform * eye_l
	cam.cull_mask = 0xFFFFF & ~(2 | 8)
	_look(eye, eye + Vector3(0, -0.08, -1.0), 74.0)
	await _shot("v09_cockpit")
	_look(eye + Vector3(0, -0.05, 0), eye + Vector3(0, -0.13, -1.0), 74.0)
	await _shot("v09b_cockpit_eye_5cm_lower")
	_look(eye + Vector3(0.05, -0.08, 0.0), v.global_transform * Vector3(-0.30, -v.tuning.com_height + 0.90, -0.62), 50.0)
	await _shot("v11_dash")
	cam.cull_mask = 0xFFFFF & ~4
	for n in v.find_children("Greenhouse*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).layers = 1
	_look(Vector3(-3.2, 0.28, -3.4), Vector3(0, 0.3, -1.2), 34.0)
	await _shot("v10_low_well")
	var panels := get_tree().get_nodes_in_group("lab_panel")
	if not panels.is_empty():
		for p in panels:
			var n := String(p.name)
			var off := Vector3.ZERO
			if n.ends_with("DoorL"): off = Vector3(-0.75, 0.10, -0.15)
			elif n.ends_with("DoorR"): off = Vector3(0.75, 0.10, -0.15)
			elif n == "PanelBonnet": off = Vector3(0, 0.40, -0.25)
			elif n == "PanelBoot": off = Vector3(0, 0.40, 0.25)
			(p as Node3D).position += off
		_look(Vector3(-7.2, 3.4, -2.2), c)
		await _shot("v12_panels")
		for p in panels:
			(p as Node3D).position = Vector3.ZERO
	var rear := v.global_transform * Vector3(0.3, -v.tuning.com_height + 0.38, 2.6)
	_look(rear + Vector3(1.3, 0.25, 1.6), rear, 30.0)
	await _shot("v13_tail")
	var pil := v.global_transform * Vector3(-0.75, -v.tuning.com_height + 1.10, -0.75)
	_look(pil + Vector3(-1.6, 0.55, -1.2), pil, 34.0)
	await _shot("v14_pillar")
	var tris := {}
	var total := 0
	for n in v.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var t := 0
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var idx = arr[Mesh.ARRAY_INDEX]
			t += (idx.size() if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		tris[str(v.get_path_to(mi))] = t
		total += t
	var keys := tris.keys()
	keys.sort_custom(func(a, b): return tris[a] > tris[b])
	var lines := PackedStringArray(["total %d tris, %d meshes" % [total, keys.size()]])
	for k in keys:
		lines.append("%7d  %s" % [tris[k], k])
	var f := FileAccess.open(out_dir.path_join("tris.txt"), FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	print("CAR LAB done ", total, " tris")


## Each kind's display car as GLB for the Blender checks. Shader materials don't travel, so every
## mesh gets a plain material named after its role; nodes keep their names.
func _export_glbs() -> void:
	DirAccess.make_dir_recursive_absolute(glb_dir)
	for k in kinds:
		var spec := CarArt.spec_for(k, Color(0.7, 0.2, 0.1))
		var root := CarArt.display(k, Color(0.7, 0.2, 0.1))
		add_child(root)
		await _frames(2)
		var out := Node3D.new()
		out.name = k
		for n in root.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null or not mi.is_visible_in_tree():
				continue
			var m2 := MeshInstance3D.new()
			m2.name = str(root.get_path_to(mi)).replace("/", "__")
			m2.mesh = mi.mesh.duplicate()
			for s in m2.mesh.get_surface_count():
				var sm := StandardMaterial3D.new()
				sm.resource_name = m2.name
				m2.mesh.surface_set_material(s, sm)
			out.add_child(m2)
			m2.global_transform = mi.global_transform
		add_child(out)
		for c in out.get_children():
			c.owner = out
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		doc.append_from_scene(out, st)
		doc.write_to_filesystem(st, glb_dir.path_join(k + ".glb"))
		# The whole spec (numbers, vectors, profiles) for tools/blender/build_car.py.
		var meta := {"kind": k}
		for key in spec:
			var j = _json(spec[key])
			if j != null:
				meta[key] = j
		var f := FileAccess.open(glb_dir.path_join(k + ".json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(meta, " "))
		root.queue_free()
		out.queue_free()
		await _frames(2)
		print("glb ", k)


static func _json(v: Variant) -> Variant:
	match typeof(v):
		TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_BOOL, TYPE_STRING_NAME:
			return v
		TYPE_VECTOR2, TYPE_VECTOR2I:
			return [v.x, v.y]
		TYPE_VECTOR3:
			return [v.x, v.y, v.z]
		TYPE_COLOR:
			return [v.r, v.g, v.b]
		TYPE_ARRAY:
			var out := []
			for e in v:
				var j = _json(e)
				if j == null:
					return null
				out.append(j)
			return out
	return null


## Look-dev only: put a Blender body (tools/blender/build_car.py) in place of the code loft. The
## GLB is in the same spec space as the loft, so pages, glass fields and trims land as before.
## Paint and trim sets for the from-scratch hero (Daniel 2026-12-18: blue with black stripes,
## and a copper like the viabella coupe for variation).
const OPALA_SETS := {
	# SS: black grille, black leather buckets, no overriders (lartbr photos).
	"blue": {"paint": Color(0.10, 0.46, 0.66), "stripe": Color(0.02, 0.02, 0.02), "band": Color(0.025, 0.025, 0.025), "stripes": true,
		"grille": Color(0.03, 0.03, 0.03), "overriders": false, "fogs": true,
		"seat": Color(0.045, 0.043, 0.042), "seat_side": Color(0.03, 0.03, 0.03), "door": Color(0.05, 0.05, 0.05),
		"dash": Color(0.04, 0.04, 0.04), "carpet": Color(0.03, 0.03, 0.03), "headliner": Color(0.52, 0.50, 0.47)},
	# Standard coupe (viabella): chrome bar grille, bumper overriders, brown cabin.
	"copper": {"paint": Color(0.46, 0.24, 0.12), "stripe": Color(0.02, 0.02, 0.02), "band": Color(0.46, 0.24, 0.12), "stripes": false,
		"grille": Color(0.70, 0.70, 0.68), "overriders": true, "fogs": false,
		"seat": Color(0.36, 0.20, 0.10), "seat_side": Color(0.24, 0.13, 0.07), "door": Color(0.30, 0.17, 0.09),
		"dash": Color(0.10, 0.06, 0.035), "carpet": Color(0.16, 0.09, 0.05), "headliner": Color(0.70, 0.62, 0.50),
		"metal": 0.0},   # Daniel 2026-12-18 picked the solid copper with its sharp reflections; "copper_metal" keeps the flake look
}


static func opala_material(name: String, set: Dictionary) -> Material:
	match name:
		"paint":
			var pm := LoftCar.solid(set.paint, PixelPaint.PAINT)
			if float(set.get("metal", 0.0)) > 0.0:     # own copy: the solid cache is shared
				pm = pm.duplicate()
				pm.set_shader_parameter("metal_flake", float(set.metal))
			return pm
		"black":
			return LoftCar.solid(set.band, PixelPaint.PAINT)
		"stripe":
			return LoftCar.solid(set.stripe, PixelPaint.PAINT)
		"pin":
			return LoftCar.solid(Color(0.90, 0.89, 0.84), PixelPaint.PAINT)
		"chrome", "rim":
			return LoftCar.solid(Color(0.82, 0.82, 0.80), PixelPaint.CHROME)
		"lamp":
			return LoftCar.solid(Color(1.0, 0.96, 0.84), PixelPaint.LAMP)
		"amber":
			return LoftCar.solid(Color(1.0, 0.55, 0.08), PixelPaint.LAMP)
		"red":
			return LoftCar.solid(Color(0.80, 0.05, 0.04), PixelPaint.LAMP)
		"plate":
			return LoftCar.solid(Color(0.93, 0.78, 0.18), PixelPaint.PAINT)
		"trim":
			return LoftCar.solid(Color(0.09, 0.08, 0.075), PixelPaint.PAINT)
		"grille":
			return LoftCar.solid(set.grille, PixelPaint.CHROME if set.grille.v > 0.4 else PixelPaint.PAINT)
		"seat", "seat_side", "door", "dash", "carpet", "headliner":
			return LoftCar.solid(set[name], PixelPaint.PAINT)
		"gauge_bg":
			return LoftCar.solid(Color(0.01, 0.01, 0.01), PixelPaint.PAINT)
		"glass":
			var g := StandardMaterial3D.new()
			g.albedo_color = Color(0.18, 0.22, 0.25, 0.42)
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			g.roughness = 0.05
			g.metallic_specular = 0.9
			g.cull_mode = BaseMaterial3D.CULL_DISABLED
			return g
	return LoftCar.solid(Color(0.03, 0.03, 0.03), PixelPaint.PAINT)      # well, cut, rubber, tyre, grille


## Look-dev: hide the procedural body and its parts, hang the from-scratch GLB under Model (same
## spec space), and put its wheel on the car's own wheel nodes. Occupants stay.
## Driver's eye drop for the from-scratch Opala (its roof and cowl are the photo's, 5-8 cm lower
## than the old loft): eye 1.14 m. Wheel centre 0.90 at z -0.46, 8% smaller, so the whole rim
## fits the cockpit view; dials 0.98 in a raised binnacle, read between the hub and the rim top.
const OPALA_EYE_DROP := 0.08


static func opala_cockpit(v: Node3D, model: Node3D) -> void:
	var cc := CarCameras.new()
	var eye_l: Vector3 = cc.cockpit_eye - Vector3(0, OPALA_EYE_DROP, 0)
	cc.free()
	var to_g := model.global_transform
	var eye_g := (v as Node3D).global_transform * eye_l
	for ci in v.get_children():
		if not ci is CockpitInterior:
			continue
		var spin: Node3D = ci.wheel_spin
		if spin:
			var tilt := spin.get_parent() as Node3D
			# Full-size rim, 2 cm nearer: its opening frames all three dials, so the rim no longer
			# crosses the outer ones (Daniel 2026-12-18 read that arc as a shadow).
			var wc := to_g * Vector3(-0.38, 0.93, -0.44)
			tilt.global_transform = Transform3D(Basis.looking_at((wc - eye_g).normalized(), Vector3.UP), wc)
			for m in tilt.find_children("*", "GeometryInstance3D", true, false):
				(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for mk in ci.get_children():
			if mk is Marker3D and String(mk.name).begins_with("gauge_"):
				var p: Vector3 = to_g.affine_inverse() * (mk as Node3D).global_position
				p.y = 0.98
				p.z = -0.553
				p.x = -0.38 + (p.x + 0.38) * 0.82     # outer dials 2 cm in, inside the rim opening
				var pg := to_g * p
				(mk as Node3D).global_transform = Transform3D(Basis.looking_at((eye_g - pg).normalized(), Vector3.UP), pg)


## The game's registration plates (VanityArt, placed against the old loft's ends) onto the
## Opala's plate spots under the bumpers.
static func opala_plates(v: Node3D, model: Node3D) -> void:
	var to_g := model.global_transform
	for c in v.get_children():
		if not c is MeshInstance3D or (c as MeshInstance3D).mesh == null:
			continue
		var mi := c as MeshInstance3D
		var bb := mi.global_transform * mi.get_aabb()
		if not (bb.size.x > 0.35 and bb.size.x < 0.5 and bb.size.y > 0.12 and bb.size.y < 0.2 and bb.size.z < 0.04):
			continue
		var front := (to_g.affine_inverse() * bb.get_center()).z < 0.0
		var target := to_g * (Vector3(0.0, 0.335, -1.909 - 0.012) if front else Vector3(0.0, 0.415, 2.614 + 0.012))
		mi.global_position += target - bb.get_center()


static func swap_opala(v: Node3D, path: String, paint_set := "blue") -> void:
	var set: Dictionary = OPALA_SETS.get(paint_set.trim_suffix("_solid").trim_suffix("_metal"), OPALA_SETS.blue).duplicate()
	if paint_set.ends_with("_solid"):
		set.metal = 0.0
	elif paint_set.ends_with("_metal"):        # the metal_flake look, kept as an option
		set.metal = 1.0
	var model := v.get_node("Model") as MeshInstance3D
	model.mesh = null
	for c in model.get_children():
		if c is Node3D and not String(c.name).to_lower().contains("occup") and not String(c.name).to_lower().contains("driver"):
			(c as Node3D).visible = false
	print("opala: model pos ", model.position, " scale ", model.scale)
	for mk in v.find_children("gauge_*", "Marker3D", true, false) + v.find_children("switchbox", "Marker3D", true, false):
		print("opala: marker ", mk.name, " model-space ", model.global_transform.affine_inverse() * (mk as Node3D).global_position)
	# The old loft's wells, bay and radiator (CarUnder) don't fit this shell; it gets its own.
	for nm in ["Under", "Underbody", "GreenhouseCowl", "Cabin"]:      # incl. the old radiator and greenhouse
		for n in v.find_children(nm, "Node3D", true, false):
			(n as Node3D).visible = false
	# The code cockpit keeps its live parts (dials on the markers, wheel, mirror, figa, armament
	# panel); its shell and dash meshes give way to the modelled interior.
	for ci in v.get_children():
		if not ci is CockpitInterior:
			continue
		for c in ci.get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).visible = false
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		push_error("car_lab: can't read " + path)
		return
	var scene := doc.generate_scene(st)
	var root := Node3D.new()
	root.name = "Opala"
	model.add_child(root)
	var wheel_mesh: Mesh = null
	for n in scene.find_children("*", "", true, false):
		var mesh: Mesh = null
		if n is ImporterMeshInstance3D:
			mesh = (n as ImporterMeshInstance3D).mesh.get_mesh()
		elif n is MeshInstance3D:
			mesh = (n as MeshInstance3D).mesh
		if mesh == null:
			continue
		if String(n.name) == "Wheel":
			wheel_mesh = mesh
			continue
		if String(n.name) == "Stripes" and not set.stripes:
			continue
		if String(n.name) == "Overriders" and not set.overriders:
			continue
		if String(n.name) == "FogLamps" and not set.fogs:
			continue
		if String(n.name).begins_with("Plate"):      # the game's own registration plates move here instead
			continue
		var mi := MeshInstance3D.new()
		mi.name = n.name
		mi.mesh = mesh
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i)
			mi.set_surface_override_material(i, opala_material(m.resource_name if m else "", set))
		root.add_child(mi)
	scene.free()
	if wheel_mesh:
		for w in v.wheels:
			var vis := w.visual as MeshInstance3D
			vis.mesh = null
			var wm := MeshInstance3D.new()
			wm.mesh = wheel_mesh
			for i in wheel_mesh.get_surface_count():
				var m := wheel_mesh.surface_get_material(i)
				wm.set_surface_override_material(i, opala_material(m.resource_name if m else "", set))
			wm.scale = Vector3(-1 if w.left else 1, 1, 1)
			vis.add_child(wm)
	var inner := root.get_node_or_null("Interior") as GeometryInstance3D
	if inner:
		inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF    # no brow/pod shadow over the dials
	opala_cockpit(v, model)
	opala_plates(v, model)
	print("opala: model scale ", model.transform.basis.get_scale(), " children ", model.get_child_count())


static func _swap_body(model: MeshInstance3D, path: String) -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		push_error("car_lab: can't read " + path)
		return
	var scene := doc.generate_scene(st)
	var meshes := {}
	for n in scene.find_children("*", "", true, false):
		if n is ImporterMeshInstance3D:
			meshes[String(n.name)] = (n as ImporterMeshInstance3D).mesh.get_mesh()
		elif n is MeshInstance3D:
			meshes[String(n.name)] = (n as MeshInstance3D).mesh
	if meshes.has("Body"):
		model.mesh = meshes.Body
		var mm := model.material_override as ShaderMaterial
		mm.set_shader_parameter("vpage", 1.0)
		if mm.next_pass is ShaderMaterial:
			(mm.next_pass as ShaderMaterial).set_shader_parameter("vpage", 1.0)
	if meshes.has("Greenhouse"):
		(model.get_node("Greenhouse") as MeshInstance3D).mesh = meshes.Greenhouse
	if meshes.has("Chrome"):
		var c := MeshInstance3D.new()
		c.name = "TrimChrome"
		c.mesh = meshes.Chrome
		c.material_override = LoftCar.solid(CarSpecs.CHROME_C, PixelPaint.CHROME)
		model.add_child(c)
	# Movable panels (bonnet, boot, doors, door glass) and extra trim from the Blender body.
	for k: String in meshes:
		var mi := MeshInstance3D.new()
		mi.name = k
		mi.mesh = meshes[k]
		if k.begins_with("Panel") or k.begins_with("GreenhouseDoor"):
			mi.material_override = model.material_override
			mi.add_to_group("lab_panel")
		elif k.begins_with("Chrome") and k != "Chrome":
			mi.material_override = LoftCar.solid(CarSpecs.CHROME_C, PixelPaint.CHROME)
		elif k.begins_with("Black"):
			mi.material_override = LoftCar.solid(Color(0.025, 0.025, 0.025))
		else:
			mi.free()
			continue
		model.add_child(mi)
	print("car_lab body swap: ", meshes.keys())
	for k in meshes:
		var arr: Array = (meshes[k] as Mesh).surface_get_arrays(0)
		var cols = arr[Mesh.ARRAY_COLOR]
		print("  ", k, " colours: ", cols.size() if cols != null else 0, " first ", cols[0] if cols != null and cols.size() > 0 else "-")
	scene.free()
