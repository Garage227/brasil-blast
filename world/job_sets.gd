extends RefCounted
## Dressed objective sites for zone jobs (launch review 2026-12-17, "A primeira entrega, staged";
## approved 2026-12-18). A job lists its sets in MissionDef.objectives:
##   {"kind": "sets", "sets": [{"set": "armazem", "marker": "w1", "style": "quay", "sign": "DEPÓSITO 7"}, ...]}
## RunController hands them to the Zone before it builds; the Zone cuts a gap in that side's
## building row (and its lamps, kiosks and passers-by) and calls build() here.
##
## Each set is a place, a person and a light (Mission Builder Manual, coleta archetype; Env Art
## Bible: one practical light per set): an open door with a lit inside, crates on pallets, a
## hand-painted sign, a caged work lamp, people at the door, a loading bay painted on the road
## at the kerb, and a thin smoke plume over the roof for the long view. No glow cubes, no beams.
##
## Styles: quay (galpão on the quay avenue: loading dock, corrugated front), sobrado (an old
## two-storey shop front on the hill, secos e molhados), yard (crates under a portal crane on
## the apron, no building), doca (Ademar's covered loading dock, the delivery).
## No class_name: preload("res://world/job_sets.gd").

const _ITEMS := preload("res://art/item_props.gd")
const _GPU := preload("res://art/people/people_gpu.gd")
const _CAST := preload("res://art/people/people_cast.gd")
const WIDTH := {"quay": 17.0, "sobrado": 12.0, "yard": 0.0, "doca": 20.0}
const DEPTH := {"quay": 13.0, "sobrado": 11.0, "yard": 0.0, "doca": 13.0}
const BAY_LEN := 7.0
const CLIPS := {"idle": [8.0, true], "wave": [2.4, true], "talk": [7.2, true], "point_at": [3.0, true], "cheer": [5.0, true]}
const SIGN_FONT := "res://art/fonts/AbrilFatface-Regular.ttf"


## Where a set goes: the street it fronts and how far along, and which side.
## {edge, s, side, frame (Transform3D at the building line, +z toward the road), bay (world)}.
static func plan(z: Zone, st: Dictionary) -> Dictionary:
	var p := z.zdef.marker(String(st.get("marker", "")))
	if p == Vector3.INF:
		return {}
	var ne := z.nearest_edge(p, String(st.get("style", "")) != "yard")
	var e: int = ne[0]
	z._on_edge(e)
	var s: float = float(ne[1]) * z.length
	var ed: Dictionary = z.zdef.edges[e]
	var prof := ZoneDef.profile(ed.get("profile", "street"))
	var side := float(st.get("side", 0.0))
	if side == 0.0:
		side = -1.0 if z.lateral_of(p, s) < 0.0 else 1.0
	var half: float = prof.half
	var walk: float = prof.walk
	var line := z.point_at(s, side * (half + walk + Zone.WALL_PAD))
	var out := -side * z.right_at(s)
	out.y = 0.0
	out = out.normalized()
	var along := Vector3.UP.cross(out)
	var frame := Transform3D(Basis(along, Vector3.UP, out), Vector3(line.x, 0.0, line.z))
	var bay := z.point_at(s, side * (half - 1.7))
	return {"edge": e, "s": s, "side": side, "half": half, "walk": walk, "frame": frame, "bay": Vector3(bay.x, 0.0, bay.z),
		"width": float(WIDTH.get(String(st.get("style", "quay")), 16.0)), "style": String(st.get("style", "quay"))}


