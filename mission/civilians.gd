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
## 3. Street life (AI plan phase 1, 2026-12-10): near the camera people walk the pavement, and they
##    hear the fight through the stimulus bus (mission/stimuli.gd): gunfire, blasts and wrecks make
##    them look, then flee along the pavement, cower, or stay and stare; panic spreads to anyone
##    close by; after a wreck a few drift over to gawk. Every fast car scares people, not only yours.
##
## Added by RunController through a preload (no class_name: the .bat launch has no class scan).

const _STIM := preload("res://mission/stimuli.gd")

const CELL := 6.0                       ## grid cell for pedestrian lookups (m)
const LOOK_AHEAD := 0.9                 ## how far ahead along a car's path people react (s)
const REACT_LAT := 1.35                 ## margin beside the car's flank that makes people move (m)
const CAR_HALF := 1.0                   ## half the width of a car (m)
const HIT_AHEAD := 1.7                  ## nose contact distance (m)
const MIN_SPEED := 4.0                  ## slower cars are walked around, not dived from (m/s)
const SCAN_RANGE := 160.0               ## only cars this close to the player move people (m)
const SCARE_MIN_R := 7.0                ## the player's car scares people this close from 15 km/h (m)
const SCARE_ANY_MS := 11.0             ## any car faster than this (40 km/h) scares people too
const SCARE_MAX_R := 22.0               ## ... and this far out at speed
const DIVE_TIME := 0.45
const LIE_TIME := 1.2
const GETUP_TIME := 0.55
const CRASH_DEDUPE := 3.0               ## one ram incident per civilian car per this long (s)
const SHOT_DEDUPE := 4.0                ## one shot incident per civilian car per this long (s)

enum { IDLE, ALERT, DIVE, LIE, GETUP, DOWN, WALK, LOOK, FLEE, COWER, GAWK }
const STATE_NAMES := ["idle", "alert", "dive", "lie", "getup", "down", "walk", "look", "flee", "cower", "gawk"]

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
var _any_cars := {}                     ## every vehicle hooked for wrecks and crashes (phase 1)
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
	_STIM.listen(hear)


func _exit_tree() -> void:
	_STIM.unlisten(hear)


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
		_street_tick(delta)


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
		if is_player or (sp > SCARE_ANY_MS and not car.is_wrecked):
			_player_scare(car, p, fwd, sp)       # every fast car clears the pavement ahead of it (phase 1)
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
					if along < HIT_AHEAD and absf(lat) < CAR_HALF + 0.3 and (_upright(st) or st == ALERT or (st == DIVE and _timer[id] < DIVE_TIME * 0.35)):
						_leave_street(id)
						_knock(id, fwd, sp, is_player, car)
						continue
					if _upright(st) and along > 0.0:
						_leave_street(id)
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
				if not _upright(_state[id]):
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
				_leave_street(id)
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
					_leave_street(id)
					_hi[id] = 1.0 + 1.4 * (1.0 - d / r)
					_knock(id, out, 18.0 + 20.0 * (1.0 - d / r), false, null)
				elif _upright(st) or st == ALERT:
					_leave_street(id)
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
func _play(id: int, clip: String, face: Vector3, rate := 1.0) -> void:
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
	mm.set_instance_custom_data(_index[id], _GPU.clip_data(mm.mesh as ArrayMesh, clip, 0.1 if clip == "dive" else _rng.randf_range(0.0, 0.6), rate))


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
		if not _any_cars.has(car):
			_any_cars[car] = true
			car.destroyed.connect(_on_wreck.bind(car))
			car.hit_taken.connect(_on_any_hit.bind(car))
	for k in _civ_cars.keys():
		if not is_instance_valid(k):
			_civ_cars.erase(k)
	for k in _any_cars.keys():
		if not is_instance_valid(k):
			_any_cars.erase(k)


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


