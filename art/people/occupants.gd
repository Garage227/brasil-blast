class_name Occupants
extends RefCounted
## People in the cars (character-bible Bloco+ look): a seated driver in every car, seen through
## tinted glass (CarGlass). One merged mesh per person kind and pose,
## shared by every car that carries it. The player's own driver is on layer 2, which the
## cockpit camera hides like the cabin shell.

static var _meshes := {}            ## "name|pose" -> ArrayMesh
const _GPU := preload("res://art/people/people_gpu.gd")
const _DRIVER_ANIM := preload("res://art/people/driver_anim.gd")


static func _mesh(spec: Dictionary, pose: String) -> ArrayMesh:
	var key := "%s|%s" % [spec.get("name", "?"), pose]
	if not _meshes.has(key):
		var sp := spec.duplicate()
		sp.erase("prop")
		# GPU-skinned (people_gpu.gd): the driver turns the wheel with the car (driver_anim.gd).
		_meshes[key] = _GPU.mesh(sp, pose, true, _GPU.DRIVER)
	return _meshes[key]


## Who drives this car: Juca for the player, the rival's own cast member, the Major's men,
## the patrol cops, or someone off the street in traffic.
static func driver_spec(v: BBVehicle) -> Dictionary:
	match v.team:
		0:
			var crew_id := str(v.get_meta("driver_id", ""))     # a crew wingman (mission/crew_wing.gd)
			if crew_id != "" and PeopleCast.IDS.has(crew_id):
				return PeopleCast.by_id(crew_id)
			return PeopleCast.by_id("chico" if Game.current_job == MissionDef.PROLOGUE else "juca")
		1:
			return PeopleCast.by_name("Homem do Major (driver)")
		2:
			return PeopleCast.by_name("Rádio Patrulha cop")
		3:
			var id := str(v.get_meta("driver_id", ""))
			if id != "" and PeopleCast.IDS.has(id):
				return PeopleCast.by_id(id)
			return PeopleCast.by_name("Homem do Major (driver)")
	var street: Array = PeopleCast.street().filter(func(s: Dictionary) -> bool:
		return not str(s.get("top", "")) in ["bikini"] and str(s.get("bottom", "")) != "trunks")
	return street[absi(v.get_instance_id()) % street.size()]


## Seats fitted per car model (2026-12-06, after the playtest): the body mesh is sampled for the
## roof height over the driver's head, the windscreen line and the cabin width at shoulder
## height, so the head clears the roof and the shoulders stay inside the glass on every model.
## The glass itself is real tinted glass now (car_glass.gdshader pass), with a dark cabin lining.
static var enabled := true

const HEAD_ROOM := 0.07          ## gap between the top of the head and the roof skin
static var _fits := {}           ## "kind|sx|sz" -> {pos, scale}
static var _heads := {}          ## mesh -> Vector3(head top y above root, head z, shoulder half-width)


static func _person_dims(mesh: ArrayMesh) -> Vector3:
	if not _heads.has(mesh):
		var top := -9.0
		var hw := 0.0
		var vs: Array[Vector3] = []
		for si in mesh.get_surface_count():
			var vv: PackedVector3Array = mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for q in vv:
				vs.append(q)
				top = maxf(top, q.y)
		var zs := 0.0
		var n := 0
		for q in vs:
			if q.y > top - 0.12:
				zs += q.z
				n += 1
			elif q.y > top - 0.55 and q.y < top - 0.3:
				hw = maxf(hw, absf(q.x))
		_heads[mesh] = Vector3(top, zs / maxf(n, 1.0), hw)
	return _heads[mesh]


