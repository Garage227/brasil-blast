class_name TrackKit
extends RefCounted
## Greybox building blocks for the test track: boxes, wedges, slopes, heightmaps, props.
## Surfaces are tagged with metadata ("surface_name", "surface_grip") that the car's rays read.

const SURFACES := {
	"asphalt": 1.0,
	"wet": 0.70,
	"cobble": 0.85,   # paralelepípedo
	"dirt": 0.60,
	"oil": 0.25,
	"concrete": 1.0,
}

var root: Node3D
var _mats := {}


func _init(parent: Node3D) -> void:
	root = parent


func mat(col: Color) -> Material:
	return RetroMaterials.solid(col)


func tag(body: CollisionObject3D, surface: String) -> void:
	body.set_meta("surface_name", surface)
	body.set_meta("surface_grip", SURFACES.get(surface, 1.0))


func box(pos: Vector3, size: Vector3, col: Color, surface := "asphalt", basis := Basis(), collide := true) -> Node3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat(col)
	if not collide:
		mi.transform = Transform3D(basis, pos)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		return mi
	var sb := StaticBody3D.new()
	sb.transform = Transform3D(basis, pos)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	sb.add_child(cs)
	sb.add_child(mi)
	tag(sb, surface)
	root.add_child(sb)
	return sb


## A painted line on the ground (no collision).
func paint(pos: Vector3, size_xz: Vector2, col := Color(0.95, 0.95, 0.9), yaw := 0.0) -> void:
	box(pos + Vector3(0, 0.006, 0), Vector3(size_xz.x, 0.01, size_xz.y), col, "", Basis(Vector3.UP, yaw), false)


## Painted ring of short dashes.
func ring(centre: Vector3, radius: float, col := Color(0.95, 0.95, 0.9), segments := 64) -> void:
	for i in segments:
		var a := TAU * i / segments
		var p := centre + Vector3(cos(a), 0, sin(a)) * radius
		paint(p, Vector2(0.25, TAU * radius / segments * 0.6), col, -a)


## Sloped slab whose top surface runs from start (y0) to end (y1) along its local -Z.
func slope(start: Vector3, end: Vector3, width: float, col: Color, thickness := 1.0, surface := "asphalt") -> Node3D:
	var d := end - start
	var flat := Vector3(d.x, 0, d.z)
	var length := d.length()
	var yaw := atan2(-flat.x, -flat.z)
	var pitch := atan2(d.y, flat.length())
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var mid := (start + end) * 0.5 - b.y * thickness * 0.5
	return box(mid, Vector3(width, thickness, length), col, surface, b)


## Wedge kicker: rises from 0 to height over length, along -Z after rotation by yaw.
func wedge(pos: Vector3, yaw: float, length: float, width: float, height: float, col: Color) -> Node3D:
	var hw := width * 0.5
	var pts := PackedVector3Array([
		Vector3(-hw, 0, 0), Vector3(hw, 0, 0),
		Vector3(-hw, 0, -length), Vector3(hw, 0, -length),
		Vector3(-hw, height, -length), Vector3(hw, height, -length)])
	var sb := StaticBody3D.new()
	sb.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	var cs := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	cs.shape = shape
	sb.add_child(cs)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := [[0, 4, 2], [1, 3, 5], [0, 1, 5], [0, 5, 4], [2, 4, 5], [2, 5, 3], [0, 2, 3], [0, 3, 1]]
	for t in tris:
		for i in t:
			st.add_vertex(pts[i])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat(col)
	sb.add_child(mi)
	tag(sb, "concrete")
	root.add_child(sb)
	return sb