# ---------------------------------------------------------------- street life (AI plan phase 1)
# Agents are the few people near the camera that are walking, looking, fleeing, cowering or
# gawking. Everyone else stays a still figure playing its idle clip. Each agent moves along a
# "track": the pavement line it stands on, kept parallel to its street (district: road offset s
# at a fixed lateral; zone: its nearest street edge at a fixed offset), so nobody walks into a
# wall or out into the road.

const WALK_R := 60.0                    ## people walk only this close to the player
const MAX_WALKERS := 40
const MAX_AGENTS := 96                  ## walkers + reacting people, all told
const WALK_SHARE := 45                  ## percent of animated people who walk when near
const WALK_MS := Vector2(1.05, 1.55)
const FLEE_MS := Vector2(4.2, 6.0)
const HOME_RANGE := 14.0                ## walkers stay this close (along the pavement) to their spot
const FLEE_RANGE := 34.0
const LOOK_S := Vector2(0.25, 0.9)
const COWER_S := Vector2(3.0, 6.5)
const GAWK_S := Vector2(9.0, 16.0)
const CONTAGION_R := 7.0
const CALM_S := 1.2                     ## a walker's pause between strolls (scaled by random)
const GAWK_DELAY := 6.0                 ## seconds after a wreck before people come over to look
const MAX_HEAR := 70                    ## people one stimulus can move (nearest cells first)

var _agents := {}                       ## ped id -> {spd, dir, t, home, threat, next}
var _trk := {}                          ## ped id -> track dictionary (see _track)
var _walk_t := 0.0
var _gawk_q: Array = []                 ## [time, pos, by_player]
var fled := 0                           ## tallies for tests and the trace
var cowered := 0
var gawked := 0
var heard := 0


func _upright(st: int) -> bool:
	return st == IDLE or st >= WALK


## Someone leaves street life for the dive/knock system: drop the agent and its clip.
func _leave_street(id: int) -> void:
	if _agents.has(id):
		_agents.erase(id)
		_play(id, "", Vector3.ZERO)
	if _state[id] >= WALK:
		_state[id] = IDLE


## Counts by state name (telemetry, overlay).
func state_counts() -> Dictionary:
	var c := {}
	for s in _state:
		var n: String = STATE_NAMES[s] if s < STATE_NAMES.size() else str(s)
		c[n] = int(c.get(n, 0)) + 1
	return c


## Stimulus bus listener: people within the radius look up, then react in character.
func hear(kind: String, pos: Vector3, r: float, _source: Node) -> void:
	if _pos.is_empty() or kind in ["horn", "siren"]:
		return
	var c0 := _cell(pos - Vector3(r, 0, r))
	var c1 := _cell(pos + Vector3(r, 0, r))
	var n := 0
	var r2 := r * r
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			for id in _grid.get(Vector2i(cx, cz), PackedInt32Array()):
				var st := _state[id]
				if not (st == IDLE or st == WALK or st == GAWK):
					continue
				var rel := _pos[id] - pos
				if absf(rel.y) > 6.0 or rel.length_squared() > r2:
					continue
				if not _start_agent(id):
					return
				var d := sqrt(rel.length_squared())
				_look(id, pos, LOOK_S.x + (LOOK_S.y - LOOK_S.x) * clampf(d / r, 0.0, 1.0) + _rng.randf_range(0.0, 0.15),
					kind == "blast")
				n += 1
				if n >= MAX_HEAR:
					return
	heard += n


func _start_agent(id: int) -> bool:
	if _agents.has(id):
		return true
	if _agents.size() >= MAX_AGENTS:
		return false
	_agents[id] = {"spd": 0.0, "dir": 1.0, "t": 0.0, "home": INF, "threat": Vector3.INF, "panic": false}
	return true


func _look(id: int, threat: Vector3, delay: float, panic: bool) -> void:
	var a: Dictionary = _agents[id]
	a.threat = threat
	a.t = delay
	a.panic = panic
	_state[id] = LOOK
	_play(id, "idle", (threat - _pos[id]) * Vector3(1, 0, 1))
	_write(id, 0.0, 0.0)


