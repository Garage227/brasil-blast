extends Node
## godot --headless --fixed-fps 120 res://tools/pile_test.tscn
## Spectacle takedowns (Daniel 2026-12-09): pile-ups of two or more cars get the full crash cam
## far more often, even inside the full cam's gap; the wilder the crash, the better the odds. A car
## the player shoved (taken down, or still flying at takedown speed) takes the cars it hits with it.

const _Director := preload("res://mission/combat_director.gd")

var run: RunController
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	print("  %-52s %s  %s" % [name, "PASS" if ok else "FAIL", info])
	if not ok:
		fails += 1

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _wait_cam() -> void:
	var f := 0
	while (run.cams.in_cinematic() or Feel.holding) and f < 120 * 12:
		await get_tree().physics_frame
		f += 1
	await _frames(30)

func _victim(ahead: float, lane: float) -> BBVehicle:
	var d := run.district
	var v: BBVehicle = run._spawn_enemy("sedan", d.offset_of(run.player.global_position) + ahead, lane, "target")
	run.ai[v].process_mode = Node.PROCESS_MODE_DISABLED
	return v

func _td(v: BBVehicle, kind: String, kmh: float) -> void:
	v.set_meta("td_kmh", kmh)
	v.linear_velocity = run.player.linear_velocity
	Feel.combat_event.emit("takedown_" + kind, v, run.player)

func _ready() -> void:
	Game.current_job = "aterro_intercept"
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
	run.autoplay_guns = false
	run.def = MissionDef.joyride("aterro")
	run.state = "live"
	run.cams.set_view(0)
	await _frames(500)
	var dir: CombatDirector = run.director
	var p := run.player
	print("speed %.0f km/h" % p.kmh())

	# 1. A plain lone takedown with the gap open: full cam as before.
	Feel._full_next = 0.0
	var a := _victim(18.0, 5.25)
	await _frames(3)
	var c0 := dir.cinemas
	_td(a, "parede", 50.0)
	_check("lone takedown, gap open: full cam", dir.cinemas == c0 + 1 and run.cams.in_cinematic(), "spec %.1f" % dir.last_spectacle)
	await _wait_cam()

	# 2. A plain lone takedown inside the gap: no cam (unchanged), low score.
	await _frames(400)        # past the pile window, still inside FULL_GAP
	var b := _victim(18.0, -5.25)
	await _frames(3)
	c0 = dir.cinemas
	_td(b, "parede", 45.0)
	_check("plain lone takedown inside the gap: no cut", dir.cinemas == c0 and not run.cams.in_cinematic(), "spec %.1f pile %d" % [dir.last_spectacle, dir.last_pile])
	_check("plain takedown scores low (<1)", dir.last_spectacle < 1.0)
	await _frames(400)

	# 3. Three cars down together inside the gap: always a cam. Forced cams past the gap are a
	# Pancadaria feature since 2026-12-18 (C1: one full cam per 45 s elsewhere), so run it with that gap.
	Feel.full_gap = Feel.FULL_GAP_PANCADARIA
	Feel._full_next = Feel._t + 30.0
	Feel._full_last = Feel._t - 6.0
	var vs := [_victim(20.0, 5.25), _victim(24.0, -5.25), _victim(28.0, 5.25)]
	await _frames(3)
	c0 = dir.cinemas
	_td(vs[0], "trafego", 90.0)
	await _frames(20)
	_td(vs[1], "engavetamento", 80.0)
	await _frames(20)
	_td(vs[2], "engavetamento", 70.0)
	_check("3-car pile inside the gap gets the cam", dir.cinemas > c0 and dir.last_pile == 3, "cams +%d pile %d spec %.1f" % [dir.cinemas - c0, dir.last_pile, dir.last_spectacle])
	_check("pile score is high (>=5)", dir.last_spectacle >= 5.0)
	await _wait_cam()

	# 4. Odds: pile of 2 well above a lone takedown; wild lone crash between; plain lone zero.
	var n := 2000
	var hits2 := 0
	var hits_wild := 0
	var hits_plain := 0
	for i in n:
		dir._force_next = 0.0
		if dir._force_roll(2.5, 2):
			hits2 += 1
		if dir._force_roll(4.5, 1):
			hits_wild += 1
		if dir._force_roll(1.0, 1):
			hits_plain += 1
	_check("pile of 2 (score 2.5): ~80% cam", hits2 > n * 0.72 and hits2 < n * 0.88, "%d%%" % (hits2 * 100 / n))
	_check("wild lone (score 4.5): ~62% cam", hits_wild > n * 0.52 and hits_wild < n * 0.72, "%d%%" % (hits_wild * 100 / n))
	_check("plain lone: never forced", hits_plain == 0)
	dir._force_next = dir._clock + 10.0
	_check("forced cams rationed (2 cars, inside FORCE_GAP)", not dir._force_roll(9.0, 2))
	_check("3+ cars ignore the ration", dir._force_roll(0.0, 3))
	dir._force_next = 0.0

	# 5. Engavetamento: a car the player shoved, still flying, takes the one it hits down.
	var s1 := _victim(30.0, 5.25)
	var s2 := _victim(36.0, 5.25)
	await _frames(3)
	s1.shunt_by = p
	s1.shunt_ms = BBVehicle.clock_ms()
	s1._prev_local_vel = Vector3(0, 0, -20.0)        # 72 km/h
	s2._track_takedown(s1, 2.0)
	_check("flying shoved car takes the next one down", s2._taken_down)
	# And one taken down 4.5 s ago still does (window 5 s, was 4 s), at dv 2.0 (was 2.5).
	var s3 := _victim(40.0, -5.25)
	var s4 := _victim(44.0, -5.25)
	await _frames(3)
	s3.shunt_by = p
	s3.shunt_ms = BBVehicle.clock_ms() - 4500
	s3._taken_down = true
	s4._track_takedown(s3, 2.0)
	_check("wreck 4.5 s on still chains (dv 2.0)", s4._taken_down)
	var s5 := _victim(48.0, 5.25)
	await _frames(3)
	s5._track_takedown(s3, 1.0)
	_check("a soft touch (dv 1.0) does not", not s5._taken_down)
	await _wait_cam()
	print("PILE_TEST ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	get_tree().quit(0 if fails == 0 else 1)
