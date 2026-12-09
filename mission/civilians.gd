extends Node
## People on the street during a run (Daniel 2026-12-08).
##
## 1. Pedestrians get out of the way. The crowd is static MultiMesh figures (CrowdKit); this
##    watches every moving car's path for the next ~0.9 s and makes anyone standing in it dive
##    clear, lie a moment, and get up where they landed. Someone who never got the chance to
##    react (you swerved at them up close) is knocked down and stays down.
## 2. A tally of civilians the player hurt (cars rammed or shot, people run down), for the
##    feel log only. No money rides on it: Daniel 2026-12-08 dropped the job score ("only the
##    job matters now, no bonuses and deductions").
##
## Added by RunController through a preload (no class_name: the .bat launch has no class scan).

const CELL := 6.0                       ## grid cell for pedestrian lookups (m)
const LOOK_AHEAD := 0.9                 ## how far ahead along a car's path people react (s)
const REACT_LAT := 1.35                 ## margin beside the car's flank that makes people move (m)
const CAR_HALF := 1.0                   ## half the width of a car (m)
const HIT_AHEAD := 1.7                  ## nose contact distance (m)
const MIN_SPEED := 4.0                  ## slower cars are walked around, not dived from (m/s)
const SCAN_RANGE := 160.0               ## only cars this close to the player move people (m)
const SCARE_MIN_R := 7.0                ## the player's car scares people this close from 15 km/h (m)
const SCARE_MAX_R := 22.0               ## ... and this far out at speed
const DIVE_TIME := 0.45
const LIE_TIME := 1.2
const GETUP_TIME := 0.55
const CRASH_DEDUPE := 3.0               ## one ram incident per civilian car per this long (s)
const SHOT_DEDUPE := 4.0                ## one shot incident per civilian car per this long (s)

enum { IDLE, ALERT, DIVE, LIE, GETUP, DOWN }

## GPU-animated crowds (people_gpu.gd, 2026-12-08): the figure plays the "dive" clip (launch, land,
## arms over the head, push up) or "knocked", turned to face the way it goes; the whole-body tilt
## below is only for static figures. The clip's lie and get-up set these state times.
const _GPU := preload("res://art/people/people_gpu.gd")
const ANIM_LIE_TIME := 1.5
const ANIM_GETUP_TIME := 0.85

var run: Node                           ## RunController

# --- pedestrians (parallel arrays, one entry per crowd figure)
var _mmi: Array[MultiMeshInstance3D] = []
var _mmi_anim := PackedByteArray()      ## per MMI: 1 when its mesh carries GPU clips
var _rest_cd := {}                      ## ped id -> custom data to go back to after a dive
var _inv: Array[Transform3D] = []       ## per MMI: world -> local
var _owner_mmi := PackedInt32Array()
var _index := PackedInt32Array()
var _pos := PackedVector3Array()        ## world feet position
var _yaw := PackedFloat32Array()
var _scale := PackedFloat32Array()
var _state := PackedByteArray()
var _timer := PackedFloat32Array()
var _from := PackedVector3Array()
var _to := PackedVector3Array()
var _dir := PackedVector3Array()        ## dive/throw direction (flat)
var _grid := {}                         ## Vector2i -> PackedInt32Array of ped ids
var _active := {}                       ## ped id -> true while animating
var _gathered := false
var _gather_tries := 0
var _rng := RandomNumberGenerator.new()

# --- civilians' cars
var _civ_cars := {}                     ## BBVehicle -> true (connected)
var _scan_t := 0.0
var _last_crash := {}
var _last_shot := {}
var _t := 0.0

# --- tallies
var crash_n := 0
var shot_n := 0
var ped_n := 0
var dived := 0                          ## people who got clear (for tests and the feel log)


func _ready() -> void:
	name = "Civilians"
	add_to_group("civilians")           # Mayhem.blast() finds us here (combat/mayhem.gd)
	_rng.randomize()


func _physics_process(delta: float) -> void:
	_t += delta
	if not _gathered and _t > 0.3:
		_gather()
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = 0.25
		_scan_cars()
	if not _pos.is_empty():
		_watch_paths()
		_animate(delta)


