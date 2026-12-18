class_name CarUnder
## What you see through the wheel arches and under a torn-off bonnet (Daniel 2026-12-07: "close
## the wheel wells", "we need engines"). Kept simple and in the car look (flat-shaded solids):
##  - inner arch liners and an inner plate per wheel, so the arch is a closed well;
##  - a floor pan, an exhaust pipe and a fuel tank, so the ground never shows through the body;
##  - suspension: lower and upper arms, a coil-over strut up front; a live axle with a diff and
##    leaf springs at the back;
##  - an engine bay (inner fenders, firewall, radiator, battery) with an engine per layout:
##    V8, straight six, four, or a rear flat four (besouro, van), whose front bay is a trunk.
## Built once per car kind / fit and shared, in vehicle-local space (like the occupants' cabin).

const DARK := Color(0.075, 0.07, 0.068)
const LINER := Color(0.21, 0.21, 0.215)      # black plastic liner
const STEEL := Color(0.42, 0.42, 0.43)        # bare inner structure, grey like the reference
const METAL := Color(0.30, 0.30, 0.31)
const RUST := Color(0.24, 0.15, 0.10)
const BLACK := Color(0.025, 0.025, 0.025)
const CHROME := Color(0.78, 0.78, 0.75)
const WELL_DEPTH := 0.16      # inner wall this far inboard of the tyre: room for strut and spring

static var _cache := {}
## Brand colours of the player's fitted parts while a build runs (named-part garage, 2026-12-10):
## engine -> air cleaner lid, suspension -> springs, brakes -> calipers.
static var _tint := {}


static func engine_kind(kind: String) -> String:
	match kind:
		"besouro", "besouro_civ", "beetle", "van":
			return "flat4_rear"
		"cometa", "furacao", "viuva", "rival", "police_sedan", "pickup":
			return "v8"
		"coupe", "wagon":
			return "six"
	return "four"


static func engine_colour(kind: String) -> Color:
	match engine_kind(kind):
		"v8":
			return Color(0.60, 0.15, 0.07)       # period engine red-orange
		"six":
			return Color(0.17, 0.30, 0.52)       # blue
		"flat4_rear":
			return Color(0.22, 0.23, 0.24)
	return Color(0.30, 0.32, 0.33)


static func fill(v: BBVehicle, model: MeshInstance3D) -> void:
	if v.tuning == null:
		return
	_attach(v, _meshes(v, model))


static func _meshes(v: BBVehicle, model: MeshInstance3D) -> Array:
	var t := v.tuning
	var tints: Dictionary = v.get_meta("brand_tints", {})
	var key := "%s|%.3f|%.3f|%.3f|%.3f|%.3f|%s" % [v.model_kind, model.scale.x, model.scale.z, model.position.y, t.wheel_radius, t.com_height, str(tints)]
	if not _cache.has(key):
		_tint = tints
		_cache[key] = _build(v, model)
		_tint = {}
	return _cache[key]


## The same underbody for a CarArt.display() car (cutscenes, stage sets, parked cars, the
## oficina): those were bare lofts on four loose wheels, so a side view in a cinematic showed
## the tyres floating under an open shell and the street through it (Daniel 2026-12-09).
## Built from the kind's fleet spec (its axles, track, wheel radius) with the ground at y = 0,
## like the display root. The meshes go under a plain Node3D, "Under", so code that walks a
## display car's MeshInstance3D children for its wheels (CineRig) never picks them up.
static func fill_display(root: Node3D, model: MeshInstance3D, kind: String, paint: Color) -> void:
	var spec := CarArt.spec_for(kind, paint)
	var ax: Vector2 = spec.axles
	var t := VehicleTuning.new()
	t.com_height = 0.0
	t.wheel_radius = float(spec.wheel_r)
	t.track_front = float(spec.track) * 2.0
	t.track_rear = t.track_front
	t.wheelbase = ax.y - ax.x
	t.weight_front = 1.0 + ax.x / t.wheelbase       # com_behind_front_axle() = -ax.x: origin on the body centre
	var hw := 0.0
	for p in spec.hw:
		hw = maxf(hw, (p as Vector2).y)
	t.size = Vector3(hw * 2.0, 1.4, float((spec.z as Vector2).y - (spec.z as Vector2).x) if spec.has("z") else 4.6)
	# A throwaway vehicle shell for the shared builder (never enters the tree, has no wheels).
	var v := BBVehicle.new()
	v.tuning = t
	v.model_kind = kind
	v.body_color = paint
	var meshes := _meshes_display(v, model)
	v.free()
	var holder := Node3D.new()
	holder.name = "Under"
	root.add_child(holder)
	_attach(holder, meshes)


