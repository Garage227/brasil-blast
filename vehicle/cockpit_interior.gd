class_name CockpitInterior
extends Node3D
## The full cockpit for the player's car, seen only by the cockpit camera (visual layer 4):
## dashboard with a wood strip, binnacle with live speedometer and tachometer, centre gauges,
## radio, steering column and a three-spoke wheel that turns with the front wheels, console and
## gear lever, door cards, passenger seat, pillars, headliner, sun visors and mirror.
## Left-hand drive; the driver's eye is CarCameras.cockpit_eye. Invented badge only.

const LAYER := 4
const _OPALA := preload("res://art/opala_art.gd")
## Look-dev only (tools/car_lab.gd sets it; the game leaves it at 0): 1 = shell fitted to the car's
## own windscreen and roof, swept dash, three-dial binnacle, smooth normals (style A);
## 2 = the same shell in clean flat facets (style B). Nothing in the game uses it until approved.
static var lookdev := 0
const EYE := Vector3(-0.38, 0.74, 0.15)     ## CarCameras.cockpit_eye (relative to CoM)
const WHEEL_RATIO := 9.0            ## steering wheel turns per front-wheel angle (visual)
const SPEEDO_MAX := 200.0
const TACHO_MAX := 6000.0

var vehicle: BBVehicle
var wheel_spin: Node3D
var mirror_textures := {}   ## set by CarCameras: "centre", "left", "right" live mirror views
var speedo_needle: Node3D
var tacho_needle: Node3D
var _st: SurfaceTool
var _sts := {}              ## "key|colour" -> SurfaceTool; one material per texture and colour
var _tints := {}            ## "key|colour" -> [texture key, colour]
var _key := "vinyl"         ## texture the following boxes are painted with
var _wheel_angle := 0.0
var figa: Node3D            ## the good-luck charm under the mirror, swings with the car
var _figa_v := Vector2.ZERO
var _last_vel := Vector3.ZERO

var VINYL := Color(0.09, 0.08, 0.07)
var PAD := Color(0.13, 0.11, 0.09)
var WOOD := Color(1, 1, 1)
const CHROME := Color(0.70, 0.70, 0.66)
var TRIM := Color(0.26, 0.14, 0.08)
var HEADLINER := Color(0.62, 0.58, 0.50)
const BLACK := Color(0.04, 0.04, 0.04)
var SEAT := Color(0.11, 0.10, 0.09)
var CARPET := Color(0.16, 0.13, 0.11)
var _theme := {}


## Switch the texture the following boxes are painted with.
func _use(key: String) -> void:
	_key = key


## The SurfaceTool for the current texture in this colour. Colour lives on the material (a
## tint uniform), not in vertex colours, so the cockpit looks the same on every GPU.
func _pick(col: Color) -> SurfaceTool:
	var id := _key + "|" + col.to_html(false)
	if not _sts.has(id):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_color(col)          # every vertex carries a colour, so later set_color calls agree
		_sts[id] = st
		_tints[id] = [_key, col]
	_st = _sts[id]
	return _st


func _ready() -> void:
	# The hero Opala (2026-12-18, approved look-dev): the look-dev cockpit's dials and wheel, fitted
	# to the Blender car's modelled interior, which replaces this script's shell and dash.
	var opala := vehicle != null and vehicle.has_meta("opala")
	var was := lookdev
	if opala:
		lookdev = 1
	_build()
	lookdev = was
	if opala:
		_OPALA.fit_cockpit(self, vehicle, EYE - Vector3(0, _OPALA.EYE_DROP, 0))


