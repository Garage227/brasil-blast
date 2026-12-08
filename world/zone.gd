class_name Zone
extends District
## A bounded mission zone built from a ZoneDef (data/zones/<id>.tres): a block grid, a block
## loop or a yard, with in-fiction edges (barricades, walls, the quay). Plan: "Brasil Blast —
## Mission Types and Level Layouts v1" (approved 2026-12-07).
##
## A Zone is a District, so everything that talks to the run's `district` keeps working: the
## corridor calls (offset_of, point_at, ...) answer on the zone's spine loop. On top of that it
## owns the street graph: `route()` gives any car its own ZoneRoute through the streets, which
## AIDriver follows exactly as it follows a corridor. The street, pavement, kerb, lamp and
## building builders are District's own, run along each edge's curve in turn.

@export var zone_id := "porto_saude"
var zdef: ZoneDef
var astar := AStar3D.new()
var edge_curves: Array[Curve3D] = []
var edge_len := PackedFloat32Array()
var node_edges := {}                       ## node -> [edge ids]
var trim := PackedFloat32Array()           ## how far each street stops short of a node (the junction square)
var pair_edge := {}                        ## Vector2i(a, b) -> edge id
var _spine_curve: Curve3D
const WALL_PAD := 0.4
## Port sheds: rust, grey, sand, slate, ochre (the corridor's Porto palette).
const PORT_RUST := [Color(0.55, 0.30, 0.20), Color(0.45, 0.47, 0.48), Color(0.62, 0.58, 0.48), Color(0.30, 0.38, 0.45), Color(0.70, 0.62, 0.40)]
## Saúde passers-by: the O Agente Secreto palette (browns, greys, wine), white shirts, a little pale blue.
const SHIRTS_INNER := [Color(0.90, 0.88, 0.82), Color(0.48, 0.38, 0.28), Color(0.55, 0.55, 0.52), Color(0.45, 0.16, 0.18),
	Color(0.62, 0.70, 0.78), Color(0.70, 0.60, 0.44), Color(0.30, 0.30, 0.32), Color(0.82, 0.78, 0.66)]
var _ped: Array[Vector3] = []              ## pavement spots for the passers-by
var quay_z := INF                          ## the yard's quay edge (sea beyond it), INF = no quay
var rev := 0                               ## bumped when the street graph changes (a dropped stack); AI re-plans
var blocked := {}                          ## edge id -> true: closed by a scripted change
var reveal_node: Node3D = null             ## the garagem's crates (O comprador's reveal shot)
var _gaps: Array = []                      ## the current edge's [s0, s1] spans left open (an arcade passes)
const CORNER_R := 12.0                     ## route corner radius at junctions (m)


func _ready() -> void:
	zdef = ZoneDef.load_id(zone_id)
	district_id = zdef.district
	_rng.seed = hash(zone_id)
	_deco.seed = hash(zone_id) + 5
	_index()
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_gst = SurfaceTool.new()
	_gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	kit = CityKit.new(hash(zone_id) + 11)
	palms = EnvKit.new()
	if district_id in ["porto", "lapa"]:
		awnings = AWNINGS_INNER
	for y in zdef.yards:
		if y.get("quay", false):
			quay_z = (y.rect as Rect2).end.y
	_zone_ground()
	for i in zdef.edges.size():
		_build_edge(i)
	for n in zdef.nodes.size():
		_build_node(n)
	for y in zdef.yards:
		_build_yard(y)
	for f in zdef.fillers:
		_build_filler(f)
	for r in zdef.ring:
		_ring_block(r)
	for pr in zdef.props:
		_build_prop(pr)
	if not _ped.is_empty():
		var crowd := Node3D.new()
		crowd.name = "Pedestrians"
		add_child(crowd)
		CrowdKit.populate(crowd, _ped, [] as Array[Vector3], SHIRTS_INNER, _night, hash(zone_id) % 997)
		_tile_crowd(crowd)
	_use_spine()
	_st.generate_normals()
	_tile_scenery(_st.commit())
	_gst.generate_normals()
	var gm := MeshInstance3D.new()
	gm.name = "SceneryGlow"
	gm.mesh = _gst.commit()
	_gmat = ShaderMaterial.new()
	_gmat.shader = RetroMaterials.shader()
	_gmat.set_shader_parameter("use_vertex_color", true)
	_gmat.set_shader_parameter("roughness", 0.6)
	_gmat.set_shader_parameter("emission_strength", 0.0)
	gm.material_override = _gmat
	add_child(gm)
	kit.finish(self)
	palms.finish(self)
	var sky := RioSkyline.new()
	sky.district = self
	add_child(sky)


# ---------------------------------------------------------------- graph

## A zone is a wide block of city, not a thin corridor: one merged mesh is never culled and is
## drawn whole into every shadow split. Cut it into TILE-metre cells by triangle centre.
const TILE := 110.0

func _tile_scenery(m: ArrayMesh) -> void:
	var arr := m.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] else PackedInt32Array()
	var n := idx.size() if idx.size() else vs.size()
	var cells := {}
	for t in range(0, n, 3):
		var i0 := idx[t] if idx.size() else t
		var i1 := idx[t + 1] if idx.size() else t + 1
		var i2 := idx[t + 2] if idx.size() else t + 2
		var c := (vs[i0] + vs[i1] + vs[i2]) / 3.0
		var key := Vector2i(floori(c.x / TILE), floori(c.z / TILE))
		if not cells.has(key):
			cells[key] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
		var b: Array = cells[key]
		for i in [i0, i1, i2]:
			b[0].append(vs[i])
			b[1].append(ns[i])
			b[2].append(cs[i] if cs.size() else Color.WHITE)
	var mat := RetroMaterials.vertex_colour()
	for key in cells:
		var b: Array = cells[key]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = b[0]
		a[Mesh.ARRAY_NORMAL] = b[1]
		a[Mesh.ARRAY_COLOR] = b[2]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var mi := MeshInstance3D.new()
		mi.name = "Scenery_%d_%d" % [key.x, key.y]
		mi.mesh = am
		mi.material_override = mat
		add_child(mi)


func _index() -> void:
	var nodes := zdef.nodes
	for i in nodes.size():
		astar.add_point(i, nodes[i])
		node_edges[i] = []
	for e in zdef.edges.size():
		var ed: Dictionary = zdef.edges[e]
		var a: int = ed.a
		var b: int = ed.b
		var c := Curve3D.new()
		c.bake_interval = 2.0
		c.add_point(nodes[a])
		c.add_point(nodes[b])
		edge_curves.append(c)
		edge_len.append(c.get_baked_length())
		node_edges[a].append(e)
		node_edges[b].append(e)
		var one_way: bool = ed.get("one_way", ed.get("profile", "street") == "alley")
		astar.connect_points(a, b, not one_way)
		pair_edge[Vector2i(a, b)] = e
		pair_edge[Vector2i(b, a)] = e
	trim.resize(nodes.size())
	for n in nodes.size():
		var es: Array = node_edges[n]
		var t := 0.0
		var turn := es.size() >= 3
		if es.size() == 2:
			turn = _out_dir(n, es[0]).dot(_out_dir(n, es[1])) > -0.95
		if turn:
			for e in es:
				var p := ZoneDef.profile(zdef.edges[e].get("profile", "street"))
				t = maxf(t, p.half + p.walk)
		trim[n] = t


## Unit direction from node n out along edge e (flat).
func _out_dir(n: int, e: int) -> Vector3:
	var ed: Dictionary = zdef.edges[e]
	var other: int = ed.b if ed.a == n else ed.a
	var d := zdef.nodes[other] - zdef.nodes[n]
	d.y = 0.0
	return d.normalized()


