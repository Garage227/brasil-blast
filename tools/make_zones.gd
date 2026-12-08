extends SceneTree
## Writes the grey-box mission zones to res://data/zones/ and their Phase A test jobs to
## res://data/missions/. After this first write the .tres files are the source: reshape them in
## tools/zone_preview.tscn (drag the intersections). Re-running this overwrites them.
## Run: godot --headless -s res://tools/make_zones.gd

const PITCH := 90.0


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ZoneDef.DIR))
	_porto_saude()
	_lapa_centro()
	_madureira()
	_copa_grade()
	_test_jobs()
	print("zones written")
	quit()


## Porto: Saúde e Gamboa blocks (5 x 4 junctions, 4 x 3 blocks of warehouses and sobrados) north of
## the quay avenue, the Cais container yard south of it, three streets closed by the police.
func _porto_saude() -> void:
	var z := ZoneDef.new()
	z.id = "porto_saude"
	z.district = "porto"
	z.title = "Saúde e o Cais"
	var nodes := PackedVector3Array()
	var idx := {}
	var xs := [0.0, 90.0, 180.0, 270.0, 360.0]
	var zs := [0.0, -90.0, -180.0, -270.0]
	for j in zs.size():
		for i in xs.size():
			idx[Vector2i(i, j)] = nodes.size()
			nodes.append(Vector3(xs[i], 0, zs[j]))
	var edges: Array[Dictionary] = []
	# East-west: the quay avenue (row 0) has the yard on its south (right) side.
	for j in zs.size():
		for i in xs.size() - 1:
			var e := {"a": idx[Vector2i(i, j)], "b": idx[Vector2i(i + 1, j)], "profile": "avenue" if j == 0 else "street",
				"dress": "warehouse" if j <= 1 else "colonial"}
			if j == 0:
				e.dress_r = "open"
			edges.append(e)
	# North-south: the middle one is an avenue up the hill.
	for i in xs.size():
		for j in zs.size() - 1:
			edges.append({"a": idx[Vector2i(i, j)], "b": idx[Vector2i(i, j + 1)], "profile": "avenue" if i == 2 else "street",
				"dress": "warehouse" if j == 0 else "mixed"})
	# Three streets that run on out of the zone, closed by the police.
	for st in [[Vector2i(0, 2), Vector3(-70, 0, -180)], [Vector2i(2, 3), Vector3(180, 0, -340)], [Vector2i(4, 1), Vector3(430, 0, -90)]]:
		var n := nodes.size()
		nodes.append(st[1])
		edges.append({"a": idx[st[0]], "b": n, "profile": "street", "dress": "colonial"})
		z.exits.append(n)
	# The Cais yard: aisles on a 5 x 3 grid, gates from the avenue at x = 90 and 270.
	var yx := [10.0, 90.0, 180.0, 270.0, 350.0]
	var yz := [40.0, 130.0, 205.0]
	var yidx := {}
	for j in yz.size():
		for i in yx.size():
			yidx[Vector2i(i, j)] = nodes.size()
			nodes.append(Vector3(yx[i], 0, yz[j]))
	for j in yz.size():
		for i in yx.size() - 1:
			edges.append({"a": yidx[Vector2i(i, j)], "b": yidx[Vector2i(i + 1, j)], "profile": "aisle"})
	for i in yx.size():
		for j in yz.size() - 1:
			edges.append({"a": yidx[Vector2i(i, j)], "b": yidx[Vector2i(i, j + 1)], "profile": "aisle"})
	edges.append({"a": idx[Vector2i(1, 0)], "b": yidx[Vector2i(1, 0)], "profile": "gate"})
	edges.append({"a": idx[Vector2i(3, 0)], "b": yidx[Vector2i(3, 0)], "profile": "gate"})
	var stacks: Array[Rect2] = []
	for bx in [[22.0, 78.0], [102.0, 168.0], [192.0, 258.0], [282.0, 338.0]]:
		for bz in [[50.0, 120.0], [140.0, 195.0]]:
			stacks.append(Rect2(bx[0], bz[0], bx[1] - bx[0], bz[1] - bz[0]))
	# The south side is the quay: apron with crane rails, three portal cranes, a freighter alongside.
	z.yards = [{"rect": Rect2(-6, 13, 372, 213), "stacks": stacks, "gates": [Vector2(90, 13), Vector2(270, 13)],
		"quay": true, "cranes": [60.0, 200.0, 310.0], "ship": Vector2(190.0, 150.0),
		"masts": [Vector2(19, 25), Vector2(135, 25), Vector2(225, 25), Vector2(341, 25)]}]
	# Block interiors.
	var fl: Array[Rect2] = []
	for j in zs.size() - 1:
		for i in xs.size() - 1:
			var x0: float = xs[i] + 26.0
			var z1: float = zs[j] - 26.0
			if i == 2 and j == 2:
				continue        # the Pedra do Sal stands in this block (Landmarks "pedra_do_sal")
			fl.append(Rect2(x0, zs[j + 1] + 26.0, PITCH - 52.0, (z1 - zs[j + 1]) - 26.0))
	z.fillers = fl
	# The city round it, with gaps where the three closed streets run out and the quay avenue's
	# west end open on Praça Mauá.
	z.ring = [Rect2(-70, -300, 46, 108), Rect2(-70, -168, 46, 164),             # west, gap at z = -180
		Rect2(-70, -332, 240, 34), Rect2(192, -332, 248, 34),                # north, gap at x = 180
		Rect2(386, -300, 54, 198), Rect2(386, -78, 54, 91),                  # east, gap at z = -90
		Rect2(-60, 15, 50, 205), Rect2(370, 15, 60, 205)]                    # beside the yard
	z.nodes = nodes
	z.edges = edges
	z.spine = PackedInt32Array([idx[Vector2i(0, 0)], idx[Vector2i(4, 0)], idx[Vector2i(4, 3)], idx[Vector2i(0, 3)], idx[Vector2i(0, 0)]])
	z.markers = {
		"start": Vector3(25, 0, 0),
		"p1": Vector3(45, 0, -180), "p2": Vector3(315, 0, -270), "p3": Vector3(225, 0, -90),
		"drop": Vector3(180, 0, 205),
		"t1": Vector3(135, 0, -270), "t2": Vector3(360, 0, -135), "t3": Vector3(230, 0, 130), "t4": Vector3(0, 0, -225),
		"e1": Vector3(150, 0, -270), "e2": Vector3(240, 0, 130),
		"lead": Vector3(120, 0, 0), "hideout": Vector3(315, 0, -270),
		"c1": Vector3(45, 0, -90), "c2": Vector3(315, 0, -180), "c3": Vector3(135, 0, 130), "c4": Vector3(270, 0, -225),
		"x1": Vector3(-60, 0, -180), "x2": Vector3(180, 0, -330), "x3": Vector3(420, 0, -90),
		# Chapter 1. A primeira entrega: from the top of the hill, three sheds, Ademar's door on the quay avenue.
		"s_entrega": Vector3(180, 0, -250), "w1": Vector3(45, 0, -90), "w2": Vector3(360, 0, -45), "w3": Vector3(225, 0, -180),
		"ademar": Vector3(300, 0, 0),
		# O navio da Praça Mauá: in at the west gate; the peruas loading under the cranes.
		"s_cais": Vector3(55, 0, 0), "y_t1": Vector3(140, 0, 205), "y_t2": Vector3(260, 0, 205), "y_e1": Vector3(200, 0, 205),
		"y_drop_a": Vector3(180, 0, 130), "y_drop_b": Vector3(270, 0, 130),
		# Pancadaria no Pátio: the gang waits round the yard.
		"y_start": Vector3(60, 0, 40), "y_b1": Vector3(180, 0, 40), "y_b2": Vector3(350, 0, 130), "y_b3": Vector3(10, 0, 130), "y_b4": Vector3(180, 0, 205),
		# The A Noite tower over Praça Mauá, past the west end of the quay avenue (Landmarks "maua").
		"maua": Vector3(-95, 0, 66),
		# Chapter 1 expansion (Mission Builder Manual, 2026-12-08).
		# O furgão do Ademar: from his door on the quay, round the blocks and up the hill to the hideout.
		"s_furgao": Vector3(345, 0, 0), "furgao": Vector3(315, 0, 0),
		"r1": Vector3(180, 0, 0), "r2": Vector3(180, 0, -90), "r3": Vector3(360, 0, -90), "r4": Vector3(360, 0, -180),
		"r5": Vector3(90, 0, -180), "r6": Vector3(90, 0, -270), "morro": Vector3(40, 0, -270),
		"ph1": Vector3(270, 0, -140), "ph2": Vector3(180, 0, -230), "ph3": Vector3(0, 0, -150), "ph4": Vector3(135, 0, -270),
		# Carro-forte do Major (ch3 O Resgate, slot 4): the armoured van loops the quay and the hill,
		# its escorts behind; the isca hideout up the west street.
		"s_cf": Vector3(25, 0, -90), "cf": Vector3(300, 0, 0), "cf_e1": Vector3(340, 0, 0), "cf_e2": Vector3(360, 0, -30),
		"q1": Vector3(90, 0, 0), "q2": Vector3(90, 0, -180), "q3": Vector3(360, 0, -180), "q4": Vector3(360, 0, 0),
		"isca_toca": Vector3(-55, 0, -180),
		# A Fuga do Galpão Sete (ch3 O Resgate, opener): tail the guard Kombi down the hill to the
		# warehouse gate on the quay, then the fake-baile posts, the yard, and out by the west street.
		"s_g7": Vector3(0, 0, -240), "g7_lead": Vector3(100, 0, -270), "g7_portao": Vector3(270, 0, 0),
		# Cerco no Cais: in by the east gate; the Major's men come through both gates and round the stacks.
		"s_cerco": Vector3(270, 0, 40),
		# Pedra do Sal (landmark): the rock and its steps fill the block between x 180-270, z -180/-270.
		"s_pedra": Vector3(0, 0, -45), "pedra_do_sal": Vector3(225, 0, -225),
	}
	z.marker_dir = {"start": Vector3(1, 0, 0), "lead": Vector3(1, 0, 0), "s_entrega": Vector3(0, 0, 1), "s_cais": Vector3(1, 0, 0),
		"y_start": Vector3(1, 0, 0), "maua": Vector3(1, 0, 0), "s_furgao": Vector3(-1, 0, 0), "furgao": Vector3(-1, 0, 0),
		"s_cerco": Vector3(0, 0, 1), "s_pedra": Vector3(0, 0, -1), "pedra_do_sal": Vector3(0, 0, -1),
		"s_cf": Vector3(1, 0, 0), "cf": Vector3(-1, 0, 0), "cf_e1": Vector3(-1, 0, 0), "s_g7": Vector3(1, 0, 0), "g7_lead": Vector3(1, 0, 0)}
	ResourceSaver.save(z, ZoneDef.DIR + z.id + ".tres")