static func _meshes_display(v: BBVehicle, model: MeshInstance3D) -> Array:
	var key := "disp|%s|%.3f|%.3f|%.3f" % [v.model_kind, model.scale.x, model.scale.z, model.position.y]
	if not _cache.has(key):
		_cache[key] = _build(v, model)
	return _cache[key]


static func _attach(host: Node3D, meshes: Array) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Underbody"
	mi.mesh = meshes[0]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(mi)
	# The cowl stands above the bonnet line, so from the driver's seat it covered the dash and
	# gauges. Named like the cabin shell: the car you drive hides it in the cockpit view
	# (CarCameras._own_greenhouse), every other view and every other car keeps it.
	var cowl := MeshInstance3D.new()
	cowl.name = "GreenhouseCowl"
	cowl.mesh = meshes[1]
	cowl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(cowl)


static var _mats := {}
const SHADER := preload("res://art/car_under.gdshader")


## Own material (car_under.gdshader): the car-paint shader darkens low surfaces and undersides to near black
## (sill AO), and plain lit materials went black at night (Daniel 2026-12-07 night shot).
static func _m(c: Color, id := PixelPaint.PAINT) -> Material:
	var key := "%s/%s" % [c.to_html(), id]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("col", c)
		m.set_shader_parameter("metal", 1.0 if id == PixelPaint.CHROME else 0.0)
		_mats[key] = m
	return _mats[key]