## Builds the set into the zone. Returns the live bits ZoneJob drives:
## {bay, dock (world point the crates come from), crew: [MultiMeshInstance3D], meshes: [ArrayMesh], boss}
static func build(z: Zone, st: Dictionary, pl: Dictionary) -> Dictionary:
	var f: Transform3D = pl.frame
	var style: String = String(pl.style)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(st.get("marker", ""))) + 3
	var live := {"bay": pl.bay, "dock": f * Vector3(0, 1.3, -1.0), "crew": [], "meshes": [], "style": style}
	var root := Node3D.new()
	root.name = "Set_" + String(st.get("marker", ""))
	z.add_child(root)
	root.global_transform = f
	match style:
		"quay", "doca":
			_galpao(z, root, f, st, pl, live, rng)
		"sobrado":
			_sobrado(z, root, f, st, pl, live, rng)
		"yard":
			_yard_point(z, root, f, st, pl, live, rng)
	_bay_paint(z, pl, st)
	return live


# ---------------------------------------------------------------- buildings

## The quay galpão and Ademar's dock: a wide shed with its roller door up, a loading dock along
## the front, a lit inside stacked with crates, the sign over the door, a work lamp, the crew.
static func _galpao(z: Zone, root: Node3D, f: Transform3D, st: Dictionary, pl: Dictionary, live: Dictionary, rng: RandomNumberGenerator) -> void:
	var doca: bool = pl.style == "doca"
	var W: float = pl.width
	var D: float = DEPTH[pl.style]
	var H := 9.0 if not doca else 8.0
	var DW := 6.0                          # door
	var DH := 4.8
	var wall: Color = Color(0.62, 0.36, 0.24) if not doca else Color(0.36, 0.44, 0.50)
	wall = Color(st.get("colour", wall))
	var dark := Color(0.09, 0.085, 0.08)
	var at := func(x: float, y: float, zz: float) -> Transform3D: return f * Transform3D(Basis(), Vector3(x, y, zz))
	# Shell: back and side walls, front wall either side of the door, lintel, gabled roof.
	z._obox(at.call(0, H * 0.5, -D), Vector3(W, H, 0.4), wall.darkened(0.1))
	for sx in [-1.0, 1.0]:
		z._obox(at.call(sx * W * 0.5, H * 0.5, -D * 0.5), Vector3(0.4, H, D), wall)
		var pw := (W - DW) * 0.5
		z._obox(at.call(sx * (DW * 0.5 + pw * 0.5), H * 0.5, 0.0), Vector3(pw, H, 0.4), wall)
		z._static_box(at.call(sx * (DW * 0.5 + pw * 0.5), H * 0.5, -D * 0.5), Vector3(pw, H, D))
		# Corrugated ribs on the front pieces.
		var k := 0.4
		while k < pw - 0.2:
			z._obox(at.call(sx * (DW * 0.5 + k), H * 0.5, 0.24), Vector3(0.12, H - 0.3, 0.08), wall.darkened(0.2))
			k += 0.6
	z._obox(at.call(0, DH + (H - DH) * 0.5, 0.0), Vector3(DW, H - DH, 0.4), wall)
	for sx in [-1.0, 1.0]:      # gable roof, two slabs
		var b := Basis(Vector3.BACK, sx * -0.22)
		z._obox(f * Transform3D(b, Vector3(sx * W * 0.25, H + 0.9, -D * 0.5)), Vector3(W * 0.5 + 0.8, 0.25, D + 0.8), Color(0.42, 0.40, 0.37))
	z._obox(at.call(0, DH + 0.35, 0.35), Vector3(DW + 0.3, 0.7, 0.5), Color(0.32, 0.33, 0.34))      # the rolled-up door
	# Inside: a dark floor and back, crates on pallets, a lamp of its own. The door's collider
	# sits a metre inside: you can nose into the mouth of the shed, not drive through it.
	z._obox(at.call(0, 0.03, -D * 0.5), Vector3(W - 0.8, 0.06, D - 0.4), Color(0.26, 0.25, 0.23))
	z._obox(at.call(0, H * 0.45, -D + 0.25), Vector3(W - 1.0, H * 0.9, 0.05), dark)
	z._static_box(at.call(0, DH * 0.5, -2.2), Vector3(DW, DH, 0.4))
	# Dark liner: inner side walls and a ceiling over the bay, so the inside reads as one shadowed room.
	for sx in [-1.0, 1.0]:
		z._obox(at.call(sx * (DW * 0.5 + 0.6), DH * 0.5 + 0.3, -D * 0.5), Vector3(0.1, DH + 0.6, D - 0.8), dark.lightened(0.04))
	z._obox(at.call(0, DH + 0.55, -D * 0.5), Vector3(DW + 1.3, 0.1, D - 0.8), dark)
	for i in 5:
		var cs := _ITEMS.crate_stack(rng.randi_range(3, 6), rng.randi())
		cs.position = Vector3(-DW * 0.5 + 0.9 + (i % 3) * 1.9, (1.2 if doca else 0.0), -3.6 - (i / 3) * 2.6)
		cs.rotation.y = rng.randf_range(-0.2, 0.2)
		root.add_child(cs)
	var inner := _ITEMS.work_lamp(0.8, 2.2, 10.0)
	inner.position = Vector3(0, H - 1.0, -D * 0.45)
	root.add_child(inner)
	# Loading dock: a concrete platform along the front, yellow-black edge, rubber bumpers.
	var dock_d := 2.2 if doca else 1.6
	var dock_w := W - 1.0 if doca else DW + 3.0
	var dock_h := 1.15
	z._obox(at.call(0, dock_h * 0.5, dock_d * 0.5), Vector3(dock_w, dock_h, dock_d), Color(0.60, 0.58, 0.54))
	z._static_box(at.call(0, dock_h * 0.5, dock_d * 0.5), Vector3(dock_w, dock_h, dock_d))
	var k2 := -dock_w * 0.5
	while k2 < dock_w * 0.5 - 0.1:
		z._obox(at.call(k2 + 0.3, dock_h - 0.08, dock_d + 0.01), Vector3(0.6, 0.16, 0.03), Color(0.92, 0.72, 0.10) if int((k2 + 100.0) / 0.6) % 2 == 0 else Color(0.1, 0.1, 0.1))
		k2 += 0.6
	for bx in [-DW * 0.5 + 0.5, DW * 0.5 - 0.5]:
		z._obox(at.call(bx, 0.6, dock_d + 0.12), Vector3(0.4, 0.5, 0.25), Color(0.08, 0.08, 0.08))
	live.dock = f * Vector3(0.6, dock_h + 0.5, dock_d - 0.4)
	for i in (3 if not doca else 2):
		var c := _ITEMS.crate_stack(2 + i, rng.randi())
		c.position = Vector3(-dock_w * 0.5 + 1.0 + i * 1.4, dock_h, dock_d * 0.45)
		root.add_child(c)
	if doca:
		# Ademar's: a canopy over the dock on two steel posts, a second lamp, the gate in the fence.
		z._obox(at.call(0, DH + 0.9, dock_d + 1.4), Vector3(W - 0.6, 0.18, 3.4), Color(0.30, 0.34, 0.36))
		z._obox(at.call(0, DH + 1.4, dock_d + 3.05), Vector3(minf(W - 2.0, 11.0) + 0.4, 1.3, 0.12), Color(0.22, 0.24, 0.26))   # fascia the sign hangs on
		for sx in [-1.0, 1.0]:
			z._obox(at.call(sx * (W * 0.5 - 1.2), (DH + 0.9) * 0.5, dock_d + 2.8), Vector3(0.18, DH + 0.9, 0.18), Color(0.25, 0.27, 0.28))
		var l2 := _ITEMS.work_lamp(0.5, 2.0, 9.0)
		l2.position = Vector3(W * 0.3, DH + 0.8, dock_d + 1.4)
		root.add_child(l2)
	# The sign: a painted board over the door, hand-lettered.
	_sign(root, Vector3(0, DH + 1.6, 0.32) if not doca else Vector3(0, DH + 1.55, 2.2 + 3.15), String(st.get("sign", "DEPÓSITO 7")), Color(st.get("sign_col", Color(0.86, 0.82, 0.70))),
		Color(st.get("ink", Color(0.55, 0.12, 0.10))), minf(W - 2.0, 11.0))
	# The work lamp over the door: this set's practical light.
	var lamp := _ITEMS.work_lamp(1.0, 3.0, 13.0)
	lamp.position = Vector3(-DW * 0.5 - 0.6, DH + 0.9, 0.9)
	root.add_child(lamp)
	# Smoke from the roof vent: the long-range mark over the roof line.
	var vent := _ITEMS.smoke_plume(Color(0.78, 0.77, 0.74), 18.0, 1.4)
	vent.position = Vector3(W * 0.3, H + 1.6, -D * 0.6)
	root.add_child(vent)
	z._obox(at.call(W * 0.3, H + 1.1, -D * 0.6), Vector3(0.7, 1.4, 0.7), Color(0.30, 0.30, 0.30))
	# The crew on the dock: a stevedore waving you in (red rag), one by the crates; Ademar at his door.
	var crew_at := [Vector3(1.6, dock_h, dock_d * 0.5), Vector3(-2.4, dock_h, dock_d * 0.35)]
	var specs := ["Operário", "Operário"]
	if doca:
		specs = ["ademar", "Operário"]
		crew_at = [Vector3(0.0, dock_h, dock_d * 0.6), Vector3(-3.0, dock_h, dock_d * 0.4)]
	for i in specs.size():
		_person(root, live, specs[i], crew_at[i], "wave" if i == 0 else "idle", i * 1.3, Color(0.75, 0.12, 0.08) if i == 0 and not doca else Color(0, 0, 0, 0))


