class_name CarArt
extends RefCounted
## Game-side car art: builds the painted, lofted model for a vehicle model kind and fits it to
## the vehicle's own axles and width, so physics and art agree where the wheels are. Models are
## built once per kind and paint and duplicated after that; each car gets its own copy of the
## body material so wear and burn-out show per car.

## Everything bolted on after the body (guns, mounts, mascot, aero, charm) joins this group so the
## wreck pass can soot it and CarDeform can carry it with the panel it sits on.
const ATTACH_GROUP := &"car_attach"
const CarFX := preload("res://art/car_fx.gd")

static var _templates := {}
static var _wheels := {}
static var _specs := {}


static func spec_for(kind: String, paint: Color) -> Dictionary:
	var key := "%s|%s" % [kind, paint.to_html()]
	if not _specs.has(key):
		_specs[key] = CarFleet.for_kind(kind, paint)
	return _specs[key]


## The car model: lower body as the MeshInstance3D itself, its cabin glasshouse as a child named
## "Greenhouse" (hidden from the driver's own cockpit view), bumpers and trim as further
## children. `ground` is the ground height in vehicle space; `axles` the game's axle z (front, rear).
static func build(kind: String, paint: Color, ground: float, size: Vector3, axles: Vector2) -> MeshInstance3D:
	var spec := spec_for(kind, paint)
	var key := "%s|%s" % [kind, paint.to_html()]
	if not _templates.has(key):
		_templates[key] = _make_template(spec)
	var model := (_templates[key] as MeshInstance3D).duplicate() as MeshInstance3D
	model.set_meta("exhaust_tips", (_templates[key] as Node).get_meta("exhaust_tips", PackedVector3Array()))
	# Own body material per car (wear, burn); textures stay shared.
	var mat := (model.material_override as ShaderMaterial).duplicate() as ShaderMaterial
	model.material_override = mat
	var gh := model.get_node("Greenhouse") as MeshInstance3D
	gh.material_override = mat
	# Fit: stretch along z so the spec's axles land on the game's, and across x to the body width.
	var swb := float(spec.axles.y) - float(spec.axles.x)
	var sz := (axles.y - axles.x) / swb
	var hw := 0.0
	for p in spec.hw:
		hw = maxf(hw, (p as Vector2).y)
	var sx := clampf(size.x / (2.0 * hw), 0.85, 1.15)
	model.scale = Vector3(sx, 1.0, sz)
	model.position = Vector3(0.0, ground, axles.x - float(spec.axles.x) * sz)
	return model


