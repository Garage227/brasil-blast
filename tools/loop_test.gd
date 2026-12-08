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
var no_buy := false
var back_to_hero := false
## Cash flow over the career (--career): what the street paid and where it went.
var money := {"pay": 0, "scrap": 0, "takedowns": 0, "repairs": 0, "parts": 0, "instalments": 0, "tow": 0}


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
	if "--career" in OS.get_cmdline_user_args():
		# A real career start: after the cold open, broke, shot-up car, Seu Dito's tab.
		Game.start_prologue()
		Game.end_prologue()
		Game.pending_story = {}
	no_buy = "--no-buy" in OS.get_cmdline_user_args()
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
	if OS.get_environment("LT_HITS") != "" and run.ally:
		run.ally.hit_taken.connect(func(a, f, by): if a > 0.0: print("   ALLYHIT %.0f %s by %s t=%.1f" % [a, f, by.name if by else "-", run.t]))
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
			en.append("%s:%s%d@%d%s" % [run.roles.get(e, "?"), "X" if e.is_wrecked else "", int(e.health_fraction() * 100), int(run.district.offset_of(e.global_position)),
				("/%dkm/%s/up%.1f/lat%.1f%s" % [int(e.kmh()), run.ai[e].mode if run.ai.has(e) else "-", e.global_transform.basis.y.y,
					run.district.lateral_of(e.global_position, run.district.offset_of(e.global_position)), ("/" + String(run.ai[e].tactic)) if run.ai.has(e) else ""]) if log_from < 1.0e5 else ""])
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
	var debt0 := Game.debt
	Game.settle_run(r)
	var street := int(r.scrap_cash) + int(r.get("takedown_cash", 0))
	money.scrap += int(r.scrap_cash)
	money.takedowns += int(r.get("takedown_cash", 0))
	if r.success:
		money.pay += Game.cash - cash0 - street
	elif r.get("totalled", false):
		money.tow += Game.tow_fee()
	print("settled: cash %d -> %d tier=%d day=%d completed=%s cars=%s salvage=%s" % [cash0, Game.cash, Game.tier, Game.day, Game.completed_jobs, Game.cars_owned, Game.salvage])
	if "cometa_gt" in Game.cars_owned and Game.current_car == "hero_coupe" and not back_to_hero:
		Game.switch_car("cometa_gt")
		print("garage: switched to %s" % Game.car_name())
	elif Game.current_car == "cometa_gt" and not r.success and attempt >= 1:
		# Two losses in a row in the nervy Cometa: a player goes back to the car they know.
		back_to_hero = true
		Game.switch_car("hero_coupe")
		print("garage: back to %s" % Game.car_name())
	var spent := Game.repair_all()
	money.repairs += spent
	print("garage: repair_all spent %d, cash %d" % [spent, Game.cash])
	if Game.repair_on_tab_cost() > 0 and not r.success:
		# Lost and broke: what a player would do, the rest of the repair on Seu Dito's tab.
		var tab := Game.repair_on_tab_cost()
		Game.repair_on_tab()
		money["tab"] = int(money.get("tab", 0)) + tab
		print("garage: repair on the tab +%d, debt %d" % [tab, Game.debt])
	# Seu Dito: pay the instalment when it falls due tomorrow (a careful player).
	if Game.debt > 0 and Game.debt_due <= Game.day + 1:
		var c0 := Game.cash
		if Game.pay_instalment():
			money.instalments += c0 - Game.cash
			print("debt: paid %d, left %d" % [c0 - Game.cash, Game.debt])
	if debt0 > 0 and Game.debt > debt0:
		print("debt: MISSED, now %d" % Game.debt)
	for slot in ([] if no_buy else ["engine", "tyres", "armour"]):
		var c1 := Game.cash
		if Game.buy_upgrade(slot):
			money.parts += c1 - Game.cash
			print("garage: bought %s T%d, cash %d" % [slot, Game.upgrades[slot], Game.cash])
	var inc: int = money.pay + money.scrap + money.takedowns
	print("MONEY after %s: cash=%d income=%d (pay %d, scrap %d = %d%%, takedowns %d) repairs=%d parts=%d instalments=%d debt=%d" % [r.job,
		Game.cash, inc, money.pay, money.scrap, int(100.0 * money.scrap / maxf(1.0, inc)), money.takedowns, money.repairs, money.parts, money.instalments, Game.debt])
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