## [underbody, cowl] meshes.
static func _build(v: BBVehicle, model: MeshInstance3D) -> Array:
	var t := v.tuning
	var mb := CarParts.MB.new()
	var cowl_mb := CarParts.MB.new()
	var g := -t.com_height
	var spec := CarArt.spec_for(v.model_kind, v.body_color)
	var clear := g + float(spec.get("clear", 0.22))
	var mp := GunArt.mounts(v, model)
	var nose: float = mp.get("nose_z", -t.size.z * 0.5)
	var tail: float = mp.get("tail_z", t.size.z * 0.5)
	var half_w := t.size.x * 0.5 * clampf(model.scale.x, 0.85, 1.15)
	var ww := float(spec.get("wheel_w", 0.22))
	var r := t.wheel_radius
	var xin := {}           # inner x of the wheel space per axle (front/rear)
	var wall := {}          # inner wall of the well: deeper than the tyre so the strut sits in view
	var zs := {"front": 0.0, "rear": 0.0}
	# Wheel positions from the tuning: CarUnder runs inside _build_body, before apply_tuning
	# sets the hardpoints (they are still zero here, which stacked all four wells in one spot).
	var ahead := t.com_behind_front_axle()
	for front: bool in [true, false]:
		var ax := "front" if front else "rear"
		var x := (t.track_front if front else t.track_rear) * 0.5
		xin[ax] = maxf(0.25, x - ww * 0.5 - 0.06)
		wall[ax] = maxf(0.2, float(xin[ax]) - WELL_DEPTH)
		zs[ax] = -ahead if front else t.wheelbase - ahead
	# ---------------------------------------------------------------- arches and suspension
	# Every corner: a display car has no physics wheels (and _build runs before a vehicle's are
	# placed), and every kind in the fleet runs on four.
	for corner in 4:
		var sx := -1.0 if corner % 2 == 0 else 1.0
		var ax := "front" if corner < 2 else "rear"
		var c := Vector3(0.0, g + r, float(zs[ax]))
		_arch(mb, sx, float(wall[ax]), _arch_edge(model, spec, sx, float(zs[ax])), c, clear, g)
		_suspension(mb, sx, float(xin[ax]), c, r, corner < 2, clear)
	if xin.has("rear"):
		var ry := g + r
		var rz: float = zs.rear
		var xr := float(xin.rear)
		CarParts.box(mb, _m(METAL), Vector3(0, ry, rz), Vector3(xr * 2.0, 0.08, 0.08))          # live axle
		CarParts.box(mb, _m(METAL.darkened(0.2)), Vector3(0, ry, rz), Vector3(0.26, 0.24, 0.26))  # diff
		CarParts.box(mb, _m(DARK), Vector3(0, ry + 0.04, rz - 0.55), Vector3(0.07, 0.07, 0.9))   # prop shaft
	# Under the middle: gearbox, transmission tunnel and a crossmember, so looking under the
	# sill shows the running gear, not a clean view through to the far wheels (2026-12-07).
	var mid_z0: float = zs.front + 0.35
	var mid_z1: float = zs.rear - 0.35
	CarParts.box(mb, _m(METAL.darkened(0.25)), Vector3(0, clear - 0.07, mid_z0 + 0.35), Vector3(0.34, 0.22, 0.55))          # gearbox
	CarParts.box(mb, _m(DARK), Vector3(0, clear - 0.02, (mid_z0 + mid_z1) * 0.5), Vector3(0.30, 0.10, mid_z1 - mid_z0))     # tunnel
	CarParts.box(mb, _m(DARK), Vector3(0, clear - 0.05, lerpf(mid_z0, mid_z1, 0.45)), Vector3(half_w * 2.0 - 0.4, 0.08, 0.10))   # crossmember
	# Front and rear subframe aprons between the wells, down near the road: the diagonal view
	# under a high nose (beetles) went straight through to the far wheel.
	for front: bool in [true, false]:
		var ax := "front" if front else "rear"
		var az: float = zs[ax] + (-1.0 if front else 1.0) * (r + 0.14)
		var wx := float(wall[ax])
		var y0 := g + 0.16
		CarParts.box(mb, _m(DARK), Vector3(0, (clear + y0) * 0.5, az), Vector3(wx * 2.0, maxf(0.04, clear - y0), 0.05))
	# ---------------------------------------------------------------- floor, exhaust, tank
	var fz0 := nose + 0.30
	var fz1 := tail - 0.30
	CarParts.box(mb, _m(DARK), Vector3(0, clear + 0.015, (fz0 + fz1) * 0.5), Vector3(half_w * 2.0 - 0.30, 0.03, fz1 - fz0))
	var ex := 0.32
	CarParts.box(mb, _m(RUST), Vector3(ex, clear - 0.04, (fz0 + fz1) * 0.5 + 0.2), Vector3(0.06, 0.06, (fz1 - fz0) * 0.8))
	CarParts.box(mb, _m(RUST.darkened(0.15)), Vector3(ex, clear - 0.05, fz1 - 0.55), Vector3(0.20, 0.12, 0.45))   # muffler
	CarParts.box(mb, _m(METAL.darkened(0.3)), Vector3(-0.15, clear - 0.04, tail - 0.75), Vector3(0.75, 0.14, 0.42))  # tank
	if v.model_kind in ["bus", "truck"]:
		# Big bodies (Daniel 2026-12-07: every vehicle meets the same bar): wells, suspension and
		# floor as above, plus a ladder frame. Their engines sit under the cab/floor and never
		# show (no opening bonnet), so no bay.
		for fx: float in [-1.0, 1.0]:
			CarParts.box(mb, _m(DARK), Vector3(fx * 0.45, clear - 0.06, (nose + tail) * 0.5), Vector3(0.12, 0.16, (tail - nose) - 0.6))
		for kz: float in [0.2, 0.4, 0.6, 0.8]:
			CarParts.box(mb, _m(DARK), Vector3(0, clear - 0.06, lerpf(nose, tail, kz)), Vector3(0.9, 0.10, 0.08))
		return [mb.commit(), cowl_mb.commit()]
	# ---------------------------------------------------------------- engine bay(s)
	var ws: float = mp.get("windscreen_z", nose + t.size.z * 0.35)
	var hood_y: float = (mp.get("hood", Vector3(0, g + 0.9, 0)) as Vector3).y
	var ek := engine_kind(v.model_kind)
	var xf := float(wall.get("front", 0.45))
	var low_y := hood_y
	for hp in mp.get("hood_profile", []):
		low_y = minf(low_y, (hp as Vector2).y)
	# Look-dev beak nose (CarParts.nose_style): the raked fascia leans back over the bay's
	# front, so the bay starts further back to stay under the skin.
	var bay_z0 := nose + (0.34 if CarSpecs.geo_trim and CarParts.nose_style == "beak" else 0.22)
	var front_bay := {"z0": bay_z0, "z1": ws - 0.04, "x": xf, "floor": clear + 0.04, "top": hood_y - 0.05, "top_front": low_y - 0.05,
		"profile": mp.get("hood_profile", [])}
	# A forward-control body (the van: cab over the front axle, its "hood" is the roof) has no
	# bonnet to lose: no bay, no cowl. Before 2026-12-09 its cowl hung in the air over the cab.
	var no_hood := ws - nose < 0.7 or hood_y > g + 1.5
	if not no_hood:
		_bay_shell(mb, front_bay)
		# Cowl and a taller firewall: with the bonnet gone, the gap up to the windscreen showed the
		# dashboard as a red and black jumble (Daniel 2026-12-07). Close it with a cowl tray.
		var cw := xf * 2.0
		CarParts.box(cowl_mb, _m(DARK), Vector3(0, hood_y + 0.06, ws - 0.04), Vector3(cw, 0.26, 0.03))
		CarParts.box(cowl_mb, _m(DARK.darkened(0.2)), Vector3(0, hood_y + 0.09, ws + 0.04), Vector3(cw, 0.025, 0.20))
		CarParts.box(mb, _m(BLACK), Vector3(xf * 0.55, hood_y - 0.06, ws - 0.14), Vector3(0.30, 0.16, 0.18))   # heater box
	if ek == "flat4_rear":
		if not no_hood:
			_trunk(mb, front_bay)
		var xr := float(wall.get("rear", 0.45))
		var rb := {"z0": float(zs.rear) + 0.1, "z1": tail - 0.22, "x": xr, "floor": clear + 0.04, "top": g + 0.78}
		_flat4(mb, rb, engine_colour(v.model_kind))
	else:
		_radiator(mb, front_bay)
		_engine(mb, front_bay, ek, engine_colour(v.model_kind))
		_battery(mb, front_bay)
	return [mb.commit(), cowl_mb.commit()]


