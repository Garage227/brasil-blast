extends RefCounted
## The hero car in the game (2026-12-18): the from-scratch Opala lookalike built in Blender from
## Daniel's reference photos (tools/blender/opala/opala.py --game), in place of the code loft.
## Car Art Bible: smooth panels, crisp lines (Daniel's pick 2026-12-17). Invented name and badge.
##
## One body material for the whole car (art/car_paint.gdshader with vcol = 1): every vertex
## carries its colour and material id, filled here per paint set, so wear, scrapes, bullet holes,
## burning and CarDeform's dents and torn panels work exactly as on the other cars. Only the
## glass has its own (transparent) material. Bonnet, boot lid and doors are their own meshes
## (model meta "panels") so a crash can hinge them and throw them off whole.
##
## Use: const OpalaArt := preload("res://art/opala_art.gd"). A vehicle with meta "opala" (the
## paint set name) gets this body in BBVehicle._build_body.

const SCENE := "res://art/cars/opala/opala.glb"
const _FX := preload("res://art/car_fx.gd")

## Driver's eye 8 cm lower than the old loft's (the photo's roof and cowl are lower): 1.14 m.
const EYE_DROP := 0.08
## Wheel centre and dial positions approved in look-dev (Daniel 2026-12-18), spec space.
const WHEEL_AT := Vector3(-0.38, 0.93, -0.44)
const DIAL_Y := 0.98
const DIAL_Z := -0.553
const DIAL_SQUEEZE := 0.82        ## outer dials pulled in toward the speedo, inside the rim opening
## Registration plate centres under the bumpers (spec space).
const PLATE_FRONT := Vector3(0.0, 0.335, -1.921)
const PLATE_REAR := Vector3(0.0, 0.415, 2.626)
const PLATE_SIZE := Vector2(0.40, 0.13)
## Live mirrors (spec space): rear-view under the windscreen header, the driver's door mirror head.
const MIRROR_CENTRE := Vector3(-0.04, 1.215, -0.17)
## Letreiro switch box (0.31 x 0.10 plate) on the dash face, right of the wheel, over the glovebox.
const SWITCHBOX_AT := Vector3(0.26, 0.855, -0.562)
const MIRROR_CENTRE_SCALE := 0.8   ## nearer the eye than in the old cabin: a smaller glass reads the same size
const MIRROR_LEFT := Vector3(-0.99, 1.03, -0.285)

## Which meshes leave with each CarDeform part.
const PANELS := {
	"bonnet": ["PanelBonnet", "Stripes"],
	"boot": ["PanelBoot"],
	"door_l": ["PanelDoorL", "GlassDoorL", "DoorCardL", "TrimDoorL"],
	"door_r": ["PanelDoorR", "GlassDoorR", "DoorCardR", "TrimDoorR"],
	"bumper_f": ["BumperFront", "Overriders", "FogLamps"],
	"bumper_r": ["BumperRear"],
}
## Meshes that never dent (cost: CarDeform walks every vertex it owns).
const RIGID := ["Interior", "Bays", "Wells", "LampsFront", "LampsRear", "Grille", "GrilleFrame"]

## Paint and trim sets. orange = the default, on the SS trim. blue = the SS (lartbr photos): black stripes and lower band, black grille,
## fog lamps, black cabin. copper = the Standard coupe (viabella): chrome grille, overriders,
## brown cabin. Daniel 2026-12-18 picked solid copper (sharp reflections); copper_metal keeps
## the metal-flake look as an option.
const SETS := {
	# The Ventania of the story: "o fastback laranja" (Story Bible; opening montage 2026-12-22).
	"orange": {"paint": Color(0.80, 0.27, 0.03), "stripe": Color(0.02, 0.02, 0.02), "band": Color(0.025, 0.025, 0.025), "stripes": true,
		"grille": Color(0.03, 0.03, 0.03), "overriders": false, "fogs": true, "metal": 0.0,
		"seat": Color(0.045, 0.043, 0.042), "seat_side": Color(0.03, 0.03, 0.03), "door": Color(0.05, 0.05, 0.05),
		"dash": Color(0.04, 0.04, 0.04), "carpet": Color(0.03, 0.03, 0.03), "headliner": Color(0.52, 0.50, 0.47)},
	"blue": {"paint": Color(0.10, 0.46, 0.66), "stripe": Color(0.02, 0.02, 0.02), "band": Color(0.025, 0.025, 0.025), "stripes": true,
		"grille": Color(0.03, 0.03, 0.03), "overriders": false, "fogs": true, "metal": 0.0,
		"seat": Color(0.045, 0.043, 0.042), "seat_side": Color(0.03, 0.03, 0.03), "door": Color(0.05, 0.05, 0.05),
		"dash": Color(0.04, 0.04, 0.04), "carpet": Color(0.03, 0.03, 0.03), "headliner": Color(0.52, 0.50, 0.47)},
	"copper": {"paint": Color(0.46, 0.24, 0.12), "stripe": Color(0.02, 0.02, 0.02), "band": Color(0.46, 0.24, 0.12), "stripes": false,
		"grille": Color(0.70, 0.70, 0.68), "overriders": true, "fogs": false, "metal": 0.0,
		"seat": Color(0.36, 0.20, 0.10), "seat_side": Color(0.24, 0.13, 0.07), "door": Color(0.30, 0.17, 0.09),
		"dash": Color(0.10, 0.06, 0.035), "carpet": Color(0.16, 0.09, 0.05), "headliner": Color(0.70, 0.62, 0.50)},
}