# ---------------------------------------------------------------- pedestrians

func _gather() -> void:
	_gather_tries += 1
	var root: Node = run if run else get_parent()
	for n in root.find_children("CrowdNear*", "MultiMeshInstance3D", true, false):
		var mi := n as MultiMeshInstance3D
		if mi.multimesh == null or not mi.is_inside_tree():
			continue
		add_crowd(mi)
	# Zones and districts build in setup; give a slow world a few more tries.
	_gathered = not _pos.is_empty() or _gather_tries >= 8


## Register one crowd MultiMesh. Public so tests can hand in their own; `local` gives the instance
## transforms directly (the headless dummy renderer does not keep MultiMesh data).
func add_crowd(mi: MultiMeshInstance3D, local: Array = []) -> void:
	var mm := mi.multimesh
	var k := _mmi.size()
	_mmi.append(mi)
	_mmi_anim.append(1 if mm.mesh != null and mm.mesh.has_meta("clips") and mm.use_custom_data else 0)
	var gx := mi.global_transform
	_inv.append(gx.affine_inverse())
	for i in mm.instance_count:
		var lt: Transform3D = local[i] if i < local.size() else mm.get_instance_transform(i)
		var wt := gx * lt
		var id := _pos.size()
		_owner_mmi.append(k)
		_index.append(i)
		_pos.append(wt.origin)
		var z := wt.basis.z
		_yaw.append(atan2(z.x, z.z))
		_scale.append(wt.basis.get_scale().y)
		_state.append(IDLE)
		_timer.append(0.0)
		_from.append(wt.origin)
		_to.append(wt.origin)
		_dir.append(Vector3.ZERO)
		_grid_add(id)


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


func _grid_add(id: int) -> void:
	var c := _cell(_pos[id])
	var a: PackedInt32Array = _grid.get(c, PackedInt32Array())
	a.append(id)
	_grid[c] = a


func _grid_move(id: int, old: Vector3) -> void:
	var c := _cell(old)
	if _grid.has(c):
		var a: PackedInt32Array = _grid[c]
		var j := a.find(id)
		if j >= 0:
			a.remove_at(j)
			_grid[c] = a
	_grid_add(id)


func pedestrian_count() -> int:
	return _pos.size()


func _watch_paths() -> void:
	var focus := _focus()
	for v in get_tree().get_nodes_in_group("vehicles"):
		var car := v as BBVehicle
		if car == null or not car.is_inside_tree():
			continue
		if car.is_wrecked and car.linear_velocity.length() < 6.0:
			continue                    # a wreck still sliding or tumbling ploughs through people too
		var p := car.global_position
		if focus != Vector3.INF and p.distance_squared_to(focus) > SCAN_RANGE * SCAN_RANGE:
			continue
		var vel := car.linear_velocity
		vel.y = 0.0
		var sp := vel.length()
		if sp < MIN_SPEED:
			continue
		var fwd := vel / sp
		var side := Vector3(fwd.z, 0.0, -fwd.x)
		var reach := sp * LOOK_AHEAD + HIT_AHEAD
		var is_player: bool = run != null and car == run.get("player")
		if is_player:
			_player_scare(car, p, fwd, sp)
		# Cells under the swept box (car now -> reach ahead, flank margins).
		var m := CAR_HALF + REACT_LAT
		var a := p - fwd * 2.0
		var b := p + fwd * reach
		var lo := Vector3(minf(a.x, b.x) - m, 0, minf(a.z, b.z) - m)
		var hi := Vector3(maxf(a.x, b.x) + m, 0, maxf(a.z, b.z) + m)
		var c0 := _cell(lo)
		var c1 := _cell(hi)
		for cx in range(c0.x, c1.x + 1):
			for cz in range(c0.y, c1.y + 1):
				var ids: PackedInt32Array = _grid.get(Vector2i(cx, cz), PackedInt32Array())
				for id in ids:
					var st := _state[id]
					if st == DOWN or st == LIE or st == GETUP:
						continue
					var rel := _pos[id] - p
					if absf(rel.y) > 2.5:
						continue                  # a deck above or a road below
					var along := rel.x * fwd.x + rel.z * fwd.z
					var lat := rel.x * side.x + rel.z * side.z
					if along < -1.8 or along > reach or absf(lat) > m:
						continue
					# Contact: the nose or flank is on them and they never got clear.
					if along < HIT_AHEAD and absf(lat) < CAR_HALF + 0.3 and (st == IDLE or st == ALERT or (st == DIVE and _timer[id] < DIVE_TIME * 0.35)):
						_knock(id, fwd, sp, is_player, car)
						continue
					if st == IDLE and along > 0.0:
						# React: closer = quicker (they see it late but jump harder).
						_state[id] = ALERT
						_timer[id] = _rng.randf_range(0.06, 0.28) * clampf(along / 8.0, 0.4, 1.0)
						var away := signf(lat) if absf(lat) > 0.15 else (1.0 if _rng.randf() < 0.5 else -1.0)
						var need := CAR_HALF + 1.7 - absf(lat)
						var dist := clampf(need, 1.6, 3.4)
						var d := side * away
						_dir[id] = d
						_to[id] = _pos[id] + d * dist + fwd * _rng.randf_range(-0.3, 0.5)
						_active[id] = true


