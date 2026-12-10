extends Node
## Headless checks for the enemy brain and squad director (AI plan phases 3-4, 2026-12-10).
##   persona   hostiles get a faction and dials; police fight as the Radio Patrulha
##   turns     at most 2 of 4 hunters attack at once, front first; the rest wait in a role
##   variety   a fight runs through more than one tactic and changes its mind now and then
##   pit       the PIT driving: nose to the rear wheel, a shove into the rear quarter, peel off
##   retreat   a hostile with its nerve gone breaks off
##   evade     a low-nerve hostile in the player's gun cone weaves out of it
##   search    zones: an unseen player is searched for, a gunshot gives him away
##   rogue     O Imprevisto: nothing before 20 s, telegraphed, a surrender leaves an empty car
##   briga     two hostiles that hit each other fight each other, then come back for you
## Run: godot --headless --fixed-fps 120 res://tools/ai_test.tscn [-- --only=turns,pit]

const _STIM := preload("res://mission/stimuli.gd")

var run: RunController
var only := ""
var fails := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	Game.save_path = "user://save_aitest.json"
	Game.reset_new_game()
	for t in ["persona", "turns", "variety", "pit", "retreat", "evade", "search", "rogue", "briga"]:
		if only == "" or t in only.split(","):
			await call("_" + t)
	print("AI TEST %s (%d fails)" % ["PASS" if fails == 0 else "FAIL", fails])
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


func _start(job: String, keep_targets := false) -> void:
	Game.current_job = job
	run = (load("res://mission/run_world.tscn") as PackedScene).instantiate()
	run.autoplay = true
	run.embedded = true
	run.takeover = false
	add_child(run)
	await _frames(2)
	for e in run.enemies.duplicate():
		if keep_targets and run.roles.get(e, "") == "target":
			run.ai[e].cruise_kmh = 60.0
			continue
		run._remove_enemy(e)
	if run.traffic:
		run.traffic.target_count = 0
		for c in run.traffic.cars.duplicate():
			run.traffic._remove(c)
	run.driver.process_mode = Node.PROCESS_MODE_DISABLED
	run.autoplay_guns = false
	run.state = "live"
	run._pace_next = 1.0e9            # no waves: the test places its own hostiles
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


## Drive the player straight down the road at `kmh` for `sec` seconds.
func _cruise(kmh: float, sec: float) -> void:
	var n := int(sec * Engine.physics_ticks_per_second)
	for i in n:
		var p := run.player
		var s := run.district.offset_of(p.global_position)
		var f := run.district.forward_at(s)
		var lat := run.district.lateral_of(p.global_position, s)
		var want := f * kmh / 3.6 + run.district.right_at(s) * (-1.75 - lat) * 0.8
		p.linear_velocity = Vector3(want.x, p.linear_velocity.y, want.z)
		p.global_basis = Basis.looking_at(f, Vector3.UP)
		p.angular_velocity = Vector3.ZERO
		await get_tree().physics_frame


func _persona() -> void:
	print("PERSONA: factions and dials")
	await _start("aterro_intercept")
	var a := _hostile("sedan", -40.0, 1.75)
	var b := _hostile("sedan", -60.0, -1.75, "police")
	await _secs(0.5)
	var br: Node = run.brain
	_check("hostiles get a brain", br.brains.has(a) and br.brains.has(b), "%d brains" % br.brains.size())
	if br.brains.has(b):
		_check("police fight as the Radio Patrulha", br.brains[b].faction == "patrulha", br.brains[b].faction)
		var sk: float = br.brains[a].skill
		_check("skill is in the normal band", sk >= 0.98 and sk <= 1.01, "%.3f" % sk)
	await _end_run()