## The body's own arch edge, in vehicle space, from the loft spec: LoftCar cuts a half circle
## over the axle (centre at wheel_r) and straight sides down to the sill line. Sampled from the
## bottom of the front side, over the top, to the bottom of the back side, with the outward
## direction (in y/z) at each point. A liner built from the physics wheel radius and a full
## circle missed it and left the painted body showing inside the well (Daniel 2026-12-07).
static func _arch_edge(model: MeshInstance3D, spec: Dictionary, sx: float, hz: float) -> Dictionary:
	var xf := model.transform
	var mz := (xf.affine_inverse() * Vector3(0, 0, hz)).z
	var ax: float = spec.axles.x if absf(mz - float(spec.axles.x)) < absf(mz - float(spec.axles.y)) else spec.axles.y
	var r: float = spec.wheel_r
	var ra: float = r + float(spec.get("arch_gap", 0.07))
	var cl: float = spec.clear
	var hw := LoftCar.prof(spec.hw, ax)
	var yz: Array[Vector2] = []        # (y, z) model space
	var dirs: Array[Vector2] = []      # outward (y, z)
	var side_n := 3
	for i in side_n:                   # front side, bottom up
		yz.append(Vector2(lerpf(cl, r, float(i) / side_n), ax - ra))
		dirs.append(Vector2(0.0, -1.0))
	var n := 20
	for i in n + 1:
		var a := lerpf(-PI * 0.5, PI * 0.5, float(i) / n)
		yz.append(Vector2(r + cos(a) * ra, ax + sin(a) * ra))
		dirs.append(Vector2(cos(a), sin(a)))
	for i in range(1, side_n + 1):    # back side, top down
		yz.append(Vector2(lerpf(r, cl, float(i) / side_n), ax + ra))
		dirs.append(Vector2(0.0, 1.0))
	var pts := PackedVector3Array()
	for q in yz:
		pts.append(xf * Vector3(sx * hw, q.x, q.y))
	return {"pts": pts, "dirs": dirs, "c": xf * Vector3(sx * hw, r, ax), "low": (xf * Vector3(0, cl, 0)).y}


