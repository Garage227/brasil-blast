class_name LetreiroDash
extends Node3D
## Letreiro cockpit dash (approved by Daniel 2026-12-18, plan doc Ge73HPqhEhDThefcz9yLtJ):
## Arauto dial faces per dash family and the aftermarket switch box, on top of CockpitInterior.
## The cockpit mesh belongs to CockpitInterior (and the hero Opala look-dev); this node only adds
## faces, needles, drums and the box, and hides the old dials and the green DashPanel.
##   A Cupê (Opala type): tach | speed | fuel, black faces, cream numerals
##   B Besouro: one big cream speedo on the body-colour dash
##   C V8 (rivals, cometa, furacão, viúva, pickup, patrol): twin chrome pods, speed | tach
##   D Trabalho (bus, truck): speed | fuel | air pressure, bigger figures
## When the cockpit carries named markers (gauge_speed, gauge_tach, gauge_fuel_temp, switchbox;
## -Z toward the driver's eye) the faces ride on them; otherwise the main-line layout below.
## Faces are drawn once (Letreiro.dial into a SubViewport, then kept as a mipmapped texture);
## the switch box face redraws only when what it shows changes, at most 8 times a second.

const LAYER := 4
const FAMILY := {
	"coupe": "A", "sedan": "A", "wagon": "A", "cab": "A", "police_sedan": "A",
	"besouro": "B", "beetle": "B", "besouro_civ": "B", "van": "B",
	"rival": "C", "cometa": "C", "furacao": "C", "viuva": "C", "pickup": "C", "patrol": "C",
	"bus": "D", "truck": "D",
}
const FACE_PX := 512
const BOX_PX := Vector2i(1024, 320)

var interior: Node3D
var vehicle: BBVehicle
var family := "A"
var _speed: Node3D
var _tach: Node3D
var _gear: Label3D
var _odo: Label3D
var _odo_km := 0.0
var _box_vp: SubViewport
var _box_draw: Control
var _box_t := 0.0
var _box_key := ""
var _ws: WeaponSystem
static var _face_cache := {}       ## spec key -> mipmapped ImageTexture
## The run's nitro bottle level (CombatDirector), set by RunHUD each frame for the player's car.
static var nitro_level := 0.0
static var nitro_car: BBVehicle = null


## Called by CarCameras / StoryStage right after the CockpitInterior is added.
static func attach(ci: Node3D) -> LetreiroDash:
	var d := LetreiroDash.new()
	d.interior = ci
	d.vehicle = ci.get("vehicle")
	d.name = "LetreiroDash"
	ci.add_child(d)
	return d


func _ready() -> void:
	# Children are ready before their parent: build once the cockpit's own _ready has run.
	_build.call_deferred()


