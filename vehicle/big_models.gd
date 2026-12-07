class_name BigModels
extends RefCounted
## Traffic and work vehicles, same flat-shaded kit as CarModel: city bus (ônibus), stake-bed
## truck (caminhão de carroceria), one-box van (furgão) and pickup (picape). Generic invented
## shapes, no real maker's lines or badges. Built around the real axle positions so the wheels
## (placed by BBVehicle from the tuning) sit in the right spot.

const DARK := Color(0.04, 0.04, 0.04)
const GLASS := CarModel.GLASS
const CHROME := Color(0.72, 0.72, 0.68)
const CREAM := Color(0.93, 0.89, 0.78)
const LAMP := Color(1.0, 0.92, 0.6)
const TAIL := Color(0.75, 0.05, 0.05)
const WOOD := Color(0.50, 0.32, 0.17)


## axles: (front axle z, rear axle z), forward is -Z.
static func build(kind: String, paint: Color, g: float, axles: Vector2) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		"bus":
			_bus(st, gst, paint, g, axles)
		"truck":
			_truck(st, gst, paint, g, axles)
		"van":
			_van(st, gst, paint, g, axles)
		_:
			_pickup(st, gst, paint, g, axles)
	st.generate_normals()
	gst.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = CarModel.flat_material()
	var gh := MeshInstance3D.new()
	gh.name = "Greenhouse"
	gh.mesh = gst.commit()
	gh.material_override = CarModel.flat_material()
	gh.layers = 1   # the player's own shell moves to layer 2 (CarCameras), hidden from the cockpit
	mi.add_child(gh)
	return mi


static func _b(st: SurfaceTool, c: Vector3, size: Vector3, col: Color) -> void:
	CarModel._box(st, c, size, col)


static func _p(st: SurfaceTool, pts: Array, hw: float, col: Color, bevel := 0.0) -> void:
	CarModel._prism(st, CarModel._ccw(PackedVector2Array(pts)), hw, col, 0.0, bevel)


static func _lamps(st: SurfaceTool, front: float, rear: float, y: float, hw: float, r := 0.11) -> void:
	for x in [-hw * 0.72, hw * 0.72]:
		CarModel._disc_z(st, Vector3(x, y, front - 0.02), r, CHROME, -1.0)
		CarModel._disc_z(st, Vector3(x, y, front - 0.03), r * 0.78, LAMP, -1.0)
		_b(st, Vector3(x, y, rear + 0.02), Vector3(0.24, 0.12, 0.04), TAIL)


## City bus, about 10.5 m: two-tone with a cream upper body, long window band with pillars,
## big windscreen, amber destination board, doors on the right, rear engine grille.
static func _bus(st: SurfaceTool, gst: SurfaceTool, paint: Color, g: float, ax: Vector2) -> void:
	var front := ax.x - 2.2
	var rear := ax.y + 2.7
	var hw := 1.22
	_p(st, [Vector2(front, g + 0.42), Vector2(rear, g + 0.42), Vector2(rear, g + 2.85), Vector2(rear - 0.3, g + 3.0),
		Vector2(front + 0.35, g + 3.0), Vector2(front, g + 2.8)], hw, CREAM, 0.1)
	var len := rear - front
	var mid := (front + rear) * 0.5
	for side in [-1.0, 1.0]:
		var x: float = side * (hw + 0.008)
		_b(st, Vector3(x, g + 0.95, mid), Vector3(0.012, 1.05, len - 0.1), paint)                 # lower colour
		_b(st, Vector3(x, g + 1.52, mid), Vector3(0.014, 0.08, len - 0.1), paint.darkened(0.3))  # beltline
		_b(gst, Vector3(x, g + 2.08, mid + 0.35), Vector3(0.012, 0.85, len - 1.6), GLASS)       # window band
		var z := front + 1.4
		while z < rear - 0.5:
			_b(gst, Vector3(x * 1.001, g + 2.08, z), Vector3(0.016, 0.85, 0.10), CREAM)
			z += 1.25
		_b(st, Vector3(x, g + 0.47, mid), Vector3(0.016, 0.10, len - 0.2), DARK)                 # rubbing strip
	# Doors on the kerb side (right): dark glass, full height.
	for dz in [front + 0.75, mid + 0.6]:
		_b(gst, Vector3(hw + 0.012, g + 1.55, dz), Vector3(0.012, 2.05, 1.05), GLASS.lightened(0.05))
	# Front: windscreen, destination board, grille, bumper, lamps.
	_b(gst, Vector3(0, g + 2.05, front - 0.012), Vector3(hw * 1.85, 1.15, 0.02), GLASS)
	_b(gst, Vector3(0, g + 2.05, front - 0.02), Vector3(0.06, 1.15, 0.02), CREAM)
	_b(st, Vector3(0, g + 2.80, front - 0.02), Vector3(hw * 1.5, 0.22, 0.03), Color(0.95, 0.62, 0.12))
	_b(st, Vector3(0, g + 0.95, front - 0.015), Vector3(hw * 1.9, 0.9, 0.02), paint)
	_b(st, Vector3(0, g + 0.82, front - 0.03), Vector3(hw * 0.9, 0.35, 0.03), DARK)
	_b(st, Vector3(0, g + 0.50, front - 0.08), Vector3(hw * 2.04, 0.18, 0.14), DARK)
	_b(st, Vector3(0, g + 0.50, rear + 0.08), Vector3(hw * 2.04, 0.18, 0.14), DARK)
	_lamps(st, front - 0.02, rear, g + 0.82, hw, 0.12)
	# Rear: engine grille slats and a small back window.
	for i in 5:
		_b(st, Vector3(0, g + 0.75 + i * 0.12, rear + 0.015), Vector3(hw * 1.2, 0.04, 0.02), DARK)
	_b(gst, Vector3(0, g + 2.2, rear + 0.012), Vector3(hw * 1.4, 0.6, 0.02), GLASS)
	_b(st, Vector3(0, g + 3.07, mid + 1.0), Vector3(0.9, 0.12, 1.2), CREAM.darkened(0.12))        # roof hatch
	# Dark wheel-arch blocks so the wheels read.
	for az in [ax.x, ax.y]:
		for side in [-1.0, 1.0]:
			_b(st, Vector3(side * (hw + 0.01), g + 0.62, az), Vector3(0.014, 0.42, 1.0), DARK)


