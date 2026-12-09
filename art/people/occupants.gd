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
	var pool := _street_pool()
	return pool[absi(v.get_instance_id()) % pool.size()]


## Freeze-frame fix (perf 2026-12-09): every traffic car built its driver's skinned mesh the first
## time that street figure came up (40-75 ms per car, mid-drive). Traffic now draws its drivers
## from a fixed pool of STREET_POOL figures spread over the street cast, and warm() builds their
## meshes (plus the Major's men and the patrol) while the job loads.
const STREET_POOL := 8
static var _pool: Array = []


static func _street_pool() -> Array:
	if _pool.is_empty():
		var street: Array = PeopleCast.street().filter(func(s: Dictionary) -> bool:
			return not str(s.get("top", "")) in ["bikini"] and str(s.get("bottom", "")) != "trunks")
		var step := maxf(1.0, float(street.size()) / STREET_POOL)
		var i := 0.0
		while i < street.size() and _pool.size() < STREET_POOL:
			_pool.append(street[int(i)])
			i += step
	return _pool


## One named driver's mesh (a crew member, a rival) ahead of their car.
static func warm_spec(sp: Dictionary) -> void:
	if enabled and not sp.is_empty():
		_person_dims(_mesh(sp, "drive"))


## Build every driver mesh a job can need (cached for the session).
static func warm() -> void:
	if not enabled:
		return
	var specs: Array = _street_pool().duplicate()
	specs.append(PeopleCast.by_name("Homem do Major (driver)"))
	specs.append(PeopleCast.by_name("Rádio Patrulha cop"))
	for sp: Dictionary in specs:
		if not sp.is_empty():
			_person_dims(_mesh(sp, "drive"))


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


## Which seats a model gets, 1970s Brazil: sport coupés high-back buckets with the headrest
## built in, the Fusca low buckets, sedans, taxis, patrol cars and workhorses a front bench.
static func _seat_style(kind: String) -> String:
	if kind in ["coupe", "rival", "cometa", "furacao", "viuva"]:
		return "bucket_high"
	if kind in ["besouro", "beetle", "besouro_civ"]:
		return "bucket"
	return "bench"


## One seat: cushion with pleats and side bolsters, a reclined back with vertical pleats, piping
## round the top, a darker shell behind, and (high-back) a headrest block in one piece with it.
## `base` = middle of the cushion's rear edge at cushion-top height; heights are in figure scale.
static func _seat(st: SurfaceTool, base: Vector3, w: float, sc: float, back_h: float, headrest: bool, col: Color, rake: Basis) -> void:
	var rib := col.darkened(0.14)
	var pipe := col.lightened(0.16)
	var shell := col.darkened(0.38)
	var depth := 0.50 * sc
	var cz := base.z - depth * 0.5
	# Cushion: a base, pleat ribs on top, bolsters at the sides.
	_box(st, Vector3(base.x, base.y - 0.07 * sc, cz), Vector3(w, 0.12 * sc, depth), Basis(), shell.lightened(0.1))
	var n := maxi(3, int(round(w / (0.11 * sc))))
	var pw := (w - 0.10 * sc) / n
	for k in n:
		var x := base.x - (w - 0.10 * sc) * 0.5 + pw * (k + 0.5)
		_box(st, Vector3(x, base.y - 0.005, cz + 0.01), Vector3(pw * 0.86, 0.035 * sc, depth * 0.9), Basis(), col if k % 2 == 0 else rib)
	for sx: float in [-1.0, 1.0]:
		_box(st, Vector3(base.x + sx * (w * 0.5 - 0.025 * sc), base.y + 0.01, cz), Vector3(0.06 * sc, 0.06 * sc, depth * 0.95), Basis(), pipe)
	# Back: pivots at the cushion's rear edge.
	var h := back_h * sc
	var th := 0.12 * sc
	var bc := base + rake * Vector3(0, h * 0.5, th * 0.5)
	_box(st, bc + rake * Vector3(0, 0, th * 0.15), Vector3(w, h, th * 0.7), rake, shell)                 # shell behind
	var m := maxi(3, int(round(w / (0.12 * sc))))
	var bw := (w - 0.10 * sc) / m
	for k in m:
		var x := -(w - 0.10 * sc) * 0.5 + bw * (k + 0.5)
		_box(st, bc + rake * Vector3(x, -0.02 * sc, -th * 0.3), Vector3(bw * 0.88, h * 0.82, 0.04 * sc), rake, col if k % 2 == 0 else rib)
	for sx: float in [-1.0, 1.0]:
		_box(st, bc + rake * Vector3(sx * (w * 0.5 - 0.03 * sc), 0, -th * 0.25), Vector3(0.07 * sc, h, th * 0.6), rake, col)
	_box(st, bc + rake * Vector3(0, h * 0.5, -th * 0.1), Vector3(w, 0.05 * sc, th * 0.9), rake, pipe)
	if headrest:
		var hw := minf(w * 0.62, 0.30 * sc)
		var hh := 0.24 * sc
		var hc := base + rake * Vector3(0, h + hh * 0.5 - 0.02 * sc, th * 0.45)
		_box(st, hc, Vector3(hw, hh, th * 0.85), rake, col)
		_box(st, hc + rake * Vector3(0, 0, th * 0.12), Vector3(hw + 0.01, hh + 0.01, th * 0.62), rake, shell)
		_box(st, hc + rake * Vector3(0, hh * 0.5, -th * 0.05), Vector3(hw, 0.035 * sc, th * 0.8), rake, pipe)