func _other(e: int, n: int) -> int:
	var ed: Dictionary = zdef.edges[e]
	return ed.b if ed.a == n else ed.a


## Closest point on any street (aisles count): [edge, t 0..1, point, distance].
func nearest_edge(p: Vector3, skip_aisles := false) -> Array:
	var best := [-1, 0.0, p, INF]
	for e in zdef.edges.size():
		var ed: Dictionary = zdef.edges[e]
		if skip_aisles and ed.get("profile", "") in ["aisle", "gate"]:
			continue
		if blocked.has(e):
			continue
		var a := zdef.nodes[ed.a]
		var b := zdef.nodes[ed.b]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.01), 0.0, 1.0)
		var q := a + ab * t
		var d := Vector2(p.x - q.x, p.z - q.z).length()
		if d < best[3]:
			best = [e, t, q, d]
	return best


## A drivable frame at a marker: snapped onto its street, in the right lane, facing marker_dir
## (or along the street, a to b).
func marker_frame(name: String, lane := NAN, height := 0.9) -> Transform3D:
	var p := zdef.marker(name)
	if p == Vector3.INF:
		push_warning("Zone %s: no marker %s" % [zone_id, name])
		p = zdef.nodes[0]
	return frame_near(p, zdef.marker_dir.get(name, Vector3.ZERO), lane, height)


func frame_near(p: Vector3, face := Vector3.ZERO, lane := NAN, height := 0.9) -> Transform3D:
	var ne := nearest_edge(p)
	var ed: Dictionary = zdef.edges[ne[0]]
	var f: Vector3 = zdef.nodes[ed.b] - zdef.nodes[ed.a]
	f.y = 0.0
	f = f.normalized()
	if face != Vector3.ZERO and f.dot(face) < 0.0:
		f = -f
	var prof := ZoneDef.profile(ed.get("profile", "street"))
	var l: float = prof.lane if is_nan(lane) else clampf(lane, -prof.half + 1.3, prof.half - 1.3)
	var right := f.cross(Vector3.UP).normalized()
	var at: Vector3 = ne[2] + right * l + Vector3.UP * height
	return Transform3D(Basis.looking_at(f, Vector3.UP), at)


func random_node(rng: RandomNumberGenerator, far_from := Vector3.INF, min_d := 0.0, among := PackedInt32Array()) -> int:
	for k in 12:
		var n := rng.randi() % zdef.nodes.size() if among.is_empty() else among[rng.randi() % among.size()]
		if (node_edges[n] as Array).size() < 2:
			continue          # not a dead end or barricade
		if far_from == Vector3.INF or zdef.nodes[n].distance_to(far_from) >= min_d:
			return n
	return rng.randi() % zdef.nodes.size() if among.is_empty() else among[rng.randi() % among.size()]


## Node ids inside a rect (x, z): the yard's own junctions, for cars that keep to the yard.
func nodes_in(r: Rect2) -> PackedInt32Array:
	var out := PackedInt32Array()
	for n in zdef.nodes.size():
		if r.has_point(Vector2(zdef.nodes[n].x, zdef.nodes[n].z)):
			out.append(n)
	return out


## The way from `from` (heading `fwd`) to `to` through the streets, as a ZoneRoute (a child of
## the zone). Chooses which end of the current street to leave by, avoiding U-turns.
func route(from: Vector3, fwd: Vector3, to: Vector3) -> ZoneRoute:
	var rp := _route_points(from, fwd, to)
	var cp: Array[Vector3] = rp[0]
	var ce: Array[int] = rp[1]
	var r := ZoneRoute.new()
	r.name = "Route"
	r.zone = self
	r.dest = to
	r.traffic_info = traffic_info
	add_child(r)
	var c := _rounded_curve(cp)
	var span_s := PackedFloat32Array()
	var span_h := PackedFloat32Array()
	for i in cp.size() - 1:
		span_s.append(maxf(0.0, c.get_closest_offset(cp[i]) - (CORNER_R if i > 0 else 0.0)))
		var e: int = ce[mini(i, ce.size() - 1)]
		span_h.append(ZoneDef.profile(zdef.edges[e].get("profile", "street")).half)
	r.setup(c, span_s, span_h)
	return r


## The corner points of the way from `from` (heading `fwd`) to `to` through the street graph,
## without building a route node: the HUD's guide line and arrow (Ch1 polish phase 3).
func path_points(from: Vector3, fwd: Vector3, to: Vector3) -> Array[Vector3]:
	return _route_points(from, fwd, to)[0]


func _route_points(from: Vector3, fwd: Vector3, to: Vector3) -> Array:
	var se := nearest_edge(from)
	var de := nearest_edge(to)
	var pts: Array[Vector3] = []
	var eds: Array[int] = []           ## edge of each span (pts[i] -> pts[i+1])
	var s_ed: Dictionary = zdef.edges[se[0]]
	var d_ed: Dictionary = zdef.edges[de[0]]
	var start_p: Vector3 = se[2]
	var end_p: Vector3 = de[2]
	fwd.y = 0.0
	if se[0] == de[0] and fwd.dot(end_p - start_p) > -2.0:
		pts = [start_p, end_p]
		eds = [se[0]]
	else:
		var best_cost := INF
		var best := PackedInt64Array()
		for sn in [s_ed.a, s_ed.b]:
			var lead: Vector3 = zdef.nodes[sn] - start_p
			var c0 := lead.length() + (80.0 if lead.dot(fwd) < 0.0 and lead.length() > 3.0 else 0.0)
			if s_ed.get("one_way", s_ed.get("profile", "") == "alley") and sn == s_ed.a and lead.length() > 3.0:
				c0 += 400.0
			for en in [d_ed.a, d_ed.b]:
				var path := astar.get_id_path(sn, en)
				if path.is_empty():
					continue
				var c := c0 + zdef.nodes[en].distance_to(end_p)
				for i in path.size() - 1:
					c += zdef.nodes[path[i]].distance_to(zdef.nodes[path[i + 1]])
				if c < best_cost:
					best_cost = c
					best = path
		pts = [start_p]
		eds = [se[0]]
		for i in best.size():
			pts.append(zdef.nodes[best[i]])
			if i < best.size() - 1:
				eds.append(pair_edge.get(Vector2i(best[i], best[i + 1]), se[0]))
		eds.append(de[0])
		pts.append(end_p)
	# A destination off the streets (inside a yard): the last leg goes straight to it.
	if de[3] > 8.0:
		pts.append(to)
		eds.append(de[0])
	# Drop points closer than 1.5 m (route starting on a node).
	var cp: Array[Vector3] = []
	var ce: Array[int] = []
	for i in pts.size():
		if cp.is_empty() or Vector2(pts[i].x - cp[-1].x, pts[i].z - cp[-1].z).length() > 1.5:
			cp.append(pts[i])
			if i < eds.size():
				ce.append(eds[i])
		elif i < eds.size() and ce.size() > 0:
			ce[-1] = eds[i]
	if cp.size() < 2:
		cp.append(cp[0] + (fwd if fwd.length() > 0.1 else Vector3.FORWARD) * 6.0)
	return [cp, ce]


## A curve through the points with a rounded corner (radius up to CORNER_R) at each turn.
func _rounded_curve(pts: Array[Vector3]) -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 1.5
	c.add_point(pts[0])
	for i in range(1, pts.size() - 1):
		var p := pts[i]
		var din := (p - pts[i - 1]).normalized()
		var dout := (pts[i + 1] - p).normalized()
		if din.angle_to(dout) < 0.12:
			c.add_point(p)
			continue
		var rr := minf(CORNER_R, minf(0.45 * p.distance_to(pts[i - 1]), 0.45 * p.distance_to(pts[i + 1])))
		var k := rr * 0.55
		c.add_point(p - din * rr, Vector3.ZERO, din * k)
		c.add_point(p + dout * rr, -dout * k, Vector3.ZERO)
	c.add_point(pts[pts.size() - 1])
	return c