func _build() -> void:
	if vehicle == null or not is_instance_valid(interior) or not is_inside_tree():
		return
	family = FAMILY.get(vehicle.model_kind, "A")
	_odo_km = 48000.0 + float(absi(hash(vehicle.model_kind)) % 90000)
	var g := -vehicle.tuning.com_height
	var markers := {}
	for mn in ["gauge_speed", "gauge_tach", "gauge_fuel_temp", "switchbox"]:
		var m := interior.find_child(mn, true, false) as Node3D
		if m:
			markers[mn] = m
	_retire_legacy(g, markers.has("gauge_speed"))
	var redline: float = vehicle.tuning.redline_rpm
	var tmax := maxf(6000.0, ceilf(redline / 1000.0 + 0.5) * 1000.0)
	var spd_max := 160.0 if family == "D" else (240.0 if family == "C" else 200.0)
	_spd_max = spd_max
	_tach_max = tmax
	if markers.has("gauge_speed"):
		# Hero cockpit markers: the radii the binnacle was cut for.
		_dial_on(markers.gauge_speed, 0.048, Letreiro.spec_speed(spd_max), "speed")
		if markers.has("gauge_tach"):
			_dial_on(markers.gauge_tach, 0.040, Letreiro.spec_tach(redline, tmax), "tach")
		if markers.has("gauge_fuel_temp"):
			_dial_on(markers.gauge_fuel_temp, 0.034, Letreiro.spec_fuel(), "fuel")
	else:
		var y := g + 0.96
		var z := -0.584
		match family:
			"B":
				_dial_at(Vector3(-0.38, y, z), 0.092, Letreiro.spec_speed(spd_max, true), "speed")
			"C":
				_pod(Vector3(-0.475, y, z), 0.072)
				_pod(Vector3(-0.285, y, z), 0.072)
				_dial_at(Vector3(-0.475, y, z + 0.012), 0.066, Letreiro.spec_speed(spd_max), "speed")
				_dial_at(Vector3(-0.285, y, z + 0.012), 0.066, Letreiro.spec_tach(redline, tmax), "tach")
			"D":
				_dial_at(Vector3(-0.50, y, z), 0.070, Letreiro.spec_speed(spd_max), "speed")
				_dial_at(Vector3(-0.38, y + 0.03, z - 0.004), 0.040, Letreiro.spec_fuel(), "fuel")
				_dial_at(Vector3(-0.26, y, z), 0.060, {"max": 10, "major": 5, "minor": 2, "numbers": ["0", "2", "4", "6", "8", "10"],
					"label": "AR", "unit": "KGF/CM²", "red_from": 0.0, "maker": true}, "air")
			_:
				# Main-line cockpit: the wheel hub sits at x -0.38, so the two big dials keep the
				# old spots either side of it and the fuel dial rides higher between them.
				_dial_at(Vector3(-0.50, y, z), 0.068, Letreiro.spec_speed(spd_max), "speed")
				_dial_at(Vector3(-0.26, y, z), 0.068, Letreiro.spec_tach(redline, tmax), "tach")
				_dial_at(Vector3(-0.38, y + 0.045, z - 0.004), 0.033, Letreiro.spec_fuel(), "fuel")
	if markers.has("switchbox"):
		var m: Node3D = markers.switchbox
		var holder := Node3D.new()
		holder.rotation.y = PI
		m.add_child(holder)
		_switch_box(holder, Vector2(0.30, 0.094), 0.016)    # proud of the dash face, not in it
	else:
		var holder := Node3D.new()
		holder.position = Vector3(0.30, g + 0.905, -0.566)
		holder.basis = Basis(Vector3.RIGHT, deg_to_rad(-15))
		add_child(holder)
		_switch_box(holder, Vector2(0.31, 0.097), 0.0)


var _spd_max := 200.0
var _tach_max := 6000.0


## Old dials and the green armament panel go: hidden (meshes) or freed (DashPanel and its
## always-updating SubViewport, a small GPU saving).
func _retire_legacy(g: float, on_markers: bool) -> void:
	for n in interior.get_children():
		if n is DashPanel:
			n.queue_free()
	for n in get_tree().get_nodes_in_group("bb_dial_legacy"):
		if interior.is_ancestor_of(n):
			(n as Node3D).visible = false
	for nn in ["speedo_needle", "tacho_needle"]:
		var p = interior.get(nn)
		if p is Node3D:
			(p as Node3D).visible = false
	if on_markers:
		return
	# Main-line cockpit: the two old faces (and their decals and rims) sit at x -0.50 / -0.26.
	for n in interior.get_children():
		if not n is MeshInstance3D or n == self:
			continue
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var bb := mi.transform * mi.mesh.get_aabb()
		if bb.size.x > 0.2 or bb.size.y > 0.2:
			continue
		var c := bb.get_center()
		for gx in [-0.50, -0.26]:
			if absf(c.x - gx) < 0.02 and absf(c.y - (g + 0.96)) < 0.02 and c.z < -0.57 and c.z > -0.61:
				mi.visible = false


# ---------------------------------------------------------------- dials

func _dial_on(marker: Node3D, r: float, spec: Dictionary, role: String) -> void:
	var face := Node3D.new()
	face.rotation.y = PI          # the face is built toward +Z; the marker's -Z faces the driver
	face.position = Vector3(0, 0, -0.002)
	marker.add_child(face)
	_build_dial(face, r, spec, role)


func _dial_at(c: Vector3, r: float, spec: Dictionary, role: String) -> void:
	var face := Node3D.new()
	face.position = c
	add_child(face)
	_build_dial(face, r, spec, role)