static func _make_template(spec: Dictionary) -> MeshInstance3D:
	spec.erase("_tw")
	spec.erase("_sw")
	var tex: Dictionary = (spec.painter as Callable).call(spec)
	var meshes := LoftCar.body_meshes(spec, true)
	var mat := LoftCar.skin(spec, tex.side, tex.top, tex.front, tex.back, tex.get("side_r", tex.side))
	# Window outlines drawn by the shader from distance fields (car-surface pass 2, 2026-12-07).
	# The pages are now x4 (PixelPaint.texture_car); the field is analytic and filtered, so it is
	# built at the design size (a quarter of the page) and costs what it did before.
	var top_t := tex.top as Texture2D
	var side_t := tex.side as Texture2D
	if spec.has("_tw"):
		mat.set_shader_parameter("top_sdf", CarSpecs.glass_sdf(spec, maxi(64, floori(top_t.get_width() / 4.0)), maxi(16, floori(top_t.get_height() / 4.0)), true))
	if spec.has("_sw"):
		mat.set_shader_parameter("side_sdf", CarSpecs.glass_sdf(spec, maxi(64, floori(side_t.get_width() / 4.0)), maxi(16, floori(side_t.get_height() / 4.0)), false))
	mat.set_shader_parameter("use_sdf", Vector2(1.0 if spec.has("_tw") else 0.0, 1.0 if spec.has("_sw") else 0.0))
	var body := MeshInstance3D.new()
	body.mesh = meshes[0]
	body.material_override = mat
	var gh := MeshInstance3D.new()
	gh.name = "Greenhouse"
	gh.mesh = meshes[1]
	gh.material_override = mat
	body.add_child(gh)
	if spec.has("extras"):
		(spec.extras as Callable).call(body, spec)
	# Trim mounted on the cabin (roof beacons, taxi signs, racks, aerials) hides with the cabin.
	var belt_top := 0.0
	for p in spec.belt:
		belt_top = maxf(belt_top, (p as Vector2).y)
	# Merge the trim into one mesh per material (and per cabin/lower half), so a car is a
	# handful of draw calls however many bumpers, lamps and mirrors it has.
	var groups := {}
	for c in body.get_children():
		if c == gh or not c is MeshInstance3D or String(c.name).begins_with("GreenhouseMirror") or (c as MeshInstance3D).material_override == null:
			continue
		var mi := c as MeshInstance3D
		var upper := mi.position.y > belt_top + 0.12
		var key := [mi.material_override, upper]
		var gk := "%d|%s" % [mi.material_override.get_instance_id(), upper]
		if not groups.has(gk):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			groups[gk] = [st, key]
		var g: Array = groups[gk]
		for si in mi.mesh.get_surface_count():
			(g[0] as SurfaceTool).append_from(mi.mesh, si, mi.transform)
		body.remove_child(mi)
		mi.free()
	var i := 0
	for gk in groups:
		var g: Array = groups[gk]
		var m := MeshInstance3D.new()
		m.mesh = (g[0] as SurfaceTool).commit()
		m.material_override = g[1][0]
		m.name = ("GreenhouseTrim%d" if g[1][1] else "Trim%d") % i
		i += 1
		body.add_child(m)
	for c in body.get_children():
		c.owner = body
	return body


## Scrapes, soot and bullet holes in proportion to damage, 0 fresh .. 1 near wrecked.
static func set_wear(model: Node, wear: float) -> void:
	var mi := model as MeshInstance3D
	if mi and mi.material_override is ShaderMaterial:
		var m := mi.material_override as ShaderMaterial
		m.set_shader_parameter("wear", clampf(wear, 0.0, 1.0))
		m.set_shader_parameter("wear_seed", float(model.get_instance_id() % 97) * 0.013)
		if m.next_pass is ShaderMaterial:     # CarGlass pane: cracks follow the same wear
			(m.next_pass as ShaderMaterial).set_shader_parameter("wear", clampf(wear, 0.0, 1.0))
			(m.next_pass as ShaderMaterial).set_shader_parameter("wear_seed", float(model.get_instance_id() % 97) * 0.013)


## Burnt-out wreck: the painted shell chars, the trim goes black.
static func burn(model: Node, ramp := 0.0) -> void:
	var mi := model as MeshInstance3D
	if mi == null:
		return
	if mi.material_override is ShaderMaterial and (mi.material_override as ShaderMaterial).shader == LoftCar.SHADER:
		var m := mi.material_override as ShaderMaterial
		m.set_shader_parameter("wear", 1.0)
		if ramp > 0.0 and mi.is_inside_tree():
			# Wreck pass (2026-12-06): the fire spreads back from the engine bay over `ramp` s.
			m.set_shader_parameter("burnt", 0.0)
			var tw := mi.create_tween()
			tw.tween_method(func(v: float) -> void: m.set_shader_parameter("burnt", v), 0.0, 1.0, ramp)
		else:
			m.set_shader_parameter("burnt", 1.0)
		CarGlass.burn(m)
	var soot := LoftCar.solid(Color(0.06, 0.055, 0.05))
	var trims: Array[MeshInstance3D] = []
	for c in mi.find_children("*", "MeshInstance3D", true, false):
		if c.name != "Greenhouse":
			trims.append(c as MeshInstance3D)
	if ramp > 0.0 and mi.is_inside_tree():
		mi.get_tree().create_timer(ramp * 0.55, false).timeout.connect(func() -> void:
			for t in trims:
				if is_instance_valid(t):
					t.material_override = soot)
	else:
		for t in trims:
			t.material_override = soot


