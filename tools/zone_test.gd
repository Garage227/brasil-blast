extends Node
## Phase A gate (mission zones, 2026-12-07): the test driver plays each grey-box zone job in the
## Porto zone. It drives to ZoneJob.goal_point through the street graph and shoots like loop_test.
## Run: godot --headless --fixed-fps 120 res://tools/zone_test.tscn [-- --only=zona_teste_coleta,zona_teste_caca]

var jobs: Array = ["zona_teste_coleta", "zona_teste_caca", "zona_teste_postos", "zona_teste_rabo", "zona_teste_cerco", "zona_teste_sobrevivencia",
	"prologo_entrega", "porto_maua", "porto_pancadaria", "lapa_arcos", "lapa_comprador", "porto_furgao", "porto_cais", "porto_pedra_sal", "lapa_brasa", "lapa_piloto", "lapa_teste", "lapa_banco", "porto_carroforte", "porto_galpao_sete", "porto_brasa"]
var run: RunController
var job_i := 0
var t_log := 0.0
var report := []
var max_time := 300.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			jobs = Array(a.substr(7).split(","))
		elif a.begins_with("--max="):
			max_time = float(a.substr(6))
	Game.save_path = "user://save_zonetest.json"
	Game.reset_new_game()
	Game.cash = 2500
	_next()


func _next() -> void:
	if job_i >= jobs.size():
		print("\n==== ZONE TEST ====")
		for r in report:
			print(r)
		get_tree().quit(0 if report.all(func(r): return r.begins_with("WIN")) else 1)
		return
	Game.current_job = jobs[job_i]
	for f in ["preso_lia", "morto_lia"]:
		Story.set_flag(f, false)              # each try starts with the crew free (a capture carries over in a career)
	for k in Game.condition:
		Game.condition[k] = 100.0             # every job starts with a repaired car
	run = (load("res://mission/run_world.tscn") as PackedScene).instantiate()
	run.autoplay = true
	run.embedded = true
	run.ended.connect(_on_ended)
	add_child(run)
	run.player.hit_taken.connect(func(a, f, by): if a > 2.0: print("   HIT %.0f %s by %s t=%.1f v=%.0f" % [a, f, by.name if by else "-", run.t, run.player.kmh()]))
	ZoneBot.setup(run)
	t_log = 0.0
	print("\n=== %s ===" % jobs[job_i])


func _physics_process(delta: float) -> void:
	if run == null or run.state == "done":
		return
	var a := run.driver as AIDriver
	ZoneBot.tick(run)
	t_log += delta
	if t_log >= 5.0:
		t_log = 0.0
		var p := run.player.global_position
		var alive := run.enemies.filter(func(e): return not e.is_wrecked).size()
		print("t=%5.1f pos=(%4d,%4d) v=%5.1f hp=%3d enemies=%d traffic=%d | %s | %s" % [run.t, int(p.x), int(p.z), run.player.kmh(),
			int(run.player.health_fraction() * 100), alive, run.traffic.cars.size() if run.traffic else 0, run.objective, run.objective_sub])
		if run.crew:
			for m in run.crew.members:
				var c: BBVehicle = m.car
				if is_instance_valid(c):
					print("     crew %s %s (%4d,%4d) v=%5.1f hp=%3d d=%d target=%s" % [m.id, m.state, int(c.global_position.x), int(c.global_position.z), c.kmh(),
						int(c.health_fraction() * 100), int(c.global_position.distance_to(p)), run.ai[c].target.name if run.ai.has(c) and run.ai[c].target else "-"])
		if run.def.type == "pancadaria":
			for e in run.enemies:
				if not e.is_wrecked:
					var ea: AIDriver = run.ai[e]
					print("     %s (%4d,%4d) v=%5.1f %s d=%d" % [e.name, int(e.global_position.x), int(e.global_position.z), e.kmh(), ea.mode, int(e.global_position.distance_to(p))])
		if run.def.type == "rabo" and run.zone_job._lead:
			var l: BBVehicle = run.zone_job._lead
			var la: AIDriver = run.ai[l]
			print("     lead=(%4d,%4d) v=%5.1f hold=%s botgoal=%s" % [int(l.global_position.x), int(l.global_position.z), l.kmh(), la.hold, a._nav_goal() if a.nav else "-"])
	if run.t > max_time and run.state == "live":
		run._end(false, "test timeout")


func _on_ended(result: Dictionary) -> void:
	var line := "%s %s  t=%.0f s  kills=%d  takedowns=%d  hp=%d%%  %s" % ["WIN " if result.success else "LOSS", jobs[job_i], result.time, result.kills,
		result.get("takedowns", 0), int(run.player.health_fraction() * 100), result.reason]
	if run.crew:
		line += "  crew=%s %s hits=%s" % [run.crew.members.map(func(m): return "%s:%s" % [m.id, m.state]), run.crew.stats,
			run.crew.members.map(func(m): return m.ai.weapons.shots_hit if is_instance_valid(m.ai) and m.ai.weapons else -1)]
	if run.telegraph:
		line += "  warned=%d" % run.telegraph.warned      # Phase 2: threats announced before they arrived
	if run.zone_job and run.zone_job.spotted > 0:
		line += "  spotted=%d" % run.zone_job.spotted
	print(line)
	report.append(line)
	run.queue_free()
	run = null
	job_i += 1
	_next.call_deferred()
