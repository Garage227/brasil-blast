class_name ZoneBot
## The test driver's brain for zone jobs (2026-12-07), shared by zone_test and loop_test:
## how the autoplay AIDriver is set up for each zone job type, and where it steers each tick.


static func setup(run: RunController) -> void:
	var a := run.driver as AIDriver
	if run.zone_job == null or a == null:
		return
	_apply(run, run.zone_job.kind)


## The driver set-up for one kind of rules (a chained job calls it again at each stage).
static func _apply(run: RunController, kind: String) -> void:
	var a := run.driver as AIDriver
	run.set_meta("bot_kind", kind)
	run.autoplay_steer = true
	run.autoplay_guns = true
	a.mode = "race"
	a.top_kmh = 185.0
	a.ram = true
	match kind:
		"escort":
			a.mode = "escort"
			a.tactic = "ram"
			a.top_kmh = 150.0
		"rabo":
			run.autoplay_guns = false
			run.autoplay_steer = false
			a.mode = "pursue"
			a.ram = false
			a.tail_gap = 75.0
			a.top_kmh = 120.0
		"sobrevivencia":
			a.mode = "cruise"
			a.cruise_kmh = 70.0
		"pancadaria":
			run.autoplay_steer = false
			a.mode = "pursue"
			a.ram = true
			a.top_kmh = 130.0


static func tick(run: RunController) -> void:
	var a := run.driver as AIDriver
	if run.zone_job == null or a == null:
		return
	if run.zone_job.kind != String(run.get_meta("bot_kind", run.zone_job.kind)):
		_apply(run, run.zone_job.kind)
	if run.def.type == "rabo" and run.zone_job.kind != "rabo" and not run.autoplay_steer:
		# The tail is over (the reveal): now drive for the open exit, guns on.
		run.autoplay_steer = true
		run.autoplay_guns = true
		a.mode = "race"
		a.top_kmh = 185.0
	if run.zone_job.kind == "rabo":
		a.target = run.zone_job._lead
	elif run.zone_job.kind == "pancadaria":
		# Take on the car leaning on you first (it comes to you), else the nearest one, and
		# meet it head-on through the aisles rather than chase a lap from behind.
		var best: BBVehicle = null
		var bd := INF
		for e in run.enemies:
			if e.is_wrecked:
				continue
			var d := e.global_position.distance_to(run.player.global_position)
			if e.has_meta("lean_t") and float(e.get_meta("lean_t")) > 0.0:
				d -= 1000.0
			if d < bd:
				bd = d
				best = e
		a.target = best
		a.top_kmh = 140.0
	elif run.zone_job.kind != "sobrevivencia" and run.zone_job.goal_point != Vector3.INF:
		a.nav_dest = run.zone_job.goal_point
	if run.zone_job.kind == "coleta" and run.zone_job.cargo != null:
		# Staged coleta: slow down for the door, stop in the painted bay until it's loaded.
		var gp2: Vector3 = run.zone_job.goal_point
		if gp2 != Vector3.INF:
			var d2 := Vector2(run.player.global_position.x - gp2.x, run.player.global_position.z - gp2.z).length()
			a.hold = d2 < 5.5
			a.top_kmh = 12.0 if d2 < 14.0 else (28.0 if d2 < 40.0 else (55.0 if d2 < 80.0 else 185.0))
			# Pull over to the bay's kerb (the bay can be across the road from the bot's lane).
			var ne: Array = run.zone.nearest_edge(gp2)
			var lat: float = (gp2 - (ne[2] as Vector3)).dot(run.player.global_transform.basis.x)
			# Only on the bay's own street: on a cross street the sideways pull made the bot circle
			# a junction until the clock ran out (Phase 2 test runs, 2026-12-18).
			var same_edge: bool = int(run.zone.nearest_edge(run.player.global_position)[0]) == int(ne[0])
			a.lane = clampf(lat * 2.0, -12.0, 12.0) if d2 < 90.0 and (same_edge or d2 < 30.0) else 1.75    # race mode drives at lane / 2
	if run.zone_job.kind == "teste":
		var zj := run.zone_job
		var g: Array = zj._gates()
		if zj._gate < g.size():
			var gp := zj.goal_point
			var d := Vector2(run.player.global_position.x - gp.x, run.player.global_position.z - gp.z).length()
			a.hold = String(g[zj._gate].get("do", "pass")) == "stop" and d < 4.0
			a.top_kmh = 70.0 if d < 40.0 else 120.0
		run.autoplay_guns = false
	if run.zone_job.kind == "piloto":
		# The wheelman waits at the bank door: stop on it, then go when the crew is in.
		var zj := run.zone_job
		var gp := zj.goal_point
		var near := gp != Vector3.INF and Vector2(run.player.global_position.x - gp.x, run.player.global_position.z - gp.z).length() < 9.0
		a.hold = near and zj.p_stage in ["approach", "wait", "board"]
		run.autoplay_guns = zj.p_stage == "escape"
		if zj.p_stage == "escape" and run.heat > 0:
			# Shake them first: run for the grid marker farthest from the nearest police car,
			# re-picked every few seconds, instead of leading them to the swap.
			var t := float(run.get_meta("bot_shake_t", 0.0)) - run.get_physics_process_delta_time()
			if t <= 0.0:
				t = 5.0
				var cops: Array = run.enemies.filter(func(e): return is_instance_valid(e) and not e.is_wrecked)
				var best := Vector3.INF
				var bs := -1.0
				for m in zj.zone.zdef.markers:
					var mp: Vector3 = zj.zone.zdef.markers[m]
					var dc := INF
					for e in cops:
						dc = minf(dc, mp.distance_to(e.global_position))
					var score := minf(dc, 250.0) - 0.15 * mp.distance_to(run.player.global_position)
					if mp.distance_to(run.player.global_position) > 60.0 and score > bs:
						bs = score
						best = mp
				run.set_meta("bot_shake_dest", best)
			run.set_meta("bot_shake_t", t)
			var dest: Vector3 = run.get_meta("bot_shake_dest", Vector3.INF)
			if dest != Vector3.INF:
				a.nav_dest = dest
