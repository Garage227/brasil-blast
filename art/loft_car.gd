class_name LoftCar
extends RefCounted
## LOOK-DEV SAMPLE, not game content yet. A car body lofted through cross-sections along its
## length instead of extruded slabs: rounded flanks that tuck under, tumblehome on the cabin,
## crowned hood and roof, real wheel-arch openings, plan-view taper at nose and tail. The skin
## is four small painted textures (side, top, front, back) like a late-90s texture page; chrome,
## bumpers, mirrors and guns are separate pieces. Origin at the ground, nose toward -z.

const STEP := 0.045
static var step := 0.13   ## look-dev: coarser rings for faceted looks
static var look_params := {"look_flat": 1.0, "painted": 1.0, "glint": 1.0}   ## look-dev: shader uniforms set on every car material
const SHADER := preload("res://art/car_paint.gdshader")


# ---------------------------------------------------------------- profiles

## Piecewise-linear profile [(z, value), ...], box-smoothed over ±smooth metres.
static func prof(p: Array, z: float, smooth := 0.05) -> float:
	if smooth <= 0.0:
		return _lin(p, z)
	var s := 0.0
	for i in 5:
		s += _lin(p, z + smooth * (float(i) - 2.0) / 2.0)
	return s / 5.0


static func _lin(p: Array, z: float) -> float:
	var a: Vector2 = p[0]
	if z <= a.x:
		return a.y
	for i in range(1, p.size()):
		var b: Vector2 = p[i]
		if z <= b.x:
			return lerpf(a.y, b.y, (z - a.x) / maxf(b.x - a.x, 1e-4))
		a = b
	return a.y


## Underside height at z: ground clearance, raised into an arch over each axle.
static func bottom(spec: Dictionary, z: float) -> float:
	var y: float = spec.clear
	var r: float = spec.wheel_r
	var ra: float = r + float(spec.get("arch_gap", 0.07))
	for ax in [spec.axles.x, spec.axles.y]:
		var dz: float = z - ax
		if absf(dz) < ra:
			y = maxf(y, r + sqrt(ra * ra - dz * dz))
	return y


## Right half of the cross-section at z, bottom centre to top centre (10 points, x >= 0).
static func section(spec: Dictionary, z: float) -> PackedVector2Array:
	var hw := prof(spec.hw, z)
	var top := prof(spec.top, z)
	var belt := minf(prof(spec.belt, z), top)
	var bot := minf(bottom(spec, z), belt - 0.03)
	var roof_hw: float = spec.roof_hw
	var tuck: float = spec.get("tuck", 0.86)
	var cabin_t := clampf((top - belt - 0.12) / 0.28, 0.0, 1.0)
	var cw_low := hw * 0.93
	var cw_hi := lerpf(cw_low * 0.97, roof_hw, cabin_t)
	# Over a wheel the flank drops straight to the arch edge (a clean cut in a flat panel);
	# a tucked bevel there reads as a shell floating round the tyre.
	var arch := smoothstep(0.0, 0.03, bottom(spec, z) - float(spec.clear))
	var pts := PackedVector2Array([
		Vector2(0.0, bot),
		Vector2(hw * lerpf(tuck, 1.0, arch), bot),
		# Over the arch this point sits ON the cut (no 4 mm sliver strip): the slivers flipped
		# light/dark per triangle and read as a saw-toothed arch edge at 3440x1440 (2026-12-07).
		Vector2(hw * lerpf(0.975, 1.0, arch), maxf(float(spec.clear) + 0.10, bot + 0.004 * (1.0 - arch))),
		Vector2(hw, maxf(lerpf(float(spec.clear), belt, 0.55), bot + 0.008)),
		Vector2(hw, belt - 0.045),
		Vector2(hw * 0.985, belt + 0.002),
		Vector2(cw_low, minf(belt + 0.02, top)),
		Vector2(cw_hi, maxf(top - 0.06 * (0.3 + cabin_t), belt + 0.035)),
		Vector2(cw_hi * 0.86, top),
		Vector2(0.0, top + float(spec.get("crown", 0.025))),
	])
	for i in range(1, pts.size()):
		pts[i].y = maxf(pts[i].y, pts[i - 1].y)
	return pts