static func _cabin_mesh(v: BBVehicle, model: MeshInstance3D, fit: Dictionary, dims: Vector3) -> ArrayMesh:
	var col: Color = InteriorPaint.theme(v.model_kind, v.body_color).seat
	if v.team in [1, 2]:
		col = _vinyl(v)                               # the Major's men and the patrol: plain dark vinyl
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
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(14.0))     # backs recline toward the rear (+z)
	# Seats rebuilt after the 2026-12-08 playtest ("Car seat": the old flat back stopped at the
	# driver's shoulder blades, so through the rear glass you saw a beige head-and-shoulders blob
	# that read as a ghost seat). Now: period seats in the car's own upholstery (the cockpit's
	# InteriorPaint theme), pleated, piped, with a darker shell on the back, sized to the seated
	# figure so the back and headrest cover him from behind.
	var style := _seat_style(v.model_kind)
	var back_z := pos.z + 0.12 * sc                 # front face of the back, just behind his spine
	if style == "bench":
		_seat(st, Vector3(0, seat_y, back_z), cx * 2.0 + 0.34 * sc, sc, 0.58, false, col, tilt)
	else:
		for side: float in [-1.0, 1.0]:
			_seat(st, Vector3(cx * side, seat_y, back_z), 0.50 * sc, sc, 0.66 if style == "bucket_high" else 0.56, style == "bucket_high", col, tilt)
	for side: float in [-1.0, 1.0]:
		# Door card with an armrest.
		var room := cx + 0.27 * sc
		_box(st, Vector3(room * side, seat_y + 0.12, head_z - 0.05), Vector3(0.04, 0.34, 0.95), Basis(), dark)
		_box(st, Vector3((room - 0.05) * side, seat_y + 0.16, head_z + 0.0), Vector3(0.07, 0.05, 0.32), Basis(), col)
	# Rear bench and parcel shelf, if the roof carries on behind the front seats.
	var bench_z := head_z + 0.78
	_seat(st, Vector3(0, seat_y - 0.04, bench_z + 0.23), cx * 2.0 + 0.36, sc, 0.50, false, col, tilt)
	_box(st, Vector3(0, seat_y + 0.46 * sc, bench_z + 0.42), Vector3(cx * 2.0 + 0.4, 0.04, 0.3), Basis(), dark)
	# Dash top under the windscreen, a lighter gauge pod, and the wheel in front of the driver.
	var dash_z := head_z - 0.78
	# Inside the nose: a cab-over van's driver sits right behind its flat front, and the dash
	# 78 cm ahead of his head stood out of the body as a black box (2026-12-09).
	if model.mesh:
		var nose_z := (model.transform * model.mesh.get_aabb()).position.z
		dash_z = maxf(dash_z, nose_z + 0.30)
	_box(st, Vector3(0, seat_y + 0.36 * sc, dash_z), Vector3(cx * 2.0 + 0.5, 0.12, 0.32), Basis(), dark)
	_box(st, Vector3(pos.x, seat_y + 0.43 * sc, dash_z + 0.1), Vector3(0.3, 0.06, 0.1), Basis(), col.lightened(0.1))
	var wb := Basis(Vector3.RIGHT, deg_to_rad(-35.0))
	_ring(st, Vector3(pos.x, seat_y + 0.36 * sc, dash_z + 0.3), 0.18 * sc, 0.028, wb, Color(0.04, 0.04, 0.04))
	_box(st, Vector3(pos.x, seat_y + 0.36 * sc, dash_z + 0.3), Vector3(0.3 * sc, 0.025, 0.025), wb, Color(0.05, 0.05, 0.05))
	var mesh := st.commit()
	_cabins[key] = mesh
	return mesh