func _build_dial(face: Node3D, r: float, spec: Dictionary, role: String) -> void:
	var span := r * 1.16 * 2.0
	var q := QuadMesh.new()
	q.size = Vector2(span, span)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.layers = LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.add_child(mi)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.45
	m.emission_enabled = true
	m.emission_energy_multiplier = 0.22     # backlit faces read at night, not glowing by day
	mi.material_override = m
	_face_texture(spec, m)
	# Needle: a tapered orange blade on a pivot, a black hub over its root.
	if role in ["speed", "tach", "fuel", "air"]:
		var pivot := Node3D.new()
		pivot.position = Vector3(0, 0, 0.004)
		face.add_child(pivot)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.BACK)
		var w := r * 0.035
		for v in [Vector3(-r * 0.18, w, 0), Vector3(r * 0.88, 0, 0), Vector3(-r * 0.18, -w, 0)]:
			st.add_vertex(v)
		var nm := MeshInstance3D.new()
		nm.mesh = st.commit()
		var nmat := StandardMaterial3D.new()
		nmat.albedo_color = Letreiro.LARANJA
		nmat.emission_enabled = true
		nmat.emission = Letreiro.LARANJA
		nmat.emission_energy_multiplier = 0.35
		nmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		nm.material_override = nmat
		nm.layers = LAYER
		nm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(nm)
		var hub := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = r * 0.09
		cyl.bottom_radius = r * 0.09
		cyl.height = 0.004
		cyl.radial_segments = 16
		hub.mesh = cyl
		hub.rotation.x = PI * 0.5
		hub.position = Vector3(0, 0, 0.006)
		var hm := StandardMaterial3D.new()
		hm.albedo_color = Color(0.08, 0.08, 0.08)
		hm.metallic = 0.6
		hm.roughness = 0.3
		hub.material_override = hm
		hub.layers = LAYER
		hub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		face.add_child(hub)
		match role:
			"speed": _speed = pivot
			"tach": _tach = pivot
			"fuel": pivot.rotation.z = _needle_z(0.72)
			"air": pivot.rotation.z = _needle_z(0.64)
	# Drums: the gear in the tach, the odometer in the speedo (cream on black).
	if role == "tach":
		_gear = _drum_label(face, Vector3(0, r * 0.34, 0.003), r * 0.30, Letreiro.CREME, Letreiro.TINTA, r * 0.24, r * 0.26)
	elif role == "speed":
		_odo = _drum_label(face, Vector3(0, r * 0.22, 0.003), r * 0.13, Color(0.1, 0.1, 0.1), Letreiro.CREME, r * 0.52, r * 0.14)
		if family == "B":
			_gear = null


func _drum_label(face: Node3D, pos: Vector3, fs: float, bg: Color, ink: Color, w: float, h: float) -> Label3D:
	var back := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	back.mesh = q
	back.position = pos - Vector3(0, 0, 0.0005)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = bg
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	back.material_override = bm
	back.layers = LAYER
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.add_child(back)
	var l := Label3D.new()
	l.font = UIStyle.font("head")
	l.font_size = 96
	l.pixel_size = fs / 96.0 * 1.2
	l.modulate = ink
	l.outline_size = 0
	l.position = pos + Vector3(0, -h * 0.02, 0.0008)
	l.layers = LAYER
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.add_child(l)
	return l


func _pod(c: Vector3, r: float) -> void:
	# V8 family: a chrome cowl ring standing proud of the dash around each dial.
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r
	cyl.bottom_radius = r * 1.06
	cyl.height = 0.03
	cyl.radial_segments = 32
	cyl.cap_top = false
	cyl.cap_bottom = false
	mi.mesh = cyl
	mi.rotation.x = PI * 0.5
	mi.position = c + Vector3(0, 0, 0.004)
	var m := StandardMaterial3D.new()
	m.albedo_color = Letreiro.CROMO
	m.metallic = 0.9
	m.roughness = 0.25
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.layers = LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


static func _needle_z(f: float) -> float:
	# Letreiro.dial sweeps 270° clockwise from 7:30 on screen (y down); in 3D (y up) that's negative.
	return -(deg_to_rad(135.0) + deg_to_rad(270.0) * clampf(f, 0.0, 1.0))


