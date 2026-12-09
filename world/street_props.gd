extends Node3D
## Destructible street furniture for a District or Zone (Daniel 2026-12-08: lamp posts, bins with
## trash in them, bancas, orelhões, "the whole ten yards" must break and look better).
##
## How it stays cheap at 3440x1440:
##  - intact props are MultiMesh instances, one MultiMesh per kind/variant/layer per 110 m tile,
##    with a visibility range per kind (lamps carry far, bins drop out early);
##  - intact props have NO collider. Each physics frame the cars (group "vehicles") are checked
##    against a 4 m grid of props with their own footprint (BBVehicle.tuning.size), so a prop costs
##    nothing until a car is on top of it;
##  - a broken prop hides its instance and throws a handful of pooled RigidBody pieces (capped,
##    the oldest are cleared away), plus one-shot paper/magazine/letter flurries.
##
## How it stays fair (feel review: I'76 first, weight and steel; road-collision rule: nothing
## may stop or snag a car unfairly):
##  - above a kind's break speed the prop gives way: the car loses a set slice of speed (a lamp
##    post about 10 km/h head-on, a bin almost nothing), off-centre hits add a little yaw, and a
##    lamp or banca scuffs the paint (never more than a cone or barrel already does);
##  - below it, a solid prop (lamp, orelhão, banca, hydrant...) stops the approach like a post,
##    but never grabs: only the velocity into it is taken away, so you slide off or back out;
##  - thrown pieces are light against a 1.2-1.5 t car (heaviest: the banca cabinet, 110 kg) and
##    ignore the car that hit them for a moment so they never spawn inside it.
## Cars never shatter (Car Art Bible); props are allowed to come apart.
##
## A knocked-down lamp goes dark: its lens is hidden and the night light for that lamp is put out
## with a flicker (District.set_night skips dead lamps afterwards).

const _ART := preload("res://art/street_props_art.gd")
const TILE := 160.0
const CELL := 4.0
const MAX_LIVE := 70                 ## thrown pieces kept in the world; the oldest are cleared
const FAR := 320.0                   ## pieces this far from every car are cleared
const VIS := {"lamp": 560.0, "banca": 340.0, "orelhao": 280.0, "mailbox": 200.0, "sign": 220.0, "bench": 170.0,
	"hydrant": 140.0, "drum": 150.0, "basket": 140.0, "bags": 130.0, "bar": 150.0}
const SHADOWS := ["lamp", "banca", "orelhao", "mailbox", "sign"]

var host: Node3D                     ## the District (or Zone) that owns these props
var props: Array = []                ## {kind, v, xf, pos, alive, lamp, top: [mm, i], glow: [mm, i]}
## The lamps' light colour (2026-12-09): cool mercury on the avenues, sodium on the elevados,
## warm incandescent in the old streets. Set by District before finish().
var lamp_tint := Color(1.0, 0.62, 0.25)
var dead_lamps := {}                 ## District.lamp_spots index -> true once knocked down
var broken := 0                      ## props broken this run (feel log)
var _grid := {}
var _built := false
var _vehicles: Array = []
var _veh_t := 0.0
var _live: Array = []                ## thrown pieces, oldest first
var _glow_mat: ShaderMaterial
var _night := false
var _sweep_t := 0.0
var _drag: Array = []                ## [car, impulse per second, offset, seconds left]: a hit's speed loss
const DRAG_TIME := 0.09              ## spread over ~10 physics frames, so it is a thump, not a wall


func _init() -> void:
	name = "StreetProps"
	top_level = true                 ## everything here is in world space (District.point_at is global)
	add_to_group("street_props")


## Register a prop. `xf`: world transform, +X toward the road, origin on the pavement.
## `variant` < 0 picks one from the position. `lamp` is the District.lamp_spots index for lamps.
func add(kind: String, xf: Transform3D, variant := -1, lamp := -1) -> int:
	if variant < 0:
		var r := RandomNumberGenerator.new()
		r.seed = hash(Vector3i(xf.origin.round())) + hash(kind)
		variant = r.randi() % int(_ART.VARIANTS.get(kind, 1))
	var i := props.size()
	props.append({"kind": kind, "v": variant, "xf": xf, "pos": xf.origin, "alive": true, "lamp": lamp})
	var key := Vector2i(floori(xf.origin.x / CELL), floori(xf.origin.z / CELL))
	if not _grid.has(key):
		_grid[key] = []
	(_grid[key] as Array).append(i)
	if _built:
		_build_one(i)
	return i