## Lapa: a tighter grid (80 m) of sobrados and bars, the Arcos da Lapa crossing the middle
## blocks over three streets, a loop round them for the samba Kombi, three streets closed off.
func _lapa_centro() -> void:
	var z := ZoneDef.new()
	z.id = "lapa_centro"
	z.district = "lapa"
	z.title = "Lapa e os Arcos"
	var P := 80.0
	var nodes := PackedVector3Array()
	var idx := {}
	var xs := [0.0, 80.0, 160.0, 240.0, 320.0]
	var zs := [0.0, -80.0, -160.0, -240.0]
	for j in zs.size():
		for i in xs.size():
			idx[Vector2i(i, j)] = nodes.size()
			nodes.append(Vector3(xs[i], 0, zs[j]))
	var edges: Array[Dictionary] = []
	for j in zs.size():
		for i in xs.size() - 1:
			var e := {"a": idx[Vector2i(i, j)], "b": idx[Vector2i(i + 1, j)], "profile": "avenue" if j == 0 else "street",
				"dress": "mixed" if j == 0 else "colonial"}
			if j == 3 and i == 0:
				e.profile = "alley"
				e.one_way = true
			if j == 3 and i == 3:
				e.gaps = [[24.0, 50.0]]           # the garagem stands here (south side)
			edges.append(e)
	var arcos_edge := -1
	for i in xs.size():
		for j in zs.size() - 1:
			var e := {"a": idx[Vector2i(i, j)], "b": idx[Vector2i(i, j + 1)], "profile": "street", "dress": "colonial"}
			if j == 1 and i in [1, 2, 3]:
				e.gaps = [[34.0, 46.0]]           # the Arcos pass over here
				if i == 2:
					arcos_edge = edges.size()
			edges.append(e)
	for st in [[Vector2i(0, 1), Vector3(-60, 0, -80)], [Vector2i(2, 3), Vector3(160, 0, -300)], [Vector2i(4, 2), Vector3(380, 0, -160)]]:
		var n := nodes.size()
		nodes.append(st[1])
		edges.append({"a": idx[st[0]], "b": n, "profile": "street", "dress": "colonial"})
		z.exits.append(n)
	z.props = [{"kind": "arcos", "edge": arcos_edge, "t": 0.5},
		{"kind": "garagem", "at": Vector3(280, 0, -232), "face": Vector3(0, 0, -1)}]
	var fl: Array[Rect2] = []
	for j in zs.size() - 1:
		for i in xs.size() - 1:
			var x0: float = xs[i] + 22.0
			var zt: float = zs[j] - 22.0
			var zb: float = zs[j + 1] + 22.0
			if j == 1 and i in [1, 2]:
				fl.append(Rect2(x0, -116.0, P - 44.0, zt + 116.0))
				fl.append(Rect2(x0, zb, P - 44.0, -124.0 - zb))
			else:
				fl.append(Rect2(x0, zb, P - 44.0, zt - zb))
	z.fillers = fl
	z.ring = [Rect2(-60, -262, 38, 168), Rect2(-60, -66, 38, 64),
		Rect2(-60, -300, 210, 36), Rect2(170, -300, 230, 36),
		Rect2(342, -262, 58, 88), Rect2(342, -146, 58, 144),
		Rect2(-60, 26, 460, 36)]
	z.nodes = nodes
	z.edges = edges
	z.spine = PackedInt32Array([idx[Vector2i(0, 0)], idx[Vector2i(4, 0)], idx[Vector2i(4, 3)], idx[Vector2i(0, 3)], idx[Vector2i(0, 0)]])
	z.markers = {
		"start": Vector3(40, 0, 0),
		# Samba debaixo dos Arcos: the Kombi's loop round the Arcos blocks, the quadra up the hill.
		"s_arcos": Vector3(0, 0, -30), "kombi": Vector3(30, 0, -80),
		"k1": Vector3(320, 0, -80), "k2": Vector3(320, 0, -160), "k3": Vector3(0, 0, -160), "k4": Vector3(0, 0, -80),
		"ensaio": Vector3(200, 0, -240),
		"h1": Vector3(80, 0, -40), "h2": Vector3(240, 0, -200), "h3": Vector3(160, 0, -40), "h4": Vector3(80, 0, -200), "h5": Vector3(240, 0, -40),
		# O comprador: Lavradio to the garagem, then the Major's men round it.
		"s_lavradio": Vector3(15, 0, 0), "buyer": Vector3(95, 0, 0), "garagem": Vector3(280, 0, -240),
		"m1": Vector3(240, 0, -200), "m2": Vector3(320, 0, -205), "m3": Vector3(200, 0, -240),
		"x1": Vector3(-50, 0, -80), "x2": Vector3(160, 0, -290), "x3": Vector3(370, 0, -160),
		"arcos": Vector3(160, 0, -120),
		# Piloto de fuga (Assalto, 2026-12-08): the bank on the avenue, the car swap down the south stub.
		"banco": Vector3(200, 0, 0), "troca": Vector3(160, 0, -268),
		# Teste do piloto gates and the chapter 2 bank job (A Queda, slots 3 and 5).
		"t1": Vector3(120, 0, 0), "t2": Vector3(240, 0, -40), "t3": Vector3(240, 0, -150), "t4": Vector3(240, 0, -215),
		"t5": Vector3(200, 0, -80), "t6": Vector3(80, 0, -80),
		"s_banco_b": Vector3(200, 0, -240), "banco_b": Vector3(80, 0, -240), "troca_b": Vector3(-35, 0, -80),
	}
	z.marker_dir = {"start": Vector3(1, 0, 0), "s_arcos": Vector3(0, 0, -1), "kombi": Vector3(1, 0, 0),
		"s_lavradio": Vector3(1, 0, 0), "buyer": Vector3(1, 0, 0), "arcos": Vector3(0, 0, -1),
		"banco": Vector3(1, 0, 0), "s_banco_b": Vector3(-1, 0, 0), "banco_b": Vector3(-1, 0, 0)}
	ResourceSaver.save(z, ZoneDef.DIR + z.id + ".tres")