## The spine: a loop through def.spine (or the first street), used by everything that still
## thinks in corridor terms (traffic windows, HUD fallbacks, the skyline).
func _use_spine() -> void:
	var pts: Array[Vector3] = []
	for n in zdef.spine:
		pts.append(zdef.nodes[n])
	if pts.size() < 2:
		var ed: Dictionary = zdef.edges[0]
		pts = [zdef.nodes[ed.a], zdef.nodes[ed.b]]
	_spine_curve = _rounded_curve(pts)
	curve = _spine_curve
	length = curve.get_baked_length()
	route_length = length


func goal_s() -> float:
	return length


## For the map: every street as a segment pair (x, z).
func map_segments() -> PackedVector2Array:
	var out := PackedVector2Array()
	for ed in zdef.edges:
		var a := zdef.nodes[ed.a]
		var b := zdef.nodes[ed.b]
		out.append(Vector2(a.x, a.z))
		out.append(Vector2(b.x, b.z))
	return out


func polyline_2d(_step := 20.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var r := zdef.bounds()
	out.append(r.position)
	out.append(r.end)
	return out


# ---------------------------------------------------------------- build

func _zone_ground() -> void:
	var sb := StaticBody3D.new()
	sb.name = "Ground"
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var b := zdef.bounds().grow(400.0)
	bs.size = Vector3(b.size.x, 1, b.size.y)
	cs.shape = bs
	sb.position = Vector3(b.get_center().x, -0.5, b.get_center().y)
	sb.add_child(cs)
	sb.set_meta("surface_name", "asphalt")
	sb.set_meta("surface_grip", TrackKit.SURFACES.get("asphalt", 1.0))
	add_child(sb)
	var g := zdef.bounds().grow(2500.0)
	var gz := minf(g.end.y, quay_z)
	_quad(Vector3(g.position.x, 0, gz), Vector3(g.end.x, 0, gz), Vector3(g.end.x, 0, g.position.y),
		Vector3(g.position.x, 0, g.position.y), Color(0.36, 0.34, 0.30))
	if quay_z < INF:
		# Guanabara Bay past the quay, a metre and a bit below the apron.
		kit.quad("sea", Vector3(g.position.x, -1.2, g.end.y), Vector3(g.end.x, -1.2, g.end.y), Vector3(g.end.x, -1.2, quay_z), Vector3(g.position.x, -1.2, quay_z))


## Point the District builders at one edge.
func _on_edge(e: int) -> void:
	curve = edge_curves[e]
	length = edge_len[e]
	route_length = length


func _side_dress(ed: Dictionary, side: float) -> String:
	var k := "dress_l" if side < 0.0 else "dress_r"
	var p: String = ed.get("profile", "street")
	if p in ["aisle", "gate"]:
		return "open"
	return ed.get(k, ed.get("dress", "mixed"))


func _in_gap(s0: float, s1: float) -> float:
	for g in _gaps:
		if s1 > g[0] and s0 < g[1]:
			return g[1]
	return -1.0


func _build_edge(e: int) -> void:
	_on_edge(e)
	var ed: Dictionary = zdef.edges[e]
	_gaps = ed.get("gaps", [])
	var pname: String = ed.get("profile", "street")
	var prof := ZoneDef.profile(pname)
	var half: float = prof.half
	var walk: float = prof.walk
	var s0: float = trim[ed.a]
	var s1: float = length - trim[ed.b]
	if s1 - s0 < 1.0:
		return
	var white := Color(0.9, 0.9, 0.85)
	if pname == "aisle":
		# Painted lane edges on the yard's concrete.
		for l in [-half, half - 0.15]:
			_strip(l, l + 0.15, 0.035, Color(0.92, 0.78, 0.18), s0, s1, 3.0)
		return
	_tstrip(prof.surface, -half, half, 0.02, s0, s1)
	match int(prof.lanes):
		4:
			for l in [-3.5, 3.5]:
				_strip(l - 0.08, l + 0.08, 0.035, white, s0, s1, 4.0)
			_strip(-0.12, 0.12, 0.035, Color(0.95, 0.78, 0.15), s0, s1)
		2:
			_strip(-0.08, 0.08, 0.035, white, s0, s1, 3.0)
	for side in [-1.0, 1.0]:
		var dress := _side_dress(ed, side)
		if dress == "open":
			continue
		if walk > 0.0:
			var l0: float = side * half
			var l1: float = side * (half + walk)
			_tstrip("paving", minf(l0, l1), maxf(l0, l1), 0.03, s0, s1)
			_zkerb(side * (half + 0.11), s0, s1)
		_wall_run(side * (half + walk + WALL_PAD), s0, s1, dress == "wall")
		if dress != "wall":
			_row(side, s0, s1, half, walk, dress)
			if walk >= 2.5:
				_zfurniture(side, s0 + 12.0, s1 - 12.0, half, dress)
			_zpeople(side, s0 + 6.0, s1 - 6.0, half, walk, dress)
	if pname == "street" and ed.get("dress", "") == "colonial":
		_washing_lines(s0 + 10.0, s1 - 10.0, half + walk)
	# Street lamps, alternating sides.
	var s := s0 + 14.0
	var k := 0
	while s < s1 - 6.0:
		var sd := -1.0 if k % 2 == 0 else 1.0
		if _side_dress(ed, sd) != "open" and _in_gap(s - 2.0, s + 2.0) < 0.0:
			_lamp(s, sd * (half + walk * 0.5))
		s += 32.0
		k += 1


func _zkerb(lat: float, s0: float, s1: float) -> void:
	var s := s0
	while s < s1:
		var e := minf(s + STEP, s1)
		var a := point_at(s, lat)
		var c := point_at(e, lat)
		var f := c - a
		if f.length() > 0.05:
			var xf := Transform3D(Basis.looking_at(f.normalized(), Vector3.UP), (a + c) * 0.5 + Vector3.UP * 0.07)
			_obox(xf, Vector3(0.22, 0.14, f.length() + 0.02), Color(0.70, 0.68, 0.64))
		s = e


## Collision along a building line (and a visible wall where the side is a plain wall).
func _wall_run(lat: float, s0: float, s1: float, visible: bool) -> void:
	var s := s0
	while s < s1 - 0.1:
		var e := minf(s + 24.0, s1)
		var a := point_at(s, lat)
		var b := point_at(e, lat)
		var f := b - a
		var xf := Transform3D(Basis.looking_at(f.normalized(), Vector3.UP), (a + b) * 0.5 + Vector3.UP * 1.25)
		_static_box(xf, Vector3(0.8, 2.5, f.length() + 0.4))
		if visible:
			_obox(xf, Vector3(0.6, 2.5, f.length() + 0.4), Color(0.62, 0.60, 0.56))
			_obox(xf.translated(Vector3.UP * 1.3), Vector3(0.7, 0.1, f.length() + 0.4), Color(0.48, 0.46, 0.43))
		s = e


## Buildings along one side of a street, from corner to corner (each row starts 0.25 m behind
## the cross street's building line, so the corner blocks overlap without fighting).
func _row(side: float, s0: float, s1: float, half: float, walk: float, dress: String) -> void:
	var setback := (half + walk) - (ROAD_HALF + WALK) + 0.3
	var s := s0 + 0.25
	var end := s1 - 0.25
	while s < end - 4.0:
		var kind := dress
		if dress == "mixed":
			kind = ["colonial", "colonial", "modern", "warehouse"][_rng.randi() % 4]
		var w := minf(_rng.randf_range(9.0, 15.0), end - s)
		if end - s - w < 6.0:
			w = end - s
		var skip := _in_gap(s, s + w)
		if skip >= 0.0:
			s = skip + 0.2
			continue
		match kind:
			"warehouse":
				var col: Color = PORT_RUST[_rng.randi() % PORT_RUST.size()]
				_building(s + w * 0.5, side, setback, w, 18.0, _rng.randf_range(8.0, 11.0), col, 6.0)
			"modern":
				var col: Color = FACADES_INNER[_rng.randi() % FACADES_INNER.size()]
				_building(s + w * 0.5, side, setback, w, 14.0, _rng.randf_range(12.0, 24.0), col, 3.0)
			_:
				var col: Color = FACADES_INNER[_rng.randi() % FACADES_INNER.size()]
				_building(s + w * 0.5, side, setback, w, 14.0, _rng.randf_range(8.0, 12.0), col, 4.0)
		s += w + 0.2


## A junction: the tarmac square (a plus over the paving), corner walls between neighbouring
## streets, and a barricade on a dead end.
func _build_node(n: int) -> void:
	var es: Array = node_edges[n]
	if es.is_empty():
		return
	var c := zdef.nodes[n]
	var t: float = trim[n]
	if t > 0.0:
		var d0 := _out_dir(n, es[0])
		var r0 := d0.cross(Vector3.UP)
		var hmax := 0.0
		var surf := "concrete"
		for e in es:
			var p := ZoneDef.profile(zdef.edges[e].get("profile", "street"))
			hmax = maxf(hmax, p.half)
			if p.surface != "concrete":
				surf = "asphalt"
		_kquad("paving", c, d0, r0, t, t, 0.025)
		_kquad(surf, c, d0, r0, t, hmax, 0.03)
		_kquad(surf, c, d0, r0, hmax, t, 0.03)
	# Corner walls: between each street and its angular neighbour.
	var order := es.duplicate()
	order.sort_custom(func(a, b): return atan2(_out_dir(n, a).z, _out_dir(n, a).x) < atan2(_out_dir(n, b).z, _out_dir(n, b).x))
	if order.size() == 1:
		_barricade(n, order[0])
		return
	for i in order.size():
		var e1: int = order[i]
		var e2: int = order[(i + 1) % order.size()]
		if order.size() == 2 and i == 1 and t <= 0.0:
			break
		# The wall closes the empty sector from e1 round to e2: aim both ends at its bisector
		# (two opposite streets of a T made "towards the other street" ambiguous: a wall drawn
		# diagonally through the junction).
		var d1 := _out_dir(n, e1)
		var d2 := _out_dir(n, e2)
		var a1 := atan2(d1.z, d1.x)
		var gap := fposmod(atan2(d2.z, d2.x) - a1, TAU)
		if gap < 0.01:
			continue
		var toward := Vector3(cos(a1 + gap * 0.5), 0.0, sin(a1 + gap * 0.5))
		var p1 := _wall_end(n, e1, toward)
		var p2 := _wall_end(n, e2, toward)
		if p1 == Vector3.INF or p2 == Vector3.INF:
			continue
		var f := p2 - p1
		if f.length() < 0.6:
			continue
		var xf := Transform3D(Basis.looking_at(f.normalized(), Vector3.UP), (p1 + p2) * 0.5 + Vector3.UP * 1.25)
		_static_box(xf, Vector3(0.8, 2.5, f.length() + 0.6))


## Where edge e's wall on the side facing `toward` meets the junction (INF: that side is open).
func _wall_end(n: int, e: int, toward: Vector3) -> Vector3:
	var ed: Dictionary = zdef.edges[e]
	var d := _out_dir(n, e)
	var r := d.cross(Vector3.UP)
	var sd := 1.0 if r.dot(toward) >= 0.0 else -1.0
	# Edge sides are named along a -> b; leaving from b flips them.
	var edge_side := sd if ed.a == n else -sd
	if _side_dress(ed, edge_side) == "open":
		return Vector3.INF
	var prof := ZoneDef.profile(ed.get("profile", "street"))
	return zdef.nodes[n] + d * trim[n] + r * sd * (prof.half + prof.walk + WALL_PAD)


func _kquad(key: String, c: Vector3, f: Vector3, r: Vector3, along: float, across: float, y: float) -> void:
	var u := Vector3.UP * y
	kit.quad(key, c - f * along - r * across + u, c + f * along - r * across + u, c + f * along + r * across + u, c - f * along + r * across + u)


## Dead end: the street is closed by the police, sawhorses across it and a car-proof wall.
func _barricade(n: int, e: int) -> void:
	var d := _out_dir(n, e)
	var prof := ZoneDef.profile(zdef.edges[e].get("profile", "street"))
	var w: float = (prof.half + prof.walk) * 2.0 + 1.6
	var c := zdef.nodes[n] - d * 1.5
	var xf := Transform3D(Basis.looking_at(d, Vector3.UP), c + Vector3.UP * 0.8)
	_static_box(xf, Vector3(w, 1.6, 1.0))
	_obox(xf.translated(Vector3.DOWN * 0.3), Vector3(w, 0.9, 0.6), Color(0.62, 0.60, 0.56))
	var count := int(w / 2.2)
	for k in count:
		var x := -w * 0.5 + 1.1 + k * 2.2
		_obox(xf.translated_local(Vector3(x, 0.45, -0.5)), Vector3(1.9, 0.28, 0.1), Color(0.85, 0.1, 0.08) if k % 2 == 0 else Color(0.92, 0.92, 0.88))


func _build_yard(y: Dictionary) -> void:
	var r: Rect2 = y.rect
	var a := Vector3(r.position.x, 0.025, r.position.y)
	kit.quad("asphalt", a, Vector3(r.end.x, 0.025, r.position.y), Vector3(r.end.x, 0.025, r.end.y), Vector3(r.position.x, 0.025, r.end.y))
	# Boundary wall with gaps where the gates come in.
	var gates: Array = y.get("gates", [])
	var corners := [Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y)]
	for i in 4:
		if i == 2 and y.get("quay", false):
			# The quay: a low parapet stops the cars (built with the dressing), not a wall.
			_static_box(Transform3D(Basis(), Vector3(r.get_center().x, 0.6, r.end.y - 0.3)), Vector3(r.size.x, 1.2, 0.6))
			continue
		var p0: Vector2 = corners[i]
		var p1: Vector2 = corners[(i + 1) % 4]
		var cuts: Array = []
		for g: Vector2 in gates:
			var ab := p1 - p0
			var tt := clampf((g - p0).dot(ab) / ab.length_squared(), 0.0, 1.0)
			if (p0 + ab * tt).distance_to(g) < 3.0:
				cuts.append(tt * ab.length())
		cuts.sort()
		var segs := []
		var from := 0.0
		var len := (p1 - p0).length()
		for cu in cuts:
			segs.append([from, cu - 8.0])
			from = cu + 8.0
		segs.append([from, len])
		var dir := (p1 - p0).normalized()
		for sg in segs:
			if sg[1] - sg[0] < 0.5:
				continue
			var m: Vector2 = p0 + dir * ((sg[0] + sg[1]) * 0.5)
			var xf := Transform3D(Basis.looking_at(Vector3(dir.x, 0, dir.y), Vector3.UP), Vector3(m.x, 1.4, m.y))
			var sz := Vector3(0.5, 2.8, sg[1] - sg[0])
			_static_box(xf, sz)
			_obox(xf, sz, Color(0.58, 0.57, 0.54))
			_obox(xf.translated(Vector3.UP * 1.45), Vector3(0.6, 0.12, sz.z), Color(0.44, 0.43, 0.41))
	# Container stacks: rows of 12 m boxes, 1 to 3 high, gaps you can drive into.
	var cols := [Color(0.62, 0.22, 0.14), Color(0.20, 0.36, 0.52), Color(0.70, 0.55, 0.18), Color(0.30, 0.44, 0.30), Color(0.55, 0.55, 0.52), Color(0.48, 0.30, 0.20)]
	for st: Rect2 in y.get("stacks", []):
		var z := st.position.y + 1.4
		var row := 0
		while z < st.end.y - 1.3:
			var x := st.position.x + 6.2
			while x < st.end.x - 6.0:
				if _rng.randf() < 0.86:
					var h := 1 + _rng.randi() % 3
					var base := Vector3(x, 0, z)
					var xf := Transform3D(Basis(Vector3.UP, PI * 0.5), base + Vector3.UP * (1.3 * h))
					_static_box(xf, Vector3(2.5, 2.6 * h, 12.2), "concrete")
					for k in h:
						var col: Color = cols[_rng.randi() % cols.size()]
						var bx := Transform3D(Basis(Vector3.UP, PI * 0.5), base + Vector3.UP * (1.3 + 2.6 * k))
						_obox(bx, Vector3(2.44, 2.56, 12.1), col)
						for rib in 9:
							_obox(bx.translated_local(Vector3(0, 0, -5.4 + rib * 1.35)), Vector3(2.5, 2.3, 0.12), col.darkened(0.18))
				x += 13.0
			row += 1
			z += 2.8 if row % 2 == 1 else 8.5        # pairs of rows with a lane between pairs
	_yard_dressing(y)


