extends Node
## Headless checks for traffic moods (AI plan phase 2, 2026-12-10): mission/traffic_moods.gd.
##   panic     a gunfight just ahead: drivers brake to a stop at the kerb, honk, some get out and run
##   flee      a blast behind them: they floor it away
##   alert     a shot further off: they slow to about half speed, then go back to cruising
##   furious   rammed by the player, a driver chases and honks, then gives up when left behind
##   yield     the player closing fast from behind: the driver moves over a lane
##   zone      city-block traffic stops for a blast ahead too
## Run: godot --headless --fixed-fps 120 res://tools/traffic_test.tscn [-- --only=panic,yield]

const _STIM := preload("res://mission/stimuli.gd")

var run: RunController
var only := ""
var fails := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	Game.save_path = "user://save_traffictest.json"
	Game.reset_new_game()
	for t in ["panic", "flee", "alert", "furious", "yield", "zone"]:
		if only == "" or t in only.split(","):
			await call("_" + t)
	print("TRAFFIC TEST %s (%d fails)" % ["PASS" if fails == 0 else "FAIL", fails])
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
	run.traffic.target_count = 0
	for c in run.traffic.cars.duplicate():
		run.traffic._remove(c)
	run.driver.process_mode = Node.PROCESS_MODE_DISABLED
	run.autoplay_guns = false
	run.state = "live"
	await _frames(30)


func _end_run() -> void:
	run.queue_free()
	await _frames(2)


func _hold_player() -> void:
	run.player.linear_velocity = Vector3.ZERO
	run.player.freeze = true


## A sedan `ahead` m in front of the player in `lane`, cruising.
func _car(ahead: float, lane: float, kind := "sedan") -> BBVehicle:
	var tr: Traffic = run.traffic
	var s := run.district.offset_of(run.player.global_position) + ahead
	tr._spawn(s, false, kind, lane)
	return tr.cars[tr.cars.size() - 1]


func _lat(c: Node3D) -> float:
	var d := run.district
	return d.lateral_of(c.global_position, d.offset_of(c.global_position))


func _panic() -> void:
	print("PANIC: a gunfight just ahead of a line of cars")
	await _start("aterro_intercept")
	_hold_player()
	var tr: Traffic = run.traffic
	tr.moods.abandon_p = 1.0
	var cars: Array[BBVehicle] = []
	for i in 4:
		cars.append(_car(40.0 + i * 30.0, District.LANES[1 + i % 2]))
	await _secs(2.0)
	var v0 := 0.0
	for c in cars:
		v0 += c.speed
	var at := run.district.point_at(run.district.offset_of(cars[1].global_position) + 15.0, 0.0)
	var h0: int = tr.moods.honks
	_STIM.post("blast", at)
	await _secs(0.3)
	var panics := 0
	for c in cars:
		if tr.moods.mood_of(c) == "panic":
			panics += 1
	_check("the drivers near the blast panicked", panics >= 3, "%d of 4" % panics)
	_check("some honked", tr.moods.honks > h0, "%d honks" % (tr.moods.honks - h0))
	await _secs(5.0)
	# The blast is between the second and third car: the first two have it ahead of them (stop
	# at the kerb), the last two have it behind them (they flee, checked in FLEE).
	var stopped := 0
	var kerb := 0
	for c in cars.slice(0, 2):
		if c.speed < 1.5:
			stopped += 1
		if absf(_lat(c)) > 3.6:
			kerb += 1
	_check("they braked to a stop", stopped == 2, "%d stopped, mean start %.0f km/h" % [stopped, v0 / cars.size() * 3.6])
	_check("pulled to the outer lane", kerb == 2, "%d at the kerb" % kerb)
	_check("drivers got out and ran", tr.moods.abandoned >= 1, "%d abandoned" % tr.moods.abandoned)
	var hidden := 0
	for c in cars:
		var drv := c.get_node_or_null("Driver") as Node3D
		if c.has_meta("abandoned") and drv and not drv.visible:
			hidden += 1
	_check("an abandoned car is empty", hidden == tr.moods.abandoned, "%d empty" % hidden)
	await _secs(6.0)
	var still := 0
	for c in cars:
		if c.has_meta("abandoned") and c.speed < 0.5:
			still += 1
	_check("abandoned cars stay put", still == tr.moods.abandoned, "%d still" % still)
	await _end_run()


func _flee() -> void:
	print("FLEE: a blast behind them")
	await _start("aterro_intercept")
	_hold_player()
	var c := _car(50.0, District.LANES[2])
	await _secs(2.5)
	var v0 := c.speed
	var behind := c.global_position - (-c.global_transform.basis.z) * 25.0
	_STIM.post("blast", behind)
	await _secs(0.2)
	_check("panicked", run.traffic.moods.mood_of(c) == "panic", run.traffic.moods.mood_of(c))
	await _secs(3.0)
	_check("floored it away", c.speed > v0 + 3.0, "%.0f -> %.0f km/h" % [v0 * 3.6, c.speed * 3.6])
	await _end_run()