## Grey-box jobs for the Phase A gate (not on the hub phone): one of each new type in the Porto zone.
## A plain grid zone (Mission Builder Manual batch 4-5, 2026-12-08): junctions at xs x zs, row 0 an
## avenue, every other street a street (or an alley where `alleys` lists [i, j, "h"|"v"]), stub
## exits that run out of the zone, fillers in every block, a ring of blocks round the outside.
func _grid(z: ZoneDef, xs: Array, zs: Array, alleys: Array, exits: Array, dress_h: String, dress_v: String) -> Dictionary:
	var nodes := PackedVector3Array()
	var idx := {}
	for j in zs.size():
		for i in xs.size():
			idx[Vector2i(i, j)] = nodes.size()
			nodes.append(Vector3(xs[i], 0, zs[j]))
	var edges: Array[Dictionary] = []
	for j in zs.size():
		for i in xs.size() - 1:
			var e := {"a": idx[Vector2i(i, j)], "b": idx[Vector2i(i + 1, j)], "profile": "avenue" if j == 0 else "street", "dress": dress_h}
			if [i, j, "h"] in alleys:
				e.profile = "alley"
			edges.append(e)
	for i in xs.size():
		for j in zs.size() - 1:
			var e := {"a": idx[Vector2i(i, j)], "b": idx[Vector2i(i, j + 1)], "profile": "street", "dress": dress_v}
			if [i, j, "v"] in alleys:
				e.profile = "alley"
			edges.append(e)
	for st in exits:
		var n := nodes.size()
		nodes.append(st[1])
		edges.append({"a": idx[st[0]], "b": n, "profile": "street", "dress": dress_v})
		z.exits.append(n)
	var fl: Array[Rect2] = []
	for j in zs.size() - 1:
		for i in xs.size() - 1:
			var x0: float = xs[i] + 22.0
			var zt: float = zs[j] - 22.0
			var zb: float = zs[j + 1] + 22.0
			fl.append(Rect2(x0, zb, xs[i + 1] - xs[i] - 44.0, zt - zb))
	z.fillers = fl
	var x_min: float = xs[0]
	var x_max: float = xs[xs.size() - 1]
	var z_top: float = zs[zs.size() - 1]
	var z_bot: float = zs[0]
	z.ring = [Rect2(x_min - 60.0, z_top - 60.0, 38.0, z_bot - z_top + 60.0), Rect2(x_max + 22.0, z_top - 60.0, 38.0, z_bot - z_top + 60.0),
		Rect2(x_min - 60.0, z_top - 60.0, x_max - x_min + 120.0, 38.0), Rect2(x_min - 60.0, z_bot + 26.0, x_max - x_min + 120.0, 36.0)]
	z.nodes = nodes
	z.edges = edges
	z.spine = PackedInt32Array([idx[Vector2i(0, 0)], idx[Vector2i(xs.size() - 1, 0)], idx[Vector2i(xs.size() - 1, zs.size() - 1)], idx[Vector2i(0, zs.size() - 1)], idx[Vector2i(0, 0)]])
	return idx