## Soot every bolted-on piece of a burning car (guns, mounts, mascot, aero), on the same beat as
## the body trim: before 2026-12-08 they stayed showroom-bright on a charred shell.
static func burn_attachments(car: Node, ramp := 0.0) -> void:
	var soot := LoftCar.solid(Color(0.07, 0.065, 0.06))
	var meshes: Array[MeshInstance3D] = []
	for n in car.get_children():
		if not (n as Node).is_in_group(ATTACH_GROUP):
			continue
		if n is MeshInstance3D:
			meshes.append(n as MeshInstance3D)
		for c in (n as Node).find_children("*", "MeshInstance3D", true, false):
			meshes.append(c as MeshInstance3D)
	var go := func() -> void:
		for m in meshes:
			if is_instance_valid(m):
				m.material_override = soot
	if ramp > 0.0 and car.is_inside_tree():
		car.get_tree().create_timer(ramp * 0.7, false).timeout.connect(go)
	else:
		go.call()


## A wheel for this kind: tyre with tread, the kind's rim painted on both faces.
static func wheel_mesh(kind: String, paint: Color, radius: float) -> Mesh:
	var spec := spec_for(kind, paint)
	var key := "%s|%s|%s|%.3f" % [spec.get("rim", "hubcap"), (spec.get("rim_col", Color(0.3, 0.3, 0.3)) as Color).to_html(), spec.get("wheel_w", 0.21), radius]
	if _wheels.has(key):
		return _wheels[key]
	if CarParts.detail:
		var dm: ArrayMesh = CarParts.wheel(spec, radius)
		_wheels[key] = dm
		return dm
	var w := float(spec.get("wheel_w", 0.21))
	var tread := PixelPaint.new(8, 32, Color(0.07, 0.07, 0.07))
	for y in range(0, 32, 3):
		tread.hline(1, 6, y, Color(0.03, 0.03, 0.03))
	var tt := tread.texture()
	var rim := LoftCar.rim_texture(str(spec.get("rim", "hubcap")), spec.get("rim_col", Color(0.3, 0.3, 0.3)))
	var m := ShaderMaterial.new()
	m.shader = LoftCar.SHADER
	m.set_shader_parameter("side_tex", rim)
	m.set_shader_parameter("side_r_tex", rim)
	for s in ["top_tex", "front_tex", "back_tex"]:
		m.set_shader_parameter(s, tt)
	m.set_shader_parameter("z_range", Vector2(-radius, radius))
	m.set_shader_parameter("y_range", Vector2(-radius, radius))
	m.set_shader_parameter("half_w", w * 0.5)
	var mesh := LoftCar.cylinder_x(radius, w, 16)
	mesh.surface_set_material(0, m)
	_wheels[key] = mesh
	return mesh


## A parked car for galleries and set dressing: the model at its own spec size with wheels,
## origin on the ground under the body centre, nose toward -z.
static func display(kind: String, paint: Color) -> Node3D:
	var spec := spec_for(kind, paint)
	var root := Node3D.new()
	root.name = str(spec.get("name", kind))
	var ax: Vector2 = spec.axles
	var hw := 0.0
	for p in spec.hw:
		hw = maxf(hw, (p as Vector2).y)
	var m := build(kind, paint, 0.0, Vector3(hw * 2.0, 1.4, 4.6), ax)
	m.name = "Model"
	root.add_child(m)
	var r: float = spec.wheel_r
	var wm := wheel_mesh(kind, paint, r)
	for z in [ax.x, ax.y]:
		for sx in [-1.0, 1.0]:
			var w := MeshInstance3D.new()
			w.mesh = wm
			w.position = Vector3(sx * float(spec.track), r, z)
			root.add_child(w)
	# Closed wheel wells, suspension, floor and engine bay, as on the game's cars: without them a
	# cutscene side view showed the wheels floating under an open shell (Daniel 2026-12-09).
	if CarParts.detail:
		CarUnder.fill_display(root, m, kind, paint)
	# On the road: AO blob under the body and a print under each tyre (2026-12-09).
	CarFX.attach_display(root, m, ax, float(spec.track), r)
	return root