func _build() -> void:
	name = "CockpitInterior"
	var g := -vehicle.tuning.com_height
	_theme = InteriorPaint.theme(vehicle.model_kind, vehicle.body_color)
	VINYL = _theme.vinyl
	PAD = _theme.pad
	TRIM = _theme.trim
	HEADLINER = _theme.headliner
	SEAT = _theme.seat
	CARPET = _theme.carpet
	var paint: Color = _theme.pillar
	_use("vinyl")
	# Dashboard: face, padded top, veneer strip, glovebox, radio.
	if lookdev == 0:
		_box(Vector3(0, g + 0.76, -0.82), Vector3(1.62, 0.34, 0.40), VINYL)
		_box(Vector3(0, g + 0.935, -0.76), Vector3(1.62, 0.05, 0.34), PAD, Basis(Vector3.RIGHT, deg_to_rad(-6)))
		_box(Vector3(0, g + 0.585, -0.635), Vector3(1.58, 0.03, 0.05), PAD)          # lower lip of the dash
	else:
		_ld_shell(g)
	match str(_theme.strip):
		"wood":
			_use("wood")
			_box(Vector3(0.05, g + 0.80, -0.618), Vector3(1.40, 0.07, 0.01), WOOD)
		"alu":
			_use("alu")
			_box(Vector3(0.05, g + 0.80, -0.618), Vector3(1.40, 0.07, 0.01), WOOD)
		_:
			_use("flat")
			_box(Vector3(0.05, g + 0.80, -0.618), Vector3(1.40, 0.07, 0.01), vehicle.body_color)
	_use("flat")
	_box(Vector3(0.05, g + 0.837, -0.615), Vector3(1.40, 0.006, 0.012), CHROME)
	_box(Vector3(0.05, g + 0.763, -0.615), Vector3(1.40, 0.006, 0.012), CHROME)
	_use("vinyl")
	_box(Vector3(0.42, g + 0.68, -0.618), Vector3(0.40, 0.12, 0.012), PAD)       # glovebox lid
	_use("flat")
	_box(Vector3(0.42, g + 0.715, -0.609), Vector3(0.06, 0.015, 0.01), CHROME)
	_box(Vector3(0.0, g + 0.69, -0.618), Vector3(0.24, 0.06, 0.014), Color(0.2, 0.2, 0.19))
	# Gauge hood over the speedometer and tachometer.
	if lookdev == 0:
		_hood(g)
	# Centre gauges (fuel, temperature).
	for x in ([-0.05, 0.06] if lookdev == 0 else []):
		_disc(Vector3(x, g + 0.865, -0.607), 0.032, Color(0.80, 0.76, 0.62), CHROME, 5)
		_use("flat")
		_box(Vector3(x + 0.008, g + 0.869, -0.603), Vector3(0.022, 0.004, 0.002), Color(0.75, 0.08, 0.05), Basis(Vector3.BACK, 0.5))
	# Steering column with its shroud.
	_use("flat")
	if lookdev == 0:
		_beam(Vector3(-0.38, g + 0.70, -0.66), Vector3(-0.38, g + 0.86, -0.38), 0.06, BLACK)
		_beam(Vector3(-0.38, g + 0.72, -0.64), Vector3(-0.38, g + 0.79, -0.52), 0.10, VINYL.darkened(0.3))
	else:
		# Column up to the raised wheel (look-dev: wheel centre g+0.95, facing the eye).
		_beam(Vector3(-0.38, g + 0.74, -0.66), Vector3(-0.38, g + 0.93, -0.37), 0.055, BLACK)
		_beam(Vector3(-0.38, g + 0.76, -0.64), Vector3(-0.38, g + 0.85, -0.49), 0.10, VINYL.darkened(0.3))
	# Footwell: firewall, carpeted floor and tunnel, pedals.
	_use("carpet")
	_box(Vector3(0, g + 0.44, -0.96), Vector3(1.62, 0.30, 0.04), CARPET)
	_box(Vector3(0, g + 0.30, 0.10), Vector3(1.62, 0.02, 2.20), CARPET)
	_box(Vector3(0, g + 0.42, -0.20), Vector3(0.30, 0.24, 1.50), CARPET)
	_use("flat")
	for px in [-0.52, -0.40, -0.27]:
		_beam(Vector3(px, g + 0.58, -0.86), Vector3(px, g + 0.42, -0.78), 0.015, BLACK)
		_box(Vector3(px, g + 0.42, -0.77), Vector3(0.07 if px > -0.5 else 0.10, 0.06, 0.012), CHROME.darkened(0.3), Basis(Vector3.RIGHT, deg_to_rad(-30)))
	# Console and gear lever on the tunnel.
	_use("vinyl")
	if lookdev == 0:
		_box(Vector3(0, g + 0.66, -0.30), Vector3(0.32, 0.22, 0.80), VINYL)
	else:
		_box(Vector3(0, g + 0.66, -0.20), Vector3(0.32, 0.22, 0.60), VINYL)   # clears the switch box mount
	_use("flat")
	_box(Vector3(0, g + 0.775, -0.10), Vector3(0.12, 0.01, 0.12), BLACK)
	_beam(Vector3(0, g + 0.78, -0.10), Vector3(0.0, g + 0.98, -0.16), 0.018, CHROME)
	_box(Vector3(0, g + 0.995, -0.165), Vector3(0.05, 0.05, 0.05), BLACK)
	# Doors, floor to sill: pleated card, carpeted kick strip, armrest, painted sill, chrome
	# handle and window crank.
	for side in [-1.0, 1.0]:
		var x: float = side * 0.80
		_use("pleats")
		_box(Vector3(x, g + 0.69, 0.20), Vector3(0.06, 0.50, 1.90), TRIM)
		_use("carpet")
		_box(Vector3(x - side * 0.002, g + 0.36, 0.20), Vector3(0.065, 0.16, 1.90), CARPET)
		_use("vinyl")
		_box(Vector3(x - side * 0.045, g + 0.76, 0.40), Vector3(0.08, 0.05, 0.50), PAD)
		_box(Vector3(x - side * 0.002, g + 0.935, 0.20), Vector3(0.065, 0.02, 1.90), PAD)
		_use("flat")
		_box(Vector3(x, g + 0.955, 0.20), Vector3(0.09, 0.025, 1.90), paint)
		_box(Vector3(x - side * 0.035, g + 0.84, -0.05), Vector3(0.02, 0.03, 0.12), CHROME)
		_box(Vector3(x - side * 0.04, g + 0.66, 0.05), Vector3(0.015, 0.015, 0.09), CHROME)
		_box(Vector3(x - side * 0.05, g + 0.66, 0.09), Vector3(0.03, 0.03, 0.03), BLACK)
	# Passenger seat (the driver's own is under the camera): pleated bucket with piping.
	_use("pleats")
	_box(Vector3(0.38, g + 0.52, 0.40), Vector3(0.50, 0.12, 0.50), SEAT)
	_box(Vector3(0.38, g + 0.88, 0.68), Vector3(0.50, 0.66, 0.10), SEAT, Basis(Vector3.RIGHT, deg_to_rad(10)))
	_use("vinyl")
	for sx in [-0.25, 0.25]:
		_box(Vector3(0.38 + sx, g + 0.88, 0.675), Vector3(0.03, 0.68, 0.12), SEAT.darkened(0.3), Basis(Vector3.RIGHT, deg_to_rad(10)))
	_box(Vector3(0.38, g + 1.28, 0.76), Vector3(0.30, 0.12, 0.10), SEAT.darkened(0.15))   # headrest
	if lookdev == 0:
		_use("flat")
		# A-pillars, header, B-pillars and roof rails, in body colour.
		for side in [-1.0, 1.0]:
			_beam(Vector3(side * 0.70, g + 0.90, -0.95), Vector3(side * 0.66, g + 1.45, -0.44), 0.07, paint)
			_beam(Vector3(side * 0.76, g + 0.95, 0.75), Vector3(side * 0.70, g + 1.46, 0.60), 0.09, paint)
			_beam(Vector3(side * 0.67, g + 1.455, -0.44), Vector3(side * 0.70, g + 1.46, 0.62), 0.06, paint)
		_box(Vector3(0, g + 1.46, -0.43), Vector3(1.44, 0.05, 0.10), paint)
		# Headliner with its stitched roof bows and a dome lamp.
		_use("headliner")
		_box(Vector3(0, g + 1.49, 0.15), Vector3(1.40, 0.02, 1.20), HEADLINER)
		_use("flat")
		for bz in [-0.20, 0.06, 0.32, 0.58]:
			_box(Vector3(0, g + 1.4785, bz), Vector3(1.38, 0.004, 0.012), HEADLINER.darkened(0.22))
		_box(Vector3(0, g + 1.476, 0.40), Vector3(0.16, 0.012, 0.08), CHROME)
		_box(Vector3(0, g + 1.472, 0.40), Vector3(0.14, 0.006, 0.06), Color(0.95, 0.90, 0.72))
		# Sun visors folded up against the headliner, on chrome rods, with the mirror stalk.
		for side in [-1.0, 1.0]:
			_visor(Vector3(side * 0.40, g + 1.474, -0.29), side)
		_beam(Vector3(0.0, g + 1.48, -0.42), Vector3(0.0, g + 1.44, -0.42), 0.02, BLACK)
		# A saint's card tucked in the driver's visor.
		_box(Vector3(-0.28, g + 1.4655, -0.29), Vector3(0.045, 0.004, 0.06), Color(0.25, 0.36, 0.62))
		_box(Vector3(-0.28, g + 1.463, -0.29), Vector3(0.022, 0.004, 0.028), Color(0.85, 0.72, 0.35))
	_use("flat")
	_box(Vector3(0.30, g + 0.905, -0.585), Vector3(0.32, 0.13, 0.02), Color(0.06, 0.06, 0.06), Basis(Vector3.RIGHT, deg_to_rad(-15)))
	for bx in [0.16, 0.44]:
		_box(Vector3(bx, g + 0.905, -0.566), Vector3(0.012, 0.012, 0.004), CHROME, Basis(Vector3.RIGHT, deg_to_rad(-15)))
	for id in _sts:
		var mi := MeshInstance3D.new()
		(_sts[id] as SurfaceTool).generate_normals()
		mi.mesh = (_sts[id] as SurfaceTool).commit()
		mi.material_override = InteriorPaint.material(_tints[id][0], _tints[id][1])
		mi.layers = LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_decal("radio", Vector3(0.0, g + 0.69, -0.6105), Vector2(0.22, 0.055))
	# Bolted-on armament panel right of centre, tilted toward the driver: weapons, armour, compass.
	var dp := DashPanel.new()
	dp.vehicle = vehicle
	dp.layer_mask = LAYER
	dp.position = Vector3(0.30, g + 0.905, -0.568)
	dp.basis = Basis(Vector3.RIGHT, deg_to_rad(-15))
	add_child(dp)
	_figa(g)
	if lookdev > 0:
		figa.position = _ld_mirror_at + Vector3(0.0, -0.045, -0.01)
	# Door mirror: chrome housing on a stalk outside the quarter-light, live glass facing the driver.
	if not mirror_textures.is_empty():
		_mirrors(g)
	# Live gauges.
	if lookdev == 0:
		speedo_needle = _gauge(Vector3(-0.50, g + 0.96, -0.593), 0.066, 2.0, "speedo")
		tacho_needle = _gauge(Vector3(-0.26, g + 0.96, -0.593), 0.066, vehicle.tuning.redline_rpm / TACHO_MAX, "tacho")
	else:
		_ld_gauges(g)
	# Steering wheel: tilted to face the driver, spins about its own axis.
	var tilt := Node3D.new()
	tilt.position = Vector3(-0.38, g + 0.87, -0.36)
	tilt.basis = Basis(Vector3.RIGHT, deg_to_rad(-27))
	if lookdev > 0:
		# Higher, and square to the driver's eye, so it reads round (Daniel 2026-12-17: "low,
		# perspective makes it look oval"). The dials show through its upper half.
		tilt.position = Vector3(-0.38, g + 0.95, -0.34)
		tilt.basis = Basis.looking_at((tilt.position - EYE).normalized(), Vector3.UP)   # +Z (the wheel face) to the eye
	add_child(tilt)
	wheel_spin = Node3D.new()
	tilt.add_child(wheel_spin)
	wheel_spin.add_child(_wheel_mesh() if lookdev == 0 else _ld_wheel())
	if lookdev > 0:
		_ld_commit()