func _build_filler(f: Rect2) -> void:
	var h := _rng.randf_range(6.0, 9.0)
	var c := Vector3(f.get_center().x, h * 0.5, f.get_center().y)
	_obox(Transform3D(Basis(), c), Vector3(f.size.x, h, f.size.y), Color(0.46, 0.43, 0.40))


## Bancas, orelhões and street trees on a pavement (fewer trees by the sheds).
func _zfurniture(side: float, s0: float, s1: float, half: float, dress: String) -> void:
	var s := s0 + _deco.randf_range(4.0, 20.0)
	var lat := side * (half + 1.1)
	while s < s1:
		if _in_gap(s - 3.0, s + 3.0) >= 0.0:
			s += 8.0
			continue
		var p := point_at(s, lat)
		var b := Basis.looking_at(forward_at(s), Vector3.UP)
		var pick := _deco.randi() % (3 if dress == "warehouse" else 4)
		match pick:
			0:
				_banca(p, b, side)
			1:
				_orelhao(p, b, -side * right_at(s))
			_:
				_tree(p, _deco.randf_range(5.0, 6.5), _deco)
		s += _deco.randf_range(30.0, 70.0)


## The crowd comes back as one MultiMesh per variant spanning the whole zone, which never culls.
## Re-split each into TILE cells (sharing the mesh) with a visibility range, like the scenery.
func _tile_crowd(crowd: Node3D) -> void:
	for c in crowd.get_children():
		if not c is MultiMeshInstance3D:
			continue
		var mm := (c as MultiMeshInstance3D).multimesh
		var cells := {}
		for i in mm.instance_count:
			var xf := mm.get_instance_transform(i)
			var key := Vector2i(floori(xf.origin.x / TILE), floori(xf.origin.z / TILE))
			if not cells.has(key):
				cells[key] = []
			(cells[key] as Array).append(xf)
		for key in cells:
			var xfs: Array = cells[key]
			var t := MultiMesh.new()
			t.transform_format = MultiMesh.TRANSFORM_3D
			t.mesh = mm.mesh
			t.instance_count = xfs.size()
			for i in xfs.size():
				t.set_instance_transform(i, xfs[i])
			var mi := MultiMeshInstance3D.new()
			mi.name = "%s_%d_%d" % [c.name, key.x, key.y]
			mi.multimesh = t
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 170.0
			mi.visibility_range_end_margin = 20.0
			crowd.add_child(mi)
		crowd.remove_child(c)
		c.queue_free()


