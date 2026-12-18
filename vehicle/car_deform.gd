class_name CarDeform
extends Node
## Bodywork you can read (damage pass, 2026-12-06). Crashes and blasts dent the real body mesh
## where they land, and each facing's armour shows on the car as parts: the bumper sags then
## drops, the bonnet or boot lid springs and flaps then flies off, a door swings ajar then goes.
## A part that's gone means that facing is bare: crits land more easily there (engine under an
## open bonnet, tank under a missing boot lid, driver behind a missing door). Enemy wheels can
## come off once they run on the rim. Enemy parts on the road are scrap the player can pick up.
##
## Cheap by design: nothing is copied until a car takes its first dent or loses a part, dents
## rebuild a car's own mesh at most ~12 times a second, and loose parts share one global cap.

const MAX_SHIFT := 0.20          ## m: the most a vertex moves from where the factory put it
const MAX_LOOSE := 24            ## loose parts in the world at once, every car together
const PART_LIFE := 14.0          ## s a loose part lies on the road before it's cleared
const REBUILD_GAP := 0.08        ## s between mesh rebuilds per car
const DENT_RANGE := 160.0        ## m from the camera: farther cars skip the dent (nobody sees it)
const PART_MASS := {"bumper_f": 14.0, "bumper_r": 14.0, "bonnet": 18.0, "boot": 14.0, "door_l": 22.0, "door_r": 22.0, "wheel": 20.0}
## Scrap paid for a part the player drives over (Cr$, x1 + 25% per tier).
const SCRAP := {"bumper_f": 40, "bumper_r": 40, "bonnet": 80, "boot": 70, "door_l": 60, "door_r": 60, "wheel": 100}
const PART_NAMES := {"bumper_f": "para-choque", "bumper_r": "para-choque", "bonnet": "capô", "boot": "tampa da mala",
	"door_l": "porta", "door_r": "porta", "wheel": "roda"}
## Which part shows each facing's plates, in the order they let go.
const FACING_PARTS := {"front": ["bumper_f", "bonnet"], "rear": ["bumper_r", "boot"], "left": ["door_l"], "right": ["door_r"]}

## Panel seams of the hero fastback (CarSpecs.hero_spec has them only in its painter).
const HERO_PANELS := {"doors": [-0.92, 0.30], "door_y": Vector2(0.32, 0.90), "ws": Vector2(-0.95, -0.48), "rw": Vector2(0.45, 1.70)}

static var _loose: Array[RigidBody3D] = []
static var _region_cache := {}

var car: BBVehicle
var model: MeshInstance3D
var spec: Dictionary
var state := {}                  ## part id -> 0 on, 1 loose (hanging), 2 off
var lost_wheels := {}            ## wheel index -> true
var _targets: Array[Dictionary] = []
var _owned := false
var _dirty := false
var _rebuild_t := 0.0
var _hinged := {}                ## part id -> {pivot, axis, rest, max, ang, vel}
var _regions := {}               ## part id -> {target index -> PackedInt32Array of triangle starts}
var _rng := RandomNumberGenerator.new()
var _pending_loose: Array[String] = []
var _pending_ops: Array[Callable] = []   ## deferred crash work (creases, torn panels), one per frame
## Hostile cars near the camera copy their mesh for denting ahead of time, one car per frame,
## so the killing frame doesn't pay the 2-3 ms first-dent copy (perf pass 2026-12-08).
const PREWARM_RANGE := 70.0
static var _warm_frame := -1


static func enabled_for(v: BBVehicle) -> bool:
	return CarParts.detail and v.get_node_or_null("Model") is MeshInstance3D


func _ready() -> void:
	car = get_parent() as BBVehicle
	model = car.get_node_or_null("Model") as MeshInstance3D
	_rng.seed = hash(car.name) ^ (car.get_instance_id() & 0xffff)
	spec = CarArt.spec_for(car.model_kind, car.body_color)
	if not spec.has("ws") and car.model_kind == "coupe":
		# The hero spec paints its seams instead of listing them: same numbers as hero_paint.
		spec = spec.duplicate()
		spec.merge(HERO_PANELS)
	for p in _parts_for_kind():
		state[p] = 0
	# The run applies the saved condition after the car is built: read it a frame later.
	_carry_over.call_deferred()


func _carry_over() -> void:
	if not is_instance_valid(car) or car.is_wrecked:
		return
	# Damage carried over from the last job shows from the first frame: dents and missing parts.
	var ch: float = car.condition.get("chassis", 100.0)
	if ch < 90.0:
		var n := int((100.0 - ch) / 12.0)
		var hw := car.tuning.size.x * 0.5
		var hz := car.tuning.size.z * 0.5
		for i in n:
			var f: String = ["front", "rear", "left", "right"][_rng.randi() % 4]
			var lp := Vector3(_rng.randf_range(-hw, hw) * 0.7, -car.tuning.com_height + 0.55, _rng.randf_range(-hz, hz) * 0.6)
			match f:
				"front": lp.z = -hz
				"rear": lp.z = hz
				"left": lp.x = -hw
				"right": lp.x = hw
			var wp := car.global_transform * lp
			_dent(wp, (car.global_position - wp).normalized(), 22.0)
	refresh(0.0, true)
	seat_attachments()


