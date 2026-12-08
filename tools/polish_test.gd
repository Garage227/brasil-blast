extends Node
## Headless checks for the systems-to-5/5 polish pass (2026-12-08):
##   attach   guns, mounts, mascot and aero soot on a wreck; a bonnet that flies takes its mascot
##   lod      AI car detail parts get a visibility range, the player's car keeps none
##   price    chassis reinforcement follows economia.tres's weapon_price_mult
##   report   F2 writes a screenshot-less report with the game state (headless: no image)
##   idle     a cast figure breathes and glances; talking moves the gesture arm
##   peds     people in a car's path dive clear; one the car is already on gets knocked
##   score    civilians hurt are tallied for the feel log; no money moves (job score dropped)
## Run: godot --headless --fixed-fps 120 res://tools/polish_test.tscn [-- --only=attach,lod]

const _LOD := preload("res://render/lod.gd")
const _IDLE := preload("res://art/people/idle_motion.gd")

var run: RunController
var only := ""
var fails := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	Game.save_path = "user://save_polishtest.json"
	Game.reset_new_game()
	for t in ["attach", "lod", "price", "report", "idle", "peds", "score"]:
		if only == "" or t in only.split(","):
			await call("_" + t)
	print("POLISH TEST %s (%d fails)" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit(0 if fails == 0 else 1)


func _check(name: String, ok: bool, info := "") -> void:
	print("  %-44s %s  %s" % [name, "PASS" if ok else "FAIL", info])
	if not ok:
		fails += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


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


func _end_run() -> void:
	run.queue_free()
	await _frames(2)


func _parked(kind: String) -> BBVehicle:
	var d := run.district
	var e := run._spawn_enemy(kind, d.offset_of(run.player.global_position) + 60.0, 1.75, "target")
	run.ai[e].process_mode = Node.PROCESS_MODE_DISABLED
	return e


func _attach() -> void:
	print("ATTACH: bolted-on pieces burn and ride their panel")
	await _start("aterro_intercept")
	var e := _parked("pickup")
	await _frames(10)
	var parts: Array[Node] = []
	for c in e.get_children():
		if c.is_in_group(CarArt.ATTACH_GROUP):
			parts.append(c)
	_check("enemy gun mounts are tagged", parts.size() >= 2, "%d tagged" % parts.size())
	# A mascot on the bonnet: blow the nose bare, it must leave with the bonnet.
	var m := MeshInstance3D.new()
	m.name = "Mascot"
	m.mesh = BoxMesh.new()
	m.add_to_group(CarArt.ATTACH_GROUP)
	m.set_meta("panel", "bonnet")
	e.add_child(m)
	m.position = Vector3(0, 0.3, -1.6)
	e.condition.armour_front = 0.0
	e.condition.chassis = 40.0
	e.deform.refresh(20.0, false, "front")
	await _frames(4)
	var gone := not is_instance_valid(m) or m.get_parent() != e
	_check("mascot leaves with the bonnet", gone and int(e.deform.state.get("bonnet", 0)) == 2,
		"bonnet %d parent %s" % [int(e.deform.state.get("bonnet", 0)), str(m.get_parent().name) if is_instance_valid(m) and m.get_parent() else "freed"])
	if is_instance_valid(m) and m.get_parent() is RigidBody3D:
		_check("it flies on the thrown panel", true)
	e.condition.chassis = 0.0
	e.wreck()
	await _frames(int(2.6 * 0.7 * 120) + 20)
	var sooted := 0
	var total := 0
	for c in e.get_children():
		if c.is_in_group(CarArt.ATTACH_GROUP):
			for mi in ([c] if c is MeshInstance3D else []) + c.find_children("*", "MeshInstance3D", true, false):
				total += 1
				if (mi as MeshInstance3D).material_override != null:
					sooted += 1
	_check("every attached mesh sooted on the wreck", total > 0 and sooted == total, "%d/%d" % [sooted, total])
	await _end_run()


func _lod() -> void:
	print("LOD: AI car detail culls with distance; the player's car never")
	await _start("aterro_intercept")
	var e := _parked("sedan")
	await _frames(60)
	var ranged := 0
	var under := false
	for gi in e.find_children("*", "GeometryInstance3D", true, false):
		if (gi as GeometryInstance3D).visibility_range_end > 0.0:
			ranged += 1
			if String(gi.name) == "Underbody":
				under = true
	_check("AI car parts carry a range", ranged >= 4 and under, "%d parts" % ranged)
	var mine := 0
	for gi in run.player.find_children("*", "GeometryInstance3D", true, false):
		if (gi as GeometryInstance3D).visibility_range_end > 0.0:
			mine += 1
	_check("player's car has none", mine == 0, "%d" % mine)
	var props := 0
	for rb in run.find_children("*", "RigidBody3D", true, false):
		for c in rb.get_children():
			if c is GeometryInstance3D and (c as GeometryInstance3D).visibility_range_end > 0.0:
				props += 1
	_check("road props carry a range", props > 0, "%d" % props)
	await _end_run()


func _price() -> void:
	print("PRICE: reinforcement follows weapon_price_mult")
	Game.reset_new_game()
	Game.tier = 4
	var base := Game.reinforce_price()
	var old := Game.econ.weapon_price_mult
	Game.econ.weapon_price_mult = 2.0
	var dbl := Game.reinforce_price()
	Game.econ.weapon_price_mult = old
	_check("x2 multiplier doubles it", base > 0 and absi(dbl - base * 2) <= 50, "%d -> %d" % [base, dbl])
	Game.cash = base
	_check("buy charges the shown price", Game.buy_reinforce() and Game.cash == 0, "cash %d" % Game.cash)


func _report() -> void:
	print("REPORT: F2 writes the game state")
	var p := GameInput.save_bug_report("polish_test")
	var ok := p != "" and FileAccess.file_exists(p)
	var txt := FileAccess.get_file_as_string(p) if ok else ""
	_check("report written", ok and txt.contains("Job:") and txt.contains("polish_test"), p)
	if ok:
		DirAccess.remove_absolute(p)
		DirAccess.remove_absolute(p.get_basename() + ".png")


func _idle() -> void:
	print("IDLE: the cast breathes, glances, talks")
	var spec := PeopleCast.by_id("seu_dito")
	var fig := PeopleKit.build(spec, "D", "stand")
	add_child(fig)
	var m := _IDLE.attach(fig)
	m._look_t = 3.0
	m._look_to = Vector2(12.0, -3.0)   # a known glance, so the check is not luck
	await get_tree().process_frame
	var chest := PeopleKit.joint(fig, "chest")
	var head := PeopleKit.joint(fig, "head")
	var c0 := chest.rotation
	var h0 := head.rotation
	var cmax := 0.0
	var hmax := 0.0
	for i in 400:
		await get_tree().process_frame
		cmax = maxf(cmax, (chest.rotation - c0).length())
		hmax = maxf(hmax, (head.rotation - h0).length())
	_check("chest moves (breathing)", cmax > 0.005, "%.3f rad" % cmax)
	_check("head moves (glances)", hmax > 0.02, "%.3f rad" % hmax)
	var arm := PeopleKit.joint(fig, "el_R")
	var a0 := arm.rotation
	m.talking = true
	var amax := 0.0
	for i in 300:
		await get_tree().process_frame
		amax = maxf(amax, (arm.rotation - a0).length())
	_check("talking moves the gesture arm", amax > 0.1, "%.3f rad" % amax)
	fig.queue_free()


func _crowd_at(points: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 1.7, 0.3)
	mm.mesh = bm
	mm.instance_count = points.size()
	for i in points.size():
		mm.set_instance_transform(i, Transform3D(Basis(), points[i]))
	var mi := MultiMeshInstance3D.new()
	mi.name = "TestCrowd"
	mi.multimesh = mm
	run.add_child(mi)
	var inv := mi.global_transform.affine_inverse()
	run.civilians.add_crowd(mi, points.map(func(w): return inv * Transform3D(Basis(), w)))
	return mi


func _drive(fwd: Vector3, speed: float, frames: int) -> void:
	for i in frames:
		run.player.linear_velocity = fwd * speed
		await get_tree().physics_frame


func _peds() -> void:
	print("PEDS: people dive out of a car's way; a late swerve knocks one down")
	await _start("aterro_intercept")
	var civ: Node = run.civilians
	await _frames(60)
	var p := run.player.global_position
	var fwd := -run.player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var side := Vector3(fwd.z, 0, -fwd.x)
	var foot := Vector3(0, p.y - 0.4, 0)
	var _mi := _crowd_at([p + fwd * 28.0 + side * 0.2 + foot, p + fwd * 34.0 - side * 1.6 + foot])
	var n0: int = civ.dived
	var first: int = civ.pedestrian_count() - 2
	await _drive(fwd, 15.0, 330)
	_check("people in the path dived clear", civ.dived - n0 >= 2, "%d dived" % (civ.dived - n0))
	_check("nobody knocked down by a car they saw coming", civ.ped_n == 0, "%d" % civ.ped_n)
	var moved: float = civ.ped_transform(first).origin.distance_to(p + fwd * 28.0 + side * 0.2 + foot)
	_check("the diver landed somewhere else", moved > 1.4, "%.1f m" % moved)
	# Distance rule (Daniel 2026-12-08): someone well off the car's line, on the pavement 6 m to the
	# side, still throws themselves clear when the player's car comes past at speed; one far off doesn't.
	var p2 := run.player.global_position
	var f3 := run.player.linear_velocity.normalized()
	f3.y = 0.0
	f3 = f3.normalized()
	var s3 := Vector3(f3.z, 0, -f3.x)
	var near_pt := p2 + f3 * 30.0 + s3 * 6.0 + Vector3(0, -0.4, 0)
	var far_pt := p2 + f3 * 30.0 - s3 * 40.0 + Vector3(0, -0.4, 0)
	var _mi3 := _crowd_at([near_pt, far_pt])
	var hooks := [0]
	civ.dive_started.connect(func(_i, _a, _d): hooks[0] += 1)
	var k: int = civ.pedestrian_count() - 2
	await _drive(f3, 15.0, 300)
	_check("off the line but close: dives anyway", civ.ped_transform(k).origin.distance_to(near_pt) > 1.5,
		"%.1f m" % civ.ped_transform(k).origin.distance_to(near_pt))
	_check("far away: stays put", civ.ped_transform(k + 1).origin.distance_to(far_pt) < 0.1)
	_check("dive_started hook fires", hooks[0] >= 1, "%d" % hooks[0])
	# A figure the nose is already on: no time to react.
	var q := run.player.global_position
	var f2 := run.player.linear_velocity.normalized()
	var _mi2 := _crowd_at([q + f2 * 1.2 + Vector3(0, -0.4, 0)])
	var ped0: int = civ.ped_n
	await _drive(f2, 15.0, 30)
	_check("a late one is knocked down", civ.ped_n == ped0 + 1, "ped_n %d" % civ.ped_n)
	await _frames(80)
	var up: Vector3 = civ.ped_transform(civ.pedestrian_count() - 1).basis.y
	_check("and stays down", up.y < 0.3, "up.y %.2f" % up.y)
	await _end_run()


func _score() -> void:
	# Daniel 2026-12-08: no job score. Civilians hurt are counted for the feel log, never charged.
	print("SCORE: civilians are tallied, never billed")
	await _start("aterro_intercept")
	var civ: Node = run.civilians
	var a := _parked("sedan")
	a.team = 4
	civ._scan_cars()
	await _frames(5)
	a.apply_hit(5.0, a.global_position, run.player)
	_check("a stray shot is tallied", civ.shot_n == 1, "shot %d" % civ.shot_n)
	run.player.linear_velocity = (a.global_position - run.player.global_position).normalized() * 12.0
	a._crash_pending = true
	a.apply_hit(9.0, a.global_position, run.player, true)
	a._crash_pending = false
	run.player.linear_velocity = Vector3.ZERO
	_check("a ram is tallied", civ.crash_n == 1, "crash %d" % civ.crash_n)
	a.apply_hit(5.0, a.global_position, a)
	_check("someone else's hit is not the player's", civ.incidents() == 2, "%d" % civ.incidents())
	run._end(true, "teste")
	var r: Dictionary = run.result
	_check("no score in the result", not r.has("score"))
	_check("civilians cost the player nothing", int(r.bonus) >= 0, "bonus %d" % r.bonus)
	await _end_run()
