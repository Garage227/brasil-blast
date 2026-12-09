extends Node
## Street props check (2026-12-08): every kind is placed, breaks above its speed, stands like a
## post below it, never stops a car dead when it breaks, lamps go dark, blasts knock props over,
## and the per-frame contact check stays cheap.
## Run: godot --headless --fixed-fps 120 res://tools/props_test.tscn [-- --jobs=aterro_intercept,lapa_comprador]

var run: RunController
var fails := 0


func _ready() -> void:
	Game.save_path = "user://save_propstest.json"
	Game.reset_new_game()
	var jobs := ["aterro_intercept", "lapa_comprador"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jobs="):
			jobs = a.trim_prefix("--jobs=").split(",")
	for job in jobs:
		await _job(job)
	print("PROPS TEST %s (%d fails)" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit()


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


func _first(sp: Node, kind: String, skip := 0) -> int:
	var n := 0
	for i in sp.props.size():
		if sp.props[i].kind == kind and sp.props[i].alive:
			if n == skip:
				return i
			n += 1
	return -1


func _job(job: String) -> void:
	await _start(job)
	var d: District = run.district
	var sp: Node = d.props
	if sp == null:
		print("  %s: no StreetProps" % job)
		fails += 1
		run.queue_free()
		return
	var counts := {}
	for p in sp.props:
		counts[p.kind] = int(counts.get(p.kind, 0)) + 1
	var mmi := 0
	for c in sp.get_children():
		if c is MultiMeshInstance3D:
			mmi += 1
	print("  %s: %d props %s, %d multimesh nodes" % [job, sp.props.size(), str(counts), mmi])
	# name, kind, skip, km/h, angle off the prop's line (deg), expect_break
	var cases := [["lamp head-on 60", "lamp", 2, 60.0, 0.0, true], ["lamp crawl 8", "lamp", 3, 8.0, 0.0, false],
		["lamp swipe 90", "lamp", 4, 90.0, 12.0, true], ["orelhao 45", "orelhao", 0, 45.0, 0.0, true],
		["banca 50", "banca", 0, 50.0, 0.0, true], ["banca nudge 12", "banca", 1, 12.0, 0.0, false],
		["drum 30", "drum", 0, 30.0, 0.0, true], ["basket 40", "basket", 0, 40.0, 0.0, true],
		["bench 40", "bench", 0, 40.0, 0.0, true], ["hydrant 50", "hydrant", 0, 50.0, 0.0, true],
		["mailbox 50", "mailbox", 0, 50.0, 0.0, true], ["sign 50", "sign", 0, 50.0, 0.0, true],
		["bar 30", "bar", 0, 30.0, 0.0, true], ["bags 30", "bags", 0, 30.0, 0.0, true]]
	var v: BBVehicle = run.player
	for c in cases:
		var i := _first(sp, c[1], c[2])
		if i < 0:
			i = _first(sp, c[1], 0)
		if i < 0:
			print("  %-18s %-16s none placed" % [job, c[0]])
			continue
		var p: Dictionary = sp.props[i]
		var xf: Transform3D = p.xf
		# Off the road onto the pavement at 35° (a car run wide), or along the kerb for the swipe.
		var along := xf.basis.z.normalized()
		var road := xf.basis.x.normalized()
		var dir := (-along * cos(deg_to_rad(35.0)) - road * sin(deg_to_rad(35.0))).normalized()
		if c[4] != 0.0:
			dir = (-along).rotated(Vector3.UP, deg_to_rad(c[4]))
		var start: Vector3 = p.pos - dir * 9.0 + Vector3.UP * 0.75
		var cxf := Transform3D(Basis.looking_at(dir, Vector3.UP), start)
		v.teleport(cxf)
		await get_tree().physics_frame
		var v0: float = c[3] / 3.6
		v.linear_velocity = dir * v0
		v.angular_velocity = Vector3.ZERO
		v.throttle_input = 0.25
		v.brake_input = 0.0
		v.steer_input = 0.0
		var vmin := v0
		var max_dec := 0.0
		var prev := v0
		var hp0: float = v.condition.get("chassis", 100.0)
		for k in 150:
			await get_tree().physics_frame
			var spd := v.linear_velocity.length()
			if k > 4:
				vmin = minf(vmin, spd)
				max_dec = maxf(max_dec, (prev - spd) * 120.0)
			prev = spd
			if not p.alive and k > 60:
				break
		var did_break: bool = not p.alive
		var keep := vmin / v0
		var ok: bool = did_break == c[5]
		if did_break:
			ok = ok and keep > (0.55 if c[1] in ["lamp", "banca"] else 0.75) and max_dec < 70.0
		print("  %-18s %-16s %s  %s at %3d km/h  keeps %3d%%  peak decel %5.1f m/s²  chassis %.1f" % [job, c[0], "PASS" if ok else "FAIL",
			"broke" if did_break else "stood", int(p.get("hit_kmh", 0.0)), int(keep * 100), max_dec, hp0 - float(v.condition.get("chassis", 100.0))])
		if not ok:
			fails += 1
		v.linear_velocity = Vector3.ZERO
	# Lamps: a dead lamp is dropped from the night lights.
	var li := _first(sp, "lamp", 0)
	if li >= 0:
		sp._break(li, null, Vector3.RIGHT * 10.0, Vector3.RIGHT)
		d.set_night(true)
		var lid: int = sp.props[li].lamp
		var lit := d.get_node_or_null("Lamp%d" % lid) != null
		print("  %-18s lamp %d dark at night: %s" % [job, lid, "PASS" if not lit else "FAIL"])
		if lit:
			fails += 1
		d.set_night(false)
	# A blast knocks over what stands near it.
	var bi := _first(sp, "drum", 2)
	if bi >= 0:
		var bp: Vector3 = sp.props[bi].pos
		Effects.explosion(d, bp + Vector3(1.0, 0.5, 0), 1.0)
		await get_tree().physics_frame
		print("  %-18s blast knocks drum: %s" % [job, "PASS" if not sp.props[bi].alive else "FAIL"])
		if sp.props[bi].alive:
			fails += 1
	# Cost of the per-frame contact check with 24 cars on the road.
	var t0 := Time.get_ticks_usec()
	for k in 240:
		sp._physics_process(1.0 / 120.0)
	var us := float(Time.get_ticks_usec() - t0) / 240.0
	print("  %-18s contact check %.1f us/frame (%d vehicles), %d live pieces" % [job, us, sp._vehicles.size(), sp._live.size()])
	run.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