func _zpeople(side: float, s0: float, s1: float, half: float, walk: float, dress: String) -> void:
	var gap := 60.0 if dress == "warehouse" else 30.0
	var s := s0 + _deco.randf_range(0.0, gap)
	while s < s1:
		var n := _deco.randi_range(1, 3)
		var lat := side * (half + walk * _deco.randf_range(0.5, 0.85))
		for k in n:
			_ped.append(point_at(s + k * _deco.randf_range(0.6, 0.9), lat))
		s += gap * _deco.randf_range(0.6, 1.4)


## Saúde: clothes lines strung across the street between the upper windows.
func _washing_lines(s0: float, s1: float, span: float) -> void:
	var cloth := [Color(0.92, 0.90, 0.84), Color(0.62, 0.70, 0.80), Color(0.70, 0.22, 0.20), Color(0.86, 0.74, 0.36),
		Color(0.40, 0.48, 0.36), Color(0.88, 0.62, 0.62)]
	var s := s0 + _deco.randf_range(0.0, 30.0)
	while s < s1:
		if _deco.randf() < 0.5:
			var y := _deco.randf_range(5.2, 6.6)
			var a := point_at(s, -span) + Vector3.UP * y
			var c := point_at(s + _deco.randf_range(-3.0, 3.0), span) + Vector3.UP * y
			var f := c - a
			var xf := Transform3D(Basis.looking_at(f.normalized(), Vector3.UP), (a + c) * 0.5)
			_obox(xf, Vector3(0.03, 0.03, f.length()), Color(0.25, 0.24, 0.22))
			var k := -f.length() * 0.5 + _deco.randf_range(2.0, 4.0)
			while k < f.length() * 0.5 - 2.0:
				var w := _deco.randf_range(0.5, 1.1)
				var h := _deco.randf_range(0.5, 1.0)
				_obox(xf.translated_local(Vector3(0, -h * 0.5 - 0.02, k)), Vector3(0.02, h, w), cloth[_deco.randi() % cloth.size()])
				k += w + _deco.randf_range(0.3, 1.6)
		s += _deco.randf_range(18.0, 40.0)