## Build the MultiMeshes once the district has placed everything (called deferred by District).
func finish() -> void:
	if _built:
		return
	_built = true
	_glow_mat = ShaderMaterial.new()
	_glow_mat.shader = RetroMaterials.shader()
	_glow_mat.set_shader_parameter("use_vertex_color", true)
	_glow_mat.set_shader_parameter("roughness", 0.6)
	_glow_mat.set_shader_parameter("emission_strength", 1.5 if _night else 0.0)
	_glow_mat.set_shader_parameter("albedo", lamp_tint.lerp(Color.WHITE, 0.25))
	var groups := {}
	for i in props.size():
		var p: Dictionary = props[i]
		var t := Vector2i(floori(p.pos.x / TILE), floori(p.pos.z / TILE))
		var key := "%s|%d|%d|%d" % [p.kind, p.v, t.x, t.y]
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(i)
	for key in groups:
		var ids: Array = groups[key]
		var p0: Dictionary = props[ids[0]]
		var d := _ART.kind(p0.kind, p0.v)
		for layer in ["base", "top", "glow"]:
			var mesh: Mesh = d.get(layer)
			if mesh == null:
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = ids.size()
			for k in ids.size():
				mm.set_instance_transform(k, props[ids[k]].xf)
				if layer != "base":
					props[ids[k]][layer] = [mm, k]
			var mi := MultiMeshInstance3D.new()
			mi.name = "%s_%s" % [key.replace("|", "_"), layer]
			mi.multimesh = mm
			mi.material_override = _glow_mat if layer == "glow" else RetroMaterials.vertex_colour()
			mi.visibility_range_end = float(VIS.get(p0.kind, 160.0))
			mi.visibility_range_end_margin = 20.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			if not p0.kind in SHADOWS or layer == "glow":
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)


## A prop added after finish() (a cutscene set dressing one more) gets its own little MultiMesh.
func _build_one(i: int) -> void:
	var p: Dictionary = props[i]
	var d := _ART.kind(p.kind, p.v)
	for layer in ["base", "top", "glow"]:
		var mesh: Mesh = d.get(layer)
		if mesh == null:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = 1
		mm.set_instance_transform(0, p.xf)
		if layer != "base":
			p[layer] = [mm, 0]
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _glow_mat if layer == "glow" else RetroMaterials.vertex_colour()
		add_child(mi)


func set_night(on: bool) -> void:
	_night = on
	if _glow_mat:
		_glow_mat.set_shader_parameter("emission_strength", 1.5 if on else 0.0)


## Explosions (rockets, mines, barrels) knock props over too. Call on every StreetProps in the tree.
static func blast_all(tree: SceneTree, at: Vector3, radius: float) -> void:
	for n in tree.get_nodes_in_group("street_props"):
		n.blast(at, radius)


func blast(at: Vector3, radius: float) -> void:
	var r := ceili(radius / CELL)
	var c := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	for x in range(c.x - r, c.x + r + 1):
		for z in range(c.y - r, c.y + r + 1):
			for i in _grid.get(Vector2i(x, z), []):
				var p: Dictionary = props[i]
				if not p.alive:
					continue
				var to: Vector3 = p.pos - at
				to.y = 0.0
				var dist := to.length()
				if dist > radius:
					continue
				var push := to.normalized() if dist > 0.05 else Vector3.RIGHT
				_break(i, null, push * lerpf(14.0, 5.0, dist / radius), push)


# ---------------------------------------------------------------- contact

func _physics_process(delta: float) -> void:
	if props.is_empty():
		return
	_veh_t -= delta
	if _veh_t <= 0.0:
		_veh_t = 0.25
		_vehicles = get_tree().get_nodes_in_group("vehicles")
	_apply_drag(delta)
	for v in _vehicles:
		if not is_instance_valid(v):
			continue
		var car := v as RigidBody3D
		if car == null or not car.is_inside_tree():
			continue
		var vel := car.linear_velocity
		vel.y = 0.0
		if vel.length_squared() < 0.25:
			continue
		var fp := _footprint(car)
		var cp := car.global_position
		var reach := ceili((maxf(fp.x, fp.y) + 1.4) / CELL)
		var c := Vector2i(floori(cp.x / CELL), floori(cp.z / CELL))
		var inv := car.global_transform.affine_inverse()
		for x in range(c.x - reach, c.x + reach + 1):
			for z in range(c.y - reach, c.y + reach + 1):
				var cell: Array = _grid.get(Vector2i(x, z), [])
				for i in cell:
					var p: Dictionary = props[i]
					if not p.alive:
						continue
					var d := _ART.kind(p.kind, p.v)
					var l: Vector3 = inv * (p.pos + Vector3.UP * 0.5)
					if absf(l.y) > 2.6:
						continue                       # a prop on the deck above or the street below
					var r: float = d.r
					if absf(l.x) < fp.x + r and absf(l.z) < fp.y + r:
						_contact(i, car, vel, d)
	_sweep_t -= delta
	if _sweep_t <= 0.0:
		_sweep_t = 1.0
		_sweep()