## The player's car scares everyone near it, wherever they stand (Daniel 2026-12-08: "just use
## distance to the player car"): pavement, crossing, road, beach. Anyone inside a radius that grows
## with speed, and not well behind the car, throws themselves clear of its line. Faster = from
## further out and a bigger leap, so a car mounting the kerb at speed sends a whole pavement flying.
## Hook for character animation: dive_started(id, world_pos, dir) fires as each one leaves the ground.
signal dive_started(id: int, at: Vector3, dir: Vector3)

func _player_scare(car: BBVehicle, p: Vector3, fwd: Vector3, sp: float) -> void:
	var r := clampf(3.5 + sp * 0.5, SCARE_MIN_R, SCARE_MAX_R)
	var side := Vector3(fwd.z, 0.0, -fwd.x)
	var c0 := _cell(p - Vector3(r, 0, r))
	var c1 := _cell(p + Vector3(r, 0, r))
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			for id in _grid.get(Vector2i(cx, cz), PackedInt32Array()):
				if _state[id] != IDLE:
					continue
				var rel := _pos[id] - p
				if absf(rel.y) > 2.5:
					continue
				rel.y = 0.0
				var d := rel.length()
				var along := rel.dot(fwd)
				if d > r or along < -2.0:
					continue                  # out of range, or already behind the car
				var lat := rel.dot(side)
				# Too late to react: the contact check in _watch_paths knocks them down instead.
				if along < HIT_AHEAD and absf(lat) < CAR_HALF + 0.3:
					continue
				_state[id] = ALERT
				# Closer = a split-second flinch; further out = a beat to look up first.
				_timer[id] = _rng.randf_range(0.03, 0.12) + 0.18 * clampf(d / r, 0.0, 1.0)
				var away := signf(lat) if absf(lat) > 0.3 else (1.0 if _rng.randf() < 0.5 else -1.0)
				var leap := clampf(CAR_HALF + 2.6 - absf(lat) + sp * 0.04, 2.0, 4.8)
				var dir := (side * away * 1.0 + fwd * _rng.randf_range(-0.15, 0.35)).normalized()
				_dir[id] = side * away
				_to[id] = _pos[id] + dir * leap
				_active[id] = true


func _focus() -> Vector3:
	if run and is_instance_valid(run.get("player")):
		return (run.player as Node3D).global_position
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	return cam.global_position if cam else Vector3.INF


