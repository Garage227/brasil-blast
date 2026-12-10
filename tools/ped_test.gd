extends Node
## Headless checks for street life (AI plan phase 1, 2026-12-10): mission/stimuli.gd + civilians.gd.
##   hear      a gunshot makes everyone in its radius look up and react within 0.8 s
##   flee      runners move away from the threat along the pavement and never step into the road
##   contagion someone bolting makes a calm neighbour outside the radius look up too
##   cower     everyone who stops running ends up cowering, then goes back to idle
##   walk      people near the player stroll their bit of pavement, staying on it
##   gawk      a wreck draws a few onlookers a few seconds later
##   reset     a new run drops the last run's listeners
## Run: godot --headless --fixed-fps 120 res://tools/ped_test.tscn [-- --only=hear,flee]

const _STIM := preload("res://mission/stimuli.gd")
const _GPU := preload("res://art/people/people_gpu.gd")
const _CIV := preload("res://mission/civilians.gd")

var run: RunController
var civ: Node
var only := ""
var fails := 0
var _mesh: ArrayMesh


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	Game.save_path = "user://save_pedtest.json"
	Game.reset_new_game()
	for t in ["hear", "contagion", "walk", "gawk", "reset"]:
		if only == "" or t in only.split(",") or (t == "hear" and ("flee" in only or "cower" in only)):
			await call("_" + t)
	print("PED TEST %s (%d fails)" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit(0 if fails == 0 else 1)


func _check(name: String, ok: bool, info := "") -> void:
	print("  %-52s %s  %s" % [name, "PASS" if ok else "FAIL", info])
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _secs(s: float) -> void:
	await _frames(int(s * Engine.physics_ticks_per_second))


func _start(job: String) -> void:
	Game.current_job = job
	run = (load("res://mission/run_world.tscn") as PackedScene).instantiate()
	run.autoplay = true
	run.embedded = true
	run.takeover = false
	add_child(run)
	await _frames(2)
	for e in run.enemies.duplicate():
		run._remove_enemy(e)
	if run.traffic:
		run.traffic.target_count = 0
		for c in run.traffic.cars.duplicate():
			run.traffic._remove(c)
	run.driver.process_mode = Node.PROCESS_MODE_DISABLED
	run.autoplay_guns = false
	run.state = "live"
	civ = run.civilians
	await _frames(60)
	run.player.linear_velocity = Vector3.ZERO
	run.player.freeze = true


func _end_run() -> void:
	run.queue_free()
	await _frames(2)


## Animated test crowd on the pavement `ahead` m in front of the player, `lat` m off the centre
## line, one person per entry of `along` (m along the road from that spot). Returns the first id.
func _crowd(ahead: float, lat: float, along: Array) -> int:
	if _mesh == null:
		var spec := {"name": "pedtest", "top": "tshirt", "top_col": Color(0.7, 0.3, 0.2), "skin": Color(0.6, 0.42, 0.3), "height": 1.72}
		_mesh = _GPU.mesh(spec, "stand", true, _GPU.CROWD)
	var d := run.district
	var s0 := d.offset_of(run.player.global_position) + ahead
	var pts := []
	for a in along:
		pts.append(d.point_at(s0 + float(a), lat))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _mesh
	mm.instance_count = pts.size()
	var mi := MultiMeshInstance3D.new()
	mi.name = "PedTestCrowd"
	mi.multimesh = mm
	run.add_child(mi)
	var first: int = civ.pedestrian_count()
	civ.add_crowd(mi, pts.map(func(w): return Transform3D(Basis(), w)))
	return first


func _states(first: int, n: int) -> Array:
	var out := []
	for i in n:
		out.append(civ.STATE_NAMES[civ._state[first + i]])
	return out


func _min_lat(first: int, n: int) -> float:
	var d := run.district
	var m := INF
	for i in n:
		var p: Vector3 = civ._pos[first + i]
		m = minf(m, absf(d.lateral_of(p, d.offset_of(p))))
	return m


func _hear() -> void:
	print("HEAR / FLEE / COWER: a gunshot on the pavement")
	await _start("aterro_intercept")
	var lat := District.ROAD_HALF + 2.5
	var n := 10
	var first := _crowd(40.0, lat, [-8, -6, -4, -2, 0, 2, 4, 6, 8, 10])
	var start: Array = []
	for i in n:
		start.append(civ._pos[first + i])
	await _frames(2)
	var shot_at: Vector3 = run.district.point_at(run.district.offset_of(run.player.global_position) + 40.0, 3.0)
	var heard0: int = civ.heard
	_STIM.post("gun", shot_at)
	_check("the bus reached the street", civ.heard - heard0 >= n, "heard %d" % (civ.heard - heard0))
	await _secs(0.8)
	var st := _states(first, n)
	var calm := st.count("idle") + st.count("walk") + st.count("look")
	_check("everyone reacted within 0.8 s", calm == 0, str(st))
	var fled0: int = civ.fled
	var min_lat := INF
	for k in 6:
		await _secs(0.5)
		min_lat = minf(min_lat, _min_lat(first, n))
	var far := 0
	for i in n:
		var p: Vector3 = civ._pos[first + i]
		if p.distance_to(shot_at) > (start[i] as Vector3).distance_to(shot_at) + 3.0:
			far += 1
	_check("runners got away from the shot", civ.fled == 0 or far >= 1, "fled %d, %d further off" % [civ.fled, far])
	_check("most people ran rather than froze", civ.fled >= n / 3, "fled %d of %d" % [civ.fled, n])
	_check("nobody stepped into the road", min_lat > District.ROAD_HALF + 0.3, "min |lat| %.2f" % min_lat)
	await _secs(6.0)
	st = _states(first, n)
	_check("runners ended up cowering", civ.cowered >= civ.fled, "fled %d cowered %d" % [civ.fled, civ.cowered])
	_check("no one still running 9 s later", st.count("flee") == 0, str(st))
	await _secs(6.0)
	st = _states(first, n)
	_check("the street calms back down", st.count("cower") + st.count("flee") + st.count("look") == 0, str(st))
	_check("trace counts carry the new states", civ.state_counts().has("idle"), str(civ.state_counts()))
	await _end_run()


func _contagion() -> void:
	print("CONTAGION: panic spreads to a neighbour the noise never reached")
	await _start("aterro_intercept")
	var lat := District.ROAD_HALF + 2.5
	var pairs := 6
	var firsts := []
	for k in pairs:
		firsts.append(_crowd(30.0 + k * 30.0, lat, [0, 5]))
	await _frames(2)
	var spread := 0
	var bolted := 0
	for f in firsts:
		var p: Vector3 = civ._pos[f]
		_STIM.post("blast", p + Vector3(0, 0, 0), 2.0)   # only the first of the pair hears it
	await _secs(1.4)
	for f in firsts:
		var a: String = civ.STATE_NAMES[civ._state[f]]
		var b: String = civ.STATE_NAMES[civ._state[f + 1]]
		if a == "flee":
			bolted += 1
			if b != "idle" and b != "walk":
				spread += 1
	_check("some of the blasted ones bolted", bolted >= 1, "%d of %d" % [bolted, pairs])
	_check("each bolt spread to the neighbour", spread == bolted, "%d of %d" % [spread, bolted])
	await _end_run()


func _walk() -> void:
	print("WALK: people near the player stroll and keep to the pavement")
	await _start("aterro_intercept")
	var lat := District.ROAD_HALF + 2.0
	var along := []
	for i in 24:
		along.append(i * 2.5 - 30.0)
	var first := _crowd(15.0, lat, along)
	var start := []
	for i in along.size():
		start.append(civ._pos[first + i])
	var walkers := 0
	var min_lat := INF
	for k in 16:
		await _secs(0.5)
		walkers = maxi(walkers, _states(first, along.size()).count("walk"))
		min_lat = minf(min_lat, _min_lat(first, along.size()))
	var moved := 0
	var strayed := 0
	for i in along.size():
		var dd: float = (civ._pos[first + i] as Vector3).distance_to(start[i])
		if dd > 1.0:
			moved += 1
		if dd > _CIV.HOME_RANGE + 2.0:
			strayed += 1
	_check("a share of them walk", walkers >= 4, "%d walking at once" % walkers)
	_check("walkers actually moved", moved >= 3, "%d moved" % moved)
	_check("nobody wandered off from their spot", strayed == 0, "%d strayed" % strayed)
	_check("walkers stay off the road", min_lat > District.ROAD_HALF + 0.3, "min |lat| %.2f" % min_lat)
	await _end_run()


func _gawk() -> void:
	print("GAWK: a wreck draws onlookers")
	await _start("aterro_intercept")
	var d := run.district
	var e := run._spawn_enemy("sedan", d.offset_of(run.player.global_position) + 45.0, 4.0, "target")
	run.ai[e].process_mode = Node.PROCESS_MODE_DISABLED
	var first := _crowd(45.0, District.ROAD_HALF + 2.5, [-24, -20, -16, 16, 20, 24])
	await _secs(0.5)
	var wrecks0: int = _STIM.posted
	e.apply_hit(5000.0, e.global_position, run.player)
	await _secs(0.3)
	_check("the wreck went out on the bus", _STIM.posted > wrecks0, "posted %d" % (_STIM.posted - wrecks0))
	await _secs(8.0)
	_check("onlookers came over", civ.gawked >= 1, "gawked %d, states %s" % [civ.gawked, str(_states(first, 6))])
	await _end_run()


func _reset() -> void:
	print("RESET: a new run starts with a clean bus")
	var probe := [0]
	var c := func(_k, _p, _r, _s): probe[0] += 1
	_STIM.listen(c)
	await _start("aterro_intercept")
	_STIM.post("horn", Vector3.ZERO)
	_check("old listeners dropped at run start", probe[0] == 0, "%d calls" % probe[0])
	_check("the new run's civilians listen", _STIM._listeners.size() >= 1, "%d listeners" % _STIM._listeners.size())
	await _end_run()