func _setup(mi: MeshInstance3D) -> void:
	mi.material_override = RetroMaterials.vertex_colour()
	mi.layers = LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	if vehicle == null:
		return
	var target := vehicle.steer_angle * WHEEL_RATIO
	_wheel_angle = lerpf(_wheel_angle, target, clampf(delta * 25.0, 0.0, 1.0))
	wheel_spin.rotation.z = -_wheel_angle
	speedo_needle.rotation.z = _needle(absf(vehicle.kmh()) / SPEEDO_MAX)
	if figa and delta > 0.0:
		# Pendulum driven by the car's acceleration in its own frame.
		var vel := vehicle.linear_velocity
		var acc := vehicle.global_transform.basis.inverse() * ((vel - _last_vel) / delta)
		_last_vel = vel
		var swing := Vector2(clampf(acc.z * 0.04, -0.7, 0.7), clampf(-acc.x * 0.04, -0.7, 0.7))
		_figa_v += ((swing - Vector2(figa.rotation.x, figa.rotation.z)) * 40.0 - _figa_v * 4.0) * delta
		figa.rotation.x += _figa_v.x * delta
		figa.rotation.z += _figa_v.y * delta
	tacho_needle.rotation.z = _needle(vehicle.engine_rpm / TACHO_MAX)


func _needle(f: float) -> float:
	return deg_to_rad(135.0 - 270.0 * clampf(f, 0.0, 1.0))


# ---------------------------------------------------------------- builders

func _box(c: Vector3, size: Vector3, col: Color, b := Basis()) -> void:
	_obox(_pick(col), Transform3D(b, c), size, col)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [a, b, c, a, c, d]:
		st.add_vertex(v)


## Gauge hood: a padded twin-pod cowl over the speedometer and tachometer. Its top rises from
## the dash pad in two humps, a light piped lip overhangs the dials, and a black face plate
## sits behind them, so it reads as one moulded binnacle rather than a box.
func _hood(g: float) -> void:
	var cx := -0.38
	var base := g + 0.875
	var zf := -0.565        # lip, in front of the dial faces (-0.593)
	var zb := -0.80         # back edge, sunk into the dash pad
	var zi := -0.598        # face plate, just behind the dials
	var n := 28
	var outer: Array[Vector2] = []
	var inner: Array[Vector2] = []
	for i in n + 1:
		var dx := lerpf(-0.27, 0.27, float(i) / n)
		var s := 0.0
		for pc in [-0.12, 0.12]:
			var u: float = (dx - pc) / 0.15
			s = maxf(s, sqrt(maxf(0.0, 1.0 - u * u)))
		var h := 0.18 * s
		outer.append(Vector2(cx + dx, base + h))
		inner.append(Vector2(cx + dx, base + maxf(0.0, h - 0.024)))
	_use("vinyl")
	var top := _pick(PAD)
	for i in n:
		var a := outer[i]
		var b := outer[i + 1]
		_quad(top, Vector3(a.x, a.y, zf), Vector3(b.x, b.y, zf),
			Vector3(b.x, base + (b.y - base) * 0.35, zb), Vector3(a.x, base + (a.y - base) * 0.35, zb))
	_use("flat")
	var lip := _pick(PAD.lightened(0.22))
	var dark := _pick(BLACK)
	for i in n:
		var a := outer[i]
		var b := outer[i + 1]
		var ai := inner[i]
		var bi := inner[i + 1]
		_quad(lip, Vector3(a.x, a.y, zf), Vector3(b.x, b.y, zf), Vector3(bi.x, bi.y, zf), Vector3(ai.x, ai.y, zf))
		_quad(dark, Vector3(ai.x, ai.y, zf), Vector3(bi.x, bi.y, zf), Vector3(bi.x, bi.y, zi), Vector3(ai.x, ai.y, zi))
		_quad(dark, Vector3(ai.x, ai.y, zi), Vector3(bi.x, bi.y, zi), Vector3(bi.x, base, zi), Vector3(ai.x, base, zi))
	# Chin under the dials, closing the hood onto the dash face.
	_box(Vector3(cx, base - 0.006, (zf + -0.62) * 0.5), Vector3(0.54, 0.012, 0.62 + zf + 0.002), PAD)
	_use("vinyl")
	_box(Vector3(cx, base - 0.03, -0.60), Vector3(0.54, 0.05, 0.04), PAD)