## The yard's furniture: a guard hut and a raised boom at each gate, light masts, and on a quay
## side a parapet with bollards, crane rails, portal cranes and a freighter alongside.
func _yard_dressing(y: Dictionary) -> void:
	var r: Rect2 = y.rect
	for g: Vector2 in y.get("gates", []):
		var hut := Vector3(g.x + 11.0, 0, g.y + 6.0)
		var hx := Transform3D(Basis(), hut + Vector3.UP * 1.3)
		_static_box(hx, Vector3(2.8, 2.6, 2.8))
		_obox(hx, Vector3(2.8, 2.6, 2.8), Color(0.80, 0.78, 0.70))
		_obox(hx.translated(Vector3.UP * 1.4), Vector3(3.4, 0.2, 3.4), Color(0.30, 0.34, 0.38))
		_obox(hx.translated(Vector3(-1.42, 0.3, 0)), Vector3(0.05, 1.0, 1.8), Color(0.20, 0.26, 0.30))   # window
		var post := Vector3(g.x + 8.4, 0, g.y + 1.0)
		_obox(Transform3D(Basis(), post + Vector3.UP * 0.6), Vector3(0.5, 1.2, 0.5), Color(0.25, 0.25, 0.25))
		var boom := Transform3D(Basis(Vector3.BACK, deg_to_rad(80.0)), post + Vector3(-0.4, 4.6, 0))
		for k in 7:
			_obox(boom.translated_local(Vector3(-3.0 + k * 1.0, 0, 0)), Vector3(1.0, 0.16, 0.16), Color(0.85, 0.1, 0.08) if k % 2 == 0 else Color(0.95, 0.95, 0.92))
	for m: Vector2 in y.get("masts", []):
		var base := Vector3(m.x, 0, m.y)
		_static_box(Transform3D(Basis(), base + Vector3.UP * 0.5), Vector3(1.2, 1.0, 1.2))
		_obox(Transform3D(Basis(), base + Vector3.UP * 0.5), Vector3(1.4, 1.0, 1.4), Color(0.55, 0.54, 0.50))
		_obox(Transform3D(Basis(), base + Vector3.UP * 11.0), Vector3(0.5, 22.0, 0.5), Color(0.42, 0.44, 0.45))
		_obox(Transform3D(Basis(), base + Vector3.UP * 22.2), Vector3(3.6, 1.4, 0.6), Color(0.25, 0.25, 0.26))
		for k in 4:
			_box_glow(Transform3D(Basis(), base + Vector3(-1.35 + k * 0.9, 22.0, 0.33)), Vector3(0.7, 0.9, 0.06), Color(1.0, 0.92, 0.70))
	if not y.get("quay", false):
		return
	var zq := r.end.y
	# Parapet with yellow and black bands, bollards behind it, the quay face down to the water.
	var x := r.position.x
	while x < r.end.x:
		var e := minf(x + 24.0, r.end.x)
		var xf := Transform3D(Basis(), Vector3((x + e) * 0.5, 0.45, zq - 0.3))
		_obox(xf, Vector3(e - x, 0.9, 0.6), Color(0.66, 0.64, 0.60))
		var k := x
		while k < e - 1.0:
			_obox(Transform3D(Basis(), Vector3(k + 1.0, 0.45, zq - 0.62)), Vector3(2.0, 0.9, 0.04), Color(0.92, 0.72, 0.10) if int(k / 2.0) % 2 == 0 else Color(0.12, 0.12, 0.12))
			k += 2.0
		_obox(Transform3D(Basis(), Vector3((x + e) * 0.5, -0.7, zq + 0.1)), Vector3(e - x, 1.6, 0.6), Color(0.40, 0.38, 0.34))
		x = e
	for k in range(int(r.position.x) + 8, int(r.end.x), 16):
		var mp := Vector3(k, 0, zq - 1.6)
		_obox(Transform3D(Basis(), mp + Vector3.UP * 0.3), Vector3(0.5, 0.6, 0.5), Color(0.14, 0.14, 0.15))      # mooring bollard
		_obox(Transform3D(Basis(), mp + Vector3.UP * 0.65), Vector3(0.75, 0.14, 0.75), Color(0.14, 0.14, 0.15))
	# Crane rails along the apron.
	for rz in [zq - 12.0, zq - 2.6]:
		for d in [-0.75, 0.75]:
			_obox(Transform3D(Basis(), Vector3(r.get_center().x, 0.05, rz + d)), Vector3(r.size.x, 0.08, 0.12), Color(0.48, 0.47, 0.46))
	for cx: float in y.get("cranes", []):
		_crane(cx, zq)
	var ship: Vector2 = y.get("ship", Vector2.ZERO)
	if ship != Vector2.ZERO:
		_freighter(ship.x, zq + 15.0, ship.y)


func _box_glow(xf: Transform3D, size: Vector3, col: Color) -> void:
	var save := _st
	_st = _gst
	_obox(xf, size, col)
	_st = save


## A level-luffing portal crane on the quay rails: four legs over the apron (you can hit them),
## the portal, the turning house, an A-frame and a boom over the ship with a hook hanging.
func _crane(cx: float, zq: float) -> void:
	var yellow := Color(0.86, 0.64, 0.14)
	var dark := Color(0.22, 0.22, 0.22)
	var z0 := zq - 12.0
	var z1 := zq - 2.6
	for lx in [cx - 5.0, cx + 5.0]:
		for lz in [z0, z1]:
			var leg := Transform3D(Basis(), Vector3(lx, 5.0, lz))
			_static_box(leg, Vector3(1.0, 10.0, 1.0))
			_obox(leg, Vector3(0.9, 10.0, 0.9), yellow)
			_obox(Transform3D(Basis(), Vector3(lx, 0.6, lz)), Vector3(1.6, 1.2, 2.4), dark)       # bogie
		_obox(Transform3D(Basis(), Vector3(lx, 9.0, (z0 + z1) * 0.5)), Vector3(0.8, 0.8, z1 - z0 + 0.8), yellow)
	for lz in [z0, z1]:
		_obox(Transform3D(Basis(), Vector3(cx, 9.0, lz)), Vector3(10.8, 0.8, 0.8), yellow)
	var mid := Vector3(cx, 0, (z0 + z1) * 0.5)
	_obox(Transform3D(Basis(), mid + Vector3.UP * 10.0), Vector3(8.0, 1.2, 8.0), yellow.darkened(0.1))
	var house := Transform3D(Basis(Vector3.UP, deg_to_rad(_deco.randf_range(-25.0, 25.0))), mid + Vector3.UP * 13.0)
	_obox(house, Vector3(5.0, 4.6, 7.0), yellow)
	_obox(house.translated_local(Vector3(0, 0.6, 3.52)), Vector3(3.6, 1.4, 0.05), Color(0.20, 0.26, 0.30))   # cab glass
	_obox(house.translated_local(Vector3(0, 2.5, -2.0)), Vector3(5.2, 0.3, 3.4), dark)
	for sx in [-1.8, 1.8]:
		_obox(house.translated_local(Vector3(sx, 5.5, -1.6)).rotated_local(Vector3.RIGHT, deg_to_rad(-12.0)), Vector3(0.5, 7.0, 0.5), yellow)
	# The boom: from the house out over the water, climbing at about 30 degrees.
	var a := house * Vector3(0, 1.5, 2.6)
	var tip := house * Vector3(0, 19.0, 30.0)
	var f := tip - a
	var bx := Transform3D(Basis.looking_at(f.normalized(), Vector3.UP), (a + tip) * 0.5)
	for ox in [-0.7, 0.7]:
		_obox(bx.translated_local(Vector3(ox, 0, 0)), Vector3(0.35, 0.6, f.length()), yellow)
	var n := int(f.length() / 2.4)
	for k in n:
		_obox(bx.translated_local(Vector3(0, 0, -f.length() * 0.5 + (k + 0.5) * f.length() / n)), Vector3(1.6, 0.2, 0.2), yellow.darkened(0.15))
	var hook := tip + Vector3.DOWN * 12.0
	_obox(Transform3D(Basis(), (tip + hook) * 0.5), Vector3(0.06, 12.0, 0.06), dark)
	_obox(Transform3D(Basis(), hook), Vector3(0.6, 0.8, 0.4), dark)