func _apply_drag(delta: float) -> void:
	if _drag.is_empty():
		return
	var keep := []
	for d in _drag:
		var car = d[0]
		if not is_instance_valid(car):
			continue
		var dt := minf(delta, float(d[3]))
		(car as RigidBody3D).apply_impulse((d[1] as Vector3) * dt, d[2])
		d[3] = float(d[3]) - dt
		if float(d[3]) > 0.0001:
			keep.append(d)
	_drag = keep


func _footprint(car: Node) -> Vector2:
	if car.has_meta("prop_fp"):
		return car.get_meta("prop_fp")
	var fp := Vector2(0.95, 2.4)
	var t = car.get("tuning")
	if t != null and t.get("size") != null:
		fp = Vector2(t.size.x * 0.5, t.size.z * 0.5)
	car.set_meta("prop_fp", fp)
	return fp


func _contact(i: int, car: RigidBody3D, vel: Vector3, d: Dictionary) -> void:
	var p: Dictionary = props[i]
	var to: Vector3 = p.pos - car.global_position
	to.y = 0.0
	var n := to.normalized() if to.length() > 0.05 else vel.normalized()
	var closing := vel.dot(n)
	var kmh := vel.length() * 3.6
	if not d.solid or (kmh >= float(d.break_kmh) and closing > -0.5):
		_break(i, car, vel, n)
		return
	# Too slow to knock it down: it stands like a post. Take away only the speed into it, and ease
	# the car back out if it has crept in, so nothing ever grabs or wedges it.
	if closing > 0.0:
		car.apply_central_impulse(-n * closing * car.mass)
	car.apply_central_impulse(-n * car.mass * 0.05)


func _break(i: int, car: RigidBody3D, vel: Vector3, n: Vector3) -> void:
	var p: Dictionary = props[i]
	if not p.alive:
		return
	p.alive = false
	broken += 1
	var d := _ART.kind(p.kind, p.v)
	for layer in ["top", "glow"]:
		if p.has(layer):
			var mm: MultiMesh = p[layer][0]
			mm.set_instance_transform(p[layer][1], Transform3D(Basis.from_scale(Vector3.ONE * 0.001), p.pos - Vector3.UP * 40.0))
	if p.lamp >= 0:
		_lamp_out(p.lamp)
	var at: Vector3 = p.pos + Vector3.UP * 0.6
	var kmh := vel.length() * 3.6
	# The car pays for it: a set slice of speed (more head-on), a little yaw off-centre, a scuff.
	if car != null and is_instance_valid(car):
		var dir := vel.normalized()
		var frontal := clampf(absf(dir.dot(n)), 0.0, 1.0)
		var dv := minf(float(d.slow) * (0.35 + 0.65 * frontal), vel.length() * 0.5)
		var off: Vector3 = (p.pos - n * float(d.r)) - car.global_position
		off.y = 0.0
		_drag.append([car, -dir * dv * car.mass / DRAG_TIME, off * 0.5, DRAG_TIME])
		p["hit_kmh"] = kmh
		if float(d.dmg) > 0.0 and car.has_method("apply_hit"):
			car.call("apply_hit", float(d.dmg) * clampf(kmh / 40.0, 0.5, 1.5), at, null, true)
		var feel := get_node_or_null("/root/Feel")
		if feel and feel.has_method("is_player") and feel.is_player(car) and dv > 0.6:
			var away: Vector3 = car.global_transform.basis.inverse() * (car.global_position - at)
			away.y = 0.0
			if away.length() > 0.01:
				feel.knock(away.normalized(), clampf(dv / 6.0, 0.15, 0.6))
	# Sound and the little extras.
	var vol := linear_to_db(clampf(kmh / 50.0, 0.35, 1.3))
	var sounds: Array = d.get("sound", [])
	var sfx := get_node_or_null("/root/Sfx")
	if sfx:
		for k in sounds.size():
			sfx.at(sounds[k], at, vol - 3.0 * k, 0.12, 0.05)
	if d.get("spark", false):
		Effects.sparks(get_parent(), at, true)
	if p.kind == "lamp":
		Effects.sparks(get_parent(), (p.xf as Transform3D) * Vector3(2.6, 9.3, 0), true)
	if d.has("flurry"):
		_flurry(str(d.flurry), at + Vector3.UP * 0.4, vel)
	if d.get("geyser", false):
		_geyser(p.pos + Vector3.UP * 0.12)
	# The pieces.
	var dirn := vel.normalized() if vel.length() > 0.5 else n
	var rng := RandomNumberGenerator.new()
	rng.seed = i * 7919 + broken
	for piece in d.pieces:
		_throw(piece, p.xf, vel, dirn, car, rng, p.kind)