## The pavement line a person stands on, built the first time they move. Empty = can't move.
func _track(id: int) -> Dictionary:
	if _trk.has(id):
		return _trk[id]
	var t := {}
	var zone: Node = run.get("zone") if run else null
	var dist: Node = run.get("district") if run else null
	var p := _pos[id]
	if zone != null and zone.has_method("nearest_edge"):
		var ne: Array = zone.nearest_edge(p, true)
		if int(ne[0]) >= 0 and float(ne[3]) < 22.0:
			var ed: Dictionary = zone.zdef.edges[int(ne[0])]
			var a: Vector3 = zone.zdef.nodes[ed.a]
			var b: Vector3 = zone.zdef.nodes[ed.b]
			var ab := Vector3(b.x - a.x, 0.0, b.z - a.z)
			var ln := ab.length()
			if ln > 16.0:
				var dir := ab / ln
				var u := float(ne[1]) * ln
				t = {"kind": 2, "a": a, "dir": dir, "len": ln, "u": u, "off": p - (a + dir * u), "u0": u}
	elif dist is District and not (dist is ZoneRoute):
		var d := dist as District
		var s := d.offset_of(p)
		var lat := d.lateral_of(p, s)
		if absf(lat) > District.ROAD_HALF + 0.4:
			t = {"kind": 1, "s": s, "lat": lat, "dy": p.y - d.point_at(s, lat).y, "s0": s}
	_trk[id] = t
	return t


## Where a track puts someone `along` metres from where they are now; also returns the walking
## direction for +along. Clamped to the street (zone edges keep 6 m off the junctions).
func _track_move(id: int, t: Dictionary, along: float) -> Array:
	if int(t.kind) == 1:
		var d := run.get("district") as District
		var s: float = clampf(float(t.s) + along, 2.0, d.length - 2.0)
		t.s = s
		var p := d.point_at(s, float(t.lat)) + Vector3.UP * float(t.dy)
		return [p, d.forward_at(s), s - float(t.s0)]
	var u: float = clampf(float(t.u) + along, 6.0, float(t.len) - 6.0)
	t.u = u
	var dir: Vector3 = t.dir
	return [(t.a as Vector3) + dir * u + (t.off as Vector3), dir, u - float(t.u0)]


## Signed position along the track relative to the person's original spot.
func _track_pos(t: Dictionary) -> float:
	return float(t.s) - float(t.s0) if int(t.kind) == 1 else float(t.u) - float(t.u0)


func _track_fwd(t: Dictionary) -> Vector3:
	if int(t.kind) == 1:
		return (run.get("district") as District).forward_at(float(t.s))
	return t.dir