## A blast (Mayhem.blast via Effects.explosion, 2026-12-09): people close in are thrown off their
## feet away from it, the ring beyond them dives flat, arms over their heads.
func blast(pos: Vector3, r: float) -> void:
	if _pos.is_empty():
		return
	var reach := r * 2.2
	var c0 := _cell(pos - Vector3(reach, 0, reach))
	var c1 := _cell(pos + Vector3(reach, 0, reach))
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			for id in _grid.get(Vector2i(cx, cz), PackedInt32Array()):
				var st := _state[id]
				if st == DOWN:
					continue
				var rel := _pos[id] - pos
				if absf(rel.y) > 3.0:
					continue
				rel.y = 0.0
				var d := rel.length()
				if d > reach:
					continue
				var out := rel / d if d > 0.05 else Vector3.RIGHT
				if d < r:
					_hi[id] = 1.0 + 1.4 * (1.0 - d / r)
					_knock(id, out, 18.0 + 20.0 * (1.0 - d / r), false, null)
				elif st == IDLE or st == ALERT:
					_state[id] = ALERT
					_timer[id] = _rng.randf_range(0.0, 0.12)
					_dir[id] = out
					_to[id] = _pos[id] + out * _rng.randf_range(2.0, 3.2)
					_active[id] = true


var _hi := {}                           ## ped id -> lift multiplier for a blast throw


func _knock(id: int, fwd: Vector3, sp: float, by_player: bool, car: Node) -> void:
	_state[id] = DOWN
	_timer[id] = 0.0
	_from[id] = _pos[id]
	var throw := clampf(sp * 0.22, 2.5, 9.0)
	var d := (fwd + Vector3(fwd.z, 0, -fwd.x) * _rng.randf_range(-0.4, 0.4)).normalized()
	_dir[id] = d
	_to[id] = _pos[id] + d * throw
	_active[id] = true
	_play(id, "knocked", -d)       # thrown backwards: they face the car
	Sfx.at("impact", _pos[id], -8.0, 0.12, 0.08)
	if by_player:
		ped_n += 1
	if car is BBVehicle and Feel.is_player(car):
		Feel.knock(Vector3(0, 0, -1), 0.2)        # head forward: a small, ugly bump


func _animate(delta: float) -> void:
	var done := []
	for id in _active:
		var st := _state[id]
		_timer[id] -= delta if st == ALERT else 0.0
		var k := 0.0
		var tilt := 0.0
		var lift := 0.0
		match st:
			ALERT:
				if _timer[id] <= 0.0:
					_state[id] = DIVE
					_timer[id] = 0.0
					_from[id] = _pos[id]
					dive_started.emit(id, _pos[id], _dir[id])
					_play(id, "dive", _dir[id])
				continue
			DIVE:
				_timer[id] += delta
				k = minf(_timer[id] / DIVE_TIME, 1.0)
				var e := 1.0 - pow(1.0 - k, 2.0)
				_set_pos(id, _from[id].lerp(_to[id], e))
				lift = sin(k * PI) * 0.55
				tilt = smoothstep(0.1, 0.8, k) * PI * 0.5
				if k >= 1.0:
					_state[id] = LIE
					_timer[id] = 0.0
					dived += 1
			LIE:
				_timer[id] += delta
				tilt = PI * 0.5
				if _timer[id] >= (ANIM_LIE_TIME if _animated(id) else LIE_TIME) + _rng.randf_range(0.0, 0.02):
					_state[id] = GETUP
					_timer[id] = 0.0
			GETUP:
				_timer[id] += delta
				k = minf(_timer[id] / (ANIM_GETUP_TIME if _animated(id) else GETUP_TIME), 1.0)
				tilt = (1.0 - smoothstep(0.0, 1.0, k)) * PI * 0.5
				if k >= 1.0:
					_state[id] = IDLE
					done.append(id)
					_play(id, "", Vector3.ZERO)
			DOWN:
				_timer[id] += delta
				k = minf(_timer[id] / 0.5, 1.0)
				_set_pos(id, _from[id].lerp(_to[id], 1.0 - pow(1.0 - k, 2.0)))
				lift = sin(k * PI) * 1.1 * float(_hi.get(id, 1.0))
				tilt = minf(k * 1.4, 1.0) * PI * 0.5
				if k >= 1.0:
					_hi.erase(id)
					done.append(id)
		if _animated(id):
			tilt = 0.0                # the clip lies them down
			lift *= 0.5
		_write(id, tilt, lift)
	for id in done:
		_active.erase(id)