## Fender liner following the arch (black plastic with moulded ribs), and the grey inner wall behind with a chassis rail and pressed holes, like a
## real wheel well (Daniel's reference photo).
static func _arch(mb: CarParts.MB, sx: float, x_in: float, edge: Dictionary, _c: Vector3, clear: float, ground: float) -> void:
	var liner := _m(LINER)
	var rib := _m(LINER.lightened(0.08))
	var steel := _m(STEEL)
	var pts: PackedVector3Array = edge.pts
	var dirs: Array[Vector2] = edge.dirs
	var ctr: Vector3 = edge.c
	var cy := ctr.y
	var cz := ctr.z
	var x0 := sx * x_in
	var inn: Array[Vector3] = []
	for i in pts.size():
		var d := dirs[i]
		var p := pts[i]
		# Liner stops just inside the skin: no black on the paint (Daniel 2026-12-07).
		inn.append(Vector3(p.x - sx * 0.01, p.y - d.x * 0.012, p.z - d.y * 0.012))
	for i in range(1, pts.size()):
		var pi_ := inn[i]
		var qi := inn[i - 1]
		var dn := dirs[i] + dirs[i - 1]
		var inward := Vector3(0.0, -dn.x, -dn.y)
		mb.quad(liner, Vector3(x0, qi.y, qi.z), qi, pi_, Vector3(x0, pi_.y, pi_.z), inward)
		# Inner wall: grey steel fan from the arch centre out to the liner.
		mb.tri(steel, Vector3(x0, cy, cz), Vector3(x0, qi.y, qi.z), Vector3(x0, pi_.y, pi_.z), Vector3(sx, 0, 0))
		if i % 4 == 0 and dirs[i].x > 0.2:
			# Moulded rib across the liner: a raised strip that catches the light.
			var rq := pi_ - Vector3(0.0, dirs[i].x, dirs[i].y) * 0.012
			CarParts.box(mb, rib, Vector3((x0 + pi_.x) * 0.5, rq.y, rq.z), Vector3(absf(pi_.x - x0) * 0.9, 0.018, 0.018))
	# Below the sides: the wall continues down to the floor line, as wide as the opening.
	var z0 := inn[0].z
	var z1 := inn[inn.size() - 1].z
	var ylo := inn[0].y
	# Down to near the road behind the tyre: through the gap under the sill the far wheel and
	# the street showed, so the car read hollow (Daniel 2026-12-07 night shot).
	var yb := ground + 0.12
	mb.quad(steel, Vector3(x0, ylo, z0), Vector3(x0, ylo, z1), Vector3(x0, yb, z1), Vector3(x0, yb, z0), Vector3(sx, 0, 0))
	var rad := absf(z1 - z0) * 0.5
	# Chassis rail and a couple of pressed holes on the inner wall.
	var rx := sx * (x_in + 0.005)
	CarParts.box(mb, _m(STEEL.darkened(0.15)), Vector3(rx - sx * 0.04, cy + rad * 0.30, cz), Vector3(0.08, 0.10, rad * 2.0))
	for hz: float in [-0.35, 0.3]:
		_disc_x(mb, _m(BLACK), Vector3(rx + sx * 0.002, cy + rad * 0.55, cz + hz * rad), 0.035, sx)


## A small dark disc lying on an x-facing wall (pressed holes).
static func _disc_x(mb: CarParts.MB, m: Material, ctr: Vector3, rad: float, sx: float, n := 8) -> void:
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		mb.tri(m, ctr, ctr + Vector3(0, cos(a0) * rad, sin(a0) * rad), ctr + Vector3(0, cos(a1) * rad, sin(a1) * rad), Vector3(sx, 0, 0))


static func _bar(mb: CarParts.MB, m: Material, a: Vector3, b: Vector3, th: float) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.01:
		return
	var f := d / l
	var up := Vector3.UP if absf(f.y) < 0.9 else Vector3.RIGHT
	var sx := f.cross(up).normalized() * th * 0.5
	var sy := sx.cross(f).normalized() * th * 0.5
	var cs := [sx + sy, -sx + sy, -sx - sy, sx - sy]
	for i in 4:
		var p0: Vector3 = cs[i]
		var p1: Vector3 = cs[(i + 1) % 4]
		mb.quad(m, a + p0, a + p1, b + p1, b + p0, (p0 + p1))
	mb.quad(m, a + cs[0], a + cs[1], a + cs[2], a + cs[3], -f)
	mb.quad(m, b + cs[0], b + cs[1], b + cs[2], b + cs[3], f)