## Bumpy strip from a heightmap (cell metres, heights in metres) laid along -Z from origin.
func heightmap(origin: Vector3, cells_x: int, cells_z: int, cell: float, heights: PackedFloat32Array, col: Color, surface: String) -> Node3D:
	var sb := StaticBody3D.new()
	var w := cells_x + 1
	var dpt := cells_z + 1
	var cs := CollisionShape3D.new()
	var hs := HeightMapShape3D.new()
	hs.map_width = w
	hs.map_depth = dpt
	hs.map_data = heights
	cs.shape = hs
	cs.scale = Vector3(cell, 1.0, cell)
	sb.add_child(cs)
	# HeightMapShape3D is centred on its node; shift so the strip starts at origin and runs along -Z.
	sb.position = origin + Vector3(0, 0, -(dpt - 1) * cell * 0.5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := -(w - 1) * cell * 0.5
	var z0 := -(dpt - 1) * cell * 0.5
	for iz in cells_z:
		for ix in cells_x:
			var h00 := heights[iz * w + ix]
			var h10 := heights[iz * w + ix + 1]
			var h01 := heights[(iz + 1) * w + ix]
			var h11 := heights[(iz + 1) * w + ix + 1]
			var p00 := Vector3(x0 + ix * cell, h00, z0 + iz * cell)
			var p10 := Vector3(x0 + (ix + 1) * cell, h10, z0 + iz * cell)
			var p01 := Vector3(x0 + ix * cell, h01, z0 + (iz + 1) * cell)
			var p11 := Vector3(x0 + (ix + 1) * cell, h11, z0 + (iz + 1) * cell)
			var shade := 0.85 + 0.15 * float((ix + iz) % 2)
			st.set_color(Color(col.r * shade, col.g * shade, col.b * shade))
			for p in [p00, p10, p11, p00, p11, p01]:
				st.add_vertex(p)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = RetroMaterials.vertex_colour()
	sb.add_child(mi)
	tag(sb, surface)
	root.add_child(sb)
	return sb


func cone(pos: Vector3) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.mass = 4.0
	rb.position = pos + Vector3(0, 0.36, 0)
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.16
	shape.height = 0.7
	cs.shape = shape
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.03
	cm.bottom_radius = 0.18
	cm.height = 0.7
	cm.radial_segments = 6
	mi.mesh = cm
	mi.material_override = mat(Color(1.0, 0.45, 0.05))
	rb.add_child(mi)
	rb.collision_layer = 4
	rb.collision_mask = 1 | 2 | 4
	root.add_child(rb)
	return rb


func dummy_car(pos: Vector3, size: Vector3, kg: float, col: Color, label: String) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = label
	rb.mass = kg
	rb.position = pos + Vector3(0, size.y * 0.5 + 0.05, 0)
	rb.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	rb.center_of_mass = Vector3(0, -size.y * 0.15, 0)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = 0.0
	rb.physics_material_override = pm
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat(col)
	rb.add_child(mi)
	var top := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(size.x * 0.8, size.y * 0.4, size.z * 0.45)
	top.mesh = tm
	top.position = Vector3(0, size.y * 0.7, 0.1)
	top.material_override = mat(col.darkened(0.4))
	rb.add_child(top)
	rb.collision_layer = 2
	rb.collision_mask = 1 | 2 | 4
	root.add_child(rb)
	return rb


func barrel(pos: Vector3) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.mass = 60.0
	rb.position = pos + Vector3(0, 0.45, 0)
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.3
	shape.height = 0.9
	cs.shape = shape
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.3
	cm.bottom_radius = 0.3
	cm.height = 0.9
	cm.radial_segments = 8
	mi.mesh = cm
	mi.material_override = mat(Color(0.15, 0.35, 0.6))
	rb.add_child(mi)
	rb.collision_layer = 4
	rb.collision_mask = 1 | 2 | 4
	root.add_child(rb)
	return rb


## Trigger volume that reports the player car entering.
func trigger(pos: Vector3, size: Vector3, zone: int, kind: String, yaw := 0.0) -> Area3D:
	var a := Area3D.new()
	a.transform = Transform3D(Basis(Vector3.UP, yaw), pos + Vector3(0, size.y * 0.5, 0))
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	a.add_child(cs)
	a.collision_layer = 0
	a.collision_mask = 2
	a.set_meta("zone", zone)
	a.set_meta("kind", kind)
	root.add_child(a)
	return a


func sign_post(pos: Vector3, text: String, yaw := 0.0) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 96
	l.pixel_size = 0.02
	l.outline_size = 16
	l.modulate = Color(1.0, 0.85, 0.3)
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.position = pos + Vector3(0, 3.5, 0)
	l.rotation.y = yaw
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	root.add_child(l)
	box(pos + Vector3(0, 1.3, 0), Vector3(0.15, 2.6, 0.15), Color(0.3, 0.3, 0.3), "", Basis(), false)
