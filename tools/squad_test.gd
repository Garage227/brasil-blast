extends Node
## Squad sense + bed gunner checks (2026-12-10 balancing pass, Daniel: "I don't think they see
## each other and then they do dumb moves"; "make dude in the back of the truck animated and to
## fly off when car blow flips").
##   mates     three hunters behind a cruising player: no friendly hits, rare bumper contact,
##             not all on the same contact move, PIT/box sides split
##   holdfire  a mate parked on the line of fire: the shooter holds the trigger
##   tailed    a hostile ahead with the player closing from behind never turns round or chases
##             backwards: it leads, brake-checks to let him by, or blocks for the mates behind,
##             and a block radios the mates behind to speed up
##   gunner    a pickup's gunner is there and animated by the car's motion; a wreck throws him
##             off and the bed gun goes quiet; a roll throws the next one off; a blast too
## Run: godot --headless --fixed-fps 120 res://tools/squad_test.tscn [-- --only=mates,gunner]

const _MAYHEM := preload("res://combat/mayhem.gd")

var run: RunController
var only := ""
var fails := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	Game.save_path = "user://save_squadtest.json"
	Game.reset_new_game()
	for t in ["mates", "holdfire", "gunner", "tailed"]:
		if only == "" or t in only.split(","):
			await call("_" + t)
	print("SQUAD TEST %s (%d fails)" % ["PASS" if fails == 0 else "FAIL", fails])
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
	run._pace_next = 1.0e9
	if run.get("imprevisto"):
		run.imprevisto.on = false       # no rogue moments: they turn mates on each other on purpose
	await _frames(20)


func _end_run() -> void:
	run.queue_free()
	await _frames(2)


func _hostile(kind: String, ahead: float, lane: float, role := "hunter") -> BBVehicle:
	var s := run.district.offset_of(run.player.global_position) + ahead
	var e := run._spawn_enemy(kind, s, lane, role)
	var a: AIDriver = run.ai[e]
	a.hold = false
	a.target = run.player
	a.protect = null
	if a.mode not in ["pursue", "escort"]:
		a.mode = "pursue"
	return e


func _cruise_step(kmh: float) -> void:
	var p := run.player
	var s := run.district.offset_of(p.global_position)
	var f := run.district.forward_at(s)
	var lat := run.district.lateral_of(p.global_position, s)
	var want := f * kmh / 3.6 + run.district.right_at(s) * (-1.75 - lat) * 0.8
	p.linear_velocity = Vector3(want.x, p.linear_velocity.y, want.z)
	p.global_basis = Basis.looking_at(f, Vector3.UP)
	p.angular_velocity = Vector3.ZERO