static func _suspension(mb: CarParts.MB, sx: float, x_in: float, c: Vector3, r: float, front: bool, clear: float) -> void:
	var metal := _m(METAL)
	var cast := _m(Color(0.42, 0.42, 0.42))
	var black := _m(BLACK)
	var spring := _m(_tint.get("suspension", Color(0.16, 0.16, 0.17)))
	var hub := Vector3(sx * (x_in + 0.02), c.y, c.z)
	CarParts.box(mb, cast, hub, Vector3(0.10, 0.20, 0.14))                                     # knuckle / hub carrier
	var top := Vector3(sx * (x_in - 0.07), c.y + r - 0.02, c.z + (0.04 if front else 0.10))
	var bot := hub + Vector3(-sx * 0.05, 0.10, 0.0)
	if front:
		# Lower control arm: a cast A-arm out to the rail, in the light under the arch.
		_bar(mb, cast, hub + Vector3(0, -0.10, 0), Vector3(sx * 0.30, c.y - 0.07, c.z - 0.20), 0.055)
		_bar(mb, cast, hub + Vector3(0, -0.10, 0), Vector3(sx * 0.30, c.y - 0.07, c.z + 0.16), 0.055)
		_bar(mb, metal, hub + Vector3(0, 0.12, 0), Vector3(sx * 0.40, c.y + 0.15, c.z - 0.02), 0.04)  # upper arm
		_bar(mb, metal, Vector3(sx * 0.30, c.y - 0.05, c.z - 0.24), Vector3(-sx * 0.30, c.y - 0.05, c.z - 0.24), 0.05)   # crossmember half
		_bar(mb, metal, hub + Vector3(0, 0.02, 0.06), Vector3(sx * 0.10, c.y + 0.02, c.z + 0.30), 0.025)                 # tie rod
	# Damper with a coil spring round it (front coil-over, rear shock with a smaller spring).
	_bar(mb, black, bot, top, 0.045)
	var turns := 5.0 if front else 4.0
	var sr := 0.075 if front else 0.06
	var axis := (top - bot)
	var len := axis.length()
	var f := axis / len
	var u := f.cross(Vector3.FORWARD).normalized()
	var v := f.cross(u).normalized()
	var s0 := bot + f * len * 0.25
	var steps := int(turns * 10.0)
	var last := s0 + u * sr
	for k in range(1, steps + 1):
		var t := float(k) / steps
		var a := t * turns * TAU
		var pnt := s0 + f * (len * 0.65 * t) + (u * cos(a) + v * sin(a)) * sr
		_bar(mb, spring, last, pnt, 0.022)
		last = pnt
	_disc_axis(mb, black, top - f * 0.02, f, 0.09, 0.025)                                       # top mount
	_disc_axis(mb, metal, s0, f, 0.085, 0.015)                                                  # spring seat
	if not front:
		# Leaf spring along the car and its shackles.
		_bar(mb, _m(Color(0.20, 0.20, 0.21)), Vector3(sx * (x_in - 0.12), c.y + 0.03, c.z - 0.55), Vector3(sx * (x_in - 0.12), c.y - 0.02, c.z), 0.06)
		_bar(mb, _m(Color(0.20, 0.20, 0.21)), Vector3(sx * (x_in - 0.12), c.y - 0.02, c.z), Vector3(sx * (x_in - 0.12), c.y + 0.03, c.z + 0.55), 0.06)
	# Brake backing: a drum/caliper shape behind the hub (fixed, does not spin).
	_disc_x(mb, _m(Color(0.28, 0.27, 0.26)), Vector3(sx * (x_in + 0.07), c.y, c.z), r * 0.62, -sx, 12)
	if front:
		CarParts.box(mb, _m(_tint.get("brakes", Color(0.45, 0.44, 0.42))), Vector3(sx * (x_in + 0.09), c.y + r * 0.35, c.z + r * 0.38), Vector3(0.06, 0.12, 0.10))   # caliper


## Flat cylinder along an arbitrary axis.
static func _disc_axis(mb: CarParts.MB, m: Material, ctr: Vector3, axis: Vector3, rad: float, h: float, n := 10) -> void:
	var f := axis.normalized()
	var u := f.cross(Vector3.RIGHT if absf(f.x) < 0.9 else Vector3.UP).normalized()
	var v := f.cross(u)
	var a := ctr - f * h * 0.5
	var b := ctr + f * h * 0.5
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := u * cos(a0) * rad + v * sin(a0) * rad
		var p1 := u * cos(a1) * rad + v * sin(a1) * rad
		mb.quad(m, a + p0, a + p1, b + p1, b + p0, p0 + p1)
		mb.tri(m, b, b + p0, b + p1, f)
		mb.tri(m, a, a + p0, a + p1, -f)