## A sun visor folded up flat under the headliner: padded panel with clipped corners, a
## piped edge, and the chrome rod it swings on along the windscreen side.
func _visor(c: Vector3, side: float) -> void:
	var w := 0.40
	var d := 0.12
	var k := 0.03
	var pts: Array[Vector2] = [Vector2(-w / 2 + k, -d / 2), Vector2(w / 2 - k, -d / 2), Vector2(w / 2, -d / 2 + k),
		Vector2(w / 2, d / 2 - k), Vector2(w / 2 - k, d / 2), Vector2(-w / 2 + k, d / 2), Vector2(-w / 2, d / 2 - k), Vector2(-w / 2, -d / 2 + k)]
	_use("vinyl")
	var body := _pick(HEADLINER.darkened(0.28))     # in the windscreen's shadow; a bright visor pulled the eye up
	var y0 := c.y - 0.008
	var y1 := c.y + 0.008
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		_quad(body, Vector3(c.x + a.x, y0, c.z + a.y), Vector3(c.x + b.x, y0, c.z + b.y), Vector3(c.x + b.x, y1, c.z + b.y), Vector3(c.x + a.x, y1, c.z + a.y))
		for v in [Vector3(c.x, y0, c.z), Vector3(c.x + a.x, y0, c.z + a.y), Vector3(c.x + b.x, y0, c.z + b.y)]:
			body.add_vertex(v)
	# Stitching: a thin darker line inset round the face.
	_use("flat")
	var sc := HEADLINER.darkened(0.30)
	_box(Vector3(c.x, y0 - 0.001, c.z - d / 2 + 0.018), Vector3(w - 0.07, 0.002, 0.004), sc)
	_box(Vector3(c.x, y0 - 0.001, c.z + d / 2 - 0.018), Vector3(w - 0.07, 0.002, 0.004), sc)
	for e in [-1.0, 1.0]:
		_box(Vector3(c.x + e * (w / 2 - 0.018), y0 - 0.001, c.z), Vector3(0.004, 0.002, d - 0.07), sc)
	_use("flat")
	_beam(Vector3(c.x - side * 0.17, c.y - 0.004, c.z - d / 2 - 0.01), Vector3(c.x + side * 0.24, c.y - 0.004, c.z - d / 2 - 0.01), 0.012, CHROME)
	_box(Vector3(c.x + side * 0.25, c.y + 0.002, c.z - d / 2 - 0.01), Vector3(0.03, 0.02, 0.03), CHROME.darkened(0.25))
	_box(Vector3(c.x - side * 0.19, c.y + 0.004, c.z - d / 2 - 0.01), Vector3(0.025, 0.012, 0.025), BLACK)


static func _obox(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var p := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	st.set_color(col)
	for f in [[0, 3, 2, 1], [4, 5, 6, 7], [0, 4, 7, 3], [1, 2, 6, 5], [3, 7, 6, 2], [0, 1, 5, 4]]:
		var a: Vector3 = xf * p[f[0]]
		var b: Vector3 = xf * p[f[1]]
		var cc: Vector3 = xf * p[f[2]]
		var d: Vector3 = xf * p[f[3]]
		for v in [a, b, cc, a, cc, d]:
			st.add_vertex(v)


## A square-section bar between two points.
func _beam(a: Vector3, b: Vector3, w: float, col: Color) -> void:
	var dir := (b - a)
	var up := Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.BACK
	var basis := Basis.looking_at(dir.normalized(), up)
	_obox(_pick(col), Transform3D(basis, (a + b) * 0.5), Vector3(w, w, dir.length()), col)


## A flat round gauge face facing the driver (+Z), with a chrome bezel and tick marks.
func _disc(c: Vector3, r: float, face: Color, bezel: Color, ticks := 0) -> void:
	var seg := 12
	_use("flat")
	var bz := _pick(bezel)
	var fc := _pick(face)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		for v in [c + Vector3(0, 0, -0.002), c + Vector3(cos(a0), sin(a0), 0) * r * 1.15 + Vector3(0, 0, -0.002), c + Vector3(cos(a1), sin(a1), 0) * r * 1.15 + Vector3(0, 0, -0.002)]:
			bz.add_vertex(v)
		for v in [c, c + Vector3(cos(a1), sin(a1), 0) * r, c + Vector3(cos(a0), sin(a0), 0) * r]:
			fc.add_vertex(v)
	for i in ticks:
		var ang := deg_to_rad(225.0 - 270.0 * i / float(ticks - 1))
		var d := Vector3(cos(ang), sin(ang), 0)
		_obox(_pick(Color(0.08, 0.08, 0.08)), Transform3D(Basis(Vector3.BACK, ang), c + d * r * 0.85 + Vector3(0, 0, 0.002)), Vector3(r * 0.25, 0.006, 0.002), Color(0.08, 0.08, 0.08))


## Live mirrors: the rear-view on its stalk under the header, and a door mirror each side
## on a stalk outside the quarter-light. Each glass faces the driver's eye.
func _mirrors(g: float) -> void:
	var eye := Vector3(-0.38, g + 1.24, 0.15)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glasses := []
	# [texture key, centre, glass size, housing colour]
	var spots := [["centre", Vector3(-0.04, g + 1.40, -0.43), Vector2(0.25, 0.066), BLACK],
		["left", Vector3(-1.02, g + 0.98, -0.74), Vector2(0.18, 0.112), CHROME],
		["right", Vector3(1.02, g + 0.98, -0.74), Vector2(0.18, 0.112), CHROME]]
	for spot in spots:
		var tex: Texture2D = mirror_textures.get(spot[0])
		if tex == null:
			continue
		var c: Vector3 = spot[1]
		var gs: Vector2 = spot[2]
		var b := Basis.looking_at((c - eye).normalized(), Vector3.UP)   # +Z faces the driver
		_obox(st, Transform3D(b, c - b.z * 0.03), Vector3(gs.x + 0.03, gs.y + 0.025, 0.05), spot[3])
		_obox(st, Transform3D(b, c - b.z * 0.012), Vector3(gs.x + 0.01, gs.y + 0.008, 0.012), BLACK)
		if spot[0] != "centre":
			# Stalk from the door to the back of the housing, kept behind the glass and below
			# the driver's sight line so it never crosses the mirror face.
			var sx := signf(c.x)
			var root := Vector3(sx * 0.84, g + 0.94, -0.80)
			var tip := c - b.z * 0.06 - Vector3(0, 0.02, 0)
			var dir := tip - root
			var sb := Basis.looking_at(dir.normalized(), Vector3.UP)
			_obox(st, Transform3D(sb, (root + tip) * 0.5), Vector3(0.025, 0.02, dir.length()), CHROME)
			_obox(st, Transform3D(Basis(), root), Vector3(0.04, 0.05, 0.08), BLACK)
		glasses.append([tex, Transform3D(b, c + b.z * 0.002), gs])
	st.generate_normals()
	var housing := MeshInstance3D.new()
	housing.mesh = st.commit()
	_setup(housing)
	add_child(housing)
	for gl in glasses:
		var glass := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = gl[2]
		glass.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = gl[0]
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR    # live mirror view, now full-res
		m.uv1_scale = Vector3(-1, 1, 1)          # mirrors flip left-right
		m.uv1_offset = Vector3(1, 0, 0)
		m.albedo_color = Color(0.92, 0.94, 0.97)
		glass.material_override = m
		glass.transform = gl[1]
		glass.layers = LAYER
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(glass)


## A backlit dial: cream face (emissive so it reads at night and at low res), chrome bezel,
## 21 dark ticks (long majors), red ticks past `red_from`, red needle with a black cap.
func _gauge(c: Vector3, r: float, red_from := 2.0, dial := "", parent: Node3D = null) -> Node3D:
	if parent == null:
		parent = self
	var face := SurfaceTool.new()
	face.begin(Mesh.PRIMITIVE_TRIANGLES)
	face.set_color(Color.WHITE)
	var trim := SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 20
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := Vector3(cos(a0), sin(a0), 0)
		var d1 := Vector3(cos(a1), sin(a1), 0)
		for v in [c, c + d1 * r, c + d0 * r]:
			face.add_vertex(v)
		trim.set_color(CHROME)
		var z := Vector3(0, 0, 0.003)
		for v in [c + d0 * r + z, c + d1 * r + z, c + d1 * r * 1.16 + z, c + d0 * r + z, c + d1 * r * 1.16 + z, c + d0 * r * 1.16 + z]:
			trim.add_vertex(v)
	var n := 0 if dial != "" else 21
	for i in n:
		var f := i / float(n - 1)
		var ang := deg_to_rad(225.0 - 270.0 * f)
		var d := Vector3(cos(ang), sin(ang), 0)
		var major := i % 2 == 0
		var len := r * (0.26 if major else 0.14)
		var col := Color(0.75, 0.06, 0.04) if f >= red_from else Color(0.06, 0.06, 0.07)
		_obox(trim, Transform3D(Basis(Vector3.BACK, ang), c + d * (r * 0.93 - len * 0.5) + Vector3(0, 0, 0.002)),
			Vector3(len, 0.0065 if major else 0.004, 0.002), col)
	# Black hub cap, drawn over the needle root.
	_obox(trim, Transform3D(Basis(), c + Vector3(0, 0, 0.008)), Vector3(r * 0.18, r * 0.18, 0.003), Color(0.05, 0.05, 0.05))
	var pairs := [[trim, RetroMaterials.vertex_colour()]]
	if dial == "":
		pairs.append([face, RetroMaterials.solid(Color(0.93, 0.89, 0.74), 0.55)])
	else:
		_decal(dial, c, Vector2(r, r) * 2.0, 0.55, parent)
	for pair in pairs:
		var mi := MeshInstance3D.new()
		mi.mesh = pair[0].commit()
		mi.layers = LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		mi.material_override = pair[1]
	var pivot := Node3D.new()
	pivot.position = c + Vector3(0, 0, 0.005)
	parent.add_child(pivot)
	var needle := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.007, r * 0.95, 0.002)
	needle.mesh = bm
	needle.position = Vector3(0, r * 0.38, 0)
	needle.material_override = RetroMaterials.solid(Color(0.92, 0.10, 0.05), 0.9)
	needle.layers = LAYER
	needle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(needle)
	return pivot