## Sample the car's own geometry (vehicle space) for the driver's seat.
static func _fit(v: BBVehicle, model: MeshInstance3D, dims: Vector3) -> Dictionary:
	var key := "%s|%.3f|%.3f|%.2f" % [v.model_kind, model.scale.x, model.scale.z, model.position.y]
	if _fits.has(key):
		return _fits[key]
	var pts: Array[Vector3] = []
	var parts: Array = [[model, model.transform]]
	var gh := model.get_node_or_null("Greenhouse") as MeshInstance3D
	if gh:
		parts.append([gh, model.transform * gh.transform])
	for pr in parts:
		var mi := pr[0] as MeshInstance3D
		var xf: Transform3D = pr[1]
		for si in mi.mesh.get_surface_count():
			var vv: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			for q in vv:
				pts.append(xf * q)
	# Roof profile along z, over the middle of the car.
	var prof := {}
	var floor_y := 9.0
	for q in pts:
		floor_y = minf(floor_y, q.y)
		if absf(q.x) < 0.5:
			var zi := roundi(q.z / 0.1)
			prof[zi] = maxf(float(prof.get(zi, -9.0)), q.y)
	var roof := -9.0
	for zi in prof:
		roof = maxf(roof, float(prof[zi]))
	var keys := prof.keys()
	keys.sort()
	var zf := 0.0                                   # front edge of the roof
	for zi in keys:
		if float(prof[zi]) >= roof - 0.05:
			zf = int(zi) * 0.1
			break
	var head_z := zf + 0.32
	var roof_at := -9.0
	for zi in prof:
		if absf(int(zi) * 0.1 - head_z) <= 0.16:
			roof_at = maxf(roof_at, float(prof[zi]))
	roof_at = minf(roof_at, roof)
	# Height: head under the roof; a low roof shrinks the figure rather than sinking it into the floor.
	var seat_min := floor_y + 0.38
	var sc := 1.0
	var root_y := roof_at - HEAD_ROOM - dims.x
	if root_y < seat_min:
		sc = clampf((roof_at - HEAD_ROOM - seat_min) / dims.x, 0.8, 1.0)
		root_y = roof_at - HEAD_ROOM - dims.x * sc
	# Width: the cabin's inner wall at shoulder height, so the shoulders stay inside the glass.
	var sh_y := root_y + (dims.x - 0.42) * sc
	var room := 0.0
	for q in pts:
		if absf(q.z - head_z) < 0.3 and absf(q.y - sh_y) < 0.12:
			room = maxf(room, absf(q.x))
	var cx := -0.38
	if room > 0.0:
		cx = -clampf(room - 0.06 - dims.z * sc, 0.2, 0.38)
	var fit := {"pos": Vector3(cx, root_y, head_z - dims.y * sc), "scale": sc}
	_fits[key] = fit
	return fit


static func fill(v: BBVehicle, model: MeshInstance3D) -> void:
	if not enabled:
		return
	if v.model_kind in ["bus", "truck"]:
		return                      # tall cabs: the glass sits above a seated figure's eye line anyway
	var spec := driver_spec(v)
	if spec.is_empty():
		return
	var dmesh := _mesh(spec, "drive")
	var mi := _GPU.single(dmesh, _GPU.strip_data(dmesh, "drive_steer", 4.0))
	mi.name = "Driver"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dims := _person_dims(dmesh)
	var fit := _fit(v, model, dims)
	mi.position = fit.pos
	mi.scale = Vector3.ONE * float(fit.scale)
	if v.team == 0:
		mi.layers = 2
	v.add_child(mi)
	var anim := _DRIVER_ANIM.new()
	anim.car = v
	anim.driver = mi
	v.add_child(anim)
	var cab := MeshInstance3D.new()
	cab.name = "Cabin"
	cab.mesh = _cabin_mesh(v, model, fit, dims)
	cab.material_override = _cabin_mat()
	cab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if v.team == 0:
		cab.layers = 2               # the cockpit view has its own interior
	v.add_child(cab)
	var m := model.material_override as ShaderMaterial
	if m:
		CarGlass.see_through(m)


# =============================================================================
# Cabin (2026-12-06, Daniel: "we need seats and internal detail for chase camera"). Seen
# through the tinted glass from the chase cam: two front buckets fitted round the seated driver,
# a rear bench, the dash top with a steering wheel, the parcel shelf and door cards. Flat
# vinyl in two tones, faceted like the cars. One cached mesh per fitted model, one draw call.
# =============================================================================

static var _cabins := {}
static var _cab_mat: StandardMaterial3D

const VINYL := {0: Color(0.08, 0.075, 0.07), 1: Color(0.10, 0.09, 0.08), 2: Color(0.12, 0.11, 0.10), 3: Color(0.32, 0.10, 0.07)}
const VINYL_STREET := [Color(0.26, 0.15, 0.09), Color(0.18, 0.17, 0.15), Color(0.30, 0.22, 0.13), Color(0.24, 0.08, 0.06)]


static func _cabin_mat() -> StandardMaterial3D:
	if _cab_mat == null:
		_cab_mat = StandardMaterial3D.new()
		_cab_mat.vertex_color_use_as_albedo = true
		_cab_mat.roughness = 0.85
		_cab_mat.metallic_specular = 0.2
	return _cab_mat


static func _vinyl(v: BBVehicle) -> Color:
	if VINYL.has(v.team):
		return VINYL[v.team]
	return VINYL_STREET[absi(hash(v.model_kind)) % VINYL_STREET.size()]