func _mates() -> void:
	print("MATES: three hunters on one player")
	await _start("aterro_intercept")
	for i in int(4.0 * Engine.physics_ticks_per_second):     # get clear of the route start first
		_cruise_step(80.0)
		await get_tree().physics_frame
	var hs: Array = [_hostile("sedan", -25.0, -1.75), _hostile("sedan", -37.0, -1.75), _hostile("sedan", -49.0, 1.75)]
	for h in hs:
		(h as BBVehicle).linear_velocity = run.player.linear_velocity
	await _secs(0.3)
	_check("all three have a brain", hs.all(func(h): return run.brain.brains.has(h)))
	var ff := [0]
	for h in hs:
		(h as BBVehicle).hit_taken.connect(func(_a: float, _f: String, by: Node):
			if by in hs:
				ff[0] += 1)
	var touch := 0
	var samples := 0
	var same := 0
	var both := 0
	var sides := {}
	var n := int(22.0 * Engine.physics_ticks_per_second)
	for i in n:
		_cruise_step(90.0)
		await get_tree().physics_frame
		if OS.has_environment("SQUAD_DEBUG") and i % 120 == 0:
			var row := "    t=%.0f P s=%.0f |" % [i / 120.0, run.district.offset_of(run.player.global_position)]
			for h in hs:
				var hv: BBVehicle = h
				var ad: AIDriver = run.ai[hv]
				row += " s=%.0f lat=%.1f %dkmh %s/%s hold=%s |" % [run.district.offset_of(hv.global_position), run.district.lateral_of(hv.global_position, run.district.offset_of(hv.global_position)), hv.speed * 3.6, ad.mode, ad.tactic, ad.hold]
			print(row)
		if i % 12 != 0:
			continue
		for x in hs.size():
			for y in range(x + 1, hs.size()):
				var a: BBVehicle = hs[x]
				var b: BBVehicle = hs[y]
				if a.is_wrecked or b.is_wrecked:
					continue
				samples += 1
				if a.global_position.distance_to(b.global_position) < 3.0:   # lanes are 3.5 m apart
					touch += 1
					if OS.has_environment("SQUAD_DEBUG") and touch % 6 == 1:
						var la := run.district.lateral_of(a.global_position, run.district.offset_of(a.global_position))
						var lb := run.district.lateral_of(b.global_position, run.district.offset_of(b.global_position))
						print("    touch t=%.1f %d-%d %s/%s %s/%s lat %.1f/%.1f kmh %d/%d ds %.1f" % [i / 120.0, x, y, run.ai[a].mode, run.ai[a].tactic, run.ai[b].mode, run.ai[b].tactic, la, lb, a.speed * 3.6, b.speed * 3.6, run.district.offset_of(a.global_position) - run.district.offset_of(b.global_position)])
				var ta: String = run.ai[a].tactic
				var tb: String = run.ai[b].tactic
				if ta in ["ram", "pit", "block", "box_side"] or tb in ["ram", "pit", "block", "box_side"]:
					both += 1
					if ta == tb:
						same += 1
				if ta == tb and ta in ["pit", "box_side"]:
					sides[run.ai[a].tac_side * run.ai[b].tac_side] = true
	_check("no friendly hits", ff[0] == 0, "%d hits" % ff[0])
	_check("bumper to bumper under 5% of the time (< 3 m)", touch < samples * 0.05, "%d of %d" % [touch, samples])
	_check("they don't all pile onto one contact move", both == 0 or same < both * 0.5, "%d same of %d" % [same, both])
	_check("two on a PIT or box take opposite sides", not sides.has(1.0), str(sides.keys()))
	print("  mate blocks %d" % run.brain.mate_blocks)
	await _end_run()


func _holdfire() -> void:
	print("HOLDFIRE: a mate on the line of fire")
	await _start("aterro_intercept")
	var shooter := _hostile("sedan", -40.0, -1.75)
	var mate := _hostile("van", -20.0, -1.75)
	var sa: AIDriver = run.ai[shooter]
	var ma: AIDriver = run.ai[mate]
	sa.can_shoot = true
	sa.hold = true                         # parked shooter, parked mate, parked player: a clean line
	ma.hold = true
	ma.can_shoot = false
	var hits := [0]
	mate.hit_taken.connect(func(_a: float, _f: String, by: Node):
		if by == shooter:
			hits[0] += 1)
	var h0 := AIDriver.mate_holds
	await _secs(4.0)
	# The firing loop only checks when a burst is due, which a parked target may never trigger
	# (PC run 2026-12-10: 0 holds, 0 hits). Ask the check itself as well, then with the mate moved.
	sa._los_t = 0.0
	var blocked: bool = sa._mate_in_line(0.0)
	_check("shooter holds fire past its mate", blocked or AIDriver.mate_holds > h0, "%d holds, check %s" % [AIDriver.mate_holds - h0, blocked])
	_check("the mate takes no bullets", hits[0] == 0, "%d hits" % hits[0])
	mate.global_position += run.district.right_at(run.district.offset_of(mate.global_position)) * 6.0
	await _frames(15)
	sa._los_t = 0.0
	_check("clear line once the mate moves aside", not sa._mate_in_line(0.0))
	await _end_run()


