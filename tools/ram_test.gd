extends Node
## Headless checks for the ram pass (2026-12-06): crash damage from closing speed, mass and
## facing; only the player's own shove opens a takedown; AI rammers close in at a sane speed.
## Run: godot --headless --fixed-fps 120 res://tools/ram_test.tscn [-- --only=brake,rear,shove,nudge]

var run: RunController
var only := ""
var fails := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	Game.save_path = "user://save_ramtest.json"
	Game.reset_new_game()
	Game.weapons_owned = ["mg"]
	Game.weapons_fitted = ["mg"]
	for t in ["brake", "rear", "shove", "nudge"]:
		if only == "" or t in only.split(","):
			await call("_" + t)
	print("RAM TEST %s (%d fails)" % ["PASS" if fails == 0 else "FAIL", fails])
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


func _tally(v: BBVehicle) -> Array:
	var sum := [0.0, 0]
	v.hit_taken.connect(func(a: float, f: String, b: Node):
		sum[0] += a
		sum[1] += 1
		if OS.get_environment("RAM_DEBUG") != "":
			print("      hit %s %.1f on %s by %s (mass %.0f)" % [v.name, a, f, str(b.name) if b else "-", v.mass]))
	return sum


## Daniel's case: the player crawls and brakes; an armed escort charges in from behind and rams.
## Nobody gets taken down, and the enemy isn't wrecked by its own bumps.
func _brake() -> void:
	print("BRAKE: crawl and brake in front of a ramming escort")
	for kind in ["sedan", "patrol"]:
		await _start("aterro_intercept")
		var d := run.district
		var p := run.player
		var s0 := d.offset_of(p.global_position) + 120.0
		p.teleport(d.frame_at(s0, 1.75, 0.9))
		var e := run._spawn_enemy(kind, s0 - 70.0, 1.75, "escort")
		var a: AIDriver = run.ai[e]
		a.mode = "pursue"
		a.ram = true
		a.target = p
		a.can_shoot = false
		e.linear_velocity = d.forward_at(s0) * 30.0
		var td := [""]
		e.taken_down.connect(func(_b, k): td[0] = k)
		var me := _tally(p)
		var them := _tally(e)
		var touches := [0]
		e.body_entered.connect(func(b): if b == p: touches[0] += 1)
		var peak := 0.0
		for i in 120 * 14:
			var t := float(i) / 120.0
			# 0-4 s rolling at ~25 km/h, then brake hard, then crawl.
			p.throttle_input = 0.25 if t < 4.0 else (0.0 if t < 7.0 else 0.12)
			p.brake_input = 1.0 if t >= 4.0 and t < 7.0 else 0.0
			p.steer_input = 0.0
			if OS.get_environment("RAM_DEBUG") != "" and i % 30 == 0:
				print("      t=%.2f dist=%.1f e=%.1f p=%.1f thr=%.2f brk=%.2f" % [t, e.global_position.distance_to(p.global_position), e.speed * 3.6, p.speed * 3.6, e.throttle_input, e.brake_input])
			peak = maxf(peak, (e.linear_velocity - p.linear_velocity).length() * 3.6 if e.global_position.distance_to(p.global_position) < 7.0 else 0.0)
			await get_tree().physics_frame
		var info := "%s: touches=%d closing_peak=%.0f km/h enemy dmg=%.1f (chassis %.0f%%) player dmg=%.1f td=%s" % [kind, touches[0], peak, them[0], e.condition.chassis, me[0], td[0]]
		_check("no takedown from being rear-ended (%s)" % kind, td[0] == "" and not e.is_wrecked, info)
		_check("rammer closes at <= ~55 km/h (%s)" % kind, peak <= 55.0, info)
		await _end_run()


## A raw rear-end (no AI cap): the enemy at 70 km/h into the player at 25 km/h. The player did
## not shove, so no takedown window opens; damage is shared, the rear takes more than the nose.
func _rear() -> void:
	print("REAR: enemy rear-ends the player at 45 km/h closing")
	await _start("aterro_intercept")
	var d := run.district
	var p := run.player
	var s0 := d.offset_of(p.global_position) + 120.0
	p.teleport(d.frame_at(s0, 1.75, 0.9))
	var e := run._spawn_enemy("sedan", s0 - 8.0, 1.75, "target")
	run.ai[e].process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(20)
	var me := _tally(p)
	var them := _tally(e)
	var fwd := d.forward_at(s0)
	p.linear_velocity = fwd * (25.0 / 3.6)
	e.linear_velocity = fwd * (70.0 / 3.6)
	for i in 120 * 2:
		p.throttle_input = 0.3
		e.throttle_input = 0.0
		await get_tree().physics_frame
	var info := "enemy dmg=%.1f player dmg=%.1f shunt_by=%s" % [them[0], me[0], str(e.shunt_by)]
	_check("rear-ended: no shove credited", e.shunt_by == null, info)
	_check("rammer takes its share (>=35% of victim)", them[0] > 0.0 and them[0] >= me[0] * 0.35 and them[0] <= me[0] * 1.2, info)
	await _end_run()


## The player rear-ends a slower enemy hard: the shove is the player's, the victim's tail takes more.
func _shove() -> void:
	print("SHOVE: player rams an enemy from behind at 50 km/h closing")
	await _start("aterro_intercept")
	var d := run.district
	var p := run.player
	var s0 := d.offset_of(p.global_position) + 120.0
	var e := run._spawn_enemy("sedan", s0, 1.75, "target")
	run.ai[e].process_mode = Node.PROCESS_MODE_DISABLED
	p.teleport(d.frame_at(s0 - 9.0, 1.75, 0.9))
	await _frames(20)
	var me := _tally(p)
	var them := _tally(e)
	var fwd := d.forward_at(s0)
	e.linear_velocity = fwd * (35.0 / 3.6)
	p.linear_velocity = fwd * (85.0 / 3.6)
	for i in 120 * 2:
		p.throttle_input = 0.4
		await get_tree().physics_frame
	var info := "enemy dmg=%.1f player dmg=%.1f shunt_by=%s" % [them[0], me[0], str(e.shunt_by)]
	_check("player's ram opens the window", e.shunt_by == p, info)
	_check("victim's tail takes more than the nose", them[0] > me[0], info)
	await _end_run()


## Pushing at a walking pace for seconds: no damage at all (no penetration spikes).
func _nudge() -> void:
	print("NUDGE: slow sustained push")
	await _start("aterro_intercept")
	var d := run.district
	var p := run.player
	var s0 := d.offset_of(p.global_position) + 120.0
	var e := run._spawn_enemy("sedan", s0, 1.75, "target")
	run.ai[e].process_mode = Node.PROCESS_MODE_DISABLED
	p.teleport(d.frame_at(s0 - 6.0, 1.75, 0.9))
	await _frames(20)
	var me := _tally(p)
	var them := _tally(e)
	p.linear_velocity = d.forward_at(s0) * 3.0
	for i in 120 * 4:
		p.throttle_input = 1.0
		e.brake_input = 1.0
		await get_tree().physics_frame
	var info := "enemy dmg=%.1f player dmg=%.1f" % [them[0], me[0]]
	_check("slow push does no damage", them[0] < 1.0 and me[0] < 1.0, info)
	await _end_run()