## Three-spoke wheel: black rim, brushed spokes, hub with an invented badge, yellow top marker.
func _wheel_mesh() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := 0.165
	var seg := 18
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := Vector3(cos(a0), sin(a0), 0) * r
		var p1 := Vector3(cos(a1), sin(a1), 0) * r
		var mid := (p0 + p1) * 0.5
		var d := (p1 - p0)
		var b := Basis(Vector3.BACK, atan2(d.y, d.x))
		_obox(st, Transform3D(b, mid), Vector3(d.length() + 0.01, 0.03, 0.035), Color(0.06, 0.05, 0.05))
	for ang in [0.0, PI, -PI * 0.5]:
		var dir := Vector3(cos(ang), sin(ang), 0)
		_obox(st, Transform3D(Basis(Vector3.BACK, ang), dir * r * 0.5 + Vector3(0, 0, 0.01)), Vector3(r * 0.95, 0.035, 0.012), Color(0.55, 0.55, 0.52))
	_obox(st, Transform3D(Basis(), Vector3(0, 0, 0.012)), Vector3(0.10, 0.09, 0.05), Color(0.08, 0.08, 0.08))
	_obox(st, Transform3D(Basis(), Vector3(0, 0, 0.04)), Vector3(0.03, 0.02, 0.004), Color(0.9, 0.72, 0.2))
	_obox(st, Transform3D(Basis(), Vector3(0, r, 0.004)), Vector3(0.022, 0.034, 0.038), Color(0.85, 0.70, 0.15))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	_setup(mi)
	return mi


## A painted face (dial, radio) on a quad facing the driver (+Z), lit a little from behind.
func _decal(key: String, c: Vector3, size: Vector2, glow := 0.15, parent: Node3D = null) -> void:
	var q := QuadMesh.new()
	q.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_texture = InteriorPaint.texture(key)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.emission_enabled = true
	m.emission_texture = m.albedo_texture
	m.emission_energy_multiplier = glow
	mi.material_override = m
	mi.position = c
	mi.layers = LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else self).add_child(mi)


## A figa (the clenched-fist good-luck charm) hanging on a cord from the mirror stalk.
## Hung from under the housing on its windscreen side (Daniel 2026-12-10): pivoted at the
## glass centre, its cord ran up across the mirror face from the driver's seat.
func _figa(g: float) -> void:
	figa = Node3D.new()
	figa.position = Vector3(-0.04, g + 1.355, -0.475)
	figa.scale = Vector3.ONE * 0.6
	add_child(figa)
	# Garage vanity (Gun Art Bible v1): another charm replaces the figa when one is chosen.
	var vid := Vanity.choice("charm")
	if vid != "charm_figa":
		var vm := VanityArt.charm_mesh(vid)
		if vm:
			figa.scale = Vector3.ONE * 0.85
			var vmi := MeshInstance3D.new()
			vmi.mesh = vm
			figa.add_child(vmi)
			return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_obox(st, Transform3D(Basis(), Vector3(0, -0.05, 0)), Vector3(0.004, 0.10, 0.004), Color(0.75, 0.10, 0.06))
	_obox(st, Transform3D(Basis(), Vector3(0, -0.115, 0)), Vector3(0.026, 0.034, 0.022), Color(0.45, 0.06, 0.04))
	_obox(st, Transform3D(Basis(), Vector3(0.004, -0.09, 0.006)), Vector3(0.012, 0.014, 0.012), Color(0.45, 0.06, 0.04))
	_obox(st, Transform3D(Basis(), Vector3(0, -0.098, 0)), Vector3(0.03, 0.006, 0.026), Color(0.85, 0.68, 0.25))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	_setup(mi)
	figa.add_child(mi)