## Madureira (ch3 O Resgate, 2026-12-08): the subúrbio under the morro. Low houses on narrow
## streets, the avenue along the rail line at the bottom, alleys climbing to the baile at the top.
## Palette from the Porto until the subúrbio dress lands (zone.gd belongs to the art threads).
func _madureira() -> void:
	var z := ZoneDef.new()
	z.id = "madureira"
	z.district = "porto"
	z.title = "Madureira"
	var xs := [0.0, 70.0, 140.0, 210.0, 280.0, 350.0]
	var zs := [0.0, -70.0, -140.0, -210.0]
	_grid(z, xs, zs, [[0, 2, "v"], [4, 1, "v"], [2, 3, "h"]], [[Vector2i(0, 1), Vector3(-60, 0, -70)], [Vector2i(5, 2), Vector3(410, 0, -140)], [Vector2i(3, 3), Vector3(210, 0, -270)]],
		"colonial", "mixed")
	z.markers = {
		"start": Vector3(30, 0, 0),
		# Subida: up the morro from the rail avenue, the gunmen on the slab corners, the baile on top.
		"s_subida": Vector3(320, 0, 0), "u1": Vector3(280, 0, -40), "u2": Vector3(210, 0, -70), "u3": Vector3(140, 0, -110),
		"u4": Vector3(70, 0, -140), "u5": Vector3(140, 0, -180), "baile": Vector3(175, 0, -210),
		"g1": Vector3(250, 0, -70), "g2": Vector3(140, 0, -80), "g3": Vector3(100, 0, -140), "g4": Vector3(70, 0, -180), "g5": Vector3(240, 0, -210),
		"bb1": Vector3(70, 0, -210), "bb2": Vector3(280, 0, -210), "bb3": Vector3(350, 0, -140), "bb4": Vector3(0, 0, -140),
		# Lista: four cars to lift round the blocks, the chop shop by the rail line.
		"s_lista": Vector3(0, 0, -30), "l1": Vector3(105, 0, -70), "l2": Vector3(315, 0, -140), "l3": Vector3(245, 0, -210), "l4": Vector3(35, 0, -140),
		"desmanche": Vector3(350, 0, -35),
		# Engavetamento: the junction in the middle, the feeder streets.
		"s_pile": Vector3(140, 0, -30), "box": Vector3(210, 0, -140), "f1": Vector3(210, 0, -20), "f2": Vector3(350, 0, -140),
		"f3": Vector3(70, 0, -140), "f4": Vector3(210, 0, -210),
		"x1": Vector3(-50, 0, -70), "x2": Vector3(400, 0, -140), "x3": Vector3(210, 0, -260),
	}
	z.marker_dir = {"start": Vector3(1, 0, 0), "s_subida": Vector3(-1, 0, 0), "s_lista": Vector3(0, 0, -1), "s_pile": Vector3(1, 0, 0),
		"f1": Vector3(0, 0, -1), "f2": Vector3(-1, 0, 0), "f3": Vector3(1, 0, 0), "f4": Vector3(0, 0, 1)}
	ResourceSaver.save(z, ZoneDef.DIR + z.id + ".tres")