## The hill shop: a two-storey sobrado, ground floor an open armazém (secos e molhados) with sacks
## and crates at the door, shutters upstairs, the sign painted on the wall.
static func _sobrado(z: Zone, root: Node3D, f: Transform3D, st: Dictionary, pl: Dictionary, live: Dictionary, rng: RandomNumberGenerator) -> void:
	var W: float = pl.width
	var D: float = DEPTH.sobrado
	var H := 8.6
	var wall := Color(st.get("colour", Color(0.80, 0.66, 0.42)))
	var trim := Color(0.92, 0.90, 0.84)
	var at := func(x: float, y: float, zz: float) -> Transform3D: return f * Transform3D(Basis(), Vector3(x, y, zz))
	var DW := 4.6
	var DH := 3.8
	z._obox(at.call(0, H * 0.5, -D), Vector3(W, H, 0.4), wall.darkened(0.1))
	for sx in [-1.0, 1.0]:
		z._obox(at.call(sx * W * 0.5, H * 0.5, -D * 0.5), Vector3(0.4, H, D), wall.darkened(0.05))
		var pw := (W - DW) * 0.5
		z._obox(at.call(sx * (DW * 0.5 + pw * 0.5), H * 0.5, 0.0), Vector3(pw, H, 0.4), wall)
		z._static_box(at.call(sx * (DW * 0.5 + pw * 0.5), H * 0.5, -D * 0.5), Vector3(pw, H, D))
		# Upstairs: a tall window with green shutters each side, a little iron balcony.
		var wx: float = sx * (DW * 0.5 + pw * 0.5)
		z._obox(at.call(wx, 6.75, 0.22), Vector3(1.3, 2.1, 0.06), Color(0.10, 0.10, 0.10))
		for sh in [-1.0, 1.0]:
			z._obox(at.call(wx + sh * 0.95, 6.75, 0.26), Vector3(0.6, 2.1, 0.06), Color(0.20, 0.42, 0.30))
		z._obox(at.call(wx, 5.7, 0.55), Vector3(1.8, 0.1, 0.7), Color(0.18, 0.18, 0.18))
		for bar in 7:     # iron balcony railing: top rail and balusters, not a solid plate
			z._obox(at.call(wx - 0.84 + bar * 0.28, 6.15, 0.88), Vector3(0.03, 0.85, 0.03), Color(0.12, 0.12, 0.12))
		z._obox(at.call(wx, 6.57, 0.88), Vector3(1.8, 0.05, 0.05), Color(0.12, 0.12, 0.12))
	z._obox(at.call(0, DH + (H - DH) * 0.5, 0.0), Vector3(DW, H - DH, 0.4), wall)
	z._obox(at.call(0, H + 0.2, 0.1), Vector3(W + 0.4, 0.4, 0.7), trim)      # cornice
	z._obox(at.call(0, DH + 0.1, 0.25), Vector3(DW + 0.5, 0.25, 0.2), trim)    # door lintel trim
	z._obox(at.call(0, 0.03, -D * 0.5), Vector3(W - 0.8, 0.06, D - 0.4), Color(0.36, 0.30, 0.24))
	z._obox(at.call(0, H * 0.4, -D + 0.25), Vector3(W - 1.0, H * 0.8, 0.05), Color(0.10, 0.09, 0.08))
	z._static_box(at.call(0, DH * 0.5, -1.6), Vector3(DW, DH, 0.4))
	# Sacks and crates inside and at the door.
	for i in 4:
		var cs := _ITEMS.crate_stack(rng.randi_range(2, 5), rng.randi())
		cs.position = Vector3(-1.3 + (i % 2) * 2.6, 0.0, -3.2 - (i / 2) * 2.4)
		root.add_child(cs)
	for i in 2:
		var c := _ITEMS.crate_stack(2 + i, rng.randi())
		c.position = Vector3(-1.2 + i * 2.4, 0.0, 1.0)
		c.rotation.y = rng.randf_range(-0.3, 0.3)
		root.add_child(c)
	live.dock = f * Vector3(0.0, 1.0, 1.6)
	var inner := _ITEMS.work_lamp(0.6, 1.8, 8.0)
	inner.position = Vector3(0, DH - 0.3, -D * 0.4)
	root.add_child(inner)
	_sign(root, Vector3(0, DH + 0.85, 0.24), String(st.get("sign", "SECOS E MOLHADOS")), Color(st.get("sign_col", Color(0.16, 0.28, 0.46))),
		Color(st.get("ink", Color(0.95, 0.90, 0.75))), W - 1.4)
	var lamp := _ITEMS.work_lamp(0.9, 2.6, 11.0)
	lamp.position = Vector3(DW * 0.5 + 0.5, DH + 0.6, 0.7)
	root.add_child(lamp)
	var vent := _ITEMS.smoke_plume(Color(0.80, 0.78, 0.74), 14.0, 1.0)
	vent.position = Vector3(-W * 0.3, H + 1.8, -D * 0.5)
	root.add_child(vent)
	z._obox(at.call(-W * 0.3, H + 1.0, -D * 0.5), Vector3(0.6, 1.6, 0.6), Color(0.55, 0.30, 0.20))   # chimney
	_person(root, live, "Operário", Vector3(1.2, 0.15, 1.6), "wave", 0.0, Color(0.75, 0.12, 0.08))
	_person(root, live, "Garçom", Vector3(-1.9, 0.15, 0.8), "idle", 2.0)