## A 1970s general-cargo ship alongside: black hull with a red boot top, hatches and derricks
## forward, a white bridge house and funnel aft. Generic shapes, no real line or name.
func _freighter(cx: float, cz: float, L: float) -> void:
	var hull := Color(0.12, 0.13, 0.15)
	var red := Color(0.55, 0.16, 0.12)
	var white := Color(0.92, 0.91, 0.86)
	var B := 18.0
	var b := Basis(Vector3.UP, PI * 0.5)            # length along x
	var c := Vector3(cx, 0, cz)
	_obox(Transform3D(b, c + Vector3.UP * -0.8), Vector3(B - 0.4, 1.2, L - 6.0), red)
	_obox(Transform3D(b, c + Vector3.UP * 3.8), Vector3(B, 8.0, L - 6.0), hull)
	for e in [-1.0, 1.0]:      # tapered ends
		_obox(Transform3D(b, c + Vector3(e * (L * 0.5 - 4.0), 4.2, 0)), Vector3(B * 0.7, 7.6, 6.0), hull)
		_obox(Transform3D(b, c + Vector3(e * (L * 0.5 - 0.5), 4.6, 0)), Vector3(B * 0.35, 6.8, 3.0), hull)
	_obox(Transform3D(b, c + Vector3.UP * 7.9), Vector3(B - 0.2, 0.2, L - 6.0), Color(0.55, 0.42, 0.30))   # deck
	_obox(Transform3D(b, c + Vector3(L * 0.5 - 8.0, 9.0, 0)), Vector3(B, 2.2, 12.0), hull)                 # forecastle
	for k in 3:        # hatches and the derrick posts between them
		var hx := cx + L * 0.5 - 22.0 - k * 22.0
		_obox(Transform3D(b, Vector3(hx, 8.8, cz)), Vector3(10.0, 1.6, 14.0), Color(0.30, 0.34, 0.30))
		var px := hx - 11.0
		for sz in [-3.5, 3.5]:
			_obox(Transform3D(Basis(), Vector3(px, 14.0, cz + sz)), Vector3(0.6, 12.0, 0.6), Color(0.80, 0.70, 0.30))
			var top := Vector3(px, 18.0, cz + sz)
			var end := Vector3(px + 12.0, 10.5, cz + sz * 1.6)
			var f := end - top
			_obox(Transform3D(Basis.looking_at(f.normalized(), Vector3.UP), (top + end) * 0.5), Vector3(0.3, 0.3, f.length()), Color(0.80, 0.70, 0.30))
	var ax := cx - L * 0.5 + 16.0
	for t in 3:          # the bridge house, three tiers
		var w := 14.0 - t * 2.0
		_obox(Transform3D(b, Vector3(ax, 10.0 + t * 2.8, cz)), Vector3(B - 2.0 - t * 1.5, 2.8, w), white)
		_obox(Transform3D(b, Vector3(ax + w * 0.5 + 0.02, 10.4 + t * 2.8, cz)), Vector3(B - 3.0 - t * 1.5, 0.9, 0.05), Color(0.18, 0.22, 0.26))
	_obox(Transform3D(b, Vector3(ax - 4.0, 20.0, cz)), Vector3(3.6, 5.0, 4.6), Color(0.62, 0.20, 0.14))      # funnel
	_obox(Transform3D(b, Vector3(ax - 4.0, 22.7, cz)), Vector3(3.7, 0.6, 4.7), Color(0.10, 0.10, 0.10))
	_obox(Transform3D(Basis(), Vector3(cx + L * 0.5 - 14.0, 18.0, cz)), Vector3(0.4, 18.0, 0.4), Color(0.80, 0.70, 0.30))   # foremast
	# Mooring lines to the bollards.
	for mx in [cx - L * 0.45, cx - L * 0.2, cx + L * 0.2, cx + L * 0.45]:
		var a := Vector3(mx, 7.8, cz - B * 0.5)
		var q := Vector3(mx + 6.0, 0.7, quay_z - 1.6)
		var f := q - a
		_obox(Transform3D(Basis.looking_at(f.normalized(), Vector3.UP), (a + q) * 0.5), Vector3(0.08, 0.08, f.length()), Color(0.50, 0.45, 0.35))


## The node nearest to p.
func nearest_node(p: Vector3) -> int:
	var best := 0
	var bd := INF
	for n in zdef.nodes.size():
		var d := Vector2(p.x - zdef.nodes[n].x, p.z - zdef.nodes[n].z).length()
		if d < bd:
			bd = d
			best = n
	return best


## Close a street for good: routes stop using it, and every AI re-plans (rev).
func block_edge(e: int) -> void:
	if e < 0 or blocked.has(e):
		return
	blocked[e] = true
	var ed: Dictionary = zdef.edges[e]
	if astar.are_points_connected(ed.a, ed.b, false):
		astar.disconnect_points(ed.a, ed.b, true)
	rev += 1


## The yard's scripted change: a crane lets go of a stack over the aisle between the nodes
## nearest `a` and `b`. Three containers fall end-on across the aisle, land in dust and a bang,
## and the aisle is shut from then on. Returns the edge it closed (-1: none).
func drop_stack(a: Vector3, b: Vector3, hang := 0.0, on_land := Callable()) -> int:
	var na := nearest_node(a)
	var nb := nearest_node(b)
	var e: int = pair_edge.get(Vector2i(na, nb), -1)
	if e < 0:
		return -1
	var pa := zdef.nodes[na]
	var pb := zdef.nodes[nb]
	var mid := (pa + pb) * 0.5
	var along := (pb - pa).normalized()
	var basis := Basis.looking_at(along.cross(Vector3.UP), Vector3.UP)     # the boxes lie across the aisle
	var fall := Node3D.new()
	fall.name = "DroppedStack"
	add_child(fall)
	fall.global_transform = Transform3D(basis.rotated(Vector3.UP, deg_to_rad(8.0)), mid + Vector3.UP * 24.0)
	var cols := [Color(0.62, 0.22, 0.14), Color(0.20, 0.36, 0.52), Color(0.70, 0.55, 0.18)]
	var save := _st
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spots := [Vector3(-1.25, 1.3, 0), Vector3(0, 3.9, 0.4), Vector3(1.25, 1.3, -0.3)]
	for k in 3:
		var bx := Transform3D(Basis(Vector3.UP, deg_to_rad([-6.0, 3.0, 10.0][k])), spots[k])
		_obox(bx, Vector3(2.44, 2.56, 12.1), cols[k])
		for rib in 9:
			_obox(bx.translated_local(Vector3(0, 0, -5.4 + rib * 1.35)), Vector3(2.5, 2.3, 0.12), (cols[k] as Color).darkened(0.18))
	_st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = _st.commit()
	mi.material_override = RetroMaterials.vertex_colour()
	fall.add_child(mi)
	_st = save
	var tw := create_tween()
	var shadow: MeshInstance3D = null
	var sw: Tween = null
	if hang > 0.0:
		# The warning (ch1 review v2: the crane is the yard's peak): the stack hangs and sways over
		# the aisle with its shadow on the ground, long enough to get out from under or lure
		# someone in, then drops.
		fall.global_position = mid + Vector3.UP * 18.0
		shadow = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(7.8, 13.0)
		shadow.mesh = pm
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.albedo_color = Color(0.0, 0.0, 0.0, 0.0)
		shadow.material_override = sm
		add_child(shadow)
		shadow.global_transform = Transform3D(basis, mid + Vector3.UP * 0.06)
		sw = fall.create_tween().set_loops(int(ceil(hang / 1.2)))
		sw.tween_property(fall, "rotation:z", deg_to_rad(4.0), 0.6).set_trans(Tween.TRANS_SINE)
		sw.tween_property(fall, "rotation:z", deg_to_rad(-4.0), 0.6).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(sm, "albedo_color:a", 0.55, hang)
		tw.parallel().tween_property(fall, "global_position", mid + Vector3.UP * 22.0, hang * 0.7).set_trans(Tween.TRANS_SINE)
		tw.tween_interval(hang * 0.3)
		Sfx.at("crash_heavy_2", mid + Vector3.UP * 20.0, 1.0, 0.4)
	tw.tween_property(fall, "global_position", mid, 1.1 if hang <= 0.0 else 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		if shadow:
			shadow.queue_free()
		if sw:
			sw.kill()
		fall.rotation = Vector3.ZERO
		fall.global_transform = Transform3D(basis.rotated(Vector3.UP, deg_to_rad(8.0)), mid)
		var xf := Transform3D(basis, mid + Vector3.UP * 2.6)
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(7.8, 5.2, 13.0)
		cs.shape = bs
		sb.add_child(cs)
		sb.set_meta("surface_name", "concrete")
		add_child(sb)
		sb.global_transform = xf
		Sfx.at("crash_heavy", mid, 4.0, 0.05)
		Sfx.at("crash_heavy_2", mid + Vector3.UP * 3.0, 2.0, 0.08)
		Effects.crash_debris(self, mid + Vector3.UP * 1.0, 80.0)
		Feel.add_trauma(0.5)
		block_edge(e)
		if on_land.is_valid():
			on_land.call(mid, basis, Vector3(7.8, 5.2, 13.0)))
	return e