## Copacabana, the blocks behind the beach (ch4 O Major, 2026-12-08): Avenida Atlântica at the
## bottom, Nossa Senhora de Copacabana through the middle, the bank on the corner, Posto Seis east.
func _copa_grade() -> void:
	var z := ZoneDef.new()
	z.id = "copa_grade"
	z.district = "copacabana"
	z.title = "Copacabana"
	var xs := [0.0, 90.0, 180.0, 270.0, 360.0, 450.0]
	var zs := [0.0, -80.0, -160.0, -240.0]
	_grid(z, xs, zs, [[1, 2, "v"]], [[Vector2i(0, 1), Vector3(-60, 0, -80)], [Vector2i(5, 1), Vector3(510, 0, -80)], [Vector2i(2, 3), Vector3(180, 0, -300)]],
		"mixed", "mixed")
	z.markers = {
		"start": Vector3(30, 0, 0),
		# Expropriação stage 1: the bank on Nossa Senhora, the swap car up the hill street.
		"s_banco": Vector3(40, 0, -160), "banco": Vector3(225, 0, -160), "troca": Vector3(180, 0, -270),
		"c1": Vector3(90, 0, -40), "c2": Vector3(360, 0, -200), "c3": Vector3(450, 0, -120), "c4": Vector3(225, 0, -80),
		"h1": Vector3(90, 0, -200), "h2": Vector3(360, 0, -80), "h3": Vector3(270, 0, -240), "h4": Vector3(0, 0, -200),
		"m1": Vector3(270, 0, -120), "m2": Vector3(405, 0, -160), "m3": Vector3(135, 0, -240),
		"posto6": Vector3(450, 0, 0),
		"x1": Vector3(-50, 0, -80), "x2": Vector3(500, 0, -80), "x3": Vector3(180, 0, -290),
	}
	z.marker_dir = {"start": Vector3(1, 0, 0), "s_banco": Vector3(1, 0, 0), "banco": Vector3(1, 0, 0)}
	ResourceSaver.save(z, ZoneDef.DIR + z.id + ".tres")


