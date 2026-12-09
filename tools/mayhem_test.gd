extends Node
## godot --headless --fixed-fps 60 res://tools/mayhem_test.tscn
## Full destruction (Daniel 2026-12-09): wrecks, takedowns and hard hits throw whole factory parts
## (never shards), drivers bail out or are thrown, blasts throw pedestrians; everything is pooled.

const _MAYHEM := preload("res://combat/mayhem.gd")

var run: RunController
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	print("  %-56s %s  %s" % [name, "PASS" if ok else "FAIL", info])
	if not ok:
		fails += 1

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _victim(ahead: float, lane: float) -> BBVehicle:
	var d := run.district
	var v: BBVehicle = run._spawn_enemy("sedan", d.offset_of(run.player.global_position) + ahead, lane, "target")
	run.ai[v].process_mode = Node.PROCESS_MODE_DISABLED
	return v

func _live_parts(m: Node) -> int:
	var n := 0
	for i in m.PARTS:
		if m._part_t[i] >= 0.0:
			n += 1
	return n

func _bodies(m: Node, st: Array) -> int:
	var n := 0
	for b in m._bodies:
		if int(b.st) in st:
			n += 1
	return n

func _ready() -> void:
	var w0 := Time.get_ticks_usec()
	_MAYHEM.warm()
	var w1 := Time.get_ticks_usec()
	load("res://mission/prologue_crash.gd").warm()
	print("  warm: mayhem %.0f ms, cold-open block men %.0f ms (load time, once per session)" % [(w1 - w0) / 1000.0, (Time.get_ticks_usec() - w1) / 1000.0])
	Game.current_job = "aterro_intercept"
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
	run.autoplay_guns = false
	run.def = MissionDef.joyride("aterro")
	run.state = "live"
	await _frames(240)
	var m: Node = run.mayhem
	_check("mayhem pool in the run", m != null and m._parts.size() == _MAYHEM.PARTS and m._bodies.size() == _MAYHEM.BODIES)
	var p := run.player

	# 1. A fast wreck: parts fly, the driver is thrown out through a door, the tank throws more.
	var a := _victim(25.0, 5.25)
	await _frames(3)
	a.linear_velocity = p.linear_velocity.normalized() * 22.0
	var t0 := Time.get_ticks_usec()
	a.wreck()
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	_check("wreck at 80 km/h throws parts", _live_parts(m) >= 2, "%d parts" % _live_parts(m))
	_check("... and the driver", m.bodies_thrown == 1 and not (a.get_node("Driver") as Node3D).visible)
	_check("... and a door came off", a.deform == null or int(a.deform.state.get("door_l", 0)) == 2 or int(a.deform.state.get("door_r", 0)) == 2 or not a.deform._pending_ops.is_empty())
	print("  wreck() stage 1 cost %.2f ms" % ms)
	var parts_before: int = m.parts_thrown
	await _frames(150)
	_check("tank throws more parts", m.parts_thrown > parts_before or a._tank_blown, "%d -> %d tank %s blown %s" % [parts_before, m.parts_thrown, a.tank_done, a._tank_blown])
	await _frames(240)
	_check("thrown driver landed and lies", _bodies(m, [_MAYHEM.LIE, _MAYHEM.SLIDE]) >= 1, "states %s" % str(m._bodies.map(func(b): return b.st)))
	var lying_y := 0.0
	for b in m._bodies:
		if int(b.st) == _MAYHEM.LIE:
			lying_y = (b.mi as Node3D).global_position.y - run.district.point_at(run.district.offset_of((b.mi as Node3D).global_position), 0.0).y
	_check("... on the road, not under it or in the air", absf(lying_y) < 1.2, "%.2f m" % lying_y)

	# 2. A slow wreck (shot dead at a crawl): the driver bails out and dives clear.
	var b2 := _victim(30.0, -5.25)
	await _frames(3)
	b2.linear_velocity = Vector3.ZERO
	var bailed0: int = m.bailed
	b2.wreck()
	await _frames(90)
	_check("slow wreck: the driver bails out", m.bailed == bailed0 + 1)

	# 3. A takedown on a tough car (it survives): a panel off the struck side + loose bits.
	var c := _victim(30.0, 5.25)
	await _frames(3)
	c.team = 3
	c.condition["chassis"] = 100.0
	c.shunt_by = p
	c.shunt_ms = BBVehicle.clock_ms()
	c._hit_at = c.global_transform * Vector3(1.0, 0.2, -1.0)
	var pt0: int = m.parts_thrown
	c._takedown("parede")
	await _frames(4)
	_check("takedown finisher: loose parts fly", m.parts_thrown > pt0, "+%d" % (m.parts_thrown - pt0))
	var off := 0
	if c.deform:
		for k in c.deform.state:
			if int(c.deform.state[k]) == 2:
				off += 1
	_check("takedown finisher: a whole panel off", c.deform == null or off >= 1, "%d off" % off)

	# 4. Rate limit and pool: a 6-car pile-up in one frame never allocates past the pool.
	var cars: Array[BBVehicle] = []
	for i in 6:
		cars.append(_victim(40.0 + i * 7.0, [5.25, -5.25][i % 2]))
	await _frames(3)
	var kids: int = m.get_child_count()
	for v in cars:
		v.linear_velocity = p.linear_velocity
		v.wreck()
	await _frames(2)
	_check("pile-up stays inside the pools", m.get_child_count() == kids and _live_parts(m) <= _MAYHEM.PARTS, "%d live" % _live_parts(m))
	await _frames(120)

	# 5. Blasts throw people.
	var civ := run.civilians
	if civ._pos.size() > 0:
		var id := 0
		var at: Vector3 = civ._pos[id]
		var st0: int = civ._state[id]
		_MAYHEM.blast(get_tree(), at + Vector3(1.0, 0, 0), 4.0)
		await _frames(2)
		_check("blast throws the pedestrian beside it", civ._state[id] != st0 and civ._state[id] == 5, "state %d" % civ._state[id])
	else:
		print("  (no pedestrians in this district: blast check skipped)")

	# 6. Picked-up scrap goes back to the pool.
	var one: RigidBody3D = null
	for rb in m._parts:
		if rb.is_in_group("loose_parts"):
			one = rb
			break
	_check("enemy parts count as scrap", one != null)
	if one:
		one.global_position = p.global_position
		var cash0 := run.scrap_cash
		run._update_loose_parts()
		_check("... picked up, back in the pool", run.scrap_cash > cash0 and is_instance_valid(one) and one.freeze)

	print("MAYHEM_TEST ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	get_tree().quit(0 if fails == 0 else 1)