## Under the crane on the quay apron: no building, the crates come off the ship onto pallets.
## A chalk board on a stand, a work lamp on a pole, two stevedores, and the guard at the gate.
static func _yard_point(z: Zone, root: Node3D, f: Transform3D, st: Dictionary, pl: Dictionary, live: Dictionary, rng: RandomNumberGenerator) -> void:
	# The aisle has no pavement: f stands on the aisle's edge. Everything goes out past it (-z).
	for i in 6:
		var cs := _ITEMS.crate_stack(rng.randi_range(4, 6), rng.randi())
		cs.position = Vector3(-5.0 + (i % 3) * 2.6, 0.0, -2.2 - (i / 3) * 2.2)
		cs.rotation.y = rng.randf_range(-0.15, 0.15)
		root.add_child(cs)
	live.dock = f * Vector3(0.0, 1.2, -1.2)
	var pole := Node3D.new()
	pole.position = Vector3(3.2, 0, -1.0)
	root.add_child(pole)
	z._obox(f * Transform3D(Basis(), Vector3(3.2, 2.2, -1.0)), Vector3(0.14, 4.4, 0.14), Color(0.30, 0.30, 0.28))
	z._obox(f * Transform3D(Basis(), Vector3(2.7, 4.35, -1.0)), Vector3(1.1, 0.1, 0.1), Color(0.30, 0.30, 0.28))
	var lamp := _ITEMS.work_lamp(0.7, 3.0, 13.0)
	lamp.position = Vector3(2.2, 4.3, -1.0)
	root.add_child(lamp)
	# Chalk board on an easel: the job written on it.
	z._obox(f * Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(-6.6, 1.1, -0.6)), Vector3(1.2, 0.9, 0.05), Color(0.12, 0.14, 0.12))
	for sx in [-1.0, 1.0]:
		z._obox(f * Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(-6.6 + sx * 0.5, 0.75, -0.62)), Vector3(0.05, 1.5, 0.05), Color(0.45, 0.33, 0.20))
	var chalk := Label3D.new()
	chalk.text = String(st.get("sign", "CAIXA P/ ADEMAR"))
	chalk.font_size = 40
	chalk.pixel_size = 0.0045
	chalk.modulate = Color(0.92, 0.92, 0.88)
	chalk.outline_size = 0
	chalk.shaded = true
	chalk.autowrap_mode = TextServer.AUTOWRAP_WORD
	chalk.width = 220.0
	chalk.position = Vector3(-6.6, 1.15, -0.56)
	chalk.rotation.x = -0.18
	root.add_child(chalk)
	var vent := _ITEMS.smoke_plume(Color(0.50, 0.48, 0.46), 16.0, 1.2)     # a brazier by the crates
	vent.position = Vector3(-8.0, 1.0, -2.0)
	root.add_child(vent)
	z._obox(f * Transform3D(Basis(), Vector3(-8.0, 0.45, -2.0)), Vector3(0.6, 0.9, 0.6), Color(0.22, 0.20, 0.18))
	_person(root, live, "Operário", Vector3(0.5, 0.0, -0.2), "wave", 0.0, Color(0.75, 0.12, 0.08))
	_person(root, live, "Operário", Vector3(-3.2, 0.0, -0.9), "idle", 1.7)
	# The guard at the nearest gate, by his hut.
	for y in z.zdef.yards:
		var best := Vector2.INF
		for g: Vector2 in y.get("gates", []):
			if best == Vector2.INF or g.distance_to(Vector2(f.origin.x, f.origin.z)) < best.distance_to(Vector2(f.origin.x, f.origin.z)):
				best = g
		if best != Vector2.INF:
			var gnode := Node3D.new()
			z.add_child(gnode)
			gnode.global_position = Vector3(best.x + 8.0, 0.0, best.y + 4.0)
			gnode.rotation.y = PI        # facing the avenue (-z)... the figure faces -Z
			_person(gnode, live, "Operário", Vector3.ZERO, "idle", 0.5, Color(0, 0, 0, 0), Color(0.30, 0.34, 0.42))