## The city round the zone: a row of plain buildings filling a rect, cut along its long side,
## window bands floor by floor and a parapet. Seen down the street ends and over the rooftops.
func _ring_block(r: Rect2) -> void:
	var along_x := r.size.x >= r.size.y
	var total := r.size.x if along_x else r.size.y
	var depth := r.size.y if along_x else r.size.x
	var near_yard := r.end.y > 12.0
	var k := 0.0
	while k < total - 4.0:
		var w := minf(_rng.randf_range(12.0, 22.0), total - k)
		var h := _rng.randf_range(9.0, 19.0) if not near_yard else _rng.randf_range(8.0, 12.0)
		var col: Color = (PORT_RUST if near_yard else FACADES_INNER)[_rng.randi() % (PORT_RUST if near_yard else FACADES_INNER).size()]
		var c := Vector3(r.position.x + k + w * 0.5, 0, r.get_center().y) if along_x else Vector3(r.get_center().x, 0, r.position.y + k + w * 0.5)
		var size := Vector3(w - 0.4, h, depth) if along_x else Vector3(depth, h, w - 0.4)
		_obox(Transform3D(Basis(), c + Vector3.UP * (h * 0.5)), size, col)
		var y := 3.0
		while y < h - 1.2:
			_obox(Transform3D(Basis(), c + Vector3.UP * (y + 0.9)), size + Vector3(0.12, -size.y + 1.0, 0.12), col.darkened(0.45))
			y += 3.2
		_obox(Transform3D(Basis(), c + Vector3.UP * (h + 0.4)), size + Vector3(0.3, -size.y + 0.8, 0.3), col.darkened(0.15))
		k += w


func _build_prop(pr: Dictionary) -> void:
	match String(pr.get("kind", "")):
		"arcos":
			var e := int(pr.edge)
			_on_edge(e)
			var sa: float = float(pr.get("t", 0.5)) * length
			_arcos_da_lapa(sa)
			# District collides only the piers next to its road; in a zone every lower pier can be
			# met, and a pier standing on another street's centre line gets an island like this one.
			var o := point_at(sa)
			var across := right_at(sa)
			var b := Basis(across, Vector3.UP, forward_at(sa))
			for k in range(-11, 12):
				if absi(k) <= 1:
					continue
				var pp := o + across * (k * 8.0)
				_static_box(Transform3D(b, pp + Vector3.UP * 4.2), Vector3(1.9, 8.4, 3.2), "concrete")
				var ne := nearest_edge(pp)
				if ne[0] >= 0 and ne[0] != e and ne[3] < 1.5:
					_on_edge(ne[0])
					var s2 := float(ne[1]) * length
					_median(s2 - 9.0, s2 + 9.0)
					_on_edge(e)
		"garagem":
			_garagem(pr.at, pr.face)


## O comprador's garage: a plain shed with its roller door up, a bare bulb, and inside the
## crates stencilled DELEGACIA DO PORTO, police seizures on their way to being sold.
func _garagem(at: Vector3, face: Vector3) -> void:
	face.y = 0.0
	face = face.normalized()
	var b := Basis.looking_at(-face, Vector3.UP)       # -z of the basis points into the shed
	var W := 14.0
	var D := 16.0
	var H := 7.5
	var c := at - face * (D * 0.5)
	var wall := Color(0.58, 0.55, 0.50)
	var dark := Color(0.10, 0.10, 0.11)
	var xf := Transform3D(b, c + Vector3.UP * (H * 0.5))
	# Walls and roof (open front at the door), a dark interior.
	_obox(xf.translated_local(Vector3(-W * 0.5, 0, 0)), Vector3(0.4, H, D), wall)
	_obox(xf.translated_local(Vector3(W * 0.5, 0, 0)), Vector3(0.4, H, D), wall)
	_obox(xf.translated_local(Vector3(0, 0, -D * 0.5)), Vector3(W, H, 0.4), wall.darkened(0.1))
	_obox(xf.translated_local(Vector3(0, H * 0.5, 0)), Vector3(W + 0.6, 0.4, D + 0.6), Color(0.35, 0.33, 0.30))
	for x in [-1.0, 1.0]:      # the front wall either side of the door
		_obox(xf.translated_local(Vector3(x * (W * 0.5 - 2.0), 0, D * 0.5)), Vector3(4.0, H, 0.4), wall)
	_obox(xf.translated_local(Vector3(0, H * 0.5 - 1.0, D * 0.5)), Vector3(6.2, 2.0, 0.4), wall)
	_obox(xf.translated_local(Vector3(0, H * 0.5 - 1.6, D * 0.5 + 0.3)), Vector3(6.0, 0.8, 0.5), Color(0.40, 0.40, 0.42))   # rolled-up door
	_obox(xf.translated_local(Vector3(0, -H * 0.5 + 0.03, 0)), Vector3(W, 0.06, D), Color(0.30, 0.29, 0.27))
	_obox(xf.translated_local(Vector3(0, 0, -D * 0.5 + 0.3)), Vector3(W - 1.0, H - 0.5, 0.05), dark)
	for k in 3:
		_static_box(xf.translated_local(Vector3([-W * 0.5, W * 0.5, 0.0][k], 0, [0.0, 0.0, -D * 0.5][k])), Vector3(0.4 if k < 2 else W, H, D if k < 2 else 0.4))
	# The crates, two stacks, stencilled.
	var wood := Color(0.55, 0.40, 0.24)
	var root := Node3D.new()
	root.name = "Garagem"
	add_child(root)
	root.global_transform = Transform3D(b, c + Vector3.UP * 0.6)
	reveal_node = root
	for i in 6:
		var cx := -2.6 + (i % 3) * 1.3
		var cy := 0.0 + (i / 3) * 1.0
		var cz := 4.8 - (i % 2) * 0.3      # at the door mouth, where the headlights find them
		_obox(Transform3D(b, root.global_position + b * Vector3(cx, cy, cz)), Vector3(1.2, 0.95, 1.0), wood.darkened(0.08 * (i % 2)))
		var lab := Label3D.new()
		lab.text = "DELEGACIA\nDO PORTO"
		lab.font_size = 28
		lab.pixel_size = 0.008
		lab.modulate = Color(0.10, 0.10, 0.10)
		lab.outline_size = 0
		lab.shaded = true
		lab.position = Vector3(cx, cy, cz + 0.51)
		root.add_child(lab)
	for i in 4:
		_obox(Transform3D(b, root.global_position + b * Vector3(2.6, (i % 2) * 1.0, 3.6 - (i / 2) * 1.4)), Vector3(1.6, 0.95, 1.2), wood)
	_box_glow(Transform3D(b, c + b * Vector3(0, H - 1.4, 3.0)), Vector3(0.25, 0.3, 0.25), Color(1.0, 0.85, 0.55))
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.82, 0.55)
	l.light_energy = 2.6
	l.omni_range = 12.0
	l.position = c + b * Vector3(0, H - 1.8, 3.0)
	add_child(l)