## Pieces bolted to a panel (mascot and scoop on the bonnet, chin spoiler on the front bumper,
## ducktail or wing on the boot lid) follow that panel: they swing with it while it hangs and
## leave with it. Safe to call again (VanityArt.dress calls it after dressing a damaged car).
func seat_attachments() -> void:
	if not is_instance_valid(car):
		return
	for n in car.get_tree().get_nodes_in_group(CarArt.ATTACH_GROUP) if car.is_inside_tree() else []:
		if not car.is_ancestor_of(n):
			continue
		var p := String((n as Node).get_meta("panel", ""))
		if p == "" or not state.has(p):
			continue
		match int(state[p]):
			1:
				_ride_hinge(n as Node3D, p)
			2:
				(n as Node).queue_free()


func _attachments_on(part: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for c in car.get_children():
		if c is Node3D and (c as Node).is_in_group(CarArt.ATTACH_GROUP) and String((c as Node).get_meta("panel", "")) == part:
			out.append(c as Node3D)
	return out


func _ride_hinge(n: Node3D, part: String) -> void:
	if not _hinged.has(part):
		return
	var pivot: Node3D = _hinged[part].pivot
	if is_instance_valid(pivot) and n.get_parent() != pivot:
		n.reparent(pivot, true)


func _parts_for_kind() -> Array[String]:
	var out: Array[String] = []
	var k := car.model_kind
	if spec.get("bumper", "chrome") != "none":
		out.append_array(["bumper_f", "bumper_r"])
	if spec.has("ws") and k not in ["bus"]:
		out.append("bonnet")
	if spec.has("rw") and not spec.has("bed_shell") and not spec.has("rear_hatch") and k not in ["bus", "van", "truck"]:
		out.append("boot")
	if spec.has("doors") and (spec.doors as Array).size() >= 2 and k not in ["bus"]:
		out.append_array(["door_l", "door_r"])
	return out


# =============================================================================
# Hits
# =============================================================================

## Called by the car for every hit that got through: dents for crashes and blasts, then parts.
func on_hit(amount: float, world_point: Vector3, facing: String, impact: bool, blast: bool) -> void:
	if car.is_wrecked:
		return
	if impact or blast or amount >= 10.0:
		var dir := car.global_position - world_point
		if facing == "top":
			dir = -car.global_transform.basis.y
		dir.y *= 0.3
		_dent(world_point, dir.normalized() if dir.length() > 0.01 else Vector3.DOWN, amount * (1.0 if impact or blast else 0.5))
	refresh(amount, false, facing)


## Bring the parts in line with the armour on each facing. `quiet` = no debris (job start).
func refresh(hit: float, quiet: bool, hit_facing := "") -> void:
	var ch: float = car.condition.get("chassis", 100.0)
	for f in FACING_PARTS:
		var a: float = car.condition.get("armour_" + f, 100.0)
		var parts: Array = FACING_PARTS[f]
		for i in parts.size():
			var p: String = parts[i]
			if not state.has(p) or int(state[p]) >= 2:
				continue
			var hard: bool = hit >= (12.0 if f in ["left", "right"] else 14.0) and hit_facing == f
			var off := false
			var loose := false
			if p.begins_with("bumper"):
				loose = a < 50.0
				off = a <= 0.0
			elif p.begins_with("door"):
				loose = a < 30.0
				off = a <= 0.0 and (ch < 50.0 or hard or quiet)
			else:
				loose = a < 25.0
				off = a <= 0.0 and (ch < 60.0 or hard or quiet)
			if off:
				_detach(p, quiet)
			elif loose and int(state[p]) == 0:
				_loosen(p, quiet)


## True once the part that covers this facing is gone: the soft parts underneath show.
func exposed(facing: String) -> bool:
	for p in FACING_PARTS.get(facing, []):
		if String(p).begins_with("bumper"):
			continue
		if int(state.get(p, 0)) >= 2:
			return true
	return false


## The killing blow (wreck, first stage): a deep crumple where it landed plus two smaller ones
## around it, the panels on that facing torn off and thrown along the blow, every other part
## sprung loose so it rattles until the tank goes.
func crash(world_point: Vector3, hit_dir: Vector3, impact: bool) -> void:
	if model == null:
		return
	var dir := hit_dir if hit_dir.length() > 0.1 else (car.global_position - world_point)
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else -car.global_transform.basis.z
	var amount := 34.0 if impact else 24.0
	_dent(world_point, dir, amount)
	var side := dir.cross(Vector3.UP).normalized()
	# The killing frame does the main crumple only; the two side creases and the torn panels follow
	# one per frame (a frame is 8-16 ms, the mesh rebuild is throttled to 80 ms anyway), which took
	# wreck stage 1 from ~5-6 ms to ~2 ms in the cloud (perf pass 2026-12-08).
	var wp2 := world_point + side * 0.55 + Vector3.UP * 0.15
	var wp3 := world_point - side * 0.55 - Vector3.UP * 0.05
	_pending_ops.append(func() -> void: _dent(wp2, dir, amount * 0.6))
	_pending_ops.append(func() -> void: _dent(wp3, dir, amount * 0.5))
	var lp := car.global_transform.affine_inverse() * world_point
	var f := "front"
	if absf(lp.x) * 1.6 > absf(lp.z):
		f = "right" if lp.x > 0.0 else "left"
	elif lp.z > 0.0:
		f = "rear"
	var torn: Array = FACING_PARTS.get(f, [])
	var at := 0
	for p in torn:
		if state.has(p) and int(state[p]) < 2:
			var push := dir * 4.0
			var part: String = p
			_pending_ops.insert(at, func() -> void:
				if state.has(part) and int(state[part]) < 2:
					_detach(part, false, push))
			at += 1
	for p in state:
		if int(state[p]) == 0 and not p in torn:
			_pending_loose.append(p)      # one per frame, so the killing frame stays light


## After the tank: the roof sags into the cabin (fire and heat), the shell sits lower.
func roof_sag() -> void:
	if model == null:
		return
	var top := car.global_transform * Vector3(0, -car.tuning.com_height + car.tuning.size.y * 0.95, 0.2)
	_dent(top, -car.global_transform.basis.y, 30.0)


## A loose part rings when it lands or bounces hard (a few times, then it lies quiet).
static func _clank_on_land(rb: RigidBody3D) -> void:
	rb.contact_monitor = true
	rb.max_contacts_reported = 1
	rb.set_meta("clanks", 0)
	rb.body_entered.connect(func(_b: Node) -> void:
		var n: int = rb.get_meta("clanks", 0)
		var v := rb.linear_velocity.length()
		if n >= 3 or v < 2.0:
			return
		rb.set_meta("clanks", n + 1)
		Sfx.at("clank", rb.global_position, linear_to_db(clampf(v / 8.0, 0.25, 1.0)) - 4.0, 0.12, 0.05)
		if v > 5.0:
			Effects.sparks(rb.get_parent(), rb.global_position, true))


## Tear one panel off now (Mayhem: a driver thrown through the door; a takedown's struck side).
## `what` is a part id ("door_l") or a facing ("front"): the first panel still on there goes.
## A hanging panel leaves for free; one still on is cut on the next frame (keeps the hit frame light).
func shed(what: String, push := Vector3.ZERO) -> bool:
	var cands: Array = FACING_PARTS.get(what, [what])
	for p in cands:
		if not state.has(p) or int(state[p]) >= 2:
			continue
		var part: String = p
		if int(state[part]) == 1:
			_detach(part, false, push)
		else:
			_pending_ops.push_front(func() -> void:
				if state.has(part) and int(state[part]) < 2:
					_detach(part, false, push))
		return true
	return false


## The wreck goes up: whatever is still on flies off in the blast.
func blow_apart(push: Vector3) -> void:
	var order: Array[String] = ["bonnet", "boot", "door_l", "door_r", "bumper_f", "bumper_r"]
	var n := 0
	for p in order:
		if state.has(p) and int(state[p]) < 2 and (n < 3 or _rng.randf() < 0.4):
			# Hanging parts are already cut and leave for free; a part still on needs a cut
			# (~2.5 ms), so only the first of those goes in the blast frame.
			if n == 0 or int(state[p]) == 1:
				_detach(p, false, push * 1.5)
			else:
				var part := p
				_pending_ops.append(func() -> void:
					if state.has(part) and int(state[part]) < 2:
						_detach(part, false, push * 1.5))
			n += 1
	var wi := _rng.randi() % car.wheels.size()
	if not lost_wheels.has(wi):
		lose_wheel(wi, push)


# =============================================================================
# Dents
# =============================================================================

func _own() -> void:
	if _owned:
		return
	_owned = true
	for mi in _mesh_nodes():
		var t := {"mi": mi, "surf": []}
		var mesh := mi.mesh
		var nm := ArrayMesh.new()
		for si in mesh.get_surface_count():
			var arr := mesh.surface_get_arrays(si)
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if idx.size() > 0:
				# Unindex: every triangle owns its corners, so a part can leave without tearing its neighbours.
				var nv := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				for k in Mesh.ARRAY_MAX:
					if k == Mesh.ARRAY_INDEX or arr[k] == null:
						continue
					arr[k] = _expand(arr[k], idx, nv)
				arr[Mesh.ARRAY_INDEX] = null
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var mat: Material = mesh.surface_get_material(si)
			var dead := PackedByteArray()
			dead.resize(v.size())
			(t.surf as Array).append({"arr": arr, "base": v.duplicate(), "cur": v.duplicate(), "dead": dead, "mat": mat})
			nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			if mat:
				nm.surface_set_material(si, mat)
		mi.mesh = nm
		_targets.append(t)


static func _expand(a: Variant, idx: PackedInt32Array, nv: int) -> Variant:
	if a is PackedVector3Array:
		var s: PackedVector3Array = a
		var o := PackedVector3Array()
		o.resize(idx.size())
		for i in idx.size():
			o[i] = s[idx[i]]
		return o
	if a is PackedVector2Array:
		var s2: PackedVector2Array = a
		var o2 := PackedVector2Array()
		o2.resize(idx.size())
		for i in idx.size():
			o2[i] = s2[idx[i]]
		return o2
	if a is PackedColorArray:
		var sc: PackedColorArray = a
		var oc := PackedColorArray()
		oc.resize(idx.size())
		for i in idx.size():
			oc[i] = sc[idx[i]]
		return oc
	if a is PackedFloat32Array:
		# Tangents (4 per vertex) and the like.
		var sf: PackedFloat32Array = a
		var per := sf.size() / maxi(1, nv)
		var of := PackedFloat32Array()
		of.resize(idx.size() * per)
		for i in idx.size():
			for j in per:
				of[i * per + j] = sf[idx[i] * per + j]
		return of
	return null


## The car's own visible bodywork: the lower body, the cabin and the trim (not mirrors, not people).
func _mesh_nodes() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = [model]
	for c in model.get_children():
		if c is MeshInstance3D and not String(c.name).begins_with("GreenhouseMirror") and not String(c.name).begins_with("Reveal") \
				and (c as MeshInstance3D).mesh != null and not c.has_meta("no_deform"):
			out.append(c as MeshInstance3D)
	return out


static func _h3(p: Vector3) -> Vector3:
	var a := sin(p.dot(Vector3(127.1, 311.7, 74.7))) * 43758.5453
	var b := sin(p.dot(Vector3(269.5, 183.3, 246.1))) * 43758.5453
	var c := sin(p.dot(Vector3(113.5, 271.9, 124.6))) * 43758.5453
	return Vector3(a - floorf(a), b - floorf(b), c - floorf(c)) * 2.0 - Vector3.ONE


## Push the metal in around a hit. Coincident corners move together (the crumple noise comes from
## the factory position), so the shell never tears; the flat-shaded facets show the creases.
func _dent(world_point: Vector3, world_dir: Vector3, amount: float) -> void:
	if model == null or amount < 4.0:
		return
	var cam := car.get_viewport().get_camera_3d() if car.is_inside_tree() else null
	if cam and cam.global_position.distance_to(world_point) > DENT_RANGE:
		return
	_own()
	var inv := model.global_transform.affine_inverse()
	var p := inv * world_point
	var dir := (inv.basis * world_dir)
	dir = dir.normalized() if dir.length() > 0.001 else Vector3.DOWN
	var depth := clampf(amount * 0.0038, 0.02, 0.13)
	var r := clampf(0.34 + amount * 0.008, 0.34, 0.8)
	var r2 := r * r
	for t in _targets:
		var mi: MeshInstance3D = t.mi
		if not is_instance_valid(mi):
			continue
		var to_local := mi.transform.affine_inverse()
		var lp := to_local * p
		var ld := (to_local.basis * dir).normalized()
		for sd in t.surf:
			var cur: PackedVector3Array = sd.cur
			var base: PackedVector3Array = sd.base
			for i in cur.size():
				var d2 := cur[i].distance_squared_to(lp)
				if d2 >= r2:
					continue
				var k := 1.0 - sqrt(d2) / r
				k = k * k * (3.0 - 2.0 * k)
				var n := _h3(base[i] * 9.0) * 0.06   # was 0.25: per-vertex jitter made spiky crumples (2026-12-07)
				var nv := cur[i] + (ld + n) * depth * k
				var off := nv - base[i]
				if off.length() > MAX_SHIFT:
					nv = base[i] + off.normalized() * MAX_SHIFT
				cur[i] = nv
			sd.cur = cur
	_dirty = true
	_knock_attachments(world_point, world_dir, depth, r)


## A dent under a bolted-on piece knocks it too: pushed in with the skin and bent a few degrees,
## so a hood gun or a mascot never floats over a crumpled bonnet. Capped so it stays usable.
func _knock_attachments(world_point: Vector3, world_dir: Vector3, depth: float, r: float) -> void:
	for c in car.get_children():
		if not (c is Node3D and (c as Node).is_in_group(CarArt.ATTACH_GROUP)):
			continue
		var n := c as Node3D
		var d := n.global_position.distance_to(world_point)
		if d >= r * 1.3:
			continue
		var k := 1.0 - d / (r * 1.3)
		var base: Vector3 = n.get_meta("rest_pos", n.position)
		n.set_meta("rest_pos", base)
		var ld := (car.global_transform.basis.inverse() * world_dir).normalized()
		var np := n.position + ld * depth * k * 0.7
		if np.distance_to(base) > MAX_SHIFT * 0.6:
			np = base + (np - base).normalized() * MAX_SHIFT * 0.6
		n.position = np
		var bend := clampf(depth * k * 0.9, 0.0, 0.07)
		var axis := ld.cross(Vector3.UP)
		if axis.length() > 0.01 and absf(n.get_meta("bent", 0.0)) < 0.16:
			n.set_meta("bent", float(n.get_meta("bent", 0.0)) + bend)
			n.rotate_object_local(n.basis.inverse() * axis.normalized(), bend)


func _process(delta: float) -> void:
	if not _pending_ops.is_empty():
		_pending_ops.pop_front().call()
	elif not _owned and model and car.ai_controlled and car.team in [1, 2, 3] and not car.is_wrecked:
		var f := Engine.get_process_frames()
		if f != _warm_frame and f % 4 == 0:
			var cam := car.get_viewport().get_camera_3d()
			if cam and cam.global_position.distance_squared_to(car.global_position) < PREWARM_RANGE * PREWARM_RANGE:
				_warm_frame = f
				_own()
	if _pending_ops.is_empty() and not _pending_loose.is_empty():
		var lp: String = _pending_loose.pop_front()
		if int(state.get(lp, 2)) == 0:
			_loosen(lp, false)
	_rebuild_t -= delta
	if _dirty and _rebuild_t <= 0.0:
		_rebuild()
	if not _hinged.is_empty():
		_swing(delta)


func _rebuild() -> void:
	_dirty = false
	_rebuild_t = REBUILD_GAP
	for t in _targets:
		var mi: MeshInstance3D = t.mi
		if not is_instance_valid(mi):
			continue
		var nm := ArrayMesh.new()
		var si := 0
		for sd in t.surf:
			var arr: Array = sd.arr
			var v: PackedVector3Array = (sd.cur as PackedVector3Array).duplicate()
			var dead: PackedByteArray = sd.dead
			for i in v.size():
				if dead[i] != 0:
					v[i] = Vector3.ZERO           # collapsed: a zero-area triangle draws nothing
			arr[Mesh.ARRAY_VERTEX] = v
			nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			if sd.mat:
				nm.surface_set_material(si, sd.mat)
			si += 1
		mi.mesh = nm


# =============================================================================
# Parts
# =============================================================================

## Spec-space triangles (by start vertex) of a part, per target. Worked out once per car on demand.
func _region(part: String) -> Dictionary:
	if _regions.has(part):
		return _regions[part]
	_own()
	var out := {}
	# Cars built with their panels as separate meshes (the hero Opala, 2026-12-18): a part is
	# its named meshes, whole, cut along the real shut lines.
	var panels: Dictionary = model.get_meta("panels", {})
	if panels.has(part):
		var names: Array = panels[part]
		for ti in _targets.size():
			var pt: Dictionary = _targets[ti]
			if not String((pt.mi as Node).name) in names:
				continue
			var all := PackedInt32Array()
			var n := 0
			for sd in pt.surf:
				n += (sd.base as PackedVector3Array).size()
			for i in range(0, n, 3):
				all.append(i)
			if all.size() > 0:
				out[ti] = all
		_regions[part] = out
		return out
	var zn: float = float(spec.z.x)
	var zb: float = float(spec.z.y)
	var by := float(spec.get("bumper_y", 0.42))
	var ws: Vector2 = spec.get("ws", Vector2(zn, zn))
	var rw: Vector2 = spec.get("rw", Vector2(zb, zb))
	var doors: Array = spec.get("doors", [0.0, 0.0])
	var dy: Vector2 = spec.get("door_y", Vector2(0.32, 0.90))
	var hw := 0.0
	for q in spec.hw:
		hw = maxf(hw, (q as Vector2).y)
	for ti in _targets.size():
		var t: Dictionary = _targets[ti]
		var mi: MeshInstance3D = t.mi
		var is_body := mi == model
		var is_cabin := String(mi.name) == "Greenhouse"
		var xf := mi.transform if not is_body else Transform3D.IDENTITY
		var tris := PackedInt32Array()
		var start := 0
		for sd in t.surf:
			var base: PackedVector3Array = sd.base
			var nrm: PackedVector3Array = (sd.arr as Array)[Mesh.ARRAY_NORMAL] if (sd.arr as Array)[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			for i in range(0, base.size() - 2, 3):
				var c := xf * ((base[i] + base[i + 1] + base[i + 2]) / 3.0)
				if part == "bonnet" or part == "boot":
					# Judge a loft quad by its whole centre, so both halves go together: half-quads
					# left behind made a sawtooth of spikes round the opening (Daniel 2026-12-07).
					var j := i + 3 if (i / 3) % 2 == 0 else i - 3
					if j >= 0 and j + 2 < base.size() and _shared(base, i, j) == 2:
						c = xf * ((base[i] + base[i + 1] + base[i + 2] + base[j] + base[j + 1] + base[j + 2]) / 6.0)
				var n := Vector3.ZERO
				if nrm.size() == base.size():
					n = (xf.basis * (nrm[i] + nrm[i + 1] + nrm[i + 2])).normalized()
				var take := false
				match part:
					"bumper_f":
						take = not is_body and not is_cabin and c.z < zn + 0.10 and absf(c.y - by) < 0.085
					"bumper_r":
						take = not is_body and not is_cabin and c.z > zb - 0.10 and absf(c.y - by) < 0.085
					# (The loft's stored normals may face in or out, so sides go by position.)
					"bonnet":
						take = is_body and absf(n.y) > 0.45 and c.y > by + 0.18 and c.z > zn + 0.06 and c.z < ws.x - 0.02 and absf(c.x) < hw * 0.92

					"boot":
						take = is_body and absf(n.y) > 0.45 and c.y > by + 0.18 and c.z > rw.y + 0.04 and c.z < zb - 0.05 and absf(c.x) < hw * 0.92

					"door_l", "door_r":
						var sgn := -1.0 if part == "door_l" else 1.0
						var inz := c.z > float(doors[0]) + 0.02 and c.z < float(doors[1]) - 0.02
						if is_body:
							take = inz and absf(n.x) > 0.5 and c.x * sgn > hw * 0.5 and c.y > dy.x and c.y < dy.y + 0.06
						elif is_cabin:
							take = inz and absf(n.x) > 0.4 and c.x * sgn > 0.3 and absf(n.y) < 0.6
				if take:
					tris.append(start + i)
			start += base.size()
		if tris.size() > 0:
			out[ti] = tris
	_regions[part] = out
	return out


## How many corner positions two triangles share (2 = the two halves of one quad).
static func _shared(base: PackedVector3Array, i: int, j: int) -> int:
	var k := 0
	for a in 3:
		for b in 3:
			if base[i + a].distance_squared_to(base[j + b]) < 1e-10:
				k += 1
	return k


## Where a part is hinged (spec space), and how it swings: [pivot, axis, rest angle, max angle].
func _hinge(part: String, bounds: AABB) -> Array:
	var side := 1.0 if _rng.randf() < 0.5 else -1.0
	match part:
		"bonnet":
			return [Vector3(0, bounds.end.y, bounds.end.z), Vector3.RIGHT, 0.10, 0.32]
		"boot":
			return [Vector3(0, bounds.end.y, bounds.position.z), Vector3.RIGHT, -0.10, -0.30]
		"door_l":
			return [Vector3(bounds.position.x, 0, bounds.position.z), Vector3.UP, -0.22, -0.55]
		"door_r":
			return [Vector3(bounds.end.x, 0, bounds.position.z), Vector3.UP, 0.22, 0.55]
		_:
			# A bumper hangs off one bracket and its other end drops.
			var px := bounds.position.x if side > 0.0 else bounds.end.x
			return [Vector3(px, bounds.get_center().y, bounds.get_center().z), Vector3.BACK, -0.16 * side, -0.26 * side]


## Lift a part's triangles out of the car into their own mesh (spec space, same materials, so
## the paint projects exactly as it did on the body).
func _cut(part: String) -> MeshInstance3D:
	var reg := _region(part)
	if reg.is_empty():
		return null
	var nm := ArrayMesh.new()
	var bounds := AABB()
	var first := true
	for ti in reg:
		var t: Dictionary = _targets[ti]
		var mi: MeshInstance3D = t.mi
		var xf := mi.transform if mi != model else Transform3D.IDENTITY
		var mat: Material = mi.material_override
		var tris: PackedInt32Array = reg[ti]
		# Split the region back into the target's surfaces.
		var start := 0
		for sd in t.surf:
			var cur: PackedVector3Array = sd.cur
			var dead: PackedByteArray = sd.dead
			var arr: Array = sd.arr
			var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var pv := PackedVector3Array()
			var pn := PackedVector3Array()
			var col: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			var pc := PackedColorArray()
			for s0 in tris:
				var li := s0 - start
				if li < 0 or li >= cur.size() or dead[li] != 0:
					continue
				for j in 3:
					var w := xf * cur[li + j]
					pv.append(w)
					pn.append((xf.basis * (nrm[li + j] if nrm.size() > li + j else Vector3.UP)).normalized())
					if col.size() > li + j:
						pc.append(col[li + j])      # vertex-coloured bodies keep their paint
					dead[li + j] = 1
					if first:
						bounds = AABB(w, Vector3.ZERO)
						first = false
					else:
						bounds = bounds.expand(w)
			sd.dead = dead
			if pv.size() > 0:
				var a := []
				a.resize(Mesh.ARRAY_MAX)
				a[Mesh.ARRAY_VERTEX] = pv
				a[Mesh.ARRAY_NORMAL] = pn
				if pc.size() == pv.size():
					a[Mesh.ARRAY_COLOR] = pc
				nm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
				var m: Material = mat if mat else (sd.mat as Material)
				nm.surface_set_material(nm.get_surface_count() - 1, m)
			start += cur.size()
	if nm.get_surface_count() == 0:
		return null
	_dirty = true
	_rebuild()
	var pmi := MeshInstance3D.new()
	pmi.name = "Part_" + part
	pmi.mesh = nm
	pmi.set_meta("bounds", bounds)
	return pmi


func _loosen(part: String, quiet: bool) -> void:
	var pmi := _cut(part)
	state[part] = 1
	if pmi == null:
		return
	var bounds: AABB = pmi.get_meta("bounds")
	var h := _hinge(part, bounds)
	var pivot := Node3D.new()
	pivot.name = "Hinge_" + part
	pivot.position = h[0]
	model.add_child(pivot)
	pmi.position = -(h[0] as Vector3)
	pivot.add_child(pmi)
	var rest: float = h[2]
	var mx: float = h[3]
	if Feel.is_player(car) and part == "bonnet":
		mx = 0.16        # your own bonnet flutters but never blinds you
		rest = 0.06
	_hinged[part] = {"pivot": pivot, "axis": h[1], "rest": rest, "max": mx, "ang": rest if quiet else 0.0, "vel": 0.0 if quiet else rest * 18.0}
	for a in _attachments_on(part):
		_ride_hinge(a, part)
	if not quiet:
		Sfx.at("debris", car.global_transform * (model.transform * (h[0] as Vector3)), -10.0, 0.15)
	if part == "bonnet" or part == "boot":
		_reveal(part, bounds)


## A sprung part swings on its hinge: thrown by the car's pitch and yaw, flapping with speed.
func _swing(delta: float) -> void:
	var kmh := absf(car.speed) * 3.6
	for p in _hinged:
		var h: Dictionary = _hinged[p]
		var pivot: Node3D = h.pivot
		if not is_instance_valid(pivot):
			continue
		var drive := 0.0
		match p:
			"bonnet", "boot":
				drive = -car.g_longitudinal * 6.0 * signf(float(h.max)) + sin(Time.get_ticks_msec() * 0.031 + float(car.get_instance_id() % 7)) * kmh * 0.05
			"door_l", "door_r":
				drive = car.g_lateral * 7.0 * signf(float(h.max)) * (1.0 if p == "door_r" else -1.0) - car.g_longitudinal * 3.0 * signf(float(h.max))
			_:
				drive = sin(Time.get_ticks_msec() * 0.02 + float(car.get_instance_id() % 5)) * kmh * 0.02
		var ang: float = h.ang
		var vel: float = h.vel
		vel += ((float(h.rest) - ang) * 60.0 + drive * 9.0 - vel * 7.0) * delta
		ang += vel * delta
		var lo := minf(0.0, float(h.max))
		var hi := maxf(0.0, float(h.max))
		if ang < lo or ang > hi:
			ang = clampf(ang, lo, hi)
			vel *= -0.3           # slams against its stop
		h.ang = ang
		h.vel = vel
		pivot.transform.basis = Basis(h.axis as Vector3, ang)


func _detach(part: String, quiet: bool, push := Vector3.ZERO) -> void:
	var pmi: MeshInstance3D = null
	# What rides on this panel (on the car, or on the hinge while it hung) leaves with it.
	var riders := _attachments_on(part)
	if _hinged.has(part) and is_instance_valid(_hinged[part].pivot):
		for c in (_hinged[part].pivot as Node3D).get_children():
			if c is Node3D and (c as Node).is_in_group(CarArt.ATTACH_GROUP):
				riders.append(c as Node3D)
	for r in riders:
		r.reparent(car.get_parent() if car.get_parent() else car, true)
	if _hinged.has(part):
		var h: Dictionary = _hinged[part]
		_hinged.erase(part)
		var pivot: Node3D = h.pivot
		if is_instance_valid(pivot):
			pmi = pivot.get_node_or_null("Part_" + part) as MeshInstance3D
			if pmi:
				pivot.remove_child(pmi)
				pmi.transform = pivot.transform * pmi.transform
			pivot.queue_free()
	else:
		pmi = _cut(part)
	state[part] = 2
	if pmi == null or quiet or not car.is_inside_tree():
		for r in riders:
			r.queue_free()
		riders.clear()
	if pmi == null:
		return
	var bounds: AABB = pmi.get_meta("bounds")
	if part == "bonnet" or part == "boot" or part.begins_with("door"):
		_reveal(part, bounds)
	if part == "door_l":
		for c in model.get_children():
			if String(c.name).begins_with("GreenhouseMirror"):
				(c as Node3D).visible = false
	if quiet or not car.is_inside_tree():
		pmi.free()
		return
	var rb := _throw(pmi, part, bounds, push)
	for r in riders:
		if rb and is_instance_valid(rb):
			r.reparent(rb, true)
			r.remove_from_group(CarArt.ATTACH_GROUP)
		else:
			r.queue_free()


## Turn a cut part into a loose body on the road.
func _throw(pmi: MeshInstance3D, part: String, bounds: AABB, push: Vector3) -> RigidBody3D:
	var world := car.get_parent()
	if world == null:
		pmi.free()
		return null
	var rb := RigidBody3D.new()
	rb.name = "Loose_" + part
	rb.mass = float(PART_MASS.get(part, 15.0))
	rb.collision_layer = 4
	rb.collision_mask = 1 | 4
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	pm.bounce = 0.15
	rb.physics_material_override = pm
	var mxf := model.global_transform
	var centre := mxf * bounds.get_center()
	world.add_child(rb)
	rb.global_transform = Transform3D(car.global_transform.basis.orthonormalized(), centre)
	# Keep the part exactly where it was on the car: its mesh is in spec space under the model.
	rb.add_child(pmi)
	pmi.global_transform = mxf * pmi.transform
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var sz := bounds.size * model.scale
	bs.size = Vector3(maxf(sz.x, 0.06), maxf(sz.y, 0.06), maxf(sz.z, 0.06))
	cs.shape = bs
	rb.add_child(cs)
	var out := centre - car.global_position
	out.y = 0.0
	out = out.normalized() if out.length() > 0.05 else car.global_transform.basis.x
	rb.linear_velocity = car.linear_velocity * 0.85 + out * _rng.randf_range(2.0, 5.0) + Vector3.UP * _rng.randf_range(2.5, 5.5) + push
	rb.angular_velocity = Vector3(_rng.randf_range(-7, 7), _rng.randf_range(-7, 7), _rng.randf_range(-7, 7))
	Effects.sparks(world, centre, true)
	Sfx.at("debris", centre, -4.0, 0.12)
	Sfx.at("impact", centre, -8.0, 0.2)
	_clank_on_land(rb)
	if Feel.is_player(car):
		Feel.add_trauma(0.12)
	_add_loose(rb, part)
	return rb


func _add_loose(rb: RigidBody3D, part: String) -> void:
	var foe := not Feel.is_player(car) and car.team in [1, 2, 3]
	if foe:
		var tier := maxi(1, int(Game.tier))
		rb.set_meta("scrap", int(round(float(SCRAP.get(part, 40)) * (1.0 + 0.25 * (tier - 1)))))
		rb.set_meta("scrap_name", PART_NAMES.get(part, "peça"))
		rb.add_to_group("loose_parts")
	# Drop the ones already gone (cleared, picked up, or a run that ended), then enforce the cap.
	var live: Array[RigidBody3D] = []
	for o: Variant in _loose:
		if is_instance_valid(o) and not (o as RigidBody3D).is_queued_for_deletion():
			live.append(o as RigidBody3D)
	_loose = live
	_loose.append(rb)
	while _loose.size() > MAX_LOOSE:
		var old := _loose.pop_front() as RigidBody3D
		old.queue_free()
	var tw := rb.create_tween()
	tw.tween_interval(PART_LIFE)
	for c in rb.get_children():
		if c is MeshInstance3D:
			tw.parallel().tween_property(c, "scale", (c as Node3D).scale * 0.01, 0.6)
	tw.tween_callback(rb.queue_free)


## Dark metal where the panel was: an engine under the bonnet, a tub under the boot lid, a bare
## door frame. Small fixed meshes, cached per car kind, only built when something comes off.
func _reveal(part: String, b: AABB) -> void:
	var key := "Reveal_" + part
	if model.get_node_or_null(key) != null:
		return
	var mb := CarParts.MB.new()
	var dark := LoftCar.solid(Color(0.09, 0.085, 0.08))
	var black := LoftCar.solid(Color(0.02, 0.02, 0.02))
	var c := b.get_center()
	match part:
		"bonnet":
			pass            # the engine bay is always there now (CarUnder), nothing to fake
		"boot":
			if model.has_meta("panels"):
				return          # the Opala has its own boot tub
			CarParts.box(mb, black, Vector3(0, b.position.y - 0.12, c.z), Vector3(b.size.x * 0.94, 0.03, b.size.z * 0.94))
			CarParts.box(mb, dark, Vector3(b.size.x * 0.25, b.position.y - 0.04, c.z), Vector3(0.24, 0.14, 0.5))
		"door_l", "door_r":
			var sx := -1.0 if part == "door_l" else 1.0
			# Inner trim up to the belt only: the window opening stays open (you see the driver).
			var dy: Vector2 = spec.get("door_y", Vector2(0.32, 0.90))
			var ix := (b.end.x if part == "door_l" else b.position.x) - sx * 0.12
			var y0 := b.position.y
			var y1 := minf(b.end.y, dy.y)
			CarParts.box(mb, LoftCar.solid(Color(0.16, 0.13, 0.12)), Vector3(ix, (y0 + y1) * 0.5, c.z), Vector3(0.03, y1 - y0, b.size.z * 0.92))
			CarParts.box(mb, black, Vector3(ix + sx * 0.05, y0 + 0.04, c.z), Vector3(0.12, 0.05, b.size.z))
	var mi := MeshInstance3D.new()
	mi.name = key
	mi.mesh = mb.commit()
	model.add_child(mi)


# =============================================================================
# Wheels
# =============================================================================

## The wheel lets go: it rolls off down the road and the car drops onto the hub.
func lose_wheel(wi: int, push := Vector3.ZERO) -> void:
	if lost_wheels.has(wi) or wi < 0 or wi >= car.wheels.size():
		return
	lost_wheels[wi] = true
	var w: BBVehicle.Wheel = car.wheels[wi]
	var vis := w.visual as MeshInstance3D
	car.wheel_lost(wi)
	if vis == null or not car.is_inside_tree() or car.get_parent() == null:
		return
	var world := car.get_parent()
	var at := vis.global_transform
	vis.visible = false
	var rb := RigidBody3D.new()
	rb.name = "Loose_wheel"
	rb.mass = float(PART_MASS.wheel)
	rb.collision_layer = 4
	rb.collision_mask = 1 | 4
	var pm := PhysicsMaterial.new()
	pm.friction = 1.0
	pm.bounce = 0.25
	rb.physics_material_override = pm
	world.add_child(rb)
	rb.global_transform = Transform3D(at.basis.orthonormalized(), at.origin)
	var m := MeshInstance3D.new()
	m.mesh = vis.mesh
	rb.add_child(m)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = car.tuning.wheel_radius
	cyl.height = float(spec.get("wheel_w", 0.22))
	cs.shape = cyl
	cs.rotation.z = PI * 0.5
	rb.add_child(cs)
	var side := car.global_transform.basis.x * (-1.0 if w.left else 1.0)
	rb.linear_velocity = car.linear_velocity * 0.95 + side * _rng.randf_range(2.0, 4.0) + Vector3.UP * 2.0 + push
	rb.angular_velocity = car.global_transform.basis.x * w.omega * (-1.0) + Vector3(0, _rng.randf_range(-3, 3), 0)
	Effects.sparks(world, at.origin, true)
	Sfx.at("debris", at.origin, -2.0, 0.1)
	Sfx.at("crash_heavy", at.origin, -10.0, 0.15)
	_clank_on_land(rb)
	_add_loose(rb, "wheel")
