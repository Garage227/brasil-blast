@tool
extends Node3D
## Zone editor preview (Mission Types and Level Layouts v1, 2026-12-07). Open
## tools/zone_preview.tscn in the Godot editor, pick a ZoneDef in `zone`, and:
##   - drag the yellow junction markers (J<n>) or the named spot markers (start, p1, drop, ...):
##     the ZoneDef .tres is updated and saved half a second after you let go;
##   - streets are drawn as lines coloured by profile (avenue orange, street yellow, alley
##     brown, gate/aisle grey), yards as white rectangles, stacks as boxes;
##   - run the scene (F6) to see the built zone from above (WASD/QE to fly, mouse wheel = height).
## The .tres stays the source of truth: tools/make_zones.gd only writes the first version.

@export var zone: ZoneDef:
	set(v):
		zone = v
		if is_inside_tree():
			_rebuild_markers()
@export var show_city := false:
	set(v):
		show_city = v
		if is_inside_tree():
			_city()
@export var snap := 1.0                       ## metres: dragged junctions snap to this grid

var _lines: MeshInstance3D
var _dirty := 0.0
var _last := {}


var _cam: Camera3D


func _ready() -> void:
	_lines = MeshInstance3D.new()
	_lines.name = "_Lines"
	add_child(_lines)
	_rebuild_markers()
	if not Engine.is_editor_hint():
		show_city = true
		_cam = Camera3D.new()
		_cam.far = 6000.0
		add_child(_cam)
		var b := zone.bounds()
		_cam.position = Vector3(b.get_center().x, 260.0, b.get_center().y + 220.0)
		_cam.look_at(Vector3(b.get_center().x, 0, b.get_center().y))
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-55, 30, 0)
		add_child(sun)
	_city()


func _unhandled_input(e: InputEvent) -> void:
	if _cam and e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam.position.y = maxf(20.0, _cam.position.y - 15.0)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam.position.y += 15.0


func _rebuild_markers() -> void:
	if zone == null:
		return
	for c in get_children():
		if c is Marker3D:
			c.free()
	var root := get_tree().edited_scene_root if Engine.is_editor_hint() else null
	for i in zone.nodes.size():
		var m := Marker3D.new()
		m.name = "J%d" % i
		m.gizmo_extents = 4.0
		add_child(m)
		m.position = zone.nodes[i]
		if root:
			m.owner = root
	for k in zone.markers.keys():
		var m := Marker3D.new()
		m.name = "M_%s" % k
		m.gizmo_extents = 2.5
		add_child(m)
		m.position = zone.markers[k]
		if root:
			m.owner = root
	_snapshot()
	_draw()


func _snapshot() -> void:
	_last.clear()
	for c in get_children():
		if c is Marker3D:
			_last[c.name] = c.position


func _process(delta: float) -> void:
	if _cam:
		var v := Vector3(Input.get_axis("ui_left", "ui_right"), 0, Input.get_axis("ui_up", "ui_down"))
		_cam.position += v * delta * 120.0
	if zone == null or not Engine.is_editor_hint():
		return
	var changed := false
	for c in get_children():
		if not c is Marker3D:
			continue
		if _last.get(c.name, c.position) != c.position:
			var p: Vector3 = c.position
			if String(c.name).begins_with("J"):
				p = p.snapped(Vector3(snap, snap, snap))
				c.position = p
				zone.nodes[int(String(c.name).substr(1))] = p
			elif String(c.name).begins_with("M_"):
				zone.markers[String(c.name).substr(2)] = p
			changed = true
	if changed:
		_snapshot()
		_draw()
		_dirty = 0.5
	if _dirty > 0.0:
		_dirty -= delta
		if _dirty <= 0.0 and zone.resource_path != "":
			ResourceSaver.save(zone, zone.resource_path)
			print("ZonePreview: saved ", zone.resource_path)


func _draw() -> void:
	if zone == null or _lines == null:
		return
	var im := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	var cols := {"avenue": Color(1.0, 0.55, 0.1), "street": Color(1.0, 0.9, 0.2), "alley": Color(0.6, 0.4, 0.2),
		"gate": Color(0.7, 0.7, 0.7), "aisle": Color(0.55, 0.55, 0.55)}
	for ed in zone.edges:
		var col: Color = cols.get(ed.get("profile", "street"), Color.WHITE)
		var a := zone.nodes[ed.a] + Vector3.UP * 0.5
		var b := zone.nodes[ed.b] + Vector3.UP * 0.5
		var half: float = ZoneDef.profile(ed.get("profile", "street")).half
		var r := (b - a).cross(Vector3.UP).normalized() * half
		for seg in [[a, b], [a + r, b + r], [a - r, b - r]]:
			im.surface_set_color(col)
			im.surface_add_vertex(seg[0])
			im.surface_set_color(col)
			im.surface_add_vertex(seg[1])
	for y in zone.yards:
		var rr: Rect2 = y.rect
		var c := [Vector3(rr.position.x, 0.5, rr.position.y), Vector3(rr.end.x, 0.5, rr.position.y), Vector3(rr.end.x, 0.5, rr.end.y), Vector3(rr.position.x, 0.5, rr.end.y)]
		for i in 4:
			im.surface_set_color(Color.WHITE)
			im.surface_add_vertex(c[i])
			im.surface_set_color(Color.WHITE)
			im.surface_add_vertex(c[(i + 1) % 4])
		for st: Rect2 in y.get("stacks", []):
			var s4 := [Vector3(st.position.x, 0.5, st.position.y), Vector3(st.end.x, 0.5, st.position.y), Vector3(st.end.x, 0.5, st.end.y), Vector3(st.position.x, 0.5, st.end.y)]
			for i in 4:
				im.surface_set_color(Color(0.4, 0.6, 0.9))
				im.surface_add_vertex(s4[i])
				im.surface_set_color(Color(0.4, 0.6, 0.9))
				im.surface_add_vertex(s4[(i + 1) % 4])
	im.surface_end()
	_lines.mesh = im


func _city() -> void:
	var old := get_node_or_null("_City")
	if old:
		old.free()
	if not show_city or zone == null or zone.resource_path == "":
		return
	var z := Zone.new()
	z.name = "_City"
	z.zone_id = zone.resource_path.get_file().get_basename()
	add_child(z)