func _animated(id: int) -> bool:
	return _mmi_anim.size() > _owner_mmi[id] and _mmi_anim[_owner_mmi[id]] == 1


## Switch a GPU-animated figure's clip ("" = back to what it was doing) and turn it to face `face`.
func _play(id: int, clip: String, face: Vector3) -> void:
	if not _animated(id):
		return
	var mi := _mmi[_owner_mmi[id]]
	if not is_instance_valid(mi):
		return
	var mm := mi.multimesh
	if clip == "":
		if _rest_cd.has(id):
			mm.set_instance_custom_data(_index[id], _rest_cd[id])
			_rest_cd.erase(id)
		return
	if not _rest_cd.has(id):
		_rest_cd[id] = mm.get_instance_custom_data(_index[id])
	if face != Vector3.ZERO:
		# People face -Z in their own space; _yaw is the angle of +Z.
		_yaw[id] = atan2(-face.x, -face.z)
	# Skip most of the dive's crouch: the leap starts now.
	mm.set_instance_custom_data(_index[id], _GPU.clip_data(mm.mesh as ArrayMesh, clip, 0.1 if clip == "dive" else 0.0))


func _set_pos(id: int, p: Vector3) -> void:
	var old := _pos[id]
	_pos[id] = p
	if _cell(old) != _cell(p):
		_grid_move(id, old)


var _tilt := {}                         ## ped id -> current tilt (rad), for ped_transform()
var _lift := {}

## Where a figure is drawn now (world). Tests read this; the MultiMesh gets the same.
func ped_transform(id: int) -> Transform3D:
	var b := Basis(Vector3.UP, _yaw[id]).scaled(Vector3.ONE * _scale[id])
	var tilt: float = _tilt.get(id, 0.0)
	if tilt > 0.001 and _dir[id] != Vector3.ZERO:
		b = Basis(Vector3.UP.cross(_dir[id]).normalized(), tilt) * b
	return Transform3D(b, _pos[id] + Vector3.UP * float(_lift.get(id, 0.0)))


## Dives head-first: the figure tips about the axis across its dive, so up turns into the dive.
func _write(id: int, tilt: float, lift: float) -> void:
	_tilt[id] = tilt
	_lift[id] = lift
	var mi := _mmi[_owner_mmi[id]]
	if not is_instance_valid(mi):
		return
	mi.multimesh.set_instance_transform(_index[id], _inv[_owner_mmi[id]] * ped_transform(id))


# ---------------------------------------------------------------- civilian cars and the reticle

func _scan_cars() -> void:
	for v in get_tree().get_nodes_in_group("vehicles"):
		var car := v as BBVehicle
		if car == null:
			continue
		if car.team == 4 and not _civ_cars.has(car):
			_civ_cars[car] = true
			car.hit_taken.connect(_on_civ_hit.bind(car))
	for k in _civ_cars.keys():
		if not is_instance_valid(k):
			_civ_cars.erase(k)


func _on_civ_hit(amount: float, _facing: String, attacker: Node, car: BBVehicle) -> void:
	if amount <= 0.0 or attacker == null or not Feel.is_player(attacker):
		return
	if car.last_hit_crash:
		if amount < 3.0 or _t - float(_last_crash.get(car, -99.0)) < CRASH_DEDUPE:
			return
		# Only when the player drove into them: a cab rear-ending you does not count.
		var pv: Vector3 = (attacker as Node3D).get("linear_velocity") if attacker is RigidBody3D else Vector3.ZERO
		var to_civ := car.global_position - (attacker as Node3D).global_position
		pv.y = 0.0
		to_civ.y = 0.0
		var n := to_civ.normalized()
		var mine := pv.dot(n)                          # how fast the player drove at them
		var theirs := -car.linear_velocity.dot(n)      # how fast they drove at the player
		if mine < 3.0 or mine < theirs:
			return
		_last_crash[car] = _t
		crash_n += 1
		return
	if _t - float(_last_shot.get(car, -99.0)) < SHOT_DEDUPE:
		return
	_last_shot[car] = _t
	shot_n += 1


# ---------------------------------------------------------------- telemetry

func incidents() -> int:
	return crash_n + shot_n + ped_n