const MATTE := 0.1
const PAINT := 1.0
const CHROME := 0.75
const LAMP := 0.25

static var _cache := {}           ## set name -> {"meshes": {name: ArrayMesh}, "glass": {name: ArrayMesh}, "wheel": ArrayMesh}


## "orange", "blue", "copper", "copper_metal" -> the set dictionary (with "metal" resolved).
static func set_of(paint: String) -> Dictionary:
	var base := paint.trim_suffix("_metal").trim_suffix("_solid")
	var s: Dictionary = (SETS.get(base, SETS.orange) as Dictionary).duplicate()
	if paint.ends_with("_metal"):
		s.metal = 1.0
	return s


## The paint set the player chose in the garage (Visual > Pintura).
static func chosen_paint() -> String:
	match Vanity.choice("paint", "hero_coupe"):
		"paint_azul":
			return "blue"
		"paint_cobre":
			return "copper"
		"paint_cobre_metal":
			return "copper_metal"
	return "orange"


## Colour (rgb, as the shader reads it) and material id (alpha) for a Blender material.
static func _tone(name: String, s: Dictionary) -> Color:
	var c := Color(0.03, 0.03, 0.03)
	var id := MATTE
	match name:
		"paint":
			c = s.paint; id = PAINT
		"black":
			c = s.band; id = PAINT
		"stripe":
			c = s.stripe; id = PAINT
		"pin":
			c = Color(0.90, 0.89, 0.84); id = PAINT
		"plate":
			c = Color(0.93, 0.78, 0.18); id = PAINT
		"trim":
			c = Color(0.09, 0.08, 0.075); id = PAINT
		"chrome", "rim":
			c = Color(0.82, 0.82, 0.80); id = CHROME
		"grille":
			c = s.grille; id = CHROME if (s.grille as Color).v > 0.4 else PAINT
		"lamp":
			c = Color(1.0, 0.96, 0.84); id = LAMP
		"amber":
			c = Color(1.0, 0.55, 0.08); id = LAMP
		"red":
			c = Color(0.80, 0.05, 0.04); id = LAMP
		"seat", "seat_side", "door", "dash", "carpet", "headliner":
			c = s[name]
		"gauge_bg":
			c = Color(0.01, 0.01, 0.01)
		"bay":
			c = Color(0.09, 0.085, 0.08)
		"engine":
			c = Color(0.16, 0.20, 0.26); id = PAINT
	# The texture path decodes sRGB pages to linear; vertex colours arrive as they are.
	var l := c.srgb_to_linear()
	return Color(l.r, l.g, l.b, id)


## One mesh, all surfaces merged into a single one with per-vertex colour and id.
static func _bake(mesh: Mesh, s: Dictionary, skip_glass: bool) -> ArrayMesh:
	var vtx := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	for si in mesh.get_surface_count():
		var m := mesh.surface_get_material(si)
		var mname := m.resource_name if m else ""
		if skip_glass == (mname == "glass"):
			continue
		var arr := mesh.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var base := vtx.size()
		vtx.append_array(v)
		if n.size() == v.size():
			nrm.append_array(n)
		else:
			for i in v.size():
				nrm.append(Vector3.UP)
		var tone := _tone(mname, s)
		for i in v.size():
			col.append(tone)
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if ix.is_empty():
			for i in v.size():
				idx.append(base + i)
		else:
			for i in ix:
				idx.append(base + i)
	if vtx.is_empty():
		return null
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vtx
	a[Mesh.ARRAY_NORMAL] = nrm
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