func _throw(piece: Dictionary, pxf: Transform3D, vel: Vector3, dirn: Vector3, car: RigidBody3D, rng: RandomNumberGenerator, kind: String) -> void:
	var rb := RigidBody3D.new()
	rb.collision_layer = 4
	rb.collision_mask = 1 | 2 | 4
	rb.mass = minf(float(piece.mass), 110.0)
	rb.continuous_cd = kind == "lamp"
	rb.can_sleep = true
	var sxf: Transform3D = piece.get("shape_xf", Transform3D())
	rb.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	rb.center_of_mass = sxf.origin
	var cs := CollisionShape3D.new()
	cs.shape = piece.shape
	cs.transform = sxf
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = piece.mesh
	mi.material_override = RetroMaterials.vertex_colour()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind in SHADOWS else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rb.add_child(mi)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	pm.bounce = 0.15
	rb.physics_material_override = pm
	add_child(rb)
	rb.global_transform = pxf * (piece.xf as Transform3D)
	# Lighter pieces fly further; long things topple over in the direction of the hit.
	# Heavy things (a banca cabinet, a pillar) are shoved and tip over; they never take off.
	var light := clampf(1.3 - float(piece.mass) / 120.0, 0.35, 1.15)
	var heavy := float(piece.mass) >= 40.0
	var side := dirn.cross(Vector3.UP)
	var lift := rng.randf_range(0.1, 0.4) if heavy else rng.randf_range(0.8, 2.6) * light
	rb.linear_velocity = vel * light * (0.7 if heavy else 1.0) + Vector3.UP * lift + side * rng.randf_range(-1.2, 1.2) * light
	var spin := 1.2 if (heavy or kind in ["lamp", "orelhao", "sign", "mailbox"]) else rng.randf_range(2.0, 6.0)
	rb.angular_velocity = Vector3.UP.cross(dirn) * spin + Vector3(rng.randf_range(-1, 1), rng.randf_range(-2, 2), rng.randf_range(-1, 1)) * light * (0.3 if heavy else 1.0)
	if car != null and is_instance_valid(car):
		rb.add_collision_exception_with(car)
		get_tree().create_timer(0.8).timeout.connect(func() -> void:
			if is_instance_valid(rb) and is_instance_valid(car):
				rb.remove_collision_exception_with(car))
	_live.append(rb)
	while _live.size() > MAX_LIVE:
		var old: Node = _live.pop_front()
		if is_instance_valid(old):
			old.queue_free()


## Once a second: clear pieces no car is near any more.
func _sweep() -> void:
	if _live.is_empty():
		return
	var cars := []
	for v in _vehicles:
		if is_instance_valid(v) and v is Node3D:
			cars.append((v as Node3D).global_position)
	var keep := []
	for rb in _live:
		if not is_instance_valid(rb):
			continue
		var near := cars.is_empty()
		for c in cars:
			if (c as Vector3).distance_squared_to(rb.global_position) < FAR * FAR:
				near = true
				break
		if near and rb.global_position.y > -50.0:
			keep.append(rb)
		else:
			rb.queue_free()
	_live = keep


# ---------------------------------------------------------------- lamps, flurries, water

func _lamp_out(idx: int) -> void:
	dead_lamps[idx] = true
	if host == null:
		return
	var l := host.get_node_or_null("Lamp%d" % idx) as Light3D
	if l == null:
		return
	# A sodium lamp dying: two flickers, then dark.
	var tw := l.create_tween()
	var e := l.light_energy
	tw.tween_property(l, "light_energy", 0.0, 0.05)
	tw.tween_property(l, "light_energy", e * 0.8, 0.06)
	tw.tween_property(l, "light_energy", 0.0, 0.08)
	tw.tween_interval(0.12)
	tw.tween_property(l, "light_energy", e * 0.4, 0.05)
	tw.tween_property(l, "light_energy", 0.0, 0.10)
	tw.tween_callback(l.queue_free)