# ---------------------------------------------------------------- look-dev shell (car_lab only)
# Fitted to the car's own windscreen and roof (its CarSpecs spec, through the Model's fit
# transform), so no pillar or header floats inside or above the glass. Style A (lookdev 1) uses
# finer sections and smooth normals with crisp creases (smooth groups); style B (lookdev 2) the
# same shapes in a few clean flat facets.

var _ld := {}                    ## "key|colour|group" -> [SurfaceTool, key, colour]
var _ld_group := 0
var _spec: Dictionary
var _mx := Transform3D()
var _ld_mirror_at := Vector3.ZERO
var _ld_cy := 0.0


func _lpick(key: String, col: Color) -> SurfaceTool:
	var id := "%s|%s|%d" % [key, col.to_html(false), _ld_group]
	if not _ld.has(id):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(_ld_group)
		st.set_color(col)
		_ld[id] = [st, key, col]
	return _ld[id][0]


func _ld_material(key: String, col: Color) -> ShaderMaterial:
	var m := InteriorPaint.material(key, col).duplicate() as ShaderMaterial
	m.set_shader_parameter("vnorm", 1.0 if lookdev == 1 else 0.0)
	return m


func _ld_commit() -> void:
	for id in _ld:
		var e: Array = _ld[id]
		var st := e[0] as SurfaceTool
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.name = "LookDev"
		mi.mesh = st.commit()
		mi.material_override = _ld_material(e[1], e[2])
		mi.layers = LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## Quads between consecutive rows of points.
static func _grid(st: SurfaceTool, rows: Array) -> void:
	for i in rows.size() - 1:
		var a: PackedVector3Array = rows[i]
		var b: PackedVector3Array = rows[i + 1]
		for j in a.size() - 1:
			_quad(st, a[j], a[j + 1], b[j + 1], b[j])


func _sp(x: float, y: float, z: float) -> Vector3:
	return _mx * Vector3(x, y, z)


func _top(z: float) -> float:
	return LoftCar.prof(_spec.top, z)


func _belt(z: float) -> float:
	return LoftCar.prof(_spec.belt, z)


## Inner half-width of the glasshouse at height y (spec space): belt width tumbling in to the roof.
func _cab_x(y: float, z: float) -> float:
	var b := _belt(z)
	var t := _top(z)
	var k := clampf((y - b) / maxf(t - b, 0.01), 0.0, 1.0)
	return lerpf(LoftCar.prof(_spec.hw, z) - 0.04, float(_spec.roof_hw) - 0.02, k)


## Headliner surface height (spec space): under the roof, crowned, rolling down at the sides.
func _liner_y(x: float, z: float, xr: float) -> float:
	var u := absf(x) / xr
	return _top(z) - 0.035 - float(_spec.get("crown", 0.02)) * u * u - 0.03 * smoothstep(0.7, 1.0, u)