func _test_jobs() -> void:
	var c := _base("zona_teste_coleta", "Teste: coleta no Porto", "coleta")
	c.brief = "Pegue as três caixas (p1, p2, p3) em qualquer ordem e entregue no cais. Cada caixa dá mais 40 s."
	c.time_limit = 150.0
	c.objectives = [{"kind": "pickup", "markers": ["p1", "p2", "p3"], "seconds_each": 40.0, "kg_each": 60.0},
		{"kind": "deliver", "marker": "drop"}]
	c.weapons_allowed = true
	_save(c)
	var h := _base("zona_teste_caca", "Teste: caça no Porto", "caca")
	h.brief = "Quatro peruas escondidas no bairro e no pátio. Ache e destrua todas antes do tempo."
	h.time_limit = 240.0
	h.enemies = [{"kind": "wagon", "marker": "t1", "role": "target"}, {"kind": "wagon", "marker": "t2", "role": "target"},
		{"kind": "van", "marker": "t3", "role": "target"}, {"kind": "wagon", "marker": "t4", "role": "target"},
		{"kind": "sedan", "marker": "e1", "role": "escort"}, {"kind": "sedan", "marker": "e2", "role": "escort"}]
	h.objectives = [{"kind": "destroy", "role": "target"}]
	_save(h)
	var r := _base("zona_teste_rabo", "Teste: rabo no Porto", "rabo")
	r.brief = "Siga o comprador até o esconderijo sem ser visto. Nem perto demais, nem longe demais."
	r.time_limit = 0.0
	r.enemies = [{"kind": "sedan", "marker": "lead", "role": "lead"}]
	r.objectives = [{"kind": "tail", "marker": "hideout", "near": 35.0, "far": 150.0}]
	_save(r)
	var k := _base("zona_teste_cerco", "Teste: cerco no Porto", "cerco")
	k.brief = "A polícia fechou o bairro. Saia por uma rua aberta."
	k.start_heat = 2
	k.objectives = [{"kind": "exit", "markers": ["x1", "x2", "x3"], "open": 1}]
	_save(k)
	var p := _base("zona_teste_postos", "Teste: postos no Porto", "postos")
	p.brief = "Passe pelos quatro postos na ordem que quiser."
	p.time_limit = 150.0
	p.objectives = [{"kind": "checkpoints", "markers": ["c1", "c2", "c3", "c4"]}]
	_save(p)
	var s := _base("zona_teste_sobrevivencia", "Teste: sobrevivência no pátio", "sobrevivencia")
	s.brief = "Aguente 90 s. A turma não para de chegar; cada carro destruído dá mais 5 s."
	s.time_limit = 90.0
	s.objectives = [{"kind": "survive", "spawn_markers": ["t3", "e2", "c3"], "max_alive": 4, "bonus": 5.0}]
	_save(s)


func _base(id: String, title: String, type: String) -> MissionDef:
	var d := MissionDef.new()
	d.id = id
	d.title = title
	d.type = type
	d.tier = 1
	d.district = "porto"
	d.layout = "porto_saude"
	d.time_of_day = "noon"
	d.pay = 1000
	d.reputation = 0
	d.weather = "clear"
	return d


func _save(d: MissionDef) -> void:
	ResourceSaver.save(d, MissionDef.DIR + d.id + ".tres")