## Ring positions along z: the regular `step`, plus dense rings through each wheel arch (the
## arch is a circle; coarse rings cut it into long slanted slivers) and exact rings at the
## arch ends, so the side panel meets the arch on a clean vertical edge.
static func ring_zs(spec: Dictionary) -> PackedFloat64Array:
	var zf: float = spec.z.x
	var zr: float = spec.z.y
	var raw: Array[float] = []
	var n := int(ceil((zr - zf) / step)) + 1
	for i in n:
		raw.append(lerpf(zf, zr, float(i) / float(n - 1)))
	var ra: float = float(spec.wheel_r) + float(spec.get("arch_gap", 0.07))
	for ax in [spec.axles.x, spec.axles.y]:
		var k := 12
		for j in k + 1:
			var a := PI * float(j) / float(k)          # even in angle: denser where the arch is steep
			raw.append(float(ax) - ra * cos(a))
		raw.append(float(ax) - ra - 0.004)
		raw.append(float(ax) + ra + 0.004)
	raw.sort()
	var out := PackedFloat64Array()
	for z in raw:
		if z < zf or z > zr:
			continue
		if out.size() > 0 and z - out[out.size() - 1] < 0.012:
			continue
		out.append(z)
	if out[out.size() - 1] < zr - 0.001:
		out.append(zr)
	return out


# ---------------------------------------------------------------- mesh

static func body_mesh(spec: Dictionary) -> ArrayMesh:
	return body_meshes(spec, false)[0]


## [lower body, greenhouse]. With split, the cabin above the beltline (section points 6..12,
## the cabin sides and roof) goes into its own mesh, so the cockpit view can hide it.
static func body_meshes(spec: Dictionary, split := true) -> Array[ArrayMesh]:
	var full := spec
	if CarParts.detail and spec.has("bed_shell"):
		# The loft stops at the cab; the load bed is built hollow (CarParts.bed_shell).
		spec = spec.duplicate()
		spec["z"] = Vector2(float(full.z.x), float(full.body_end))
	var zf: float = spec.z.x
	var zr: float = spec.z.y
	var zs := ring_zs(spec)
	var n := zs.size()
	var rings: Array[PackedVector3Array] = []
	var cabin := PackedByteArray()          # per ring: 1 where the cabin stands above the belt
	for i in n:
		var z: float = zs[i]
		var half := section(spec, z)
		cabin.append(1 if half[9].y - half[5].y > 0.14 else 0)
		var ring := PackedVector3Array()
		for p in half:
			ring.append(Vector3(p.x, p.y, z))
		for k in range(half.size() - 2, 0, -1):
			ring.append(Vector3(-half[k].x, half[k].y, z))
		rings.append(ring)
	var m := rings[0].size()
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	var upper := PackedByteArray()          # per triangle: 1 = greenhouse
	for r in rings:
		verts.append_array(r)
	for i in n - 1:
		for k in m:
			var a := i * m + k
			var b := i * m + (k + 1) % m
			var c := (i + 1) * m + k
			var d := (i + 1) * m + (k + 1) % m
			idx.append_array([a, b, c, b, d, c])
			# Only the glasshouse goes up top: over the hood and deck the same quads are panels
			# the driver must still see from the cockpit.
			var up := 1 if (split and k >= 6 and k + 1 <= 12 and (cabin[i] == 1 or cabin[i + 1] == 1)) else 0
			upper.append(up)
			upper.append(up)
	# Caps (flat): nose and tail, fanned from the centroid.
	for e in [[0, -1.0], [n - 1, 1.0]]:
		var ring := rings[e[0]]
		var cen := Vector3.ZERO
		for p in ring:
			cen += p
		cen /= float(m)
		var base := verts.size()
		verts.append(cen)
		for p in ring:
			verts.append(p)
		for k in m:
			var a := base + 1 + k
			var b := base + 1 + (k + 1) % m
			if e[1] < 0.0:
				idx.append_array([base, b, a])
			else:
				idx.append_array([base, a, b])
			upper.append(0)
	# Unweld: each corner takes the average of only those neighbour faces within ~40 degrees,
	# so hard creases (arch cut, sill, caps) keep their edge instead of a smeared normal.
	var fnorm := PackedVector3Array()
	var vfaces := []
	vfaces.resize(verts.size())
	for vi in verts.size():
		vfaces[vi] = PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var a := verts[idx[t]]
		var fn := (verts[idx[t + 2]] - a).cross(verts[idx[t + 1]] - a)
		fnorm.append(fn.normalized() if fn.length() > 1e-9 else Vector3.UP)
		for j in 3:
			(vfaces[idx[t + j]] as PackedInt32Array).append(t / 3)
	var uv := PackedVector3Array()
	var un := PackedVector3Array()
	var uidx := PackedInt32Array()
	for t in range(0, idx.size(), 3):
		var f0 := fnorm[t / 3]
		for j in 3:
			var vi := idx[t + j]
			var acc := Vector3.ZERO
			for f in (vfaces[vi] as PackedInt32Array):
				if fnorm[f].dot(f0) > 0.76:
					acc += fnorm[f]
			uv.append(verts[vi])
			un.append(acc.normalized() if acc.length() > 1e-6 else f0)
			uidx.append(t + j)
	verts = uv
	idx = uidx
	var norms := un
	var out: Array[ArrayMesh] = []
	for part in [0, 1]:
		var sub := PackedInt32Array()
		for t in upper.size():
			if upper[t] == part:
				sub.append_array([idx[t * 3], idx[t * 3 + 1], idx[t * 3 + 2]])
		var mesh := ArrayMesh.new()
		if sub.size() > 0:
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = verts
			arr[Mesh.ARRAY_NORMAL] = norms
			arr[Mesh.ARRAY_INDEX] = sub
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.append(mesh)
	if CarParts.detail and full.has("bed_shell") and out[0].get_surface_count() > 0:
		var bst := SurfaceTool.new()
		bst.begin(Mesh.PRIMITIVE_TRIANGLES)
		CarParts.bed_shell(bst, full)
		bst.index()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.append_from(out[0], 0, Transform3D.IDENTITY)
		st.append_from(bst.commit(), 0, Transform3D.IDENTITY)
		out[0] = st.commit()
	return out