## Stake-bed truck: bonneted cab, wooden carroceria with vertical stakes, cargo of crates and sacks.
static func _truck(st: SurfaceTool, gst: SurfaceTool, paint: Color, g: float, ax: Vector2) -> void:
	var front := ax.x - 1.25
	var cab_rear := front + 2.75
	var rear := ax.y + 1.7
	var hw := 1.15
	# Cab with a short bonnet.
	_p(st, [Vector2(front, g + 0.55), Vector2(cab_rear, g + 0.55), Vector2(cab_rear, g + 2.55),
		Vector2(front + 1.15, g + 2.6), Vector2(front + 0.85, g + 1.6), Vector2(front, g + 1.5)], hw, paint, 0.09)
	_b(gst, Vector3(0, g + 2.05, front + 1.0), Vector3(hw * 1.8, 0.75, 0.04), GLASS)
	for side in [-1.0, 1.0]:
		_b(gst, Vector3(side * (hw + 0.008), g + 2.05, front + 1.85), Vector3(0.012, 0.65, 1.0), GLASS)
		_b(st, Vector3(side * (hw + 0.1), g + 2.0, front + 1.15), Vector3(0.05, 0.35, 0.18), CHROME)   # mirrors
	_b(st, Vector3(0, g + 1.1, front - 0.02), Vector3(hw * 1.3, 0.6, 0.03), DARK)                      # grille
	for i in 4:
		_b(st, Vector3(0, g + 0.88 + i * 0.14, front - 0.035), Vector3(hw * 1.25, 0.03, 0.02), CHROME)
	_b(st, Vector3(0, g + 0.6, front - 0.1), Vector3(hw * 2.06, 0.2, 0.16), CHROME.darkened(0.3))
	_lamps(st, front, rear, g + 1.15, hw, 0.12)
	# Chassis rails and the bed.
	for x in [-0.55, 0.55]:
		_b(st, Vector3(x, g + 0.7, (cab_rear + rear) * 0.5), Vector3(0.18, 0.22, rear - cab_rear), DARK)
	var bz := (cab_rear + 0.1 + rear) * 0.5
	var bl := rear - cab_rear - 0.1
	_b(st, Vector3(0, g + 1.0, bz), Vector3(hw * 2.0, 0.12, bl), WOOD.darkened(0.2))
	for side in [-1.0, 1.0]:
		for k in 3:
			_b(st, Vector3(side * hw, g + 1.25 + k * 0.32, bz), Vector3(0.06, 0.16, bl), WOOD)
		var z := cab_rear + 0.2
		while z < rear:
			_b(st, Vector3(side * (hw + 0.02), g + 1.55, z), Vector3(0.08, 1.05, 0.08), WOOD.darkened(0.35))
			z += 0.9
	for k in 3:
		_b(st, Vector3(0, g + 1.25 + k * 0.32, rear), Vector3(hw * 2.0, 0.16, 0.06), WOOD)
		_b(st, Vector3(0, g + 1.25 + k * 0.32, cab_rear + 0.12), Vector3(hw * 2.0, 0.16, 0.06), WOOD)
	# Cargo: crates and sacks, a little uneven.
	var rng := RandomNumberGenerator.new()
	rng.seed = int(paint.r * 1000.0) + 7
	var z2 := cab_rear + 0.6
	while z2 < rear - 0.4:
		for x in [-0.55, 0.55]:
			var h := rng.randf_range(0.45, 0.95)
			var sack := rng.randf() < 0.4
			_b(st, Vector3(x, g + 1.06 + h * 0.5, z2), Vector3(0.95, h, 0.8),
				Color(0.80, 0.72, 0.52) if sack else Color(0.62, 0.45, 0.25))
		z2 += 0.9
	for az in [ax.x, ax.y]:
		for side in [-1.0, 1.0]:
			_b(st, Vector3(side * (hw + 0.01), g + 0.75, az), Vector3(0.014, 0.36, 0.95), DARK)


