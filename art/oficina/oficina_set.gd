class_name OficinaSet
extends RefCounted
## Seu Dito's oficina in Madureira as a 3D place for the cast board.
## An open-fronted shed: half-green, half-whitewashed walls, oil-stained concrete, a bench,
## tyres, drums, an engine on a stand, a hanging bulb and the hand-painted sign.

static func _tex_mat(p: PixelPaint, metres: Vector2) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://render/retro_tex.gdshader")
	m.set_shader_parameter("tex", p.texture())
	m.set_shader_parameter("metres", metres)
	return m


static func _box(root: Node3D, c: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = c
	root.add_child(mi)
	return mi


static func _cyl(root: Node3D, c: Vector3, r: float, h: float, col: Color, sides := 10, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = sides
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = RetroMaterials.solid(col)
	mi.position = c
	mi.rotation_degrees = rot
	root.add_child(mi)
	return mi


static func build(root: Node3D) -> void:
	# Floor: concrete with oil stains.
	var fl := PixelPaint.new(64, 64, Color(0.46, 0.44, 0.40), PixelPaint.PAINT, 11)
	for i in 7:
		fl.disc(fl.rng.randi_range(4, 60), fl.rng.randi_range(4, 60), fl.rng.randf_range(2.0, 6.0), Color(0.22, 0.2, 0.18))
	fl.hline(0, 63, 31, Color(0.36, 0.34, 0.31))
	fl.vline(31, 0, 63, Color(0.36, 0.34, 0.31))
	_box(root, Vector3(0, -0.05, 1.5), Vector3(13, 0.1, 11), _tex_mat(fl, Vector2(4, 4)))
	# Walls: green dado to 1.3 m, whitewash above, damp and grime.
	var wl := PixelPaint.new(64, 64, Color(0.86, 0.84, 0.76), PixelPaint.PAINT, 12)
	wl.rect(0, 36, 63, 63, Color(0.22, 0.42, 0.34))
	wl.hline(0, 63, 36, Color(0.14, 0.28, 0.22))
	for i in 4:
		wl.disc(wl.rng.randi_range(0, 63), wl.rng.randi_range(4, 26), 4.0, Color(0.80, 0.77, 0.68))
	var wm := _tex_mat(wl, Vector2(3.0, 3.6))
	_box(root, Vector3(0, 1.8, 6.6), Vector3(13, 3.6, 0.2), wm)
	_box(root, Vector3(-6.4, 1.8, 1.5), Vector3(0.2, 3.6, 10.5), wm)
	_box(root, Vector3(6.4, 1.8, 3.8), Vector3(0.2, 3.6, 5.8), wm)
	# Roof: corrugated sheets on two beams, a gap at the front for daylight.
	var rf := PixelPaint.new(32, 32, Color(0.5, 0.5, 0.5), PixelPaint.PAINT, 13)
	for x in range(0, 32, 4):
		rf.vline(x, 0, 31, Color(0.36, 0.36, 0.38))
	rf.rust_spots(3, 0, 0, 31, 31)
	_box(root, Vector3(0, 3.65, 3.0), Vector3(13.2, 0.06, 7.8), _tex_mat(rf, Vector2(2, 2)))
	for z in [0.0, 4.0]:
		_box(root, Vector3(0, 3.55, z), Vector3(13, 0.16, 0.16), RetroMaterials.solid(Color(0.3, 0.2, 0.12)))
	# Sign over the opening: a hand-painted board at native resolution (2026-12-09, no pixel
	# lettering): yellow ground, red border, the name in bold slab caps with a dark shadow.
	var sk := 8
	var sgi := CityKit._page(96, 16, sk, Color(0.95, 0.82, 0.22))
	CityKit._r(sgi, sk, 0, 0, 95, 1.2, Color(0.70, 0.15, 0.10))
	CityKit._r(sgi, sk, 0, 14.8, 95, 15.99, Color(0.70, 0.15, 0.10))
	CityKit._r(sgi, sk, 1.5, 2.2, 94.5, 2.45, Color(0.70, 0.15, 0.10))
	CityKit._r(sgi, sk, 1.5, 13.55, 94.5, 13.8, Color(0.70, 0.15, 0.10))
	CityKit._letters(sgi, sk, 48.0, 4.0, 7.2, "OFICINA DO DITO", Color(0.62, 0.10, 0.08), Color(0.12, 0.08, 0.06), CityKit.FONT_PAINT, 88.0)
	# Weathering: the paint has faded and run a little under the eave.
	var wr := RandomNumberGenerator.new()
	wr.seed = 1974
	for n in 30:
		var x := wr.randf_range(0.0, 95.0)
		CityKit._r(sgi, sk, x, 0, x + 0.2, wr.randf_range(3.0, 10.0), Color(0.80, 0.68, 0.22))
	var sg_tex := CityKit._finish(sgi)
	var sm := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(4.8, 0.8)
	sm.mesh = qm
	var smat := StandardMaterial3D.new()
	smat.albedo_texture = sg_tex
	smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sm.material_override = smat
	sm.position = Vector3(-2.0, 3.1, 6.45)
	sm.rotation_degrees = Vector3(0, 180, 0)
	root.add_child(sm)
	# Workbench with a vice, tools and a radio on the back wall.
	var wood := Color(0.40, 0.26, 0.14)
	_box(root, Vector3(-3.0, 0.9, 6.1), Vector3(3.6, 0.08, 0.8), RetroMaterials.solid(wood))
	for x in [-4.7, -1.3]:
		_box(root, Vector3(x, 0.45, 6.1), Vector3(0.08, 0.9, 0.7), RetroMaterials.solid(wood.darkened(0.3)))
	_box(root, Vector3(-3.0, 1.9, 6.45), Vector3(3.2, 1.2, 0.04), RetroMaterials.solid(Color(0.35, 0.3, 0.22)))
	for i in 9:
		_box(root, Vector3(-4.3 + i * 0.32, 1.9 + (i % 3) * 0.12, 6.4), Vector3(0.04, 0.3, 0.03), RetroMaterials.solid(Color(0.6, 0.6, 0.62)))
	_box(root, Vector3(-2.0, 1.05, 6.1), Vector3(0.45, 0.22, 0.2), RetroMaterials.solid(Color(0.55, 0.3, 0.12)))
	_box(root, Vector3(-4.2, 1.0, 6.0), Vector3(0.25, 0.14, 0.2), RetroMaterials.solid(Color(0.2, 0.25, 0.35)))
	# Tyre stacks and oil drums.
	for st in [Vector3(-5.6, 0, 4.8), Vector3(-5.6, 0, 3.6), Vector3(5.6, 0, 5.6)]:
		for k in 4:
			_cyl(root, st + Vector3(0, 0.12 + k * 0.24, 0), 0.34, 0.22, Color(0.08, 0.08, 0.08), 12)
	for d in [Vector3(4.6, 0.45, 6.0), Vector3(5.4, 0.45, 6.1), Vector3(5.0, 0.45, 5.3)]:
		_cyl(root, d, 0.3, 0.9, [Color(0.6, 0.15, 0.1), Color(0.2, 0.35, 0.55), Color(0.75, 0.6, 0.1)][int(d.x * 10) % 3], 12)
	# Engine on a stand and a chain hoist.
	_box(root, Vector3(3.6, 0.45, 2.8), Vector3(0.1, 0.9, 0.1), RetroMaterials.solid(Color(0.2, 0.3, 0.6)))
	_box(root, Vector3(3.6, 0.95, 2.8), Vector3(0.7, 0.5, 0.55), RetroMaterials.solid(Color(0.25, 0.25, 0.27)))
	_box(root, Vector3(3.6, 1.28, 2.8), Vector3(0.5, 0.16, 0.45), RetroMaterials.solid(Color(0.7, 0.2, 0.12)))
	_box(root, Vector3(3.6, 2.4, 2.8), Vector3(0.03, 2.2, 0.03), RetroMaterials.solid(Color(0.3, 0.3, 0.3)))
	_box(root, Vector3(3.6, 1.45, 2.8), Vector3(0.12, 0.12, 0.06), RetroMaterials.solid(Color(0.85, 0.65, 0.1)))
	# Bare bulb, warm.
	_cyl(root, Vector3(-1.0, 3.1, 2.4), 0.06, 0.12, Color(1.0, 0.9, 0.6), 8)
	var bulb := OmniLight3D.new()
	bulb.position = Vector3(-1.0, 2.9, 2.4)
	bulb.light_color = Color(1.0, 0.78, 0.5)
	bulb.light_energy = 2.2
	bulb.omni_range = 9.0
	root.add_child(bulb)
	var fill := OmniLight3D.new()
	fill.position = Vector3(1.5, 2.2, -2.5)
	fill.light_color = Color(0.9, 0.85, 0.8)
	fill.light_energy = 0.8
	fill.omni_range = 10.0
	root.add_child(fill)