static func _meshes(paint: String) -> Dictionary:
	if _cache.has(paint):
		return _cache[paint]
	var s := set_of(paint)
	var out := {"meshes": {}, "glass": {}, "wheel": null}
	var ps := load(SCENE) as PackedScene
	if ps == null:
		push_error("OpalaArt: can't load " + SCENE)
		_cache[paint] = out
		return out
	var scene := ps.instantiate()
	for n in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var nm := String(mi.name)
		if mi.mesh == null or nm.begins_with("Plate"):      # the game's own plates go on instead
			continue
		if (nm == "Stripes" and not s.stripes) or (nm == "Overriders" and not s.overriders) or (nm == "FogLamps" and not s.fogs):
			continue
		if nm == "Wheel":
			out.wheel = _bake(mi.mesh, s, true)
			continue
		var is_glass := nm.begins_with("Glass")
		var m := _bake(mi.mesh, s, not is_glass)
		if m:
			(out.glass if is_glass else out.meshes)[nm] = m
	scene.free()
	_cache[paint] = out
	return out


static func glass_material() -> StandardMaterial3D:
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(0.18, 0.22, 0.25, 0.42)
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.roughness = 0.05
	g.metallic_specular = 0.9
	g.cull_mode = BaseMaterial3D.CULL_DISABLED
	return g


static func body_material(s: Dictionary) -> ShaderMaterial:
	var m := LoftCar.solid(s.paint).duplicate() as ShaderMaterial
	m.set_shader_parameter("vcol", 1.0)
	m.set_shader_parameter("look_flat", 0.0)          # smooth panels: the shell carries real normals
	m.set_shader_parameter("metal_flake", float(s.get("metal", 0.0)))
	return m


## Put the Opala on a built car: the model (CarArt.build, already fitted to the axles) keeps its
## transform; its loft meshes go, the Blender ones come in, and the wheels change.
static func dress(v: BBVehicle, model: MeshInstance3D, paint: String) -> void:
	var wmat := skin(model, paint)
	var data := _meshes(paint)
	if wmat == null or data.wheel == null:
		return
	# Wheels: the five-slot wheel on every hub, mirrored on the left.
	for w in v.wheels:
		var vis := w.visual as MeshInstance3D
		if vis == null:
			continue
		vis.mesh = null
		var wm := MeshInstance3D.new()
		wm.name = "OpalaWheel"
		wm.mesh = data.wheel
		wm.material_override = wmat
		wm.scale = Vector3(-1 if w.left else 1, 1, 1)
		vis.add_child(wm)