func _street_tick(delta: float) -> void:
	_walk_t -= delta
	if _walk_t <= 0.0:
		_walk_t = 0.25
		_recruit_walkers()
		_run_gawk_queue()
	if _agents.is_empty():
		return
	var focus := _focus()
	var drop := []
	for id in _agents:
		var a: Dictionary = _agents[id]
		var st := _state[id]
		if not _upright(st) or st == IDLE:
			drop.append(id)
			continue
		a.t -= delta
		match st:
			WALK:
				if focus != Vector3.INF and _pos[id].distance_to(focus) > WALK_R + 20.0:
					drop.append(id)
					continue
				if a.spd <= 0.0:
					if a.t <= 0.0:          # pause over: pick a way and go
						var t := _track(id)
						if t.is_empty():
							drop.append(id)
							continue
						var home := _track_pos(t)
						a.dir = -signf(home) if absf(home) > HOME_RANGE * 0.6 else (1.0 if _rng.randf() < 0.5 else -1.0)
						a.spd = _rng.randf_range(WALK_MS.x, WALK_MS.y)
						a.t = _rng.randf_range(5.0, 14.0)
						_play(id, "walk", _track_fwd(t) * a.dir, a.spd / 1.3)
					continue
				var t2 := _track(id)
				var mv := _track_move(id, t2, a.dir * a.spd * delta)
				_set_pos(id, mv[0])
				if a.t <= 0.0 or absf(float(mv[2])) > HOME_RANGE:
					a.spd = 0.0
					a.t = CALM_S * _rng.randf_range(1.0, 5.0)
					_play(id, ["idle", "talk", "smoke"][_rng.randi() % 3], Vector3.ZERO)
				else:
					_face(id, (mv[1] as Vector3) * a.dir)
				_write(id, 0.0, 0.0)
			LOOK:
				if a.t <= 0.0:
					_react(id, a)
			FLEE:
				var t3 := _track(id)
				var mv2 := _track_move(id, t3, a.dir * a.spd * delta)
				var moved := (mv2[0] as Vector3).distance_to(_pos[id])
				_set_pos(id, mv2[0])
				_face(id, (mv2[1] as Vector3) * a.dir)
				_write(id, 0.0, 0.0)
				var far: bool = (a.threat as Vector3).distance_to(_pos[id]) > 30.0
				if a.t <= 0.0 or far or absf(float(mv2[2])) > FLEE_RANGE or moved < a.spd * delta * 0.3:
					_cower(id, a)
			COWER:
				if a.t <= 0.0:
					drop.append(id)
			GAWK:
				var t4: Dictionary = _track(id)
				if a.spd > 0.0 and not t4.is_empty():
					var to: Vector3 = a.threat
					var fwd := _track_fwd(t4)
					var ahead := (to - _pos[id]).dot(fwd)
					if absf(ahead) < 2.0 or _pos[id].distance_to(to) < 9.0:
						a.spd = 0.0
						_play(id, "cheer" if a.get("cheer", false) else "talk", (to - _pos[id]) * Vector3(1, 0, 1))
					else:
						a.dir = signf(ahead)
						var mv3 := _track_move(id, t4, a.dir * a.spd * delta)
						_set_pos(id, mv3[0])
						_face(id, (mv3[1] as Vector3) * a.dir)
					_write(id, 0.0, 0.0)
				if a.t <= 0.0:
					drop.append(id)
	for id in drop:
		_agents.erase(id)
		if _upright(_state[id]):
			_state[id] = IDLE
			_play(id, "", Vector3.ZERO)
			_write(id, 0.0, 0.0)


func _face(id: int, dir: Vector3) -> void:
	if dir.length_squared() > 0.0001:
		_yaw[id] = atan2(-dir.x, -dir.z)


## After the look: run, hide, or stay and stare. A blast makes almost everyone run.
func _react(id: int, a: Dictionary) -> void:
	var roll := (hash(id * 7919) % 100 + _rng.randi_range(0, 19)) % 100
	var t := _track(id) if _animated(id) else {}
	var threat: Vector3 = a.threat
	if not t.is_empty() and roll < (85 if a.panic else 62):
		var fwd := _track_fwd(t)
		a.dir = -signf((threat - _pos[id]).dot(fwd)) if absf((threat - _pos[id]).dot(fwd)) > 0.5 else (1.0 if _rng.randf() < 0.5 else -1.0)
		a.spd = _rng.randf_range(FLEE_MS.x, FLEE_MS.y)
		a.t = _rng.randf_range(3.5, 7.0)
		_state[id] = FLEE
		fled += 1
		_play(id, "walk", fwd * a.dir, a.spd / 1.3)
		_spread(id, threat)
	elif roll < 90 or not _animated(id):
		_cower(id, a)
	else:
		# Stays put and stares: the one who always has to see.
		_state[id] = GAWK
		a.spd = 0.0
		a.t = _rng.randf_range(GAWK_S.x, GAWK_S.y) * 0.5
		_play(id, "talk", (threat - _pos[id]) * Vector3(1, 0, 1))
		_write(id, 0.0, 0.0)


func _cower(id: int, a: Dictionary) -> void:
	_state[id] = COWER
	a.spd = 0.0
	a.t = _rng.randf_range(COWER_S.x, COWER_S.y)
	cowered += 1
	_play(id, "cower", (_pos[id] - (a.threat as Vector3)) * Vector3(1, 0, 1))
	_write(id, 0.0, 0.0)