func _turns() -> void:
	print("TURNS: four hunters, at most two attack")
	await _start("aterro_intercept")
	var cars := []
	for i in 4:
		cars.append(_hostile(["sedan", "pickup"][i % 2], [-25.0, -40.0, 30.0, 45.0][i], District.LANES[i % 4]))
	var most := 0
	var front_ok := true
	for k in 24:
		await _cruise(80.0, 0.5)
		most = maxi(most, run.brain.turns_now())
		# Front first: if any car ahead within 80 m has no turn, no car behind may hold one.
		var p := run.player
		var pf := -p.global_transform.basis.z
		var ahead_waiting := false
		var behind_turn := false
		for v in cars:
			if not is_instance_valid(v) or v.is_wrecked or not run.brain.brains.has(v):
				continue
			var rel: Vector3 = v.global_position - p.global_position
			var front := pf.dot(rel.normalized()) > 0.2
			if front and rel.length() < 80.0 and not run.brain.brains[v].turn:
				ahead_waiting = true
			if not front and run.brain.brains[v].turn and rel.length() > 40.0:
				behind_turn = true
		if ahead_waiting and behind_turn:
			front_ok = false
	_check("never more than 2 attack turns", most <= 2 and most >= 1, "max %d" % most)
	_check("turns go to cars in front first", front_ok)
	var roles := {}
	for v in cars:
		if is_instance_valid(v) and run.brain.brains.has(v):
			roles[run.brain.brains[v].tactic] = true
	_check("waiting cars hold a role", roles.has("shadow") or roles.has("flank") or roles.has("chase"), str(roles.keys()))
	await _end_run()


func _variety() -> void:
	print("VARIETY: a fight changes its mind")
	await _start("aterro_intercept")
	var cars := []
	for i in 3:
		cars.append(_hostile(["sedan", "pickup", "sedan"][i], [-30.0, 25.0, -55.0][i], District.LANES[i + 1]))
	var seen := {}
	var p0: int = run.brain.picks
	for k in 40:
		await _cruise(85.0, 0.5)
		for v in cars:
			if is_instance_valid(v) and run.brain.brains.has(v):
				seen[run.brain.brains[v].tactic] = true
	var per_min: float = (run.brain.picks - p0) / 3.0 / (20.0 / 60.0)
	_check("more than two tactics used", seen.size() >= 3, str(seen.keys()))
	_check("1 to 12 decisions per car per minute", per_min >= 1.0 and per_min <= 12.0, "%.1f" % per_min)
	await _end_run()


func _pit() -> void:
	print("PIT: the driving under the tactic")
	await _start("aterro_intercept")
	var e := _hostile("sedan", -14.0, 1.75, "target")      # role target: the brain leaves it to us
	e.linear_velocity = run.district.forward_at(run.district.offset_of(e.global_position)) * 25.0
	run.player.linear_velocity = e.linear_velocity
	var a: AIDriver = run.ai[e]
	a.mode = "escort"
	a.protect = null
	a.target = run.player
	a.tactic = "pit"
	a.top_kmh = 170.0
	var hit := false
	var touched := [false]
	run.player.hit_taken.connect(func(_amt, _f, by):
		if by == e:
			touched[0] = true)
	var min_sep := 99.0
	for k in 60:
		await _cruise(90.0, 0.25)
		if a._tac_phase == "hit":
			hit = true
		var dd := run.district
		var sep := absf(dd.lateral_of(e.global_position, dd.offset_of(e.global_position)) - dd.lateral_of(run.player.global_position, dd.offset_of(run.player.global_position)))
		min_sep = minf(min_sep, sep)
		if k % 4 == 0:
			var d := run.district
			var ps := d.offset_of(run.player.global_position)
			var es := d.offset_of(e.global_position)
			print("    pit k%d gap %.1f lat_e %.1f lat_p %.1f v_e %.0f phase %s" % [k, es - ps, d.lateral_of(e.global_position, es), d.lateral_of(run.player.global_position, ps), e.speed * 3.6, a._tac_phase])
	_check("lined up and went in", hit)
	_check("made contact with the player", touched[0] or min_sep < 1.85, "min centre gap %.2f m" % min_sep)
	await _end_run()


func _retreat() -> void:
	print("RETREAT: nerve gone")
	await _start("aterro_intercept")
	var e := _hostile("sedan", -30.0, 1.75)
	await _secs(0.5)
	run.brain.brains[e].nerve = 0.2
	e.condition["chassis"] = 20.0
	await _cruise(70.0, 1.5)
	_check("broke off", run.brain.brains[e].tactic == "retreat", "%s hp %.2f" % [run.brain.brains[e].tactic, e.health_fraction()])
	await _end_run()