## Inner fenders and firewall: the bay is a closed box under the bonnet.
static func _bay_shell(mb: CarParts.MB, b: Dictionary) -> void:
	var m := _m(DARK)
	var z0: float = b.z0
	var z1: float = b.z1
	var x: float = b.x
	var y0: float = b.floor
	var y1: float = b.top
	var h := maxf(0.15, y1 - y0)
	# Inner fenders in slices that stay 5 cm under the bonnet skin above them: one flat-topped
	# wall stood out through a sloping nose (besouro, 2026-12-09).
	var prof: Array = b.get("profile", [])
	var n := maxi(1, ceili((z1 - z0) / 0.2))
	for k in n:
		var za := lerpf(z0, z1, float(k) / n)
		var zb := lerpf(z0, z1, float(k + 1) / n)
		var top := y1
		for p in prof:
			var q := p as Vector2
			if q.x >= za - 0.1 and q.x <= zb + 0.1:
				top = minf(top, q.y - 0.05)
		var hk := maxf(0.05, top - y0)
		for sx: float in [-1.0, 1.0]:
			CarParts.box(mb, m, Vector3(sx * x, y0 + hk * 0.5, (za + zb) * 0.5), Vector3(0.03, hk, zb - za))
	CarParts.box(mb, m, Vector3(0, y0 + h * 0.5, z1), Vector3(x * 2.0, h, 0.03))                       # firewall
	CarParts.box(mb, _m(BLACK), Vector3(0, y0, (z0 + z1) * 0.5), Vector3(x * 2.0, 0.02, z1 - z0))      # bay floor


static func _radiator(mb: CarParts.MB, b: Dictionary) -> void:
	var z: float = float(b.z0) + 0.05
	var h := maxf(0.15, float(b.get("top_front", b.top)) - float(b.floor))
	CarParts.box(mb, _m(METAL.darkened(0.25)), Vector3(0, float(b.floor) + h * 0.5, z), Vector3(float(b.x) * 1.6, h * 0.85, 0.06))
	CarParts.box(mb, _m(BLACK), Vector3(0, float(b.floor) + h * 0.5, z + 0.035), Vector3(float(b.x) * 1.4, h * 0.7, 0.01))
	CarParts.box(mb, _m(BLACK), Vector3(0, float(b.floor) + h * 0.5, z + 0.12), Vector3(0.05, h * 0.5, 0.2))   # hose / fan shroud


static func _battery(mb: CarParts.MB, b: Dictionary) -> void:
	var x: float = float(b.x) - 0.16
	var z: float = float(b.z0) + 0.30
	CarParts.box(mb, _m(BLACK), Vector3(-x, float(b.floor) + 0.10, z), Vector3(0.18, 0.20, 0.26))
	CarParts.box(mb, _m(Color(0.7, 0.08, 0.05)), Vector3(-x + 0.05, float(b.floor) + 0.215, z - 0.08), Vector3(0.04, 0.03, 0.04))