## One-box van: short nose, white upper half, window row, split two-tone.
static func _van(st: SurfaceTool, gst: SurfaceTool, paint: Color, g: float, ax: Vector2) -> void:
	var front := ax.x - 0.75
	var rear := ax.y + 0.9
	var hw := 0.9
	_p(st, [Vector2(front, g + 0.35), Vector2(rear, g + 0.35), Vector2(rear, g + 1.92), Vector2(rear - 0.15, g + 1.98),
		Vector2(front + 0.5, g + 1.98), Vector2(front + 0.05, g + 1.3), Vector2(front, g + 1.0)], hw, paint, 0.08)
	var mid := (front + rear) * 0.5
	for side in [-1.0, 1.0]:
		var x: float = side * (hw + 0.006)
		_b(st, Vector3(x, g + 1.62, mid + 0.2), Vector3(0.012, 0.72, rear - front - 0.6), CREAM)
		_b(gst, Vector3(x * 1.002, g + 1.55, mid + 0.25), Vector3(0.012, 0.42, rear - front - 1.4), GLASS)
		_b(st, Vector3(x, g + 0.95, front + 0.95), Vector3(0.012, 0.6, 0.012), paint.darkened(0.5))   # door gap
		_b(st, Vector3(x, g + 0.40, mid), Vector3(0.014, 0.08, rear - front - 0.3), DARK)
	_b(gst, Vector3(0, g + 1.62, front + 0.25), Vector3(hw * 1.75, 0.5, 0.04), GLASS)
	_b(st, Vector3(0, g + 1.12, front - 0.01), Vector3(hw * 1.9, 0.12, 0.02), CREAM)
	_b(st, Vector3(0, g + 0.42, front - 0.06), Vector3(hw * 2.04, 0.12, 0.1), CHROME)
	_b(st, Vector3(0, g + 0.42, rear + 0.06), Vector3(hw * 2.04, 0.12, 0.1), CHROME)
	_lamps(st, front, rear, g + 0.78, hw, 0.1)
	_b(gst, Vector3(0, g + 1.55, rear + 0.01), Vector3(hw * 1.3, 0.4, 0.02), GLASS)


## Pickup: car nose and cab, open bed with side walls and a tailgate.
static func _pickup(st: SurfaceTool, gst: SurfaceTool, paint: Color, g: float, ax: Vector2) -> void:
	var front := ax.x - 1.0
	var rear := ax.y + 1.15
	var hw := 0.92
	var cab_rear := ax.x + 1.55
	_p(st, [Vector2(front, g + 0.32), Vector2(rear, g + 0.32), Vector2(rear, g + 0.62), Vector2(cab_rear, g + 0.62),
		Vector2(cab_rear, g + 0.92), Vector2(front + 0.1, g + 0.88), Vector2(front, g + 0.7)], hw, paint, 0.07)
	var cab := PackedVector2Array([Vector2(ax.x + 0.15, g + 0.9), Vector2(cab_rear, g + 0.92), Vector2(cab_rear - 0.05, g + 1.55),
		Vector2(ax.x + 0.75, g + 1.56), Vector2(ax.x + 0.35, g + 1.1)])
	CarModel._glasshouse(gst, cab, hw - 0.1, paint, [cab[0], cab[3]], [cab[2], cab[1]], [])
	var bl := rear - cab_rear
	var bz := (rear + cab_rear) * 0.5
	for side in [-1.0, 1.0]:
		_b(st, Vector3(side * (hw - 0.04), g + 0.85, bz), Vector3(0.08, 0.46, bl), paint)
		_b(st, Vector3(side * (hw + 0.006), g + 0.74, (front + cab_rear) * 0.5), Vector3(0.012, 0.03, cab_rear - front - 0.2), CHROME)
	_b(st, Vector3(0, g + 0.85, rear - 0.04), Vector3(hw * 2.0, 0.46, 0.08), paint)
	_b(st, Vector3(0, g + 0.63, bz), Vector3(hw * 1.9, 0.02, bl - 0.1), DARK.lightened(0.1))
	_b(st, Vector3(0, g + 0.62, front - 0.015), Vector3(hw * 1.1, 0.16, 0.03), DARK)
	_b(st, Vector3(0, g + 0.40, front - 0.05), Vector3(hw * 2.04, 0.12, 0.1), CHROME)
	_b(st, Vector3(0, g + 0.40, rear + 0.05), Vector3(hw * 2.04, 0.12, 0.1), CHROME)
	_lamps(st, front, rear, g + 0.62, hw, 0.1)
