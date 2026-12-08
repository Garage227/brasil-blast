extends Node
## Headless checks for the systems-to-5/5 polish pass (2026-12-08):
##   attach   guns, mounts, mascot and aero soot on a wreck; a bonnet that flies takes its mascot
##   lod      AI car detail parts get a visibility range, the player's car keeps none
##   price    chassis reinforcement follows economia.tres's weapon_price_mult
##   report   F2 writes a screenshot-less report with the game state (headless: no image)
##   idle     a cast figure breathes and glances; talking moves the gesture arm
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
	for t in ["attach", "lod", "price", "report", "idle"]:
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