static func _engine(mb: CarParts.MB, b: Dictionary, ek: String, col: Color) -> void:
	var paint := _m(col)
	var dark := _m(DARK)
	var chrome := _m(CHROME, PixelPaint.CHROME)
	var y0: float = float(b.floor) + 0.06
	var room := maxf(0.18, float(b.top) - y0)
	var zc := (float(b.z0) + float(b.z1)) * 0.5 + 0.08
	var w := 0.55 if ek == "v8" else (0.34 if ek == "six" else 0.32)
	var l := minf(0.70 if ek == "v8" else (0.82 if ek == "six" else 0.55), (float(b.z1) - float(b.z0)) * 0.62)
	var bh := room * 0.55
	CarParts.box(mb, paint, Vector3(0, y0 + bh * 0.5, zc), Vector3(w, bh, l))                                   # block
	CarParts.box(mb, dark, Vector3(0, y0 + bh * 0.25, zc - l * 0.5 - 0.05), Vector3(w * 0.7, bh * 0.5, 0.08))   # timing cover / pulley
	var top := y0 + bh
	if ek == "v8":
		for sx: float in [-1.0, 1.0]:
			CarParts.box(mb, chrome, Vector3(sx * w * 0.32, top + 0.04, zc), Vector3(0.13, 0.08, l * 0.9))        # valve covers
			CarParts.box(mb, _m(RUST), Vector3(sx * (w * 0.5 + 0.03), y0 + bh * 0.45, zc), Vector3(0.05, 0.09, l * 0.8))   # headers
		CarParts.box(mb, paint, Vector3(0, top + 0.03, zc), Vector3(w * 0.32, 0.06, l * 0.7))                    # intake
	else:
		CarParts.box(mb, _m(col.lightened(0.1)), Vector3(0, top + 0.04, zc), Vector3(w * 0.6, 0.08, l * 0.92))   # valve cover
		CarParts.box(mb, _m(RUST), Vector3(w * 0.5 + 0.03, y0 + bh * 0.5, zc), Vector3(0.05, 0.08, l * 0.8))
	# Round air cleaner on top: black can with a chrome lid, kept under the bonnet line.
	var ay := minf(top + 0.12, float(b.top) - 0.05)
	_disc(mb, _m(_tint.get("engine", BLACK)), Vector3(0, ay - 0.03, zc - 0.02), 0.19, 0.06)
	_disc(mb, chrome, Vector3(0, ay + 0.005, zc - 0.02), 0.17, 0.012)


## Rear flat four: fan shroud, two cylinder banks, air cleaner; tucked behind the rear axle.
static func _flat4(mb: CarParts.MB, b: Dictionary, col: Color) -> void:
	var y0: float = float(b.floor) + 0.06
	var room := maxf(0.2, float(b.top) - y0)
	var zc := (float(b.z0) + float(b.z1)) * 0.5
	CarParts.box(mb, _m(col), Vector3(0, y0 + room * 0.3, zc), Vector3(0.40, room * 0.5, 0.45))
	for sx: float in [-1.0, 1.0]:
		CarParts.box(mb, _m(METAL), Vector3(sx * 0.33, y0 + room * 0.25, zc), Vector3(0.24, room * 0.3, 0.38))
	CarParts.box(mb, _m(Color(0.12, 0.13, 0.12)), Vector3(0, y0 + room * 0.70, zc + 0.05), Vector3(0.52, room * 0.35, 0.30))   # fan shroud
	_disc(mb, _m(BLACK), Vector3(0, y0 + room * 0.95, zc - 0.10), 0.14, 0.05)
	_bay_shell(mb, b)


## A front trunk where the engine is at the back: spare wheel lying flat and the fuel tank.
static func _trunk(mb: CarParts.MB, b: Dictionary) -> void:
	var zc := (float(b.z0) + float(b.z1)) * 0.5
	CarParts.box(mb, _m(METAL.darkened(0.2)), Vector3(0, float(b.floor) + 0.10, float(b.z1) - 0.22), Vector3(float(b.x) * 1.6, 0.18, 0.30))
	_disc(mb, _m(BLACK), Vector3(0, float(b.floor) + 0.08, zc - 0.10), 0.27, 0.14)
	_disc(mb, _m(CHROME, PixelPaint.CHROME), Vector3(0, float(b.floor) + 0.155, zc - 0.10), 0.13, 0.01)


## Flat cylinder (axis up) with `n` facets.
static func _disc(mb: CarParts.MB, m: Material, c: Vector3, rad: float, h: float, n := 10) -> void:
	var y0 := c.y - h * 0.5
	var y1 := c.y + h * 0.5
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := Vector3(cos(a0) * rad, 0, sin(a0) * rad)
		var p1 := Vector3(cos(a1) * rad, 0, sin(a1) * rad)
		var o := c + Vector3(0, 0, 0)
		mb.quad(m, Vector3(o.x + p0.x, y0, o.z + p0.z), Vector3(o.x + p1.x, y0, o.z + p1.z), Vector3(o.x + p1.x, y1, o.z + p1.z), Vector3(o.x + p0.x, y1, o.z + p0.z), p0 + p1)
		mb.tri(m, Vector3(o.x, y1, o.z), Vector3(o.x + p0.x, y1, o.z + p0.z), Vector3(o.x + p1.x, y1, o.z + p1.z), Vector3.UP)
		mb.tri(m, Vector3(o.x, y0, o.z), Vector3(o.x + p0.x, y0, o.z + p0.z), Vector3(o.x + p1.x, y0, o.z + p1.z), Vector3.DOWN)