const FLURRY := {
	"trash": [Color(0.93, 0.91, 0.85), Color(0.86, 0.82, 0.70), Color(0.66, 0.52, 0.34), Color(0.30, 0.42, 0.28), Color(0.10, 0.10, 0.11)],
	"magazines": [Color(0.85, 0.20, 0.15), Color(0.95, 0.78, 0.18), Color(0.20, 0.35, 0.70), Color(0.92, 0.90, 0.84), Color(0.15, 0.50, 0.32), Color(0.85, 0.45, 0.12)],
	"letters": [Color(0.95, 0.94, 0.90), Color(0.90, 0.88, 0.80), Color(0.84, 0.78, 0.62)],
}
static var _flurry_mat: StandardMaterial3D
static var _flurry_mesh: QuadMesh


func _flurry(kind: String, at: Vector3, vel: Vector3) -> void:
	if _flurry_mat == null:
		_flurry_mat = StandardMaterial3D.new()
		_flurry_mat.vertex_color_use_as_albedo = true
		_flurry_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_flurry_mat.roughness = 0.9
		_flurry_mesh = QuadMesh.new()
		_flurry_mesh.size = Vector2(0.22, 0.16)
		_flurry_mesh.material = _flurry_mat
	var cols: Array = FLURRY.get(kind, FLURRY.trash)
	var pt := CPUParticles3D.new()
	pt.mesh = _flurry_mesh
	pt.amount = 22 if kind == "magazines" else 16
	pt.one_shot = true
	pt.explosiveness = 0.92
	pt.lifetime = 4.0
	pt.local_coords = false
	pt.direction = (vel.normalized() * 0.6 + Vector3.UP).normalized()
	pt.spread = 55.0
	pt.initial_velocity_min = 2.0 + vel.length() * 0.15
	pt.initial_velocity_max = 4.0 + vel.length() * 0.35
	pt.gravity = Vector3(0, -2.2, 0)            # paper flutters down slowly
	pt.damping_min = 1.2
	pt.damping_max = 2.4
	pt.angular_velocity_min = -360.0
	pt.angular_velocity_max = 360.0
	pt.particle_flag_rotate_y = true
	pt.scale_amount_min = 0.7
	pt.scale_amount_max = 1.4
	var g := Gradient.new()
	g.offsets = PackedFloat32Array()
	g.colors = PackedColorArray()
	for k in cols.size():
		g.add_point(float(k) / maxf(1.0, float(cols.size() - 1)), cols[k])
	pt.color_initial_ramp = g
	add_child(pt)
	pt.global_position = at
	pt.emitting = true
	get_tree().create_timer(5.0).timeout.connect(pt.queue_free)


## A knocked-off hydrant: a white column of water for nine seconds, falling as spray.
func _geyser(at: Vector3) -> void:
	var m := QuadMesh.new()
	m.size = Vector2(0.45, 0.45)
	m.material = Effects.soft_smoke_mat()
	var pt := CPUParticles3D.new()
	pt.mesh = m
	pt.amount = 140
	pt.lifetime = 1.7
	pt.local_coords = false
	pt.direction = Vector3.UP
	pt.spread = 5.0
	pt.initial_velocity_min = 8.0
	pt.initial_velocity_max = 11.5
	pt.gravity = Vector3(0, -9.8, 0)
	pt.scale_amount_min = 0.5
	pt.scale_amount_max = 1.6
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.35))
	sc.add_point(Vector2(1.0, 1.6))
	pt.scale_amount_curve = sc
	var g := Gradient.new()
	g.set_color(0, Color(0.95, 0.97, 1.0, 0.75))
	g.set_color(1, Color(0.82, 0.88, 0.94, 0.0))
	pt.color_ramp = g
	add_child(pt)
	pt.global_position = at
	pt.emitting = true
	var sfx := get_node_or_null("/root/Sfx")
	if sfx:
		sfx.at("splash", at, -2.0, 0.1)
	get_tree().create_timer(9.0).timeout.connect(func() -> void:
		if is_instance_valid(pt):
			pt.emitting = false)
	get_tree().create_timer(11.5).timeout.connect(pt.queue_free)