# ---------------------------------------------------------------- pieces

## Hand-painted board: a coloured plank with lettering, a darker frame.
static func _sign(root: Node3D, at: Vector3, text: String, board: Color, ink: Color, width: float) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 1.0, 0.08)
	mi.mesh = bm
	mi.material_override = _ITEMS.mat(board, 0.9)
	mi.position = at
	root.add_child(mi)
	var fr := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(width + 0.16, 1.16, 0.05)
	fr.mesh = fm
	fr.material_override = _ITEMS.mat(board.darkened(0.45), 0.9)
	fr.position = at + Vector3(0, 0, -0.04)
	root.add_child(fr)
	var lab := Label3D.new()
	lab.text = text
	if ResourceLoader.exists(SIGN_FONT):
		lab.font = load(SIGN_FONT)
	lab.font_size = 96
	lab.pixel_size = minf(0.0075, width / maxf(float(text.length()) * 70.0, 1.0))
	lab.modulate = ink
	lab.outline_size = 0
	lab.shaded = true
	lab.double_sided = false
	lab.position = at + Vector3(0, 0, 0.05)
	root.add_child(lab)


## One person on the set (GPU-skinned figure). `spec` is a cast id or a street type name.
## `rag`: a red rag in the waving hand (alpha 0 = none). `shirt` tints a uniform (alpha 0 = keep).
static func _person(root: Node3D, live: Dictionary, spec_name: String, at: Vector3, clip: String, phase: float, rag := Color(0, 0, 0, 0), shirt := Color(0, 0, 0, 0)) -> void:
	var spec: Dictionary = _CAST.by_id(spec_name)
	if spec.is_empty():
		spec = _CAST.by_name(spec_name)
	if spec.is_empty():
		return
	if shirt.a > 0.0:
		spec = spec.duplicate()
		spec["top_col"] = shirt
	var m := _GPU.mesh(spec, "stand", true, CLIPS)
	var fig := _GPU.single(m, _GPU.clip_data(m, clip, phase))
	fig.name = "Crew_" + spec_name
	fig.position = at
	fig.rotation.y = PI          # figures face -Z; the set faces +Z (the street)
	fig.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(fig)
	fig.set_meta("mesh", m)
	(live.crew as Array).append(fig)
	if rag.a > 0.0:
		var r := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.22, 0.30, 0.02)
		r.mesh = bm
		r.material_override = _ITEMS.mat(rag, 0.95)
		r.position = at + Vector3(-0.42, 1.95, 0.0)
		r.visible = clip == "wave"
		r.name = "Rag"
		root.add_child(r)