static func _smooth_normals(v: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var nrm := PackedVector3Array()
	nrm.resize(v.size())
	for t in range(0, idx.size(), 3):
		var a := v[idx[t]]
		# Godot's front faces wind clockwise, so this points out of a front face.
		var fn := (v[idx[t + 2]] - a).cross(v[idx[t + 1]] - a)
		for j in 3:
			nrm[idx[t + j]] += fn
	for i in nrm.size():
		nrm[i] = nrm[i].normalized() if nrm[i].length() > 1e-8 else Vector3.UP
	return nrm


## A rounded-rectangle bar along x (bumpers, trims), ends swept back by `sweep` metres.
static func bar(width: float, height: float, depth: float, r: float, sweep := 0.0, segs := 10) -> ArrayMesh:
	var prof2 := PackedVector2Array()        # (z, y) rounded rect, ccw
	var corners := [Vector2(depth * 0.5 - r, height * 0.5 - r), Vector2(-depth * 0.5 + r, height * 0.5 - r),
		Vector2(-depth * 0.5 + r, -height * 0.5 + r), Vector2(depth * 0.5 - r, -height * 0.5 + r)]
	for c in 4:
		for s in 3:
			var ang := PI * 0.5 * (float(c) + float(s) / 2.0)
			prof2.append(corners[c] + Vector2(cos(ang), sin(ang)) * r)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var k := prof2.size()
	for i in segs:
		var x0 := lerpf(-width * 0.5, width * 0.5, float(i) / segs)
		var x1 := lerpf(-width * 0.5, width * 0.5, float(i + 1) / segs)
		var s0 := sweep * pow(2.0 * x0 / width, 2.0)
		var s1 := sweep * pow(2.0 * x1 / width, 2.0)
		for j in k:
			var p := prof2[j]
			var q := prof2[(j + 1) % k]
			var a := Vector3(x0, p.y, p.x + s0)
			var b := Vector3(x0, q.y, q.x + s0)
			var c2 := Vector3(x1, p.y, p.x + s1)
			var d := Vector3(x1, q.y, q.x + s1)
			for vv in [a, c2, b, b, c2, d]:
				st.add_vertex(vv)
	for e in [[-width * 0.5, -1.0], [width * 0.5, 1.0]]:
		var sw := sweep
		for j in range(1, k - 1):
			var tri := [prof2[0], prof2[j], prof2[j + 1]]
			if e[1] > 0.0:
				tri = [prof2[0], prof2[j + 1], prof2[j]]
			for p in tri:
				st.add_vertex(Vector3(e[0], p.y, p.x + sw))
	st.index()
	st.generate_normals()
	return st.commit()


## A cylinder along x, radius r, width w, `n` sides (wheels, gun barrels when rotated).
static func cylinder_x(r: float, w: float, n := 16, r2 := -1.0) -> ArrayMesh:
	if r2 < 0.0:
		r2 = r
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r2
	cm.height = w
	cm.radial_segments = n
	cm.rings = 1
	var st := SurfaceTool.new()
	st.create_from(cm, 0)
	var arr := st.commit_to_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var rot := Basis(Vector3(0, 0, 1), -PI * 0.5)
	for i in v.size():
		v[i] = rot * v[i]
		nn[i] = rot * nn[i]
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_TANGENT] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


