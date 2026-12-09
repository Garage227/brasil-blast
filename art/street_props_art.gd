extends RefCounted
## Street furniture of 1970s Rio, built in code as flat-shaded vertex-colour meshes (Environment
## Art Bible: hard planes, Kodachrome palette, the car is the shiniest thing on the street).
## Every kind comes in three layers so world/street_props.gd can break it:
##   base  stays where it stood after a hit (a plinth, a sheared stub, a flange)
##   top   the intact part, hidden when the prop breaks
##   glow  lamp lenses lit at night, hidden when the prop breaks
## and a list of pieces, each its own mesh + collision shape + mass, thrown when it breaks.
## Everything is in the prop's local frame: +X points at the road, +Y up, origin on the pavement.
## Meshes are cached per kind/variant, so every prop of a kind shares one MultiMesh mesh.
##
## Period references (look only): galvanised steel cobra-head street lights on curved arms; the
## 1971 orelhão fibreglass hood on its post with the grey public phone and its dial; green steel
## bancas de jornal with the yellow roof and the hatch open on racks of magazines; oil-drum bins
## and wire baskets overflowing with trash; red cast-iron column hydrants; yellow ECT post pillars;
## round bus-stop plates; slatted park benches; folding tin bar tables with beer crates.

const KINDS := ["lamp", "orelhao", "banca", "drum", "basket", "bags", "hydrant", "mailbox", "sign", "bench", "bar"]

static var _cache := {}


## {base, top, glow: ArrayMesh or null, pieces: [{mesh, xf, shape, mass}], r: footprint radius, h: height}
static func kind(k: String, variant := 0) -> Dictionary:
	var key := "%s:%d" % [k, variant]
	if not _cache.has(key):
		var d: Dictionary
		match k:
			"lamp": d = _lamp(variant)
			"orelhao": d = _orelhao(variant)
			"banca": d = _banca(variant)
			"drum": d = _drum(variant)
			"basket": d = _basket(variant)
			"bags": d = _bags(variant)
			"hydrant": d = _hydrant(variant)
			"mailbox": d = _mailbox(variant)
			"sign": d = _sign(variant)
			"bench": d = _bench(variant)
			"bar": d = _bar(variant)
			_: d = _drum(0)
		_cache[key] = d
	return _cache[key]


## Variants per kind (StreetProps picks one from its own RNG).
const VARIANTS := {"lamp": 3, "orelhao": 2, "banca": 3, "drum": 3, "basket": 1, "bags": 2, "hydrant": 1,
	"mailbox": 1, "sign": 3, "bench": 2, "bar": 2}


# ---------------------------------------------------------------- mesh writer