func _alert() -> void:
	print("ALERT: a shot further off")
	await _start("aterro_intercept")
	_hold_player()
	var c := _car(50.0, District.LANES[2])
	await _secs(2.5)
	var v0 := c.speed
	var off := c.global_position + (-c.global_transform.basis.z) * 36.0 + c.global_transform.basis.x * 8.0
	_STIM.post("gun", off)
	await _secs(0.2)
	_check("alerted, not panicked", run.traffic.moods.mood_of(c) == "alert", run.traffic.moods.mood_of(c))
	await _secs(3.0)
	_check("slowed down", c.speed < v0 * 0.8, "%.0f -> %.0f km/h" % [v0 * 3.6, c.speed * 3.6])
	await _secs(7.0)
	_check("calmed and back to cruising", run.traffic.moods.mood_of(c) == "" and c.speed > v0 * 0.8,
		"%s %.0f km/h" % [run.traffic.moods.mood_of(c), c.speed * 3.6])
	await _end_run()


func _furious() -> void:
	print("FURIOUS: a rammed driver comes after the player")
	await _start("aterro_intercept")
	var tr: Traffic = run.traffic
	tr.moods.fury_p = 1.0
	var c := _car(14.0, _lat(run.player))
	await _frames(20)
	tr.moods.tick(0.1)                    # hook the new car's hits
	run.player.linear_velocity = (c.global_position - run.player.global_position).normalized() * 12.0
	c._crash_pending = true
	c.apply_hit(9.0, c.global_position, run.player, true)
	c._crash_pending = false
	_check("the rammed driver is furious", tr.moods.mood_of(c) == "furious", tr.moods.mood_of(c))
	var d: AIDriver = tr.drivers[c]
	_check("and comes after the player", d.mode == "pursue" and d.target == run.player, "%s" % d.mode)
	var h0: int = tr.moods.honks
	run.player.linear_velocity = Vector3.ZERO
	await _secs(4.0)
	_check("leaning on the horn", tr.moods.honks > h0, "%d honks, wrecked %s, mood %s" % [tr.moods.honks - h0, c.is_wrecked, tr.moods.mood_of(c)])
	# Left far behind: gives up.
	run.player.freeze = false
	var far := run.district.offset_of(run.player.global_position) + 170.0
	run.player.teleport(run.district.frame_at(far, 1.75, 1.0))
	await _secs(0.6)
	if not is_instance_valid(c):
		_check("gives up when left behind (car still exists)", false)
		await _end_run()
		return
	_check("gives up when left behind", tr.moods.mood_of(c) == "" and d.mode == "cruise", "%s %s" % [tr.moods.mood_of(c), d.mode])
	await _end_run()


func _yield() -> void:
	print("YIELD: the player closing fast from behind")
	await _start("aterro_intercept")
	var tr: Traffic = run.traffic
	var moved := 0
	var tries := 0
	var lane: float = District.LANES[1]
	for k in 3:
		var c := _car(30.0 + k * 45.0, lane)
		if hash(c.get_instance_id() * 13) % 100 < int(tr.moods.YIELD_P * 100.0):
			tries += 1
	run.player.teleport(run.district.frame_at(run.district.offset_of(run.player.global_position), lane, 0.8))
	await _frames(10)
	var fwd := run.district.forward_at(run.district.offset_of(run.player.global_position))
	for i in 240:
		run.player.linear_velocity = fwd * 30.0
		await get_tree().physics_frame
	moved = tr.moods.yielded
	for c in tr.cars:
		print("    car lat %.1f s-ahead %.0f kmh %.0f" % [_lat(c), run.district.offset_of(c.global_position) - run.district.offset_of(run.player.global_position), c.speed * 3.6])
	_check("polite drivers moved over", moved >= mini(tries, 1), "%d yielded of %d polite" % [moved, tries])
	await _end_run()


func _zone() -> void:
	print("ZONE: city-block traffic stops for a blast ahead")
	await _start("porto_cais")
	if not (run.traffic is ZoneTraffic):
		_check("porto_cais has zone traffic", false)
		await _end_run()
		return
	_hold_player()
	var tr: ZoneTraffic = run.traffic
	tr.target_count = 6
	await _secs(3.0)
	var hit := 0
	for c: BBVehicle in tr.cars:
		var at := c.global_position + (-c.global_transform.basis.z) * 15.0
		_STIM.post("blast", at, 30.0)
	await _secs(4.0)
	var stopped := 0
	for c: BBVehicle in tr.cars:
		if tr.moods.mood_of(c) in ["panic", "abandon"]:
			hit += 1
			if c.speed < 2.0:
				stopped += 1
	_check("zone drivers panicked", hit >= 1, "%d of %d" % [hit, tr.cars.size()])
	_check("and stopped", stopped >= hit - 1 and hit > 0, "%d stopped" % stopped)
	await _end_run()