## Plays a clip on every figure of a set (e.g. "point_at" while loading, "cheer" when done).
static func crew_clip(live: Dictionary, clip: String) -> void:
	for fig in live.get("crew", []):
		if is_instance_valid(fig):
			var m: ArrayMesh = fig.get_meta("mesh")
			_GPU.set_clip(fig, _GPU.clip_data(m, clip, randf() * 0.5))


## The bay on the road: a yellow box at the kerb lane with CARGA E DESCARGA painted in it.
static func _bay_paint(z: Zone, pl: Dictionary, st: Dictionary) -> void:
	if pl.style == "yard":
		return
	z._on_edge(int(pl.edge))
	var s: float = pl.s
	var side: float = pl.side
	var half: float = pl.half
	var l0 := side * (half - 3.3)
	var l1 := side * (half - 0.15)
	var yel := Color(0.93, 0.76, 0.16)
	z._strip(minf(l0, l1), minf(l0, l1) + 0.15, 0.04, yel, s - BAY_LEN * 0.5, s + BAY_LEN * 0.5)
	z._strip(maxf(l0, l1) - 0.15, maxf(l0, l1), 0.04, yel, s - BAY_LEN * 0.5, s + BAY_LEN * 0.5)
	for e in [-1.0, 1.0]:
		var c := z.point_at(s + e * BAY_LEN * 0.5, (l0 + l1) * 0.5)
		var xf := Transform3D(Basis.looking_at(z.right_at(s), Vector3.UP), c + Vector3.UP * 0.04)
		z._obox(xf, Vector3(0.15, 0.02, absf(l1 - l0)), yel)
	var lab := Label3D.new()
	lab.text = "CARGA E\nDESCARGA"
	lab.font_size = 96
	lab.pixel_size = 0.011
	lab.modulate = yel
	lab.outline_size = 0
	lab.shaded = true
	lab.no_depth_test = false
	z.add_child(lab)
	var p := z.point_at(s, (l0 + l1) * 0.5)
	lab.global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, side * z.right_at(s)), p + Vector3.UP * 0.05)