# ---------------------------------------------------------------- materials

static func skin(spec: Dictionary, side: Texture2D, top: Texture2D, front: Texture2D, back: Texture2D, side_r: Texture2D = null) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("side_tex", side)
	m.set_shader_parameter("side_r_tex", side_r if side_r else side)
	m.set_shader_parameter("top_tex", top)
	m.set_shader_parameter("front_tex", front)
	m.set_shader_parameter("back_tex", back)
	m.set_shader_parameter("z_range", spec.z)
	m.set_shader_parameter("y_range", Vector2(0.0, spec.tex_h))
	m.set_shader_parameter("half_w", spec.tex_hw)
	for k in look_params:
		m.set_shader_parameter(k, look_params[k])
	return m


static var _solid_cache := {}


static func solid(c: Color, id := PixelPaint.PAINT) -> ShaderMaterial:
	var key := "%s/%s" % [c.to_html(), id]
	if _solid_cache.has(key):
		return _solid_cache[key]
	var pp := PixelPaint.new(2, 2, c, id)
	var t := pp.texture()
	var m := ShaderMaterial.new()
	m.shader = SHADER
	for s in ["side_tex", "side_r_tex", "top_tex", "front_tex", "back_tex"]:
		m.set_shader_parameter(s, t)
	for k in look_params:
		m.set_shader_parameter(k, look_params[k])
	_solid_cache[key] = m
	return m


## Environment colours for chrome/glass reflections and the lamp glow, shared by every car.
static func set_env(_root: Node, sky: Color, horizon: Color, ground: Color, glow := 0.0) -> void:
	RenderingServer.global_shader_parameter_set("bb_sky", Vector3(sky.r, sky.g, sky.b))
	RenderingServer.global_shader_parameter_set("bb_horizon", Vector3(horizon.r, horizon.g, horizon.b))
	RenderingServer.global_shader_parameter_set("bb_ground", Vector3(ground.r, ground.g, ground.b))
	RenderingServer.global_shader_parameter_set("bb_lamp_glow", glow)


static func part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, r := 0.02) -> MeshInstance3D:
	return part(parent, bar(size.x, size.y, size.z, minf(r, minf(size.y, size.z) * 0.45), 0.0, 1), mat, pos)


# ---------------------------------------------------------------- wheels