static func _box(st: SurfaceTool, c: Vector3, size: Vector3, b: Basis, col: Color) -> void:
	var h := size * 0.5
	var faces := [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var w: Vector3 = f[2]
		var o := n * h
		var du := u * h
		var dw := w * h
		var q := [o - du - dw, o + du - dw, o + du + dw, o - du + dw]
		var shade := 1.0 + 0.12 * n.y - 0.05 * absf(n.x)
		st.set_color(Color(col.r * shade, col.g * shade, col.b * shade))
		st.set_normal(b * n)
		for k in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(c + b * (q[k] as Vector3))


static func _ring(st: SurfaceTool, c: Vector3, r: float, thick: float, b: Basis, col: Color, n := 10) -> void:
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := c + b * Vector3(cos(a0) * r, sin(a0) * r, 0.0)
		var p1 := c + b * Vector3(cos(a1) * r, sin(a1) * r, 0.0)
		var mid := (p0 + p1) * 0.5
		var seg := p1 - p0
		var bb := Basis.looking_at(seg.normalized(), b.z) if seg.length() > 0.001 else b
		_box(st, mid, Vector3(thick, thick, seg.length() + thick * 0.5), bb, col)


static func _cabin_mesh(v: BBVehicle, model: MeshInstance3D, fit: Dictionary, dims: Vector3) -> ArrayMesh:
	var col := _vinyl(v)
	var key := "%s|%.3f|%.3f|%.2f|%s|%d" % [v.model_kind, model.scale.x, model.scale.z, model.position.y, col.to_html(), v.team]
	if _cabins.has(key):
		return _cabins[key]
	var sc: float = fit.scale
	var pos: Vector3 = fit.pos
	var seat_y := pos.y + 0.02 * sc                   # cushion top at the hips
	var head_z := pos.z + dims.y * sc
	var cx := absf(pos.x)
	var piping := col.lightened(0.22)
	var dark := col.darkened(0.45)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(-14.0))
	for side: float in [-1.0, 1.0]:
		var x := cx * side
		# Bucket: cushion in three pleated strips, a raked back with a rolled top.
		for k in 3:
			_box(st, Vector3(x + (k - 1) * 0.15 * sc, seat_y - 0.05, head_z - 0.12), Vector3(0.14 * sc, 0.1, 0.48 * sc), Basis(), col if k != 1 else piping)
		var back_c := Vector3(x, seat_y + 0.28 * sc, head_z + 0.17)
		_box(st, back_c, Vector3(0.46 * sc, 0.58 * sc, 0.11), tilt, col)
		_box(st, back_c + tilt * Vector3(0, 0.29 * sc, 0.0), Vector3(0.46 * sc, 0.06, 0.14), tilt, piping)
		# Door card with an armrest.
		var room := cx + 0.27 * sc
		_box(st, Vector3(room * side, seat_y + 0.12, head_z - 0.05), Vector3(0.04, 0.34, 0.95), Basis(), dark)
		_box(st, Vector3((room - 0.05) * side, seat_y + 0.16, head_z + 0.0), Vector3(0.07, 0.05, 0.32), Basis(), col)
	# Rear bench and parcel shelf, if the roof carries on behind the front seats.
	var bench_z := head_z + 0.78
	_box(st, Vector3(0, seat_y - 0.07, bench_z), Vector3(cx * 2.0 + 0.36, 0.12, 0.46), Basis(), col)
	_box(st, Vector3(0, seat_y + 0.20 * sc, bench_z + 0.24), Vector3(cx * 2.0 + 0.36, 0.5 * sc, 0.1), tilt, col)
	_box(st, Vector3(0, seat_y + 0.46 * sc, bench_z + 0.42), Vector3(cx * 2.0 + 0.4, 0.04, 0.3), Basis(), dark)
	# Dash top under the windscreen, a lighter gauge pod, and the wheel in front of the driver.
	var dash_z := head_z - 0.78
	_box(st, Vector3(0, seat_y + 0.36 * sc, dash_z), Vector3(cx * 2.0 + 0.5, 0.12, 0.32), Basis(), dark)
	_box(st, Vector3(pos.x, seat_y + 0.43 * sc, dash_z + 0.1), Vector3(0.3, 0.06, 0.1), Basis(), col.lightened(0.1))
	var wb := Basis(Vector3.RIGHT, deg_to_rad(-35.0))
	_ring(st, Vector3(pos.x, seat_y + 0.36 * sc, dash_z + 0.3), 0.18 * sc, 0.028, wb, Color(0.04, 0.04, 0.04))
	_box(st, Vector3(pos.x, seat_y + 0.36 * sc, dash_z + 0.3), Vector3(0.3 * sc, 0.025, 0.025), wb, Color(0.05, 0.05, 0.05))
	var mesh := st.commit()
	_cabins[key] = mesh
	return mesh