## Rounded rectangle outline (half sizes, corner radius), counter-clockwise from the right middle.
static func _rrect(hx: float, hy: float, rad: float, seg: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var cs := [Vector2(hx - rad, hy - rad), Vector2(-hx + rad, hy - rad), Vector2(-hx + rad, -hy + rad), Vector2(hx - rad, -hy + rad)]
	for q in 4:
		for i in seg + 1:
			var a := PI * 0.5 * (q + float(i) / seg)
			out.append(cs[q] + Vector2(cos(a), sin(a)) * rad)
	out.append(out[0])
	return out


func _ld_shell(g: float) -> void:
	var fine := lookdev == 1
	var model := vehicle.get_node_or_null("Model") as Node3D
	_spec = CarArt.spec_for(vehicle.model_kind, vehicle.body_color)
	_mx = model.transform if model else Transform3D(Basis(), Vector3(0, g, 0))
	# Windscreen foot (zb), header (zt) and rear-window top (zr), from the roof profile.
	var roof_y := 0.0
	for p in _spec.top:
		roof_y = maxf(roof_y, (p as Vector2).y)
	var zb := -2.0
	while zb < 0.0 and _top(zb) < _belt(zb) + 0.04:
		zb += 0.005
	var zt := zb
	while zt < 0.5 and _top(zt) < roof_y - 0.045:
		zt += 0.005
	var zr := 2.0
	while zr > zt and _top(zr) < roof_y - 0.05:
		zr -= 0.005
	var xr := float(_spec.roof_hw) - 0.025

	# --- A-pillar trim: a rounded (A) or ridged (B) strip from the dash to the header, wrapping
	# from the windscreen edge back to the side glass, in dark trim vinyl.
	var pillar := PAD.lerp(VINYL, 0.4)
	var nt := 12 if fine else 3
	var nk := 8 if fine else 2
	for side in [-1.0, 1.0]:
		_ld_group += 1
		var st := _lpick("vinyl", pillar)
		var rows := []
		for i in nt + 1:
			var t := float(i) / nt
			var z := lerpf(zb + 0.015, zt + 0.004, t)
			var y := _top(z)
			var xo := _cab_x(y, z) - 0.01
			var w := lerpf(0.09, 0.07, t)
			var e_in := Vector3(side * (xo - w), y - 0.012, z + 0.012)
			var e_out := Vector3(side * xo, y - 0.025, z + 0.075)
			var dir := Vector3(-side * 0.55, -0.25, 0.8).normalized()
			var row := PackedVector3Array()
			for k in nk + 1:
				var u := float(k) / nk
				var p := e_in.lerp(e_out, u) + dir * 0.03 * sin(PI * u)
				row.append(_sp(p.x, p.y, p.z))
			rows.append(row)
		_grid(st, rows)

	# --- Header: a padded roll across the top of the windscreen, following the roof crown.
	_ld_group += 1
	var hst := _lpick("vinyl", pillar)
	var hrows := []
	var nx := 18 if fine else 6
	var xh := _cab_x(_top(zt), zt) - 0.02
	for i in nx + 1:
		var x := lerpf(-xh, xh, float(i) / nx)
		var drop := _top(zt) - _liner_y(x, zt, xr) - 0.035
		var e_g := Vector3(x, _top(zt) - 0.012 - drop, zt + 0.006)
		var e_r := Vector3(x, _liner_y(x, zt + 0.09, xr) - 0.002, zt + 0.09)
		var row := PackedVector3Array()
		for k in nk + 1:
			var u := float(k) / nk
			var p := e_g.lerp(e_r, u) + Vector3(0, -0.85, 0.5).normalized() * 0.022 * sin(PI * u)
			row.append(_sp(p.x, p.y, p.z))
		hrows.append(row)
	_grid(hst, hrows)

	# --- Headliner: one crowned surface from the header to the rear window, with side rails
	# dropping to the side-window frame, so the hidden roof never shows.
	_ld_group += 1
	var lst := _lpick("vinyl", HEADLINER.darkened(0.12))     # fine grain; the perforated tile read as a ceiling
	var lrows := []
	var nz := 14 if fine else 5
	var nlx := 20 if fine else 6
	for i in nz + 1:
		var z := lerpf(zt + 0.088, zr, float(i) / nz)
		var row := PackedVector3Array()
		for j in nlx + 1:
			var x := lerpf(-xr, xr, float(j) / nlx)
			row.append(_sp(x, _liner_y(x, z, xr), z))
		lrows.append(row)
	_grid(lst, lrows)
	_ld_group += 1
	for side in [-1.0, 1.0]:
		var rst := _lpick("vinyl", pillar)
		var rrows := []
		for i in nz + 1:
			var z := lerpf(zt + 0.03, zr, float(i) / nz)
			var y := _liner_y(xr, z, xr)
			var row := PackedVector3Array()
			row.append(_sp(side * xr, y + 0.004, z))
			row.append(_sp(side * (xr + 0.010), y - 0.018, z))
			row.append(_sp(side * (xr + 0.006), y - 0.036, z))
			rrows.append(row)
		_grid(rst, rrows)
	# Roof bows: faint seams pressed into the headliner.
	_use("flat")
	var nb := 4
	for b in nb:
		var z := lerpf(zt + 0.2, zr - 0.1, float(b) / (nb - 1))
		var c := _sp(0, _liner_y(0, z, xr) - 0.001, z)
		_box(c, Vector3(2.0 * xr * 0.94, 0.003, 0.01), HEADLINER.darkened(0.18))
	# Dome lamp.
	var dz := lerpf(zt, zr, 0.62)
	var dc := _sp(0, _liner_y(0, dz, xr), dz)
	_box(dc + Vector3(0, -0.006, 0), Vector3(0.16, 0.012, 0.08), CHROME)
	_box(dc + Vector3(0, -0.012, 0), Vector3(0.14, 0.004, 0.06), Color(0.95, 0.90, 0.72))
	# Sun visors folded up under the liner, a saint's card in the driver's.
	var vz := zt + 0.15
	for side in [-1.0, 1.0]:
		var vc := _sp(side * 0.40, _liner_y(0.40, vz, xr) - 0.012, vz)
		_visor(vc, side)
	var card := _sp(-0.28, _liner_y(0.28, vz, xr) - 0.0215, vz)
	_box(card, Vector3(0.045, 0.004, 0.06), Color(0.25, 0.36, 0.62))
	_box(card + Vector3(0, -0.0025, 0), Vector3(0.022, 0.004, 0.028), Color(0.85, 0.72, 0.35))
	# Rear-view mirror on a stalk from the header (the live glass goes here in the game).
	var mz := zt + 0.06
	var root := _sp(-0.04, _liner_y(0.04, mz, xr), mz)
	_ld_mirror_at = root + Vector3(0, -0.085, 0.02)
	_beam(root, _ld_mirror_at + Vector3(0, 0.02, -0.02), 0.018, BLACK)
	var mb := Basis.looking_at((EYE - _ld_mirror_at).normalized(), Vector3.UP)
	_obox(_pick(BLACK), Transform3D(mb, _ld_mirror_at + mb.z * 0.02), Vector3(0.27, 0.075, 0.035), BLACK)
	_obox(_pick(Color(0.55, 0.60, 0.64)), Transform3D(mb, _ld_mirror_at - mb.z * 0.0), Vector3(0.25, 0.058, 0.004), Color(0.55, 0.60, 0.64))

	# --- Dash: one swept section from the windscreen foot over a padded roll to the face and its
	# lip. Pad (top and roll) and face are separate smooth groups, so the crease stays crisp.
	var wf := _sp(0, _top(zb), zb)
	var xd := 0.80
	var top_pts: Array[Vector2] = [Vector2(wf.z + 0.015, wf.y - 0.012), Vector2(-0.80, g + 0.934), Vector2(-0.70, g + 0.937)]
	var rseg := 8 if fine else 2
	var rc := Vector2(-0.650, g + 0.902)
	for i in rseg + 1:
		var a := deg_to_rad(lerpf(90.0, -60.0, float(i) / rseg))
		top_pts.append(rc + Vector2(cos(a) * 0.035, sin(a) * 0.035))
	var face_pts: Array[Vector2] = [top_pts[-1], Vector2(-0.627, g + 0.855), Vector2(-0.624, g + 0.66)]
	var lseg := 4 if fine else 1
	for i in lseg + 1:
		var a := deg_to_rad(lerpf(0.0, -90.0, float(i) / lseg))
		face_pts.append(Vector2(-0.644, g + 0.645) + Vector2(cos(a) * 0.02, sin(a) * 0.02 + 0.0))
	face_pts.append(Vector2(-0.82, g + 0.625))
	for part in [[top_pts, PAD], [face_pts, VINYL]]:
		_ld_group += 1
		var dst := _lpick("vinyl", part[1])
		var a_row := PackedVector3Array()
		var b_row := PackedVector3Array()
		for p in part[0]:
			a_row.append(Vector3(-xd, p.y, p.x))
			b_row.append(Vector3(xd, p.y, p.x))
		_grid(dst, [a_row, b_row])
	# End caps against the door cards.
	_use("vinyl")
	var outline: Array[Vector2] = top_pts.duplicate()
	outline.append_array(face_pts.slice(1))
	outline.append(Vector2(wf.z + 0.015, g + 0.625))
	var ctr := Vector2(-0.78, g + 0.80)
	for x in [-xd, xd]:
		var cst := _pick(VINYL)
		for i in outline.size():
			var p0: Vector2 = outline[i]
			var p1: Vector2 = outline[(i + 1) % outline.size()]
			for v in [Vector3(x, ctr.y, ctr.x), Vector3(x, p0.y, p0.x), Vector3(x, p1.y, p1.x)]:
				cst.add_vertex(v)

	# --- Binnacle: one cowl with a rounded opening ~0.30 x 0.12 m for three dials, a piped lip
	# with a slight brow, a black tunnel and face plate; it sinks back into the dash pad.
	var cx := -0.38
	var cy := g + 0.975
	_ld_cy = cy
	var cseg := 6 if fine else 1
	var inner := _rrect(0.15, 0.06, 0.03, cseg)
	var outer := _rrect(0.168, 0.078, 0.048, cseg)
	var lip_z := func(y: float) -> float: return -0.565 + 0.02 * (y - cy) / 0.06
	var zplate := -0.628
	var ring := func(pts: PackedVector2Array, zf: Callable, ys := 1.0, dy := 0.0) -> PackedVector3Array:
		var out := PackedVector3Array()
		for p in pts:
			var y: float = cy + dy + p.y * ys
			out.append(Vector3(cx + p.x, y, zf.call(cy + p.y)))
		return out
	_ld_group += 1
	_grid(_lpick("vinyl", PAD), [ring.call(outer, lip_z), ring.call(outer, func(_y: float) -> float: return -0.70, 0.55, -0.03)])
	_ld_group += 1
	_grid(_lpick("flat", PAD.lightened(0.16)), [ring.call(inner, lip_z), ring.call(outer, lip_z)])
	_ld_group += 1
	var tun := Color(0.035, 0.035, 0.035)
	_grid(_lpick("flat", tun), [ring.call(inner, lip_z), ring.call(inner, func(_y: float) -> float: return zplate)])
	var fst := _lpick("flat", Color(0.025, 0.025, 0.025))
	var fr: PackedVector3Array = ring.call(inner, func(_y: float) -> float: return zplate)
	for i in fr.size() - 1:
		for v in [Vector3(cx, cy, zplate), fr[i], fr[i + 1]]:
			fst.add_vertex(v)

	# --- Switch box mount (the HUD thread designs the box): a flat black plate 0.32 x 0.10 m
	# hung under the dash centre on two brackets, tilted to the driver. Marker "switchbox".
	var sc := Vector3(0.0, g + 0.585, -0.635)
	var sb := Basis.looking_at((EYE - sc).normalized(), Vector3.UP)
	var mk := Marker3D.new()
	mk.name = "switchbox"
	mk.transform = Transform3D(sb, sc)
	add_child(mk)
	_use("flat")
	_obox(_pick(Color(0.05, 0.05, 0.05)), Transform3D(sb, sc + sb.z * 0.007), Vector3(0.32, 0.10, 0.012), Color(0.05, 0.05, 0.05))
	for e in [-1.0, 1.0]:
		var top_c: Vector3 = sc + sb.x * e * 0.13 + sb.y * 0.05
		_beam(top_c + sb.z * 0.01, Vector3(top_c.x, g + 0.62, top_c.z + 0.012), 0.012, CHROME.darkened(0.35))
		for f in [-1.0, 1.0]:
			_obox(_pick(CHROME), Transform3D(sb, sc + sb.x * e * 0.145 + sb.y * f * 0.035 - sb.z * 0.0005), Vector3(0.008, 0.008, 0.003), CHROME)


## Three dials in the binnacle on named markers (-Z toward the driver's eye, origin = needle
## pivot): gauge_speed, gauge_tach, gauge_fuel_temp. The live speed and rpm needles ride on them.
func _ld_gauges(_g: float) -> void:
	# Family A (HUD thread, 2026-12-17): tach | speed | fuel-temp, the speedo centred on the eye and larger.
	var dials := [["gauge_tach", -0.475, 0.040, "tacho"], ["gauge_speed", -0.37, 0.048, "speedo"], ["gauge_fuel_temp", -0.272, 0.034, ""]]
	for d in dials:
		var c := Vector3(d[1], _ld_cy, -0.612)
		var mk := Marker3D.new()
		mk.name = d[0]
		mk.transform = Transform3D(Basis.looking_at((EYE - c).normalized(), Vector3.UP), c)
		add_child(mk)
		var face := Node3D.new()
		face.rotation.y = PI          # the dial builder faces +Z; the marker's -Z faces the driver
		face.add_to_group(&"bb_dial_legacy")   # the Letreiro dash (UI thread) hides these and puts its own faces on the markers
		mk.add_child(face)
		var red := vehicle.tuning.redline_rpm / TACHO_MAX if d[0] == "gauge_tach" else 2.0
		var pivot := _gauge(Vector3.ZERO, d[2], red, d[3], face)
		match d[0]:
			"gauge_speed": speedo_needle = pivot
			"gauge_tach": tacho_needle = pivot
			_: pivot.rotation.z = _needle(0.7)


## Steering wheel: a round rim (torus), three dished spokes, a padded horn boss with the badge.
func _ld_wheel() -> Node3D:
	var fine := lookdev == 1
	var root := Node3D.new()
	var sts := {}
	var pick := func(col: Color, grp: int) -> SurfaceTool:
		var id := col.to_html(false) + str(grp)
		if not sts.has(id):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_smooth_group(grp)
			sts[id] = [st, col]
		return sts[id][0]
	# Opala SS interior photo (Daniel 2026-12-18): a big, thin rim with two spokes dropping a
	# little either side of a wide horizontal horn bar.
	var rim_c := Color(0.06, 0.05, 0.05)
	var alu := Color(0.58, 0.58, 0.55)
	var R := 0.178
	var na := 48 if fine else 14
	var nb := 10 if fine else 4
	var rows := []
	for i in na + 1:
		var a := TAU * i / na
		var row := PackedVector3Array()
		for j in nb + 1:
			var b := TAU * j / nb + (0.0 if fine else PI / nb)
			var rr := R + 0.0105 * cos(b)
			row.append(Vector3(cos(a) * rr, sin(a) * rr, 0.0125 * sin(b)))
		rows.append(row)
	_grid(pick.call(rim_c, 1), rows)
	var ns := 8 if fine else 4
	for si in 2:
		var ang: float = [-0.13, PI + 0.13][si]
		var dir := Vector3(cos(ang), sin(ang), 0)
		var nrm := Vector3(-dir.y, dir.x, 0)
		var srows := []
		for k in 5:
			var t := k / 4.0
			var r := lerpf(0.07, R - 0.006, t)
			var w := lerpf(0.020, 0.012, t)
			var c := dir * r + Vector3(0, 0, lerpf(0.026, 0.0, t))
			var row := PackedVector3Array()
			for j in ns + 1:
				var b := TAU * j / ns + (0.0 if fine else PI / ns)
				row.append(c + nrm * cos(b) * w + Vector3(0, 0, sin(b) * 0.005))
			srows.append(row)
		_grid(pick.call(alu, 2 + si), srows)
	# Horn bar: a wide padded bar across the hub, a brushed insert along its face.
	_obox(pick.call(Color(0.07, 0.065, 0.06), 9), Transform3D(Basis(), Vector3(0, -0.006, 0.026)), Vector3(0.16, 0.058, 0.030), Color(0.07, 0.065, 0.06))
	_obox(pick.call(alu.darkened(0.2), 12), Transform3D(Basis(), Vector3(0, -0.006, 0.0425)), Vector3(0.13, 0.026, 0.003), alu.darkened(0.2))
	_obox(pick.call(Color(0.9, 0.72, 0.2), 10), Transform3D(Basis(), Vector3(0, -0.006, 0.0445)), Vector3(0.03, 0.014, 0.002), Color(0.9, 0.72, 0.2))
	_obox(pick.call(Color(0.85, 0.70, 0.15), 11), Transform3D(Basis(), Vector3(0, R, 0.0)), Vector3(0.016, 0.03, 0.036), Color(0.85, 0.70, 0.15))
	for id in sts:
		var st := sts[id][0] as SurfaceTool
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = _ld_material("flat", sts[id][1])
		mi.layers = LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root