class MB:
	var st := SurfaceTool.new()
	var n := 0

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
		st.set_color(col)
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)
		n += 1

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
		tri(a, b, c, col)
		tri(a, c, d, col)

	## Box with its own face shading: tops a touch lighter, undersides darker (hard planes read
	## at distance even before the light does it).
	func box(xf: Transform3D, size: Vector3, col: Color) -> void:
		var h := size * 0.5
		var c := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
			Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
		var faces := [[0, 3, 2, 1, 0.0], [4, 5, 6, 7, 0.0], [0, 4, 7, 3, 0.02], [1, 2, 6, 5, 0.02], [3, 7, 6, 2, -0.05], [0, 1, 5, 4, 0.12]]
		for f in faces:
			var k: float = f[4]
			var fc := col.darkened(k) if k > 0.0 else col.lightened(-k)
			quad(xf * c[f[0]], xf * c[f[1]], xf * c[f[2]], xf * c[f[3]], fc)

	## Prism along local +Y from y0 to y1: `sides` faces, radii r0 (bottom) and r1 (top).
	func prism(xf: Transform3D, r0: float, r1: float, y0: float, y1: float, sides: int, col: Color, caps := true, shade := 0.06) -> void:
		var bot := []
		var top := []
		for i in sides:
			var a := TAU * (float(i) + 0.5) / float(sides)
			bot.append(xf * Vector3(cos(a) * r0, y0, sin(a) * r0))
			top.append(xf * Vector3(cos(a) * r1, y1, sin(a) * r1))
		for i in sides:
			var j := (i + 1) % sides
			var fc := col.darkened(shade * (0.5 + 0.5 * sin(TAU * float(i) / float(sides))))
			quad(bot[i], top[i], top[j], bot[j], fc)
		if caps:
			var cb := xf * Vector3(0, y0, 0)
			var ct := xf * Vector3(0, y1, 0)
			for i in sides:
				var j := (i + 1) % sides
				tri(ct, top[j], top[i], col.lightened(0.05))
				tri(cb, bot[i], bot[j], col.darkened(0.15))

	## A bent tube through `pts` (world-of-mesh points), square section `w`.
	func tube(pts: Array, w: float, col: Color) -> void:
		for i in pts.size() - 1:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var d := b - a
			var up := Vector3.UP if absf(d.normalized().dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
			var xf := Transform3D(Basis.looking_at(d.normalized(), up), (a + b) * 0.5)
			box(xf, Vector3(w, w, d.length() + w * 0.6), col)

	var _mesh: ArrayMesh = null

	func mesh() -> ArrayMesh:
		if n == 0:
			return null
		if _mesh == null:
			var arr := st.commit_to_arrays()
			var out := SurfaceTool.new()
			out.create_from_arrays(arr)
			out.generate_normals()
			_mesh = out.commit()
		return _mesh


static func _t(p: Vector3, b := Basis()) -> Transform3D:
	return Transform3D(b, p)


static func _piece(mb: MB, xf: Transform3D, shape: Shape3D, mass: float) -> Dictionary:
	return {"mesh": mb.mesh(), "xf": xf, "shape": shape, "mass": mass}


static func _boxshape(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return s


static func _cylshape(r: float, h: float) -> CylinderShape3D:
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = h
	return s


# ---------------------------------------------------------------- lamp post

## Galvanised steel street light: octagonal tapered pole on a cast plinth, a curved arm reaching
## over the road and a cobra-head luminaire; the lens takes the district's lamp colour (2026-12-09). Variant 1 has posters pasted
## round it at eye height, variant 2 a wire trash basket strapped to it (Cidade de Deus streets).
## A hit shears the pole above the plinth and the whole top falls as one long steel piece.
static func _lamp(v: int) -> Dictionary:
	var steel := Color(0.40, 0.41, 0.40)
	var dark := Color(0.24, 0.25, 0.25)
	var conc := Color(0.62, 0.60, 0.55)
	var base := MB.new()
	base.prism(_t(Vector3.ZERO), 0.30, 0.27, 0.0, 0.30, 8, conc)            # concrete plinth
	base.prism(_t(Vector3.ZERO), 0.16, 0.15, 0.30, 0.42, 8, dark)           # cast collar
	for k in 4:   # anchor bolts
		var a := TAU * k / 4.0 + PI / 4.0
		base.box(_t(Vector3(cos(a) * 0.21, 0.33, sin(a) * 0.21)), Vector3(0.04, 0.06, 0.04), dark)
	base.prism(_t(Vector3.ZERO), 0.105, 0.10, 0.42, 0.62, 8, steel)          # the sheared stub
	# Top (pole above the stub, arm, head), built relative to the shear point at y 0.62.
	var top := MB.new()
	var glow := MB.new()
	var y0 := 0.62
	top.prism(_t(Vector3.ZERO), 0.10, 0.06, y0, 8.6, 8, steel, false, 0.10)
	top.prism(_t(Vector3.ZERO), 0.12, 0.12, 1.05, 1.55, 8, steel.darkened(0.08))   # service door band
	top.box(_t(Vector3(0.11, 1.30, 0)), Vector3(0.02, 0.34, 0.12), dark)
	top.prism(_t(Vector3.ZERO), 0.07, 0.065, 8.55, 8.75, 8, dark)
	# The arm: up, then a smooth bend out over the kerb, ending in the head.
	var arm := [Vector3(0, 8.6, 0)]
	for i in 7:
		var a := PI * 0.5 * float(i + 1) / 7.0
		arm.append(Vector3(0.9 * (1.0 - cos(a)), 8.6 + 0.9 * sin(a), 0))
	arm.append(Vector3(2.3, 9.5, 0))
	top.tube(arm, 0.09, steel)
	# Cobra head: tapered housing, a hood, the lens underneath.
	var hc := Vector3(2.62, 9.46, 0)
	var hb := Basis(Vector3.BACK, deg_to_rad(-6.0))
	top.box(_t(hc, hb), Vector3(0.80, 0.18, 0.40), Color(0.46, 0.47, 0.46))
	top.box(_t(hc + Vector3(0.02, 0.11, 0), hb), Vector3(0.66, 0.08, 0.30), Color(0.52, 0.53, 0.52))
	top.box(_t(hc + Vector3(-0.42, 0.0, 0), hb), Vector3(0.12, 0.14, 0.26), dark)
	glow.box(_t(hc + Vector3(0.02, -0.105, 0), hb), Vector3(0.62, 0.04, 0.30), Color(0.97, 0.96, 0.93))   # white lens: StreetProps tints it per district (mercury / sodium)
	if v == 1:
		# Posters pasted round the pole at eye height, torn and layered.
		var cols := [Color(0.92, 0.86, 0.62), Color(0.85, 0.30, 0.18), Color(0.25, 0.32, 0.55), Color(0.95, 0.93, 0.88)]
		for k in 4:
			var a := TAU * k / 4.0 + 0.3
			var p := Vector3(cos(a) * 0.112, 1.85 + 0.08 * (k % 2), sin(a) * 0.112)
			top.box(_t(p, Basis(Vector3.UP, -a)), Vector3(0.012, 0.46 - 0.06 * k, 0.12), cols[k])
	elif v == 2:
		_wire_basket(top, Vector3(-0.32, 0.95, 0), 0.22)
	var pieces := [_piece(top, Transform3D(), _boxshape(Vector3(0.24, 8.1, 0.24)), 120.0)]
	pieces[0]["shape_xf"] = _t(Vector3(0, 4.6, 0))
	pieces[0]["glow_dead"] = true
	return {"base": base.mesh(), "top": top.mesh(), "glow": glow.mesh(), "pieces": pieces, "r": 0.22, "h": 9.6,
		"break_kmh": 16.0, "slow": 3.2, "dmg": 3.0, "solid": true, "sound": ["clank", "crash_heavy"], "spark": true}


static func _wire_basket(mb: MB, c: Vector3, r: float) -> void:
	var wire := Color(0.16, 0.17, 0.16)
	mb.prism(_t(c), r, r, -0.22, -0.19, 8, wire, false)
	mb.prism(_t(c), r + 0.01, r + 0.01, 0.18, 0.21, 8, wire, false)
	for k in 8:
		var a := TAU * k / 8.0
		mb.box(_t(c + Vector3(cos(a) * r, 0, sin(a) * r)), Vector3(0.015, 0.42, 0.015), wire)
	# Trash heaped over the rim: crumpled paper, a bottle, a bag.
	mb.prism(_t(c), r * 0.92, r * 0.6, -0.18, 0.26, 7, Color(0.86, 0.84, 0.76))
	mb.box(_t(c + Vector3(0.06, 0.28, 0.04), Basis(Vector3(1, 0, 1).normalized(), 0.6)), Vector3(0.12, 0.10, 0.10), Color(0.70, 0.20, 0.16))
	mb.prism(_t(c + Vector3(-0.08, 0.20, -0.05), Basis(Vector3.BACK, 0.5)), 0.03, 0.02, 0.0, 0.22, 6, Color(0.18, 0.36, 0.20))


# ---------------------------------------------------------------- orelhão

## The 1971 orelhão: an egg-shaped fibreglass hood, orange outside and cream inside, open at the
## front and below, a thick lip round the mouth, on a dark steel post with a concrete foot. Inside
## on the back wall the grey public phone: coin-and-ficha box, a chrome dial, the black handset on
## its hook and a coiled cord. Variant 1 is the faded, scratched one. The mouth faces -X (the
## pavement), so the caller stands on the pavement with the road behind the hood.
## A hit snaps the post: the hood and post fall away together, the foot stays.
static func _orelhao(v: int) -> Dictionary:
	var post := Color(0.20, 0.20, 0.21)
	var base := MB.new()
	base.prism(_t(Vector3(0.52, 0, 0)), 0.20, 0.18, 0.0, 0.10, 8, Color(0.58, 0.56, 0.52))
	base.prism(_t(Vector3(0.52, 0, 0)), 0.065, 0.06, 0.10, 0.35, 8, post)
	var top := _orelhao_top(v, true)
	var pieces := [_piece(top, Transform3D(), _boxshape(Vector3(0.95, 2.3, 0.95)), 38.0)]
	pieces[0]["shape_xf"] = _t(Vector3(0.15, 1.55, 0))
	return {"base": base.mesh(), "top": top.mesh(), "glow": null, "pieces": pieces, "r": 0.50, "h": 2.7,
		"break_kmh": 12.0, "slow": 1.6, "dmg": 1.0, "solid": true, "sound": ["crumple", "clank"], "spark": false}


static func _orelhao_top(v: int, handset: bool) -> MB:
	var orange := Color(1.0, 0.60, 0.10) if v == 0 else Color(0.22, 0.42, 0.70)   # v1: the blue long-distance (DDD) hood (Rio reference doc enrichment 14)
	var inside := Color(0.92, 0.82, 0.62)
	var post := Color(0.20, 0.20, 0.21)
	var top := MB.new()
	_orelhao_hood(top, HOOD_C, orange, inside, v)
	# The post stands just behind the shell (road side), a bracket into its back, the crown cap.
	top.prism(_t(Vector3(0.52, 0, 0)), 0.06, 0.055, 0.35, 1.95, 8, post)
	top.tube([Vector3(0.52, 1.95, 0), Vector3(0.52, 2.06, 0)], 0.08, post)
	top.box(_t(Vector3(0.47, 1.55, 0)), Vector3(0.10, 0.10, 0.12), post)
	# The phone, on the inner back wall (road side, +X) facing -X, at head height inside the hood.
	_phone_box(top, PHONE_C, handset)
	return top


const HOOD_C := Vector3(0.0, 1.84, 0.0)    ## centre of the egg: lower edge ~1.47 m, top ~2.56 m
const PHONE_C := Vector3(0.36, 1.52, 0.0)  ## the phone body's centre, on the inner back wall


## The hood shell (also used on its own by the cutscene set).
static func _orelhao_hood(mb: MB, c: Vector3, orange: Color, inside: Color, v: int) -> void:
	var rx := 0.48     # across (Z)
	var ry := 0.72
	var rz := 0.46     # front-back (X)
	var nu := 24
	var nv := 14
	var front := Vector3(-1, 0, 0)
	var pts := []
	for j in nv + 1:
		var th := PI * float(j) / float(nv)
		var row := []
		for i in nu:
			var ph := TAU * float(i) / float(nu)
			row.append(c + Vector3(-cos(ph) * sin(th) * rz, cos(th) * ry, sin(ph) * sin(th) * rx))
		pts.append(row)
	var keep := []
	for j in nv:
		var rowk := []
		for i in nu:
			var i2 := (i + 1) % nu
			var mid: Vector3 = (pts[j][i] + pts[j][i2] + pts[j + 1][i2] + pts[j + 1][i]) * 0.25
			var rel := mid - c
			var h := rel.y / ry
			var f := rel.normalized().dot(front)
			rowk.append(not (h < -0.52 or (f > 0.40 and h < 0.45)))
		keep.append(rowk)
	for j in nv:
		for i in nu:
			if not keep[j][i]:
				continue
			var i2 := (i + 1) % nu
			var a: Vector3 = pts[j][i]
			var b: Vector3 = pts[j][i2]
			var cc: Vector3 = pts[j + 1][i2]
			var d: Vector3 = pts[j + 1][i]
			var rel := ((a + b + cc + d) * 0.25 - c)
			var h := rel.y / ry
			# Kodachrome orange, warmer up top, grimier toward the open bell; the faded one is streaky.
			var col := orange.lightened(0.10 * clampf(h, 0.0, 1.0)).darkened(0.14 * clampf(-h, 0.0, 1.0))
			if v == 1 and (i * 7 + j * 3) % 5 == 0:
				col = col.lerp(Color(0.86, 0.70, 0.52), 0.35)
			mb.quad(a, b, cc, d, col)
			var k := 0.96
			mb.quad(c + (a - c) * k, c + (d - c) * k, c + (cc - c) * k, c + (b - c) * k, inside.darkened(0.10 * clampf(-h + 0.3, 0.0, 1.0)))
			# Lip: close the edge where a kept face meets a cut one, so the shell has thickness.
			var edges := [[j, i - 1, d, a], [j, i + 1, b, cc], [j + 1, i, cc, d], [j - 1, i, a, b]]
			for e in edges:
				var jj: int = e[0]
				var ii: int = (int(e[1]) + nu) % nu
				if jj < 0 or jj >= nv or not keep[jj][ii]:
					var p0: Vector3 = e[2]
					var p1: Vector3 = e[3]
					mb.quad(p0, p1, c + (p1 - c) * k, c + (p0 - c) * k, orange.darkened(0.30))


static func _phone_box(mb: MB, at: Vector3, handset := true) -> void:
	var grey := Color(0.50, 0.52, 0.50)
	var b := Basis()
	mb.box(_t(at, b), Vector3(0.14, 0.40, 0.26), grey)                                  # body
	mb.box(_t(at + Vector3(-0.072, 0.15, 0), b), Vector3(0.01, 0.06, 0.20), Color(0.78, 0.76, 0.66))   # instruction plate
	mb.box(_t(at + Vector3(-0.075, 0.08, 0.07), b), Vector3(0.012, 0.03, 0.05), Color(0.10, 0.10, 0.10))  # ficha slot
	# Chrome dial: a ring of ten finger holes as dark notches round a pale disc.
	var dc := at + Vector3(-0.075, -0.03, -0.02)
	mb.prism(_t(dc, Basis(Vector3.BACK, PI * 0.5)), 0.065, 0.065, 0.0, 0.012, 12, Color(0.80, 0.80, 0.76))
	for k in 10:
		var a := TAU * k / 12.0 + 0.4
		mb.box(_t(dc + Vector3(-0.013, sin(a) * 0.045, cos(a) * 0.045)), Vector3(0.006, 0.015, 0.015), Color(0.12, 0.12, 0.12))
	mb.box(_t(at + Vector3(-0.07, -0.16, 0), b), Vector3(0.02, 0.05, 0.18), Color(0.38, 0.40, 0.38))  # coin return
	if not handset:
		return
	# Handset on its hook on the right of the box, and the coiled cord hanging under it.
	var hs := at + Vector3(-0.06, 0.02, 0.17)
	mb.box(_t(hs), Vector3(0.05, 0.26, 0.05), Color(0.05, 0.05, 0.055))
	mb.box(_t(hs + Vector3(-0.025, 0.12, 0)), Vector3(0.07, 0.06, 0.07), Color(0.05, 0.05, 0.055))
	mb.box(_t(hs + Vector3(-0.025, -0.12, 0)), Vector3(0.07, 0.06, 0.07), Color(0.05, 0.05, 0.055))
	var cord := []
	for k in 9:
		var t := float(k) / 8.0
		cord.append(hs + Vector3(0.01 + 0.015 * sin(t * 18.0), -0.14 - 0.30 * sin(t * PI * 0.8), -0.08 * t + 0.015 * cos(t * 18.0)))
	mb.tube(cord, 0.014, Color(0.06, 0.06, 0.06))


## A standalone orelhão for a cutscene set: {node, handset: Node3D (hide it when it is off the hook),
## ear: local point a caller's ear goes to, stand: where the caller's feet go, look: camera aim}.
static func orelhao_set(v := 0, handset_on_hook := true) -> Dictionary:
	var root := Node3D.new()
	root.name = "Orelhao"
	var d := kind("orelhao", v)
	for m in [d.base, _orelhao_top(v, false).mesh()]:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = RetroMaterials.vertex_colour()
		root.add_child(mi)
	# The hook carries a handset in the shared mesh; a lifted call covers it with the receiver
	# in the caller's hand, so the set's handset is a separate node the stage can hide.
	var hs := MeshInstance3D.new()
	hs.name = "Handset"
	var mb := MB.new()
	mb.box(_t(Vector3.ZERO), Vector3(0.055, 0.27, 0.055), Color(0.05, 0.05, 0.055))
	mb.box(_t(Vector3(-0.025, 0.12, 0)), Vector3(0.075, 0.065, 0.075), Color(0.05, 0.05, 0.055))
	mb.box(_t(Vector3(-0.025, -0.12, 0)), Vector3(0.075, 0.065, 0.075), Color(0.05, 0.05, 0.055))
	hs.mesh = mb.mesh()
	hs.material_override = RetroMaterials.vertex_colour()
	hs.position = PHONE_C + Vector3(-0.06, 0.02, 0.17)
	hs.visible = handset_on_hook
	root.add_child(hs)
	return {"node": root, "handset": hs, "ear": Vector3(-0.02, 1.62, 0.0), "stand": Vector3(-0.12, 0, 0.0),
		"look": Vector3(0.05, 1.62, 0.0)}


## Any kind as a plain Node3D (intact, no physics): for cutscene sets and look-dev.
static func node(k: String, v := 0) -> Node3D:
	var root := Node3D.new()
	root.name = k.capitalize()
	var d := kind(k, v)
	for layer in ["base", "top", "glow"]:
		var m: Mesh = d.get(layer)
		if m == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = RetroMaterials.vertex_colour()
		root.add_child(mi)
	return root


## A handset in a caller's hand (for a cutscene): a black receiver mesh, origin at its middle.
static func handset_mesh() -> MeshInstance3D:
	var mb := MB.new()
	mb.box(_t(Vector3.ZERO), Vector3(0.055, 0.24, 0.05), Color(0.05, 0.05, 0.055))
	mb.box(_t(Vector3(0.02, 0.11, 0)), Vector3(0.07, 0.06, 0.07), Color(0.05, 0.05, 0.055))
	mb.box(_t(Vector3(0.02, -0.11, 0)), Vector3(0.07, 0.06, 0.07), Color(0.05, 0.05, 0.055))
	var mi := MeshInstance3D.new()
	mi.mesh = mb.mesh()
	mi.material_override = RetroMaterials.vertex_colour()
	return mi


# ---------------------------------------------------------------- banca de jornal

## Banca de jornal: a worn green steel cabinet (ribbed sides, darker plinth), a yellow roof with
## a lip, and on the road side the hatch propped open on racks of magazines, papers pegged on a
## line and a sign board. Variants: green, the blue one, the rusty green one with lottery posters.
## A hit tears the roof sheet off, throws the hatch and spills magazines; the cabinet is shoved.
static func _banca(v: int) -> Dictionary:
	var gr: Color = [Color(0.20, 0.38, 0.26), Color(0.16, 0.30, 0.46), Color(0.26, 0.36, 0.22)][v % 3]
	var roof_c := Color(0.93, 0.74, 0.16)
	var base := MB.new()
	base.box(_t(Vector3(0, 0.06, 0)), Vector3(1.72, 0.12, 2.72), Color(0.50, 0.49, 0.46))     # concrete pad
	var body := MB.new()
	body.box(_t(Vector3(0, 1.10, 0)), Vector3(1.6, 1.9, 2.6), gr)
	body.box(_t(Vector3(0, 0.24, 0)), Vector3(1.66, 0.24, 2.66), Color(0.30, 0.30, 0.28))
	body.box(_t(Vector3(0, 2.08, 0)), Vector3(1.64, 0.10, 2.64), gr.darkened(0.35))
	for k in 7:   # ribs on the pavement side and ends
		body.box(_t(Vector3(-0.81, 1.10, -1.1 + k * 0.366)), Vector3(0.03, 1.7, 0.05), gr.darkened(0.15))
	for e in [-1.0, 1.0]:
		for k in 4:
			body.box(_t(Vector3(-0.6 + k * 0.4, 1.10, e * 1.31)), Vector3(0.05, 1.7, 0.03), gr.darkened(0.15))
	if v == 2:   # loteria posters on the end
		body.box(_t(Vector3(-0.2, 1.3, 1.32)), Vector3(0.6, 0.8, 0.01), Color(0.92, 0.88, 0.70))
		body.box(_t(Vector3(0.35, 1.4, 1.32)), Vector3(0.4, 0.5, 0.01), Color(0.80, 0.18, 0.14))
	# Inside of the open hatch: dark, with three racks of magazines and a row of papers.
	body.box(_t(Vector3(0.80, 1.00, 0)), Vector3(0.04, 1.55, 2.3), Color(0.09, 0.09, 0.08))
	var mags := [Color(0.85, 0.20, 0.15), Color(0.95, 0.78, 0.18), Color(0.20, 0.35, 0.70), Color(0.92, 0.90, 0.84),
		Color(0.15, 0.50, 0.32), Color(0.85, 0.45, 0.12), Color(0.70, 0.30, 0.55)]
	for row in 3:
		body.box(_t(Vector3(0.84, 0.43 + row * 0.45, 0)), Vector3(0.10, 0.03, 2.25), Color(0.35, 0.33, 0.30))
		for k in 7:
			var mc: Color = mags[(row * 3 + k * 2 + v) % mags.size()]
			body.box(_t(Vector3(0.84, 0.60 + row * 0.45, -0.96 + k * 0.32), Basis(Vector3.BACK, -0.18)), Vector3(0.02, 0.30, 0.26), mc.darkened(0.06 * row))
	for k in 6:
		body.box(_t(Vector3(0.95, 1.72, -0.95 + k * 0.38)), Vector3(0.015, 0.34, 0.27), Color(0.90, 0.88, 0.82))
	body.box(_t(Vector3(0.95, 1.92, 0)), Vector3(0.01, 0.01, 2.3), Color(0.2, 0.2, 0.2))
	# Sign board over the hatch: white with red and blue blocks (no words to localise).
	body.box(_t(Vector3(0.84, 2.22, 0)), Vector3(0.03, 0.24, 2.0), Color(0.95, 0.93, 0.86))
	body.box(_t(Vector3(0.86, 2.22, -0.5)), Vector3(0.02, 0.13, 0.85), Color(0.78, 0.12, 0.10))
	body.box(_t(Vector3(0.86, 2.22, 0.55)), Vector3(0.02, 0.13, 0.6), Color(0.12, 0.20, 0.45))
	var roof := MB.new()
	roof.box(_t(Vector3(0, 0, 0)), Vector3(2.3, 0.12, 3.3), roof_c)
	roof.box(_t(Vector3(0, 0.10, 0)), Vector3(2.0, 0.08, 3.0), roof_c.darkened(0.12))
	roof.box(_t(Vector3(0, -0.10, 0)), Vector3(2.34, 0.06, 3.34), roof_c.darkened(0.25))
	var hatch := MB.new()
	hatch.box(_t(Vector3.ZERO), Vector3(0.05, 1.4, 2.3), gr.darkened(0.05))
	hatch.box(_t(Vector3(0.03, 0, 0)), Vector3(0.01, 1.2, 2.1), gr.darkened(0.2))
	# The intact look is body + roof + propped hatch in one mesh.
	var top := MB.new()
	_merge(top, body, Transform3D())
	_merge(top, roof, _t(Vector3(0, 2.40, 0)))
	_merge(top, hatch, _t(Vector3(1.25, 2.05, 0), Basis(Vector3.BACK, deg_to_rad(-62.0))))
	var pieces := [
		_piece(body, Transform3D(), _boxshape(Vector3(1.6, 2.0, 2.6)), 150.0),
		_piece(roof, _t(Vector3(0, 2.40, 0)), _boxshape(Vector3(2.3, 0.2, 3.3)), 25.0),
		_piece(hatch, _t(Vector3(1.25, 2.05, 0), Basis(Vector3.BACK, deg_to_rad(-62.0))), _boxshape(Vector3(0.06, 1.4, 2.3)), 14.0)]
	pieces[0]["shape_xf"] = _t(Vector3(0, 1.1, 0))
	return {"base": base.mesh(), "top": top.mesh(), "glow": null, "pieces": pieces, "r": 1.25, "h": 2.6,
		"break_kmh": 22.0, "slow": 3.6, "dmg": 3.0, "solid": true, "sound": ["crumple", "debris"], "spark": false,
		"flurry": "magazines", "box": Vector2(0.85, 1.35)}


static func _merge(into: MB, from: MB, xf: Transform3D) -> void:
	var arr := from.st.commit_to_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if idx.is_empty():
		for i in range(0, verts.size(), 3):
			into.tri(xf * verts[i], xf * verts[i + 1], xf * verts[i + 2], cols[i])
	else:
		for i in range(0, idx.size(), 3):
			into.tri(xf * verts[idx[i]], xf * verts[idx[i + 1]], xf * verts[idx[i + 2]], cols[idx[i]])


# ---------------------------------------------------------------- trash

## 200-litre oil drum used as a bin: dented, painted (faded blue, orange, municipal grey) with a
## white band, overflowing with a knotted bag, papers, a bottle and a crushed can.
static func _drum(v: int) -> Dictionary:
	var paint: Color = [Color(0.22, 0.34, 0.52), Color(0.86, 0.42, 0.10), Color(0.46, 0.47, 0.44)][v % 3]
	var drum := MB.new()
	drum.prism(_t(Vector3.ZERO), 0.29, 0.29, 0.0, 0.88, 12, paint, false, 0.10)
	drum.prism(_t(Vector3.ZERO), 0.30, 0.30, 0.28, 0.32, 12, paint.darkened(0.2), false)   # rolling hoops
	drum.prism(_t(Vector3.ZERO), 0.30, 0.30, 0.58, 0.62, 12, paint.darkened(0.2), false)
	drum.prism(_t(Vector3.ZERO), 0.295, 0.295, 0.42, 0.50, 12, Color(0.90, 0.88, 0.82), false)   # white band
	drum.prism(_t(Vector3.ZERO), 0.30, 0.30, 0.86, 0.90, 12, paint.darkened(0.3), false)          # rim
	drum.prism(_t(Vector3.ZERO), 0.29, 0.29, 0.0, 0.02, 12, Color(0.12, 0.10, 0.09), true)
	drum.prism(_t(Vector3.ZERO), 0.292, 0.292, 0.04, 0.16, 12, paint.darkened(0.25).lerp(Color(0.40, 0.22, 0.10), 0.5), false)  # rust at the foot
	var trash := MB.new()
	_trash_heap(trash, Vector3(0, 0.86, 0), 0.27, v)
	var top := MB.new()
	_merge(top, drum, Transform3D())
	_merge(top, trash, Transform3D())
	var pieces := [_piece(drum, Transform3D(), _cylshape(0.29, 0.88), 14.0),
		_piece(_bag_mesh(Color(0.08, 0.08, 0.09)), _t(Vector3(0.0, 1.0, 0.04)), _boxshape(Vector3(0.36, 0.30, 0.34)), 4.0)]
	pieces[0]["shape_xf"] = _t(Vector3(0, 0.44, 0))
	return {"base": null, "top": top.mesh(), "glow": null, "pieces": pieces, "r": 0.30, "h": 1.1,
		"break_kmh": 2.0, "slow": 0.25, "dmg": 0.0, "solid": false, "sound": ["clank"], "spark": false, "flurry": "trash"}


static func _trash_heap(mb: MB, c: Vector3, r: float, v: int) -> void:
	mb.prism(_t(c), r, r * 0.7, -0.02, 0.10, 9, Color(0.30, 0.27, 0.22))       # the fill level
	# A black bag knotted on top, papers, a green bottle, a can, a cardboard flap.
	_merge(mb, _bag_mesh(Color(0.08, 0.08, 0.09)), _t(c + Vector3(0.02, 0.14, 0.04), Basis(Vector3.BACK, 0.25)))
	var papers := [Color(0.92, 0.90, 0.84), Color(0.86, 0.82, 0.70), Color(0.95, 0.93, 0.88)]
	for k in 4:
		var a := TAU * k / 4.0 + 0.5 * v
		mb.box(_t(c + Vector3(cos(a) * r * 0.7, 0.10 + 0.04 * k, sin(a) * r * 0.7), Basis(Vector3(cos(a), 0.4, sin(a)).normalized(), 0.8)),
			Vector3(0.16, 0.02, 0.12), papers[k % 3])
	mb.prism(_t(c + Vector3(-0.14, 0.08, -0.06), Basis(Vector3.FORWARD, 0.9)), 0.035, 0.02, 0.0, 0.24, 6, Color(0.16, 0.40, 0.22))
	mb.prism(_t(c + Vector3(0.12, 0.1, -0.12), Basis(Vector3.RIGHT, 1.2)), 0.035, 0.035, 0.0, 0.07, 6, Color(0.80, 0.16, 0.12))
	mb.box(_t(c + Vector3(-0.05, 0.14, 0.16), Basis(Vector3.RIGHT, -0.6)), Vector3(0.26, 0.02, 0.20), Color(0.66, 0.52, 0.34))


static func _bag_mesh(col: Color) -> MB:
	# A plump knotted sack: a squat ball of bands, a pinched neck and two ear-flaps of the knot.
	var mb := MB.new()
	var rings := [[-0.16, 0.12], [-0.11, 0.17], [-0.02, 0.19], [0.07, 0.16], [0.13, 0.08], [0.16, 0.035]]
	for k in rings.size() - 1:
		mb.prism(_t(Vector3.ZERO), rings[k][1], rings[k + 1][1], rings[k][0], rings[k + 1][0], 9, col.lightened(0.05 * k), k == 0, 0.18)
	mb.prism(_t(Vector3.ZERO), 0.035, 0.05, 0.16, 0.22, 6, col)
	mb.box(_t(Vector3(0.04, 0.24, 0), Basis(Vector3.BACK, -0.7)), Vector3(0.09, 0.03, 0.05), col)
	mb.box(_t(Vector3(-0.04, 0.24, 0), Basis(Vector3.BACK, 0.7)), Vector3(0.09, 0.03, 0.05), col)
	return mb


## A wire basket on its own post (the bin on corners and at bus stops).
static func _basket(_v: int) -> Dictionary:
	var top := MB.new()
	top.prism(_t(Vector3.ZERO), 0.035, 0.035, 0.0, 1.05, 6, Color(0.30, 0.31, 0.30))
	_wire_basket(top, Vector3(0, 0.85, 0), 0.22)
	var pieces := [_piece(top, Transform3D(), _boxshape(Vector3(0.44, 1.1, 0.44)), 6.0)]
	pieces[0]["shape_xf"] = _t(Vector3(0, 0.75, 0))
	return {"base": null, "top": top.mesh(), "glow": null, "pieces": pieces, "r": 0.24, "h": 1.15,
		"break_kmh": 2.0, "slow": 0.15, "dmg": 0.0, "solid": false, "sound": ["clank"], "spark": false, "flurry": "trash"}


## A heap of trash bags and flattened boxes left out by a bar for the lorry.
static func _bags(v: int) -> Dictionary:
	var top := MB.new()
	var cols := [Color(0.08, 0.08, 0.09), Color(0.14, 0.20, 0.34), Color(0.10, 0.10, 0.11), Color(0.60, 0.56, 0.48)]
	var spots := [Vector3(0, 0.15, 0), Vector3(0.3, 0.15, 0.32), Vector3(-0.22, 0.15, 0.38), Vector3(0.1, 0.42, 0.15)]
	for k in spots.size():
		_merge(top, _bag_mesh(cols[(k + v) % cols.size()]), _t(spots[k], Basis(Vector3.UP, 0.7 * k)))
	top.box(_t(Vector3(-0.30, 0.25, -0.25), Basis(Vector3.BACK, 0.35)), Vector3(0.05, 0.6, 0.5), Color(0.66, 0.52, 0.34))
	top.box(_t(Vector3(0.25, 0.12, -0.3)), Vector3(0.40, 0.24, 0.30), Color(0.70, 0.56, 0.36))
	_trash_heap(top, Vector3(0.05, 0.0, -0.05), 0.2, v)
	var pieces := []
	for k in 3:
		var p := _piece(_bag_mesh(cols[(k + v) % cols.size()]), _t(spots[k]), _boxshape(Vector3(0.32, 0.32, 0.32)), 5.0)
		pieces.append(p)
	return {"base": null, "top": top.mesh(), "glow": null, "pieces": pieces, "r": 0.5, "h": 0.7,
		"break_kmh": 2.0, "slow": 0.3, "dmg": 0.0, "solid": false, "sound": ["debris"], "spark": false, "flurry": "trash"}


# ---------------------------------------------------------------- hydrant, mailbox, sign

## Red cast-iron column hydrant: domed cap with a pentagon nut, two side outlets with chained caps.
## A hit knocks it off its flange and the main lets go: a white column of water for a while.
static func _hydrant(_v: int) -> Dictionary:
	var red := Color(0.74, 0.12, 0.08)
	var base := MB.new()
	base.prism(_t(Vector3.ZERO), 0.16, 0.16, 0.0, 0.08, 10, red.darkened(0.3))
	base.prism(_t(Vector3.ZERO), 0.06, 0.06, 0.08, 0.12, 6, Color(0.30, 0.30, 0.30))
	var top := MB.new()
	top.prism(_t(Vector3.ZERO), 0.12, 0.11, 0.08, 0.62, 10, red)
	top.prism(_t(Vector3.ZERO), 0.14, 0.14, 0.58, 0.64, 10, red.darkened(0.15))
	top.prism(_t(Vector3.ZERO), 0.13, 0.04, 0.64, 0.76, 10, red.lightened(0.05))
	top.prism(_t(Vector3.ZERO), 0.03, 0.03, 0.76, 0.81, 5, Color(0.70, 0.62, 0.30))
	for e in [-1.0, 1.0]:
		top.prism(_t(Vector3(0, 0.42, e * 0.11), Basis(Vector3.RIGHT, PI * 0.5 * e)), 0.045, 0.045, 0.0, 0.09, 8, red)
		top.prism(_t(Vector3(0, 0.42, e * 0.20), Basis(Vector3.RIGHT, PI * 0.5 * e)), 0.055, 0.055, 0.0, 0.03, 8, Color(0.70, 0.62, 0.30))
	top.prism(_t(Vector3(0.11, 0.30, 0), Basis(Vector3.BACK, -PI * 0.5)), 0.06, 0.06, 0.0, 0.07, 8, red.darkened(0.1))
	var pieces := [_piece(top, Transform3D(), _cylshape(0.13, 0.72), 45.0)]
	pieces[0]["shape_xf"] = _t(Vector3(0, 0.44, 0))
	return {"base": base.mesh(), "top": top.mesh(), "glow": null, "pieces": pieces, "r": 0.17, "h": 0.82,
		"break_kmh": 10.0, "slow": 1.2, "dmg": 1.0, "solid": true, "sound": ["clank", "splash"], "spark": true, "geyser": true}


## Yellow ECT collection pillar (the post office's colours since 1969): rounded top, blue band,
## the letter slot, on a foot plate. Falls over whole and spills letters.
static func _mailbox(_v: int) -> Dictionary:
	var yel := Color(0.95, 0.76, 0.10)
	var blue := Color(0.12, 0.26, 0.55)
	var base := MB.new()
	base.box(_t(Vector3(0, 0.03, 0)), Vector3(0.50, 0.06, 0.50), Color(0.32, 0.32, 0.30))
	var top := MB.new()
	top.prism(_t(Vector3.ZERO), 0.22, 0.22, 0.06, 1.20, 12, yel, false, 0.08)
	top.prism(_t(Vector3.ZERO), 0.22, 0.10, 1.20, 1.36, 12, yel.lightened(0.05))
	top.prism(_t(Vector3.ZERO), 0.225, 0.225, 0.90, 1.02, 12, blue, false)
	top.box(_t(Vector3(0.20, 1.10, 0)), Vector3(0.06, 0.04, 0.22), Color(0.08, 0.08, 0.08))
	top.box(_t(Vector3(0.215, 1.14, 0)), Vector3(0.03, 0.03, 0.26), yel.darkened(0.25))
	top.box(_t(Vector3(0.22, 0.60, 0)), Vector3(0.01, 0.22, 0.16), Color(0.92, 0.90, 0.84))
	var pieces := [_piece(top, Transform3D(), _cylshape(0.22, 1.3), 60.0)]
	pieces[0]["shape_xf"] = _t(Vector3(0, 0.7, 0))
	return {"base": base.mesh(), "top": top.mesh(), "glow": null, "pieces": pieces, "r": 0.24, "h": 1.36,
		"break_kmh": 12.0, "slow": 1.0, "dmg": 0.5, "solid": true, "sound": ["clank", "crumple"], "spark": false, "flurry": "letters"}


## A sign on a thin post: 0 the round bus-stop plate (white disc, blue rim, a bus pictogram as
## blocks), 1 a no-parking disc, 2 a blue street-name plate on a corner. Bends flat when hit.
static func _sign(v: int) -> Dictionary:
	var pole := Color(0.34, 0.35, 0.34)
	var base := MB.new()
	base.prism(_t(Vector3.ZERO), 0.05, 0.05, 0.0, 0.25, 6, pole)
	var top := MB.new()
	top.prism(_t(Vector3.ZERO), 0.035, 0.035, 0.25, 2.6, 6, pole)
	var c := Vector3(0, 2.35, 0)
	var face := Basis(Vector3.BACK, PI * 0.5)      # disc facing +-X (the road and the pavement)
	match v:
		0:
			top.prism(_t(c, face), 0.30, 0.30, -0.012, 0.012, 14, Color(0.15, 0.30, 0.62))
			top.prism(_t(c, face), 0.25, 0.25, -0.016, 0.016, 14, Color(0.95, 0.94, 0.90))
			for e in [-1.0, 1.0]:
				top.box(_t(c + Vector3(e * 0.02, 0.02, 0)), Vector3(0.01, 0.16, 0.28), Color(0.12, 0.14, 0.16))
				top.box(_t(c + Vector3(e * 0.02, -0.08, -0.08)), Vector3(0.01, 0.05, 0.05), Color(0.12, 0.14, 0.16))
				top.box(_t(c + Vector3(e * 0.02, -0.08, 0.08)), Vector3(0.01, 0.05, 0.05), Color(0.12, 0.14, 0.16))
		1:
			top.prism(_t(c, face), 0.30, 0.30, -0.012, 0.012, 14, Color(0.80, 0.12, 0.10))
			top.prism(_t(c, face), 0.24, 0.24, -0.016, 0.016, 14, Color(0.16, 0.30, 0.62))
			top.box(_t(c, Basis(Vector3.RIGHT, PI * 0.25)), Vector3(0.04, 0.06, 0.50), Color(0.80, 0.12, 0.10))
		_:
			top.box(_t(c + Vector3(0, 0.1, 0)), Vector3(0.03, 0.24, 0.70), Color(0.14, 0.26, 0.55))
			top.box(_t(c + Vector3(0, 0.1, 0)), Vector3(0.035, 0.18, 0.64), Color(0.92, 0.92, 0.88))
			top.box(_t(c + Vector3(0, 0.1, 0)), Vector3(0.04, 0.06, 0.48), Color(0.14, 0.26, 0.55))
	var pieces := [_piece(top, Transform3D(), _boxshape(Vector3(0.1, 2.4, 0.4)), 9.0)]
	pieces[0]["shape_xf"] = _t(Vector3(0, 1.4, 0))
	return {"base": base.mesh(), "top": top.mesh(), "glow": null, "pieces": pieces, "r": 0.12, "h": 2.7,
		"break_kmh": 6.0, "slow": 0.4, "dmg": 0.0, "solid": true, "sound": ["clank"], "spark": false}


# ---------------------------------------------------------------- bench, bar table

## Slatted park bench with cast-iron ends (variant 1 is the concrete-legged praça bench).
## Seat and back split from the ends when hit.
static func _bench(v: int) -> Dictionary:
	var wood := Color(0.56, 0.37, 0.20)
	var iron := Color(0.12, 0.12, 0.12) if v == 0 else Color(0.66, 0.64, 0.58)
	var seat := MB.new()
	for k in 3:
		seat.box(_t(Vector3(-0.18 + k * 0.17, 0.45, 0)), Vector3(0.13, 0.05, 1.8), wood.lightened(0.03 * k))
	var back := MB.new()
	for k in 2:
		back.box(_t(Vector3(-0.30, 0.68 + k * 0.17, 0), Basis(Vector3.BACK, 0.22)), Vector3(0.05, 0.12, 1.8), wood.darkened(0.04 * k))
	var ends := MB.new()
	for e in [-0.78, 0.78]:
		if v == 0:
			ends.box(_t(Vector3(-0.05, 0.22, e)), Vector3(0.55, 0.06, 0.06), iron)
			ends.box(_t(Vector3(-0.28, 0.45, e), Basis(Vector3.BACK, 0.2)), Vector3(0.06, 0.9, 0.06), iron)
			ends.box(_t(Vector3(0.18, 0.22, e)), Vector3(0.06, 0.45, 0.06), iron)
		else:
			ends.box(_t(Vector3(-0.05, 0.21, e)), Vector3(0.5, 0.42, 0.14), iron)
	var top := MB.new()
	_merge(top, seat, Transform3D())
	_merge(top, back, Transform3D())
	_merge(top, ends, Transform3D())
	var pieces := [_piece(seat, Transform3D(), _boxshape(Vector3(0.5, 0.1, 1.8)), 14.0),
		_piece(back, Transform3D(), _boxshape(Vector3(0.12, 0.35, 1.8)), 8.0),
		_piece(ends, Transform3D(), _boxshape(Vector3(0.55, 0.5, 1.6)), 30.0 if v == 0 else 80.0)]
	pieces[0]["shape_xf"] = _t(Vector3(0, 0.45, 0))
	pieces[1]["shape_xf"] = _t(Vector3(-0.30, 0.77, 0))
	pieces[2]["shape_xf"] = _t(Vector3(-0.05, 0.25, 0))
	return {"base": null, "top": top.mesh(), "glow": null, "pieces": pieces, "r": 0.35, "h": 0.95,
		"break_kmh": 5.0, "slow": 0.6, "dmg": 0.0, "solid": true, "sound": ["debris"], "spark": false, "box": Vector2(0.35, 0.95)}


## A botequim's pavement set: a folding tin table painted (red or yellow) with two chairs, a crate
## of empty bottles beside it. Everything scatters.
static func _bar(v: int) -> Dictionary:
	var tin := Color(0.80, 0.16, 0.12) if v == 0 else Color(0.92, 0.72, 0.14)
	var leg := Color(0.30, 0.30, 0.30)
	var table := MB.new()
	table.box(_t(Vector3(0, 0.74, 0)), Vector3(0.72, 0.03, 0.72), tin)
	table.box(_t(Vector3(0, 0.70, 0)), Vector3(0.74, 0.06, 0.74), tin.darkened(0.25))
	for x in [-0.30, 0.30]:
		for z in [-0.30, 0.30]:
			table.box(_t(Vector3(x, 0.36, z)), Vector3(0.03, 0.70, 0.03), leg)
		table.box(_t(Vector3(x, 0.12, 0)), Vector3(0.025, 0.025, 0.60), leg)
	for k in 3:
		table.prism(_t(Vector3(-0.15 + k * 0.14, 0.76, -0.1 + 0.08 * k)), 0.03, 0.025, 0.0, 0.24, 6, Color(0.36, 0.20, 0.08))
	var chair := MB.new()
	chair.box(_t(Vector3(0, 0.45, 0)), Vector3(0.42, 0.03, 0.42), tin)
	chair.box(_t(Vector3(0.20, 0.72, 0), Basis(Vector3.BACK, -0.1)), Vector3(0.03, 0.42, 0.42), tin)
	for x in [-0.18, 0.18]:
		for z in [-0.18, 0.18]:
			chair.box(_t(Vector3(x, 0.22, z)), Vector3(0.025, 0.45, 0.025), leg)
	var crate := MB.new()
	crate.box(_t(Vector3(0, 0.15, 0)), Vector3(0.36, 0.30, 0.50), Color(0.70, 0.18, 0.12) if v == 1 else Color(0.80, 0.62, 0.20))
	for x in 3:
		for z in 4:
			crate.prism(_t(Vector3(-0.11 + x * 0.11, 0.26, -0.18 + z * 0.12)), 0.03, 0.03, 0.0, 0.16, 6, Color(0.36, 0.20, 0.08))
	var top := MB.new()
	_merge(top, table, Transform3D())
	var c1 := _t(Vector3(0, 0, 0.62), Basis(Vector3.UP, PI * 0.5))
	var c2 := _t(Vector3(0.05, 0, -0.64), Basis(Vector3.UP, -PI * 0.5 + 0.3))
	var cr := _t(Vector3(-0.62, 0, 0.30), Basis(Vector3.UP, 0.2))
	_merge(top, chair, c1)
	_merge(top, chair, c2)
	_merge(top, crate, cr)
	var pieces := [_piece(table, Transform3D(), _boxshape(Vector3(0.74, 0.76, 0.74)), 8.0),
		_piece(chair, c1, _boxshape(Vector3(0.45, 0.9, 0.45)), 3.0),
		_piece(chair, c2, _boxshape(Vector3(0.45, 0.9, 0.45)), 3.0),
		_piece(crate, cr, _boxshape(Vector3(0.36, 0.34, 0.5)), 9.0)]
	pieces[0]["shape_xf"] = _t(Vector3(0, 0.38, 0))
	for k in [1, 2]:
		pieces[k]["shape_xf"] = _t(Vector3(0, 0.45, 0))
	pieces[3]["shape_xf"] = _t(Vector3(0, 0.17, 0))
	return {"base": null, "top": top.mesh(), "glow": null, "pieces": pieces, "r": 0.75, "h": 1.0,
		"break_kmh": 2.0, "slow": 0.4, "dmg": 0.0, "solid": false, "sound": ["glass", "debris"], "spark": false}