## Panic spreads: anyone calm within CONTAGION_R of someone who bolts looks up a beat later.
func _spread(id: int, threat: Vector3) -> void:
	var p := _pos[id]
	var c0 := _cell(p - Vector3(CONTAGION_R, 0, CONTAGION_R))
	var c1 := _cell(p + Vector3(CONTAGION_R, 0, CONTAGION_R))
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			for j in _grid.get(Vector2i(cx, cz), PackedInt32Array()):
				if j == id:
					continue
				var st := _state[j]
				if not (st == IDLE or st == WALK):
					continue
				if _pos[j].distance_squared_to(p) > CONTAGION_R * CONTAGION_R:
					continue
				if not _start_agent(j):
					return
				_look(j, threat, _rng.randf_range(0.25, 0.6), false)


## Near the player, a share of the animated people stroll their bit of pavement.
func _recruit_walkers() -> void:
	var focus := _focus()
	if focus == Vector3.INF or run == null:
		return
	var walkers := 0
	for id in _agents:
		if _state[id] == WALK:
			walkers += 1
	if walkers >= MAX_WALKERS:
		return
	var c0 := _cell(focus - Vector3(WALK_R, 0, WALK_R))
	var c1 := _cell(focus + Vector3(WALK_R, 0, WALK_R))
	var r2 := WALK_R * WALK_R
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			for id in _grid.get(Vector2i(cx, cz), PackedInt32Array()):
				if _state[id] != IDLE or _agents.has(id) or not _animated(id):
					continue
				if hash(id * 31 + 7) % 100 >= WALK_SHARE:
					continue
				if _pos[id].distance_squared_to(focus) > r2:
					continue
				if _track(id).is_empty() or not _start_agent(id):
					continue
				_state[id] = WALK
				var a: Dictionary = _agents[id]
				a.spd = 0.0
				a.t = _rng.randf_range(0.0, 2.0)
				walkers += 1
				if walkers >= MAX_WALKERS:
					return


## Any car wrecked: the street hears it, and a few people come over to look a little later.
func _on_wreck(_by: Node, car: BBVehicle) -> void:
	if not is_instance_valid(car):
		return
	_STIM.post("wreck", car.global_position, -1.0, car)
	_gawk_q.append([_t + GAWK_DELAY, car.global_position, Feel.is_player(car.last_attacker)])


func _on_any_hit(amount: float, _facing: String, _attacker: Node, car: BBVehicle) -> void:
	if amount >= 8.0 and car.last_hit_crash and is_instance_valid(car):
		_STIM.post("crash", car.global_position, -1.0, car)


func _run_gawk_queue() -> void:
	while not _gawk_q.is_empty() and float(_gawk_q[0][0]) <= _t:
		var g: Array = _gawk_q.pop_front()
		var at: Vector3 = g[1]
		var n := 0
		var c0 := _cell(at - Vector3(28, 0, 28))
		var c1 := _cell(at + Vector3(28, 0, 28))
		for cx in range(c0.x, c1.x + 1):
			for cz in range(c0.y, c1.y + 1):
				for id in _grid.get(Vector2i(cx, cz), PackedInt32Array()):
					var st := _state[id]
					if not (st == IDLE or st == WALK) or not _animated(id):
						continue
					if _pos[id].distance_to(at) > 28.0 or _track(id).is_empty():
						continue
					if not _start_agent(id):
						return
					var a: Dictionary = _agents[id]
					_state[id] = GAWK
					a.threat = at
					a.spd = _rng.randf_range(WALK_MS.x, WALK_MS.y)
					a.t = _rng.randf_range(GAWK_S.x, GAWK_S.y)
					a["cheer"] = bool(g[2]) and _rng.randf() < 0.25
					_play(id, "walk", (at - _pos[id]) * Vector3(1, 0, 1), a.spd / 1.3)
					gawked += 1
					n += 1
					if n >= 5:
						break
				if n >= 5:
					break
			if n >= 5:
				break
