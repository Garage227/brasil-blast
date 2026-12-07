extends Node
## Headless playthrough of the whole slice loop: new game → each job with the AI driving and
## shooting for the player → settle → garage (repair, upgrade) → next job, until the pega.
## Run: godot --headless --fixed-fps 120 res://tools/loop_test.tscn [-- --only=aterro_pega --tries=3]
## Uses its own save slot so a real save is untouched.

var jobs: Array = MissionDef.IDS.duplicate()
var tries := 3
var run: RunController
var job_i := 0
var attempt := 0
var t_log := 0.0
var report := []
var max_time := 240.0
var log_fine := 5.0          ## --log=SECONDS after --from=T: finer trace for debugging
var log_from := 1.0e9


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			jobs = Array(a.substr(7).split(","))
		elif a.begins_with("--log="):
			log_fine = float(a.substr(6))
		elif a.begins_with("--from="):
			log_from = float(a.substr(7))
		elif a.begins_with("--tries="):
			tries = int(a.substr(8))
	Game.save_path = "user://save_looptest.json"
	Game.reset_new_game()
	Game.cash = 2500
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tier="):
			# Start further up the career with the kit a player would have by then.
			var t := int(a.substr(7))
			Game.tier = t
			for sl in Game.SLOTS:
				Game.upgrades[sl] = t
			Game.weapons_owned = ["mg", "mines", "oil", "smoke", "cannon", "rockets"]
			Game.weapons_fitted = ["mg", "mines"] if t < 3 else (["mg", "mines", "cannon"] if t == 3 else ["mg", "oil", "rockets"])
			Game.cash = 4000 * t
			for k in Game.condition:
				Game.condition[k] = 100.0       # a player arriving at this tier has a repaired car
	_next()


func _next() -> void:
	if job_i >= jobs.size():
		_done()
		return
	Game.current_job = jobs[job_i]
	run = (load("res://mission/run_world.tscn") as PackedScene).instantiate()
	run.autoplay = true
	run.autoplay_ram = "--ram" in OS.get_cmdline_user_args()
	run.embedded = true
	run.ended.connect(_on_ended)
	add_child(run)
	if OS.get_environment("LT_HITS") != "":
		run.player.hit_taken.connect(func(a, f, by): if a > 0.0: print("   HIT %.0f %s by %s t=%.1f" % [a, f, by.name if by else "-", run.t]))
	ZoneBot.setup(run)                    # zone jobs: the zone test driver's brain
	t_log = 0.0
	print("\n=== %s (attempt %d) ===" % [jobs[job_i], attempt + 1])


func _physics_process(delta: float) -> void:
	if run == null or run.state == "done":
		return
	ZoneBot.tick(run)
	t_log += delta
	if t_log >= (log_fine if run.t >= log_from else 5.0):
		t_log = 0.0
		var ps := run.district.offset_of(run.player.global_position)
		var en := []
		for e in run.enemies:
			en.append("%s:%s%d@%d" % [run.roles.get(e, "?"), "X" if e.is_wrecked else "", int(e.health_fraction() * 100), int(run.district.offset_of(e.global_position))])
		print("t=%5.1f s=%6.1f/%d lat=%5.1f up=%.2f v=%5.1f hp=%3d heat=%d | %s | %s" % [run.t, ps, int(run.district.length),
			run.district.lateral_of(run.player.global_position, ps), run.player.global_transform.basis.y.y, run.player.kmh(), int(run.player.health_fraction() * 100), run.heat, run.objective_sub, " ".join(en)])
		if run.traffic:
			var tr := []
			var slow := 0
			var down := 0
			for c in run.traffic.cars:
				var cs := run.district.offset_of(c.global_position)
				if c.kmh() < 15.0:
					slow += 1
				if c.global_transform.basis.y.y < 0.6 or c.is_wrecked:
					down += 1
				if cs > ps - 10.0 and cs < ps + 90.0:
					tr.append("%s@%+d/%.1f/%d" % [c.get_meta("traffic_kind"), int(cs - ps), run.district.lateral_of(c.global_position, cs), int(c.kmh())])
			var dd = run.driver
			var dg := ""
			if dd is AIDriver:
				dg = "dodge=%.1f/%.1f mode=%s mg=%d" % [dd._dodge_lat, dd._dodge_t, dd.mode, run.gunner.weapons.ammo("mg") if run.gunner.weapons else -1]
			print("     traffic n=%d slow=%d down=%d %s near: %s" % [run.traffic.cars.size(), slow, down, dg, " ".join(tr)])
	if run.t > max_time and run.state == "live":
		run._end(false, "TEST TIMEOUT")


func _on_ended(r: Dictionary) -> void:
	print("RESULT %s success=%s reason=%s kills=%d salvage=%s scrap=%d time=%.1f acc=%.2f" % [r.job, r.success, r.reason, r.kills, r.salvage, r.scrap_cash, r.time, r.accuracy])
	var cash0 := Game.cash
	Game.settle_run(r)
	print("settled: cash %d -> %d tier=%d day=%d completed=%s cars=%s salvage=%s" % [cash0, Game.cash, Game.tier, Game.day, Game.completed_jobs, Game.cars_owned, Game.salvage])
	if "cometa_gt" in Game.cars_owned and Game.current_car == "hero_coupe":
		Game.switch_car("cometa_gt")
		print("garage: switched to %s" % Game.car_name())
	var spent := Game.repair_all()
	print("garage: repair_all spent %d, cash %d" % [spent, Game.cash])
	for slot in ["engine", "tyres", "armour"]:
		if Game.buy_upgrade(slot):
			print("garage: bought %s T%d, cash %d" % [slot, Game.upgrades[slot], Game.cash])
	report.append([r.job, r.success, r.reason, "%.0fs" % r.time])
	run.queue_free()
	run = null
	attempt += 1
	if r.success or attempt >= tries:
		job_i += 1
		attempt = 0
	call_deferred("_next")


func _done() -> void:
	print("\n=== LOOP REPORT ===")
	for r in report:
		print(r)
	print("final: cash=%d rep=%d tier=%d cars=%s" % [Game.cash, Game.reputation, Game.tier, Game.cars_owned])
	get_tree().quit()