## The face texture: drawn once into a SubViewport, then kept as a mipmapped image (cached by spec).
func _face_texture(spec: Dictionary, m: StandardMaterial3D) -> void:
	var key := var_to_str(spec)
	if _face_cache.has(key):
		m.albedo_texture = _face_cache[key]
		m.emission_texture = _face_cache[key]
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(FACE_PX, FACE_PX)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.msaa_2d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var cv := Control.new()
	cv.size = Vector2(FACE_PX, FACE_PX)
	cv.draw.connect(func():
		Letreiro.dial(cv, Vector2(FACE_PX, FACE_PX) * 0.5, FACE_PX * 0.5 / 1.16, spec, 0.0, false))
	vp.add_child(cv)
	add_child(vp)
	m.albedo_texture = vp.get_texture()
	m.emission_texture = vp.get_texture()
	_bake.call_deferred(vp, key, m)


func _bake(vp: SubViewport, key: String, m: StandardMaterial3D) -> void:
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp):
		return
	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		return     # headless: keep the viewport texture
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_face_cache[key] = tex
	m.albedo_texture = tex
	m.emission_texture = tex
	vp.queue_free()


# ---------------------------------------------------------------- switch box

func _switch_box(holder: Node3D, size: Vector2, back_off: float) -> void:
	# Hammertone body, a little bigger than the face, then the face itself.
	var body := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(size.x + 0.012, size.y + 0.012, 0.022)
	body.mesh = bx
	body.position = Vector3(0, 0, -0.012 + back_off)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Letreiro.MARTELADO
	bm.metallic = 0.35
	bm.roughness = 0.55
	body.material_override = bm
	body.layers = LAYER
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(body)
	_box_vp = SubViewport.new()
	_box_vp.size = BOX_PX
	_box_vp.transparent_bg = false
	_box_vp.disable_3d = true
	_box_vp.msaa_2d = Viewport.MSAA_4X
	_box_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_box_draw = Control.new()
	_box_draw.size = Vector2(BOX_PX)
	_box_draw.draw.connect(_paint_box)
	_box_vp.add_child(_box_draw)
	add_child(_box_vp)
	var q := QuadMesh.new()
	q.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = Vector3(0, 0, 0.0005 + back_off)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _box_vp.get_texture()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	m.emission_enabled = true
	m.emission_texture = _box_vp.get_texture()
	m.emission_energy_multiplier = 0.3
	m.roughness = 0.6
	mi.material_override = m
	mi.layers = LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)


func _weapons() -> WeaponSystem:
	if _ws and is_instance_valid(_ws):
		return _ws
	for c in vehicle.get_children():
		if c is WeaponSystem:
			_ws = c
			return _ws
	return null


var _data := {}
func _box_state() -> Dictionary:
	var nf := -1.0
	if vehicle.nitro and nitro_car == vehicle:
		nf = clampf(nitro_level, 0.0, 1.0)
	var nw := ""
	if _weapons() == null:
		nw = "SEM ARMAS"
	return Letreiro.switch_data(vehicle, _weapons(), nf, nw)


func _paint_box() -> void:
	var d := _data if not _data.is_empty() else _box_state()
	d["plate"] = "ARAUTO · IND. BRASILEIRA · CAIXA DE COMANDO"
	Letreiro.switch_box(_box_draw, Rect2(Vector2(6, 6), Vector2(BOX_PX) - Vector2(12, 12)), d, (BOX_PX.y - 12) / 150.0, false)


# ---------------------------------------------------------------- live

func _process(delta: float) -> void:
	if vehicle == null or not is_instance_valid(vehicle):
		return
	if _speed:
		_speed.rotation.z = _needle_z(absf(vehicle.kmh()) / _spd_max)
	if _tach:
		_tach.rotation.z = _needle_z(vehicle.engine_rpm / _tach_max)
	if _gear:
		_gear.text = "R" if vehicle.gear == -1 else ("N" if vehicle.gear == 0 else str(vehicle.gear))
	_odo_km += absf(vehicle.kmh()) / 3600.0 * delta
	if _odo:
		_odo.text = "%06d" % int(_odo_km)
	_box_t -= delta
	if _box_vp and _box_t <= 0.0:
		_box_t = 0.125
		_data = _box_state()
		var key := var_to_str(_data)
		var pulsing: bool = _data.get("nitro", 0.0) >= 0.999 or _data.get("boiled", false)
		if key != _box_key or pulsing:
			_box_key = key
			_box_draw.queue_redraw()
			_box_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