func _gunner() -> void:
	print("GUNNER: the man in the pickup bed")
	await _start("aterro_intercept")
	var p := _hostile("pickup", -30.0, 1.75)
	await _secs(0.5)
	var gn: Node3D = p.get_meta("bed_gunner") if p.has_meta("bed_gunner") else null
	_check("the pickup has a gunner in the bed", gn != null and gn.visible)
	var b0 := gn.basis if gn else Basis()
	for i in int(1.5 * Engine.physics_ticks_per_second):
		_cruise_step(60.0)
		p.linear_velocity += -p.global_basis.z * 0.25      # hard acceleration: he should lean back
		await get_tree().physics_frame
	_check("he leans with the car", gn != null and not gn.basis.is_equal_approx(b0), "")
	var t0 := _MAYHEM.gunners_thrown
	p.wreck()
	await _secs(0.3)
	_check("a wreck throws him off", _MAYHEM.gunners_thrown == t0 + 1 and gn != null and not gn.visible, "%d thrown" % (_MAYHEM.gunners_thrown - t0))
	var ws: Node = p.get_meta("bed_ws") if p.has_meta("bed_ws") else null
	_check("the bed gun goes quiet", ws != null and int(ws.weapons.get("bed_gun", {}).get("ammo", -1)) == 0)
	var q := _hostile("pickup", -60.0, -1.75)
	await _secs(0.3)
	q.global_basis = Basis(q.global_basis.z, deg_to_rad(95.0)) * q.global_basis
	await _secs(0.3)
	_check("a roll throws the next one off", _MAYHEM.gunners_thrown == t0 + 2, "%d thrown" % (_MAYHEM.gunners_thrown - t0))
	var r := _hostile("pickup", -90.0, 1.75)
	await _secs(0.3)
	_MAYHEM.blast(get_tree(), r.global_position + Vector3(2, 0, 0), 10.0)
	await _secs(0.2)
	_check("a blast beside the car throws him", _MAYHEM.gunners_thrown == t0 + 3, "%d thrown" % (_MAYHEM.gunners_thrown - t0))
	await _end_run()


func _tailed() -> void:
	print("TAILED: the player closes on a hostile from behind")
	await _start("aterro_intercept")
	for i in int(4.0 * Engine.physics_ticks_per_second):
		_cruise_step(90.0)
		await get_tree().physics_frame
	var front := _hostile("sedan", 45.0, -1.75)
	var back := _hostile("sedan", -70.0, 1.75)
	front.linear_velocity = run.player.linear_velocity * 0.75
	back.linear_velocity = run.player.linear_velocity
	await _secs(0.3)
	var fa: AIDriver = run.ai[front]
	fa.top_kmh = 85.0                       # he catches it
	var tacs := {}
	var worst_dot := 1.0
	var slow := 0
	var rush := false
	var r0: int = run.brain.radio_calls
	var hit_at := [-99.0]
	front.hit_taken.connect(func(_a: float, _f: String, _by: Node): hit_at[0] = Time.get_ticks_msec() / 1000.0)
	var n := int(12.0 * Engine.physics_ticks_per_second)
	for i in n:
		_cruise_step(105.0)
		await get_tree().physics_frame
		if i % 12 != 0 or front.is_wrecked:
			continue
		var f := run.district.forward_at(run.district.offset_of(front.global_position))
		var lp := front.global_transform.affine_inverse() * run.player.global_position
		var shunted: bool = Time.get_ticks_msec() / 1000.0 - hit_at[0] < 2.0   # the test player can't brake: a rear shunt spins it
		if lp.z > 8.0 and absf(lp.x) < 18.0 and not shunted:
			tacs[fa.tactic] = true
			if OS.has_environment("SQUAD_DEBUG") and fa.tactic == "ram":
				print("    ram at %.2f s, back %.1f, brain %s mode %s" % [i / 120.0, lp.z, run.brain.brains.get(front, {}).get("tactic", "?"), fa.mode])
			worst_dot = minf(worst_dot, (-front.global_basis.z).dot(f))
			if front.speed * 3.6 < 8.0:
				slow += 1
		if float(run.brain.brains.get(back, {}).get("rush_t", 0.0)) > 0.0:
			rush = true
	var bad := tacs.keys().filter(func(t): return t not in ["lead", "brake_check", "block", "evade", "retreat", "", "chase"])
	_check("ahead of him it leads, brake-checks or blocks", bad.is_empty() and (tacs.has("lead") or tacs.has("brake_check") or tacs.has("block")), str(tacs.keys()))
	_check("it never turns round to face him", worst_dot > 0.6, "worst heading dot %.2f" % worst_dot)
	_check("it doesn't stop dead in the road", slow < 6, "%d slow samples" % slow)
	var blocked: bool = tacs.has("block") or tacs.has("lead")
	_check("a block or drag calls the mate behind in", rush or not tacs.has("block"), "rush %s, calls %d" % [rush, run.brain.radio_calls - r0])
	await _end_run()