## Painted rim face: `style` mag (slotted, dark centre), steel (painted with a chrome cap),
## hubcap (full chrome dish with ribs).
static func rim_texture(style: String, rim_col: Color) -> ImageTexture:
	var s := 32
	var pp := PixelPaint.new(s, s, Color(0.06, 0.06, 0.06))
	var c := s * 0.5
	pp.disc(c, c, 15.5, Color(0.08, 0.08, 0.08))
	for k in 24:      # sidewall: faint raised lettering ticks
		var a := TAU * k / 24.0
		if k % 3 != 0:
			pp.px(roundi(c + cos(a) * 14.0), roundi(c + sin(a) * 14.0), Color(0.16, 0.16, 0.15))
	match style:
		"mag":
			pp.disc(c, c, 11.5, Color(0.72, 0.72, 0.70), PixelPaint.CHROME)
			pp.disc(c, c, 10.0, rim_col)
			for k in 5:
				var a := TAU * k / 5.0 + 0.3
				for t in range(3, 9):
					pp.disc(c + cos(a) * t, c + sin(a) * t, 1.4, Color(0.05, 0.05, 0.05))
			pp.disc(c, c, 3.0, Color(0.8, 0.8, 0.78), PixelPaint.CHROME)
			for k in 5:
				var a := TAU * k / 5.0 + 0.93
				pp.px(roundi(c + cos(a) * 4.6), roundi(c + sin(a) * 4.6), Color(0.85, 0.85, 0.8), PixelPaint.CHROME)
		"steel":
			pp.disc(c, c, 11.0, rim_col)
			pp.ring(c, c, 11.0, 1.0, rim_col.darkened(0.35))
			for k in 6:
				var a := TAU * k / 6.0
				pp.disc(c + cos(a) * 7.5, c + sin(a) * 7.5, 1.3, Color(0.04, 0.04, 0.04))
			pp.disc(c, c, 4.5, Color(0.78, 0.78, 0.75), PixelPaint.CHROME)
		_:
			pp.disc(c, c, 11.5, Color(0.80, 0.80, 0.78), PixelPaint.CHROME)
			for k in 12:
				var a := TAU * k / 12.0
				pp.line(Vector2i(roundi(c + cos(a) * 4), roundi(c + sin(a) * 4)), Vector2i(roundi(c + cos(a) * 10), roundi(c + sin(a) * 10)), Color(0.45, 0.45, 0.44), PixelPaint.CHROME)
			pp.disc(c, c, 3.0, Color(0.9, 0.9, 0.86), PixelPaint.CHROME)
	return pp.texture_car()


static func wheel(parent: Node3D, spec: Dictionary, pos: Vector3, outward: float) -> Node3D:
	var r: float = spec.wheel_r
	var w: float = spec.get("wheel_w", 0.21)
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	var tread := PixelPaint.new(8, 32, Color(0.07, 0.07, 0.07))
	for y in range(0, 32, 3):
		tread.hline(1, 6, y, Color(0.03, 0.03, 0.03))
	var tt := tread.texture_car()
	var rim := rim_texture(str(spec.get("rim", "hubcap")), spec.get("rim_col", Color(0.3, 0.3, 0.3)))
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("side_tex", rim)
	m.set_shader_parameter("side_r_tex", rim)
	for s in ["top_tex", "front_tex", "back_tex"]:
		m.set_shader_parameter(s, tt)
	m.set_shader_parameter("z_range", Vector2(-r, r))
	m.set_shader_parameter("y_range", Vector2(-r, r))
	m.set_shader_parameter("half_w", w * 0.5)
	var mi := part(n, cylinder_x(r, w, 18), m, Vector3.ZERO)
	mi.rotation.x = 0.0
	# Slight dish: the rim face sits a touch inside the tyre's outer wall.
	part(n, cylinder_x(r * 0.72, 0.01, 18), m, Vector3(outward * (w * 0.5 - 0.012), 0, 0))
	return n


# ---------------------------------------------------------------- assembly

static func build(spec: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = str(spec.get("name", "Car"))
	var tex: Dictionary = (spec.painter as Callable).call(spec)
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = body_mesh(spec)
	body.material_override = skin(spec, tex.side, tex.top, tex.front, tex.back, tex.get("side_r", tex.side))
	root.add_child(body)
	var tw: float = spec.track
	for ax in [spec.axles.x, spec.axles.y]:
		for sx in [-1.0, 1.0]:
			wheel(root, spec, Vector3(sx * tw, spec.wheel_r, ax), sx)
	if spec.has("extras"):
		(spec.extras as Callable).call(root, spec)
	return root