## Swap a CarArt model's loft meshes for the Opala's (keeps the model's fitted transform).
## Returns the wheel material (null if the asset is missing).
static func skin(model: MeshInstance3D, paint: String) -> ShaderMaterial:
	var data := _meshes(paint)
	if (data.meshes as Dictionary).is_empty():
		return null
	var s := set_of(paint)
	for c in model.get_children():
		if c is MeshInstance3D:
			model.remove_child(c)
			c.queue_free()
	var mat := body_material(s)
	model.mesh = data.meshes.get("Body")
	model.material_override = mat
	var glass := glass_material()
	for nm in data.meshes:
		if nm == "Body":
			continue
		var mi := MeshInstance3D.new()
		mi.name = nm
		mi.mesh = data.meshes[nm]
		mi.material_override = mat
		if nm in RIGID:
			mi.set_meta("no_deform", true)
		if nm in ["Interior", "DoorCardL", "DoorCardR", "Bays"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # no brow/pod shadow over the dials
		model.add_child(mi)
	for nm in data.glass:
		var gi := MeshInstance3D.new()
		gi.name = nm
		gi.mesh = data.glass[nm]
		gi.material_override = glass
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.add_child(gi)
	model.set_meta("opala", paint)
	model.set_meta("panels", PANELS)
	return mat.duplicate() as ShaderMaterial    # tyres never take the body's wear


## A parked hero for cutscenes and stills (as CarArt.display: body, wheels, ground shadow).
static func display(paint: String) -> Node3D:
	var game_col: Color = Game.CARS.hero_coupe.colour
	var spec := CarArt.spec_for("coupe", game_col)
	var root := Node3D.new()
	root.name = "Opala"
	var ax: Vector2 = spec.axles
	var hw := 0.0
	for p in spec.hw:
		hw = maxf(hw, (p as Vector2).y)
	var m := CarArt.build("coupe", game_col, 0.0, Vector3(hw * 2.0, 1.4, 4.6), ax)
	m.name = "Model"
	root.add_child(m)
	var wmat := skin(m, paint)
	var r: float = spec.wheel_r
	var data := _meshes(paint)
	for z in [ax.x, ax.y]:
		for sx in [-1.0, 1.0]:
			var w := MeshInstance3D.new()
			w.mesh = data.wheel
			w.material_override = wmat
			w.position = Vector3(sx * float(spec.track), r, z)
			w.scale = Vector3(sx, 1, 1)
			root.add_child(w)
	_FX.attach_display(root, m, ax, float(spec.track), r)
	return root


## Spec-space point -> vehicle space for a car dressed with the Opala.
static func to_vehicle(model: Node3D, p: Vector3) -> Vector3:
	return model.transform * p


## The cockpit for the Opala (CockpitInterior calls this after building): its own shell and dash
## meshes give way to the modelled interior; the wheel and the dial markers move to the
## positions Daniel approved. Live parts (dials, needles, wheel, figa, armament panel) stay.
static func fit_cockpit(ci: Node3D, v: BBVehicle, eye: Vector3) -> void:
	var model := v.get_node_or_null("Model") as Node3D
	if model == null:
		return
	var to_v := ci.transform.affine_inverse() * model.transform      # spec -> interior space
	var mirrors: Dictionary = ci.get("mirror_textures")
	for c in ci.get_children():
		if not c is MeshInstance3D:
			continue
		var mi := c as MeshInstance3D
		mi.visible = false
		# Live mirror glass moves onto the Opala: the centre one under the header, the driver's
		# on the door mirror head. The SS photos show no passenger mirror, so none on the right.
		if mi.mesh is QuadMesh and mi.material_override is StandardMaterial3D:
			var tex := (mi.material_override as StandardMaterial3D).albedo_texture
			var at := Vector3.ZERO
			if tex != null and tex == mirrors.get("centre"):
				at = MIRROR_CENTRE
			elif tex != null and tex == mirrors.get("left"):
				at = MIRROR_LEFT
			else:
				continue
			var pv := to_v * at
			var mb := Basis.looking_at((pv - eye).normalized(), Vector3.UP)   # +Z to the driver
			if at == MIRROR_CENTRE:
				mb = mb * Basis.from_scale(Vector3(MIRROR_CENTRE_SCALE, MIRROR_CENTRE_SCALE, 1.0))
			mi.transform = Transform3D(mb, pv)
			mi.visible = true
			if at == MIRROR_CENTRE:
				var box := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3((mi.mesh as QuadMesh).size.x + 0.025, (mi.mesh as QuadMesh).size.y + 0.02, 0.03)
				box.mesh = bm
				box.material_override = LoftCar.solid(Color(0.03, 0.03, 0.03))
				box.layers = mi.layers
				box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				box.transform = mi.transform.translated_local(Vector3(0, 0, -0.017))
				ci.add_child(box)
	var spin: Node3D = ci.get("wheel_spin")
	if spin:
		var tilt := spin.get_parent() as Node3D
		var wc := to_v * WHEEL_AT
		tilt.transform = Transform3D(Basis.looking_at((wc - eye).normalized(), Vector3.UP), wc)
		for m in tilt.find_children("*", "GeometryInstance3D", true, false):
			(m as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The Letreiro switch box (armour, ammo, nitro: the only cockpit readout) sits flush on the
	# dash face right of the wheel, over the glovebox; under the dash it fell below the view.
	var sb := ci.get_node_or_null("switchbox") as Node3D
	if sb:
		var sp := to_v * SWITCHBOX_AT
		sb.transform = Transform3D(Basis.looking_at((eye - sp).normalized(), Vector3.UP), sp)   # -Z to the driver, as cockpit_interior sets it
	var from_v := to_v.affine_inverse()
	for mk in ci.get_children():
		if mk is Marker3D and String(mk.name).begins_with("gauge_"):
			var p := from_v * (mk as Node3D).position
			p.y = DIAL_Y
			p.z = DIAL_Z
			p.x = WHEEL_AT.x + (p.x - WHEEL_AT.x) * DIAL_SQUEEZE
			var pv := to_v * p
			(mk as Node3D).transform = Transform3D(Basis.looking_at((eye - pv).normalized(), Vector3.UP), pv)


## Mark a vehicle that is about to be built as the hero car (car id from Game.CARS), so
## BBVehicle._build_body dresses it with the Opala in the garage's paint. Other cars untouched.
static func mark(v: Node, car_id: String) -> void:
	if car_id == "hero_coupe":
		v.set_meta("opala", chosen_paint())
