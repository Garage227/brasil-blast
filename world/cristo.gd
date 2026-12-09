class_name Cristo
extends RefCounted
## The statue on the Corcovado (2026-12-08, Daniel: "one of the 7 modern wonders, work on it as
## long as it takes"). Built to the real proportions so the silhouette reads at four kilometres:
## an 8 m pedestal with the chapel cornice, a 30 m figure in a long robe with the sash at the
## waist, the arms straight out (28 m tip to tip) with the sleeves hanging in a deep drape
## below them, open hands, the head slightly bowed. Local frame: feet of the pedestal at the
## origin, the figure faces +Z, metres x k. Smooth normals on the figure, flat on the stonework.
## Vertex colour carries how strongly a face takes the floodlights (render/cristo.gdshader).

const STONE := Color(0.88, 0.88, 0.84)        ## soapstone tiles, a little warm grey by day
const PEDESTAL := Color(0.74, 0.73, 0.70)
const PLATFORM := Color(0.42, 0.41, 0.40)     ## the summit terrace, lit only by spill

const H := 38.0                               ## pedestal + figure, before k


static func build(k: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	_stonework(st, k)
	st.set_smooth_group(0)
	_figure(st, k)
	_arms(st, k)
	_head(st, k)
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------- pedestal and terrace

static func _stonework(st: SurfaceTool, k: float) -> void:
	# The summit terrace (spill light only), a step, the pedestal tapering a little with a
	# cornice band where the chapel roof sits, and a plinth for the feet.
	_frustum(st, Vector3(0, -3.0, 0) * k, Vector3(15, 0, 12) * k, Vector3(14, 0, 11) * k, 3.0 * k, PLATFORM)
	_frustum(st, Vector3.ZERO, Vector3(11.0, 0, 11.0) * k, Vector3(10.4, 0, 10.4) * k, 1.0 * k, PEDESTAL)
	_frustum(st, Vector3(0, 1.0, 0) * k, Vector3(8.6, 0, 8.6) * k, Vector3(7.6, 0, 7.6) * k, 5.6 * k, PEDESTAL)
	_frustum(st, Vector3(0, 6.6, 0) * k, Vector3(8.4, 0, 8.4) * k, Vector3(8.4, 0, 8.4) * k, 0.6 * k, PEDESTAL)
	_frustum(st, Vector3(0, 7.2, 0) * k, Vector3(7.0, 0, 6.0) * k, Vector3(6.4, 0, 5.2) * k, 0.8 * k, STONE)


## A box with a smaller top (x/z sizes), flat shaded.
static func _frustum(st: SurfaceTool, base: Vector3, s0: Vector3, s1: Vector3, h: float, col: Color) -> void:
	var b := [Vector3(-s0.x, 0, -s0.z), Vector3(s0.x, 0, -s0.z), Vector3(s0.x, 0, s0.z), Vector3(-s0.x, 0, s0.z)]
	var t := [Vector3(-s1.x, 0, -s1.z), Vector3(s1.x, 0, -s1.z), Vector3(s1.x, 0, s1.z), Vector3(-s1.x, 0, s1.z)]
	for i in 4:
		b[i] = base + b[i] * 0.5
		t[i] = base + t[i] * 0.5 + Vector3.UP * h
	for i in 4:
		var j := (i + 1) % 4
		_q(st, b[j], b[i], t[i], t[j], col)
	_q(st, t[0], t[1], t[2], t[3], col)


# ---------------------------------------------------------------- the robe

## [height above the pedestal top (m), half width, half depth, front bulge]: the robe falls
## almost straight to a slightly flared hem, the sash pinches the waist, the chest and the
## shoulders broaden, then the neck.
const BODY := [
	[0.0, 2.75, 2.05, 0.10], [0.8, 2.70, 2.00, 0.12], [4.0, 2.55, 1.90, 0.18], [8.0, 2.40, 1.82, 0.22],
	[11.5, 2.30, 1.76, 0.22], [13.4, 2.22, 1.70, 0.18], [14.0, 2.32, 1.78, 0.16], [14.6, 2.22, 1.70, 0.18],
	[17.5, 2.45, 1.78, 0.22], [20.5, 2.70, 1.86, 0.20], [22.6, 2.95, 1.88, 0.14], [23.6, 2.95, 1.80, 0.06],
	[24.3, 2.45, 1.55, 0.0], [24.8, 1.20, 1.05, 0.0], [25.4, 0.85, 0.85, 0.0]]
const BASE_Y := 8.0


static func _figure(st: SurfaceTool, k: float) -> void:
	var n := 28
	var rings := []
	for r in BODY:
		var row := []
		for i in n:
			var a := TAU * i / n
			var x := cos(a) * float(r[1])
			var z := sin(a) * float(r[2])
			if z > 0.0:
				z += float(r[3]) * pow(maxf(sin(a), 0.0), 6.0)     # the robe's front fold
			row.append(Vector3(x, BASE_Y + float(r[0]), z) * k)
		rings.append(row)
	for j in rings.size() - 1:
		for i in n:
			var i1 := (i + 1) % n
			_q(st, rings[j][i1], rings[j][i], rings[j + 1][i], rings[j + 1][i1], STONE)
	_cap(st, rings[rings.size() - 1], Vector3(0, BASE_Y + 25.6, 0) * k, false)


# ---------------------------------------------------------------- arms, sleeves, hands

## [x from the centre (m), top, bottom, half depth]: the arm level with the shoulders, the
## sleeve hanging in a deep drape that narrows toward the wrist, then the open hand, flat
## and upright, palm to the front, the fingers drooping a touch.
const ARM := [
	[1.9, 24.2, 15.8, 1.25], [3.2, 24.3, 17.4, 1.10], [5.0, 24.2, 19.2, 0.95], [7.0, 24.05, 20.9, 0.82],
	[9.0, 23.9, 22.0, 0.70], [10.2, 23.8, 22.5, 0.62], [10.5, 23.55, 22.75, 0.40], [11.0, 23.65, 22.55, 0.30],
	[12.4, 23.70, 22.35, 0.22], [13.4, 23.50, 22.30, 0.18], [14.0, 23.15, 22.45, 0.12]]


static func _arms(st: SurfaceTool, k: float) -> void:
	for side in [-1.0, 1.0]:
		var n := 12
		var rings := []
		for r in ARM:
			var row := []
			var top := float(r[1])
			var bot := float(r[2])
			var cy := (top + bot) * 0.5
			var hy := (top - bot) * 0.5
			var hz := float(r[3])
			for i in n:
				var a := TAU * i / n
				# Squarish section (superellipse), rounder on top where the arm is.
				var cy_ := cos(a)
				var sz_ := sin(a)
				var py := cy + hy * signf(cy_) * pow(absf(cy_), 0.55)
				var pz := hz * signf(sz_) * pow(absf(sz_), 0.6)
				row.append(Vector3(side * float(r[0]), BASE_Y + py, pz) * k)
			rings.append(row)
		for j in rings.size() - 1:
			for i in n:
				var i1 := (i + 1) % n
				if side > 0.0:
					_q(st, rings[j][i], rings[j][i1], rings[j + 1][i1], rings[j + 1][i], STONE)
				else:
					_q(st, rings[j][i1], rings[j][i], rings[j + 1][i], rings[j + 1][i1], STONE)
		var tip: Array = rings[rings.size() - 1]
		var c := Vector3.ZERO
		for v in tip:
			c += v
		_cap(st, tip, c / tip.size() + Vector3(side * 0.15, 0, 0) * k, side < 0.0)


# ---------------------------------------------------------------- head

static func _head(st: SurfaceTool, k: float) -> void:
	# Head and the hair to the shoulders: an egg, bowed forward a little.
	var c := Vector3(0, BASE_Y + 27.2, 0.25)
	var rad := Vector3(1.25, 1.85, 1.40)
	var bow := Basis(Vector3.RIGHT, 0.22)
	var nu := 20
	var nv := 12
	var pts := []
	for j in nv + 1:
		var th := PI * float(j) / nv
		var row := []
		for i in nu:
			var ph := TAU * float(i) / nu
			var v := Vector3(sin(th) * cos(ph) * rad.x, cos(th) * rad.y, sin(th) * sin(ph) * rad.z)
			if v.y < 0.0:
				v.x *= 1.0 + 0.25 * (-v.y / rad.y)              # hair falling to the shoulders
			row.append((c + bow * v) * k)
		pts.append(row)
	for j in nv:
		for i in nu:
			var i1 := (i + 1) % nu
			_q(st, pts[j][i], pts[j][i1], pts[j + 1][i1], pts[j + 1][i], STONE)


# ---------------------------------------------------------------- helpers

static func _q(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for v in [a, b, c, a, c, d]:
		st.set_color(col)
		st.add_vertex(v)


static func _cap(st: SurfaceTool, ring: Array, c: Vector3, flip: bool) -> void:
	for i in ring.size():
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % ring.size()]
		for v in ([a, c, b] if flip else [a, b, c]):
			st.set_color(STONE)
			st.add_vertex(v)