func _evade() -> void:
	print("EVADE: low nerve in the gun cone")
	await _start("aterro_intercept")
	var e := _hostile("sedan", 30.0, -1.75)
	await _secs(0.3)
	var b: Dictionary = run.brain.brains[e]
	b.nerve = 0.1
	b.aggr = 0.1
	var seen := false
	for k in 16:
		await _cruise(70.0, 0.25)
		if b.tactic == "evade":
			seen = true
	_check("weaves out of the cone", seen, b.tactic)
	await _end_run()


func _search() -> void:
	print("SEARCH: zones, unseen player")
	await _start("porto_cais")
	if run.zone == null:
		_check("porto_cais is a zone job", false)
		await _end_run()
		return
	run.player.freeze = true
	var pp := run.player.global_position
	var n: int = run.zone.random_node(RandomNumberGenerator.new(), pp, 200.0)
	var xf: Transform3D = run.zone.frame_near(run.zone.zdef.nodes[n], run.zone.zdef.nodes[n] - pp)   # facing away
	var e := run._spawn_enemy("sedan", 0.0, 1.75, "hunter", "", null, xf)
	var a: AIDriver = run.ai[e]
	a.hold = false
	a.target = run.player
	a.protect = null
	await _secs(0.3)
	var b: Dictionary = run.brain.brains[e]
	b.known = false
	b.seen_t = -10.0
	b.last = pp + Vector3(40, 0, 40)
	var searched := false
	for k in 20:
		await _secs(0.25)
		if b.tactic == "search":
			searched = true
			break
	_check("searches when it can't see him", searched, "%s, %.0f m" % [b.tactic, e.global_position.distance_to(pp)])
	_STIM.post("gun", e.global_position + Vector3(30, 0, 0), -1.0, run.player)
	await _secs(0.6)
	_check("a gunshot gives him away", b.known and b.tactic != "search", "%s" % b.tactic)
	await _end_run()


func _rogue() -> void:
	print("ROGUE: rendicao, the rules")
	await _start("aterro_intercept", true)
	var e := _hostile("sedan", -40.0, 1.75)
	await _secs(0.3)
	run.brain.brains[e].nerve = 0.2
	e.condition["chassis"] = 10.0
	var im: Node = run.imprevisto
	im.next_t = 0.0
	var tele_t := -1.0
	var guard := 0
	while run.t < 26.0 and guard < 400:
		guard += 1
		await _cruise(70.0, 0.1)
		if tele_t < 0.0 and not im._pending.is_empty():
			tele_t = run.t
	_check("nothing before 20 s", im.log.size() > 0 and float(im.log[0][0]) >= 20.0, str(im.log))
	if im.log.is_empty():
		await _end_run()
		return
	var go_t: float = im.log[0][0]
	_check("telegraphed 1.2-2 s before", tele_t >= 0.0 and go_t - tele_t >= 1.1 and go_t - tele_t <= 2.1, "%.2f s" % (go_t - tele_t))
	_check("it was a surrender", str(im.log[0][1]) == "rendicao", str(im.log[0][1]))
	_check("next one 90-120 s later", im.next_t - tele_t >= 89.0 and im.next_t - tele_t <= 121.0, "%.0f s" % (im.next_t - tele_t))
	await _cruise(70.0, 3.5)
	var drv := e.get_node_or_null("Driver") as Node3D
	_check("the car is left empty and stopped", e.has_meta("surrendered") and e.speed < 2.0 and (drv == null or not drv.visible), "%.0f km/h" % (e.speed * 3.6))
	_check("not a hostile any more", run.ai[e].target == null and not run.brain.brains.has(e))
	await _end_run()


func _briga() -> void:
	print("BRIGA: two hostiles fall out")
	await _start("aterro_intercept", true)
	var a := _hostile("sedan", -30.0, 1.75)
	var b := _hostile("sedan", -36.0, -1.75)
	await _secs(0.3)
	var im: Node = run.imprevisto
	var guard := 0
	while run.t < 21.0 and guard < 200:
		guard += 1
		await _cruise(70.0, 0.25)
	a.apply_hit(5.0, a.global_position, b)
	im.next_t = run.t
	var fought := false
	for k in 40:
		await _cruise(70.0, 0.1)
		if run.ai[a].target == b and run.ai[b].target == a:
			fought = true
			break
	_check("they go for each other", fought, str(im.log))
	await _cruise(70.0, 11.0)
	var back: bool = (not is_instance_valid(a) or a.is_wrecked or run.ai[a].target == run.player)
	_check("then back on the player", back)
	await _end_run()
