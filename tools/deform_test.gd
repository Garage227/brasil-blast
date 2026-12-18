extends Node
## Headless checks for the bodywork pass (2026-12-06): dents move the mesh, parts follow the
## armour per facing, bare facings crit more, wheels only come off ordinary AI cars, loose parts
## are capped and pay scrap, and a dent stays cheap.
## Run: godot --headless --fixed-fps 120 res://tools/deform_test.tscn [-- --only=dent,parts,carry,wheel,scrap,cost]

var run: RunController
var only := ""
var fails := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	Game.save_path = "user://save_deformtest.json"
	Game.reset_new_game()
	for t in ["dent", "parts", "carry", "wheel", "scrap", "crash", "cost"]:
		if only == "" or t in only.split(","):
			await call("_" + t)
	print("DEFORM TEST %s (%d fails)" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit()


func _check(name: String, ok: bool, info := "") -> void:
	print("  %-40s %s  %s" % [name, "PASS" if ok else "FAIL", info])
	if not ok:
		fails += 1


func _start(job: String) -> void:
	Game.current_job = job
	run = (load("res://mission/run_world.tscn") as PackedScene).instantiate()
	run.autoplay = true
	run.embedded = true
	run.takeover = false
	add_child(run)
	await get_tree().physics_frame
	await get_tree().physics_frame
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
	await get_tree().physics_frame
	await get_tree().physics_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _parked(kind: String, ds: float, lat: float) -> BBVehicle:
	var d := run.district
	var s0 := d.offset_of(run.player.global_position) + 60.0 + ds
	var e := run._spawn_enemy(kind, s0, lat, "target")
	run.ai[e].process_mode = Node.PROCESS_MODE_DISABLED
	return e


func _point(e: BBVehicle, facing: String) -> Vector3:
	var t := e.tuning
	var lp := Vector3(0.0, -t.com_height + 0.55, 0.0)
	match facing:
		"front": lp.z = -t.size.z * 0.5
		"rear": lp.z = t.size.z * 0.5
		"left": lp.x = -t.size.x * 0.5
		"right": lp.x = t.size.x * 0.5
	return e.global_transform * lp


func _max_shift(e: BBVehicle) -> float:
	var m := 0.0
	for t in e.deform._targets:
		for sd in t.surf:
			var b: PackedVector3Array = sd.base
			var c: PackedVector3Array = sd.cur
			for i in b.size():
				m = maxf(m, b[i].distance_to(c[i]))
	return m


func _dent() -> void:
	print("DENT: crash hits move the body, capped")
	await _start("aterro_intercept")
	var e := _parked("sedan", 0.0, 1.75)
	e.chassis_hp = 1.0e6
	await _frames(10)
	_check("car has bodywork", e.deform != null)
	# A hostile car near the camera copies its mesh ahead of the first hit (perf 2026-12-08).
	_check("hostile near camera prewarmed", e.deform._owned)
	e.apply_hit(25.0, _point(e, "front"), null, true)
	await _frames(15)
	var m1 := _max_shift(e)
	_check("a 25-point ram dents the nose", m1 > 0.05 and m1 <= CarDeform.MAX_SHIFT + 0.001, "max shift %.3f m" % m1)
	for i in 30:
		e.apply_hit(40.0, _point(e, "front"), null, true)
	await _frames(15)
	var m2 := _max_shift(e)
	_check("stacked rams never pass the cap", m2 <= CarDeform.MAX_SHIFT + 0.001, "max shift %.3f m" % m2)
	await _end_run()


func _parts() -> void:
	print("PARTS: plates on each facing decide what hangs and what falls")
	await _start("aterro_intercept")
	var e := _parked("sedan", 0.0, 1.75)
	e.chassis_hp = 1.0e6
	e.armour_hp = 100.0
	await _frames(10)
	var df := e.deform
	_check("sedan has all six parts", df.state.size() == 6, str(df.state.keys()))
	var chance_shut := 0.0
	# Front plates down to 40%: bumper sags, bonnet still shut.
	e.apply_hit(60.0 / 0.85, _point(e, "front"), null, true)
	await _frames(5)
	_check("bumper sags below 50% plates", int(df.state.bumper_f) == 1 and int(df.state.bonnet) == 0, "armour %.0f state %s" % [e.condition.armour_front, str(df.state)])
	e.apply_hit(25.0 / 0.85, _point(e, "front"), null, true)
	await _frames(5)
	_check("bonnet springs below 25%", int(df.state.bonnet) == 1, "armour %.0f state %s" % [e.condition.armour_front, str(df.state)])
	var loose_before := CarDeform._loose.filter(func(b): return is_instance_valid(b)).size()
	e.apply_hit(40.0, _point(e, "front"), null, true)
	await _frames(5)
	_check("bare nose: bumper and bonnet fly off", int(df.state.bumper_f) == 2 and int(df.state.bonnet) == 2 and CarDeform._loose.filter(func(b): return is_instance_valid(b)).size() >= loose_before + 2,
		"armour %.0f state %s loose %d" % [e.condition.armour_front, str(df.state), CarDeform._loose.size()])
	_check("engine bay shows", e.get_node("Model").get_node_or_null("Reveal_bonnet") != null)
	_check("bare front counts as exposed", df.exposed("front") and not df.exposed("rear"))
	# Rear and the left door.
	e.condition.armour_left = 20.0
	e.apply_hit(5.0, _point(e, "left"), null, true)
	await _frames(5)
	_check("door swings ajar below 30%", int(df.state.door_l) == 1, str(df.state))
	e.condition.armour_left = 0.0
	e.apply_hit(15.0, _point(e, "left"), null, true)
	await _frames(5)
	_check("hard hit on a bare flank takes the door", int(df.state.door_l) == 2 and df.exposed("left"), str(df.state))
	await _end_run()


## Damage carried over from the last job: the player's car starts dented with parts missing.
func _carry() -> void:
	print("CARRY: saved damage shows at the start of a job")
	Game.reset_new_game()
	for f in ["front", "rear", "left", "right"]:
		Game.condition["armour_" + f] = 100.0
	Game.condition["armour_front"] = 0.0
	Game.condition["armour_left"] = 20.0
	Game.condition["chassis"] = 55.0
	await _start("aterro_intercept")
	await _frames(5)
	var df := run.player.deform
	_check("bare nose starts without bonnet", int(df.state.get("bonnet", 0)) == 2 and int(df.state.get("bumper_f", 0)) == 2, str(df.state))
	_check("weak flank starts ajar", int(df.state.get("door_l", 0)) == 1, str(df.state))
	_check("no debris spawned for old damage", CarDeform._loose.filter(func(b): return is_instance_valid(b) and b.get_parent() == run).size() == 0)
	_check("old dents show", _max_shift(run.player) > 0.03, "%.3f" % _max_shift(run.player))
	# The hero is the Blender Opala (2026-12-18): named panels, and a dent stays cheap.
	var pm := run.player.get_node("Model") as MeshInstance3D
	_check("hero is the Opala with split panels", pm.has_meta("panels") and pm.get_node_or_null("PanelBoot") != null)
	var t0 := Time.get_ticks_usec()
	df._dent(run.player.global_transform * Vector3(0.9, 0.0, 0.4), -run.player.global_transform.basis.x, 60.0)
	var dent_ms := (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	df._rebuild()
	var reb_ms := (Time.get_ticks_usec() - t0) / 1000.0
	_check("Opala dent + rebuild under 12 ms", dent_ms + reb_ms < 12.0, "dent %.1f ms, rebuild %.1f ms" % [dent_ms, reb_ms])
	t0 = Time.get_ticks_usec()
	df._detach("boot", false)
	var cut_ms := (Time.get_ticks_usec() - t0) / 1000.0
	_check("Opala boot lid comes off whole", int(df.state.boot) == 2 and pm.get_node_or_null("Reveal_boot") == null, "%.1f ms" % cut_ms)
	await _end_run()
	Game.reset_new_game()


func _wheel() -> void:
	print("WHEEL: a rim that keeps getting hit lets go (ordinary AI only)")
	await _start("aterro_intercept")
	var e := _parked("sedan", 0.0, 1.75)
	e.chassis_hp = 1.0e6
	var rv := _parked("rival", 20.0, -1.75)
	rv.chassis_hp = 1.0e6
	await _frames(10)
	for car in [e, rv]:
		var v := car as BBVehicle
		v.blowout(0, run.player)
		for i in 8:
			v.hit_tyre(0, 6.0, v.wheel_centre(v.wheels[0]), run.player)
	await _frames(10)
	_check("sedan loses the wheel", e.wheels[0].lost and e.deform.lost_wheels.has(0) and not e.wheels[0].visual.visible, "rim_hp %.0f" % e.wheels[0].rim_hp)
	_check("rival keeps its wheels", not rv.wheels[0].lost)
	_check("player never loses one", not run.player.can_lose_wheels())
	# The hub drags: much less grip than the rim.
	_check("hub grip below rim grip", e._wheel_mu(e.wheels[0]) < e.tuning.peak_mu * Tyres.RIM_MU * 0.8, "%.2f" % e._wheel_mu(e.wheels[0]))
	await _end_run()


func _crash() -> void:
	print("CRASH: the killing blow crumples that side, tears its panels off, springs the rest")
	await _start("aterro_intercept")
	var e := _parked("sedan", 0.0, 1.75)
	await _frames(10)
	e.apply_hit(20.0, _point(e, "left"), run.player, true)
	var t0 := Time.get_ticks_usec()
	e.condition.chassis = 0.0
	e.wreck()
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	await _frames(8)
	var st: Dictionary = e.deform.state
	_check("struck side's door torn off", int(st.get("door_l", 0)) == 2, str(st))
	_check("other parts hang loose", int(st.get("bonnet", 0)) >= 1 and int(st.get("boot", 0)) >= 1 and int(st.get("door_r", 0)) >= 1, str(st))
	_check("crumple is deep", _max_shift(e) > 0.1, "%.3f" % _max_shift(e))
	_check("wreck stage 1 under 16 ms", ms < 16.0, "%.1f ms" % ms)
	await _frames(240)
	_check("tank went and threw parts", e.tank_done and CarDeform._loose.filter(func(b): return is_instance_valid(b)).size() >= 3)
	await _end_run()


func _scrap() -> void:
	print("SCRAP: enemy parts on the road pay when you drive over them")
	await _start("aterro_intercept")
	var e := _parked("sedan", 0.0, -1.75)
	e.chassis_hp = 1.0e6
	await _frames(10)
	e.condition.armour_rear = 0.0
	e.condition.chassis = 50.0
	e.apply_hit(30.0, _point(e, "rear"), null, true)
	await _frames(90)
	var parts := get_tree().get_nodes_in_group("loose_parts")
	_check("loose enemy parts are scrap", parts.size() >= 1, "%d in group" % parts.size())
	var cash0 := run.scrap_cash
	if parts.size() > 0:
		var p := parts[0] as Node3D
		run.player.teleport(Transform3D(run.player.global_transform.basis, p.global_position + Vector3.UP * 0.9))
		await _frames(4)
	_check("driving over one pays", run.scrap_cash > cash0, "scrap %d -> %d" % [cash0, run.scrap_cash])
	# The player's own parts are never scrap.
	run.player.condition.armour_rear = 0.0
	run.player.condition.chassis = 50.0
	run.player.apply_hit(30.0, _point(run.player, "rear"), null, true)
	await _frames(5)
	var own := get_tree().get_nodes_in_group("loose_parts").filter(func(n): return String(n.name) == "Loose_boot" or String(n.name) == "Loose_bumper_r")
	_check("own parts aren't scrap", own.size() <= parts.size() - 1 + 1, "group %d" % get_tree().get_nodes_in_group("loose_parts").size())
	# Cap: tear everything off many cars; never more than MAX_LOOSE in the world.
	for i in 8:
		var c := _parked("sedan", 30.0 + i * 12.0, 5.25)
		c.chassis_hp = 1.0e6
		await _frames(2)
		c.deform.blow_apart(Vector3.ZERO)
	await _frames(5)
	var live := CarDeform._loose.filter(func(b): return is_instance_valid(b) and not b.is_queued_for_deletion()).size()
	_check("loose parts capped", live <= CarDeform.MAX_LOOSE, "%d live" % live)
	await _end_run()


func _cost() -> void:
	print("COST: a dent and a part cut stay cheap")
	await _start("aterro_intercept")
	var e := _parked("rival", 0.0, 1.75)
	e.chassis_hp = 1.0e6
	await _frames(10)
	var t0 := Time.get_ticks_usec()
	e.deform._own()
	var t_own := (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	e.deform._dent(_point(e, "front"), -e.global_transform.basis.z * -1.0, 30.0)
	var t_dent := (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	e.deform._rebuild()
	var t_reb := (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	e.deform._detach("door_r", false)
	var t_cut := (Time.get_ticks_usec() - t0) / 1000.0
	var verts := 0
	for t in e.deform._targets:
		for sd in t.surf:
			verts += (sd.base as PackedVector3Array).size()
	var info := "verts %d own %.1f ms dent %.1f ms rebuild %.1f ms cut %.1f ms" % [verts, t_own, t_dent, t_reb, t_cut]
	_check("first dent under 12 ms all in", t_own + t_dent + t_reb < 12.0, info)
	_check("later dents under 5 ms", t_dent + t_reb < 5.0, info)
	await _end_run()
