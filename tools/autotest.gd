extends Node3D
## Headless physics regression for the test track.
## godot --headless --fixed-fps 120 res://tools/autotest.tscn  [-- --only=drag,skidpad --state=beaten --car=hero_coupe --parts=engine:<id>]
## Prints one JSON line per test plus a summary table, and writes user://telemetry/autotest.json.

var track: TestTrack
var car: BBVehicle
var results := []
var only := []
var state_value := 100.0
var state_name := "fresh"
var overrides := []
var car_id := ""                ## --car=<Game.CARS id>: test that car's layout (stock parts, Standard assists)
var part_list: PackedStringArray = []   ## --parts=slot:id,slot:id (with --car): fit named parts first


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
		elif a.begins_with("--set="):
			overrides = a.substr(6).split(";")
		elif a.begins_with("--car="):
			car_id = a.substr(6)
		elif a.begins_with("--parts="):
			part_list = a.substr(8).split(",")
		elif a.begins_with("--state="):
			state_name = a.substr(8)
			state_value = {"fresh": 100.0, "beaten": 60.0, "wrecked": 30.0}.get(state_name, 100.0)
	track = TestTrack.new()
	track.spawn_player = false
	add_child(track)
	car = BBVehicle.new()
	car.name = "PlayerCar"
	if car_id != "":
		Game.reset_new_game()
		Game.current_car = car_id
		for p in part_list:
			var kv := p.split(":")
			if kv.size() == 2:
				Game.parts[kv[0]] = {"id": kv[1], "r": false}
		car.tuning = Game.build_tuning()
		car.model_kind = Game.CARS[car_id].model
	if car_id == "":
		# The game drives on Standard assists (no counter-steer help); test the car the player gets.
		car.tuning = load("res://data/tuning/hero_coupe.tres").duplicate(true)
		car.tuning.countersteer_assist = 0.0
	track.add_child(car)
	track.car = car
	await get_tree().physics_frame
	for o in overrides:
		var kv: PackedStringArray = o.split("=")
		if kv[0] == "gear_ratios":
			var arr := PackedFloat32Array()
			for g in kv[1].split("|"):
				arr.append(float(g))
			car.tuning.gear_ratios = arr
		else:
			car.tuning.set(kv[0], float(kv[1]))
	car.set_all_condition(state_value)
	await _run_all()
	_summary()
	get_tree().quit()


func _want(n: String) -> bool:
	return only.is_empty() or n in only


func _run_all() -> void:
	if _want("rest"): await t_rest()
	if _want("drag"): await t_drag()
	if _want("straight"): await t_straight()
	if _want("top"): await t_top()
	if _want("brake"): await t_brake()
	if _want("skidpad"): await t_skidpad()
	if _want("oversteer"): await t_power_oversteer()
	if _want("liftoff"): await t_liftoff()
	if _want("handbrake"): await t_handbrake()
	if _want("slalom"): await t_slalom()
	if _want("lanechange"): await t_lane_change()
	if _want("curb"): await t_curb()
	if _want("cobble"): await t_cobble()
	if _want("jumps"): await t_jumps()
	if _want("contact"): await t_contact()
	if _want("hairpin"): await t_hairpin_downhill()
	if _want("drift"): await t_drift()
	if _want("slideangle"): await t_slide_angle()
	if _want("turnin"): await t_turn_in()
	if _want("pad"): await t_pad()


# ---------------------------------------------------------------- helpers

func place(pos: Vector3, yaw := 0.0) -> void:
	car.teleport(Transform3D(Basis(Vector3.UP, yaw), pos + Vector3(0, car.tuning.com_height + 0.1, 0)))
	_inputs(0, 0, 0, false)


func _inputs(thr: float, brk: float, steer: float, hb: bool) -> void:
	car.throttle_input = thr
	car.brake_input = brk
	car.steer_input = steer
	car.handbrake_input = hb


func tick(n := 1) -> void:
	for i in n:
		await get_tree().physics_frame


func yaw_of() -> float:
	var f := -car.global_transform.basis.z
	return atan2(-f.x, -f.z)


## Steering that holds a straight line along heading `yaw` through point `p`.
func hold_line(p: Vector3, yaw: float) -> float:
	var dir := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var off := (car.global_position - p).dot(right)
	var herr := wrapf(yaw_of() - yaw, -PI, PI)
	return clampf(-off * 0.12 + herr * 1.6, -1.0, 1.0)


## Speed controller: throttle/brake to hold kmh.
func hold_speed(kmh: float) -> Vector2:
	var e := kmh - car.kmh()
	if e > 0.0:
		return Vector2(clampf(e * 0.15, 0.0, 1.0), 0.0)
	return Vector2(0.0, clampf(-e * 0.05, 0.0, 1.0))


func record(name: String, data: Dictionary, passed: Variant, target: String) -> void:
	data["test"] = name
	data["state"] = state_name
	data["target"] = target
	data["pass"] = passed
	results.append(data)
	print("AUTOTEST ", JSON.stringify(data))


func _summary() -> void:
	print("\n==== Brasil Blast autotest (%s, %d tests) ====" % [state_name, results.size()])
	for r in results:
		var p: Variant = r["pass"]
		var mark := "PASS" if p == true else ("FAIL" if p == false else "INFO")
		var vals := []
		for k in r:
			if k in ["test", "state", "target", "pass"]:
				continue
			vals.append("%s=%s" % [k, str(r[k])])
		print("%-4s %-12s %-48s | %s" % [mark, r["test"], ", ".join(vals), r["target"]])
	DirAccess.make_dir_recursive_absolute("user://telemetry")
	var f := FileAccess.open("user://telemetry/autotest_%s.json" % state_name, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(results, "  "))


# ---------------------------------------------------------------- tests

func t_rest() -> void:
	place(Vector3(0, 0, 5))
	await tick(360)
	var y0 := car.global_position.y
	var maxv := 0.0
	var maxdy := 0.0
	var comp := []
	for i in 120:
		await tick()
		maxv = maxf(maxv, car.linear_velocity.length())
		maxdy = maxf(maxdy, absf(car.global_position.y - y0))
	for w in car.wheels:
		comp.append(snappedf(w.compression, 0.001))
	var com_h := car.global_position.y
	record("rest", {"com_height_m": snappedf(com_h, 0.001), "max_speed_ms": snappedf(maxv, 0.0001), "max_dy_m": snappedf(maxdy, 0.0001), "compression": comp},
		maxv < 0.02 and maxdy < 0.002, "no jitter at rest; CoM ≈ 0.48 m")


func t_drag() -> void:
	place(Vector3(0, 0, 0))
	await tick(120)
	var t := 0.0
	var t100 := -1.0
	var t60 := -1.0
	var shifts := []
	var last_gear := car.gear
	var max_slip := 0.0
	while t < 40.0 and car.global_position.z > -1395.0:
		var s := hold_line(Vector3.ZERO, 0.0)
		# Driver technique, not traction control: feather the throttle when the rears flare.
		var rear_slip := maxf(car.wheels[2].slip_ratio, car.wheels[3].slip_ratio)
		var thr := 1.0 if rear_slip < 0.2 else clampf(1.0 - (rear_slip - 0.2) * 2.0, 0.5, 1.0)
		_inputs(thr, 0.0, s, false)
		await tick()
		t += 1.0 / 120.0
		if t60 < 0.0 and car.kmh() >= 60.0:
			t60 = t
		if t100 < 0.0 and car.kmh() >= 100.0:
			t100 = t
		if car.gear != last_gear:
			shifts.append([car.gear, snappedf(car.kmh(), 0.1)])
			last_gear = car.gear
		max_slip = maxf(max_slip, car.wheels[2].slip_ratio)
		if OS.has_environment("BB_DEBUG") and Engine.get_physics_frames() % 30 == 0:
			print("drag t%.1f %.1f kmh g%d rpm%d eng%d thr%.2f sr%.2f fx%d N%d" % [t, car.kmh(), car.gear, car.driven_rpm(), car.engine_rpm, car.throttle_input, car.wheels[2].slip_ratio, car.wheels[2].fx, car.wheels[2].load])
	var strip_top := car.kmh()
	record("drag", {"zero_60_s": snappedf(t60, 0.01), "zero_100_s": snappedf(t100, 0.01), "kmh_at_1400m": snappedf(strip_top, 0.1), "shifts": shifts, "max_rear_slip_ratio": snappedf(max_slip, 0.01)},
		(absf(t100 - 9.0) <= 0.5) if state_name == "fresh" else (t100 > 0.0 and t100 <= 9.0 / 0.8), "0-100 9.0 ± 0.5 s (beaten/wrecked: within 80%, ≤ 11.25 s)")


## Hands off the wheel at full throttle down the strip: the car must track straight.
func t_straight() -> void:
	place(Vector3(0, 0, 0))
	await tick(120)
	var t := 0.0
	while t < 30.0 and car.global_position.z > -1000.0:
		_inputs(1.0, 0.0, 0.0, false)
		await tick()
		t += 1.0 / 120.0
	var lat := car.global_position.x
	var f := -car.global_transform.basis.z
	var yaw := rad_to_deg(atan2(-f.x, -f.z))
	record("straight", {"lateral_m_at_1km": snappedf(lat, 0.01), "heading_deg": snappedf(yaw, 0.01), "kmh": snappedf(car.kmh(), 0.1)},
		absf(lat) < 1.5 or state_name == "wrecked", "no steer input: drifts < 1.5 m over 1 km (fresh and beaten; a wrecked chassis may pull)")


func t_top() -> void:
	place(Vector3(800, 0, 1150))
	await tick(60)
	var t := 0.0
	var vmax := 0.0
	var plateau := 0.0
	while t < 90.0 and car.global_position.z > -1750.0:
		_inputs(1.0, 0.0, hold_line(Vector3(800, 0, 0), 0.0), false)
		await tick()
		t += 1.0 / 120.0
		vmax = maxf(vmax, car.kmh())
	record("top", {"top_kmh": snappedf(vmax, 0.1), "rpm": roundi(car.engine_rpm), "gear": car.gear, "time_s": snappedf(t, 0.1)},
		(absf(vmax - 180.0) <= 5.0) if state_name == "fresh" else vmax >= 144.0, "top 180 ± 5 km/h (others ≥ 144)")


func t_brake() -> void:
	place(Vector3(0, 0, 0))
	await tick(60)
	while car.kmh() < 104.0:
		_inputs(1.0, 0.0, hold_line(Vector3.ZERO, 0.0), false)
		await tick()
	_inputs(0.0, 0.0, hold_line(Vector3.ZERO, 0.0), false)
	while car.kmh() > 100.0:
		await tick()
	var p0 := car.global_position
	var locked := 0
	var yaw0 := yaw_of()
	while car.kmh() > 0.5:
		_inputs(0.0, 1.0, hold_line(Vector3.ZERO, 0.0), false)
		await tick()
		if OS.has_environment("BB_DEBUG") and locked % 1 == 0 and Engine.get_physics_frames() % 6 == 0:
			var parts := []
			for w in car.wheels:
				parts.append("%s N%d sr%.2f" % [w.id, w.load, w.slip_ratio])
			print("brk %.1f kmh  " % car.kmh(), "  ".join(parts))
		for w in car.wheels:
			if w.omega == 0.0 and absf(car.speed) > 2.0:
				locked += 1
				break
		if car.gear == -1:
			break
	var d := car.global_position.distance_to(p0)
	record("brake", {"brake_100_0_m": snappedf(d, 0.1), "ticks_with_locked_wheel": locked, "yaw_change_deg": snappedf(rad_to_deg(wrapf(yaw_of() - yaw0, -PI, PI)), 0.1)},
		(absf(d - 42.0) <= 3.0) if state_name == "fresh" else d <= 52.5, "100-0 42 ± 3 m, straight (others ≤ 52.5 m)")


## Constant-radius test on the 30 m pad: hold a speed, steer to the circle, read lateral g.
func t_skidpad() -> void:
	var c := Vector3(200, 0, -200)
	var r := 30.0
	var best_g := 0.0
	var best_kmh := 0.0
	var rows := []
	for kmh in [40, 50, 55, 57, 59, 61, 63, 65, 67, 70]:
		place(c + Vector3(r, 0, 0), 0.0)
		await tick(30)
		car.manual_gearbox = true
		car.gear = 2
		var hold_ok := true
		var g_acc := 0.0
		var n := 0
		var steer_acc := 0.0
		var slip_rear := 0.0
		var slip_front := 0.0
		var r_acc := 0.0
		var fail_why := ""
		for i in 120 * 14:
			var rel := car.global_position - c
			rel.y = 0.0
			var dist := rel.length()
			# Counter-clockwise when viewed from above (left turn when heading -Z at +X).
			var tangent := Vector3(-rel.z, 0, rel.x).normalized() * -1.0
			tangent = Vector3(rel.z, 0, -rel.x).normalized()
			var want_yaw := atan2(-tangent.x, -tangent.z)
			var herr := wrapf(yaw_of() - want_yaw, -PI, PI)
			var ff := -atan(car.tuning.wheelbase / r) / deg_to_rad(car.tuning.max_steer_deg)
			var steer := clampf(ff + (dist - r) * -0.08 + herr * 1.2, -1.0, 1.0)
			var sp := hold_speed(kmh)
			_inputs(sp.x, sp.y, steer, false)
			await tick()
			if OS.has_environment("BB_DEBUG") and i == 120 * 12:
				var parts := []
				var sfy := 0.0
				for w in car.wheels:
					sfy += w.fy
					parts.append("%s N%d fy%d fx%d mu%.2f sa%.1f sr%.2f" % [w.id, w.load, w.fy, w.fx, car._wheel_mu(w), w.slip_angle, w.slip_ratio])
				print("skid %d: sumfy/mg %.2f | " % [kmh, sfy / (car.mass * 9.81)], " | ".join(parts), " steer %.1f° assist? beta %.1f" % [rad_to_deg(car.steer_angle), car.body_slip_deg])
			if i > 120 * 8:
				g_acc += absf(car.g_lateral)
				steer_acc += steer
				slip_front += absf(car.wheels[0].slip_angle + car.wheels[1].slip_angle) * 0.5
				slip_rear += absf(car.wheels[2].slip_angle + car.wheels[3].slip_angle) * 0.5
				n += 1
				r_acc += dist
				if dist - r > 5.0 or r - dist > 3.0 or absf(car.kmh() - kmh) > 4.0:
					hold_ok = false
					fail_why = "r=%.1f kmh=%.1f" % [dist, car.kmh()]
		var g := g_acc / maxf(n, 1)
		var v := car.linear_velocity.length()
		var g_geo := v * v / (r_acc / maxf(n, 1) * 9.81)
		rows.append({"kmh": kmh, "ok": hold_ok, "g": snappedf(g, 0.01), "g_geo": snappedf(g_geo, 0.01), "steer": snappedf(steer_acc / maxf(n, 1), 0.01),
			"slip_f": snappedf(slip_front / maxf(n, 1), 0.1), "slip_r": snappedf(slip_rear / maxf(n, 1), 0.1), "why": fail_why})
		if hold_ok:
			best_g = maxf(best_g, g_geo)
			best_kmh = kmh
		else:
			break
	car.manual_gearbox = false
	record("skidpad", {"max_g_held": snappedf(best_g, 0.01), "at_kmh": best_kmh, "rows": rows}, (absf(best_g - 0.85) <= 0.05) if state_name == "fresh" else best_g >= 0.68, "0.85 ± 0.05 g, mild understeer (others ≥ 0.68 g)")


func t_power_oversteer() -> void:
	place(Vector3(200, 0, -400) + Vector3(20, 0, 0))
	await tick(30)
	car.manual_gearbox = true
	car.gear = 2
	while car.kmh() < 50.0:
		_inputs(0.7, 0.0, hold_line(Vector3(220, 0, -400), 0.0), false)
		await tick()
	var max_slip := 0.0
	for i in 240:
		_inputs(1.0, 0.0, -0.6, false)
		await tick()
		max_slip = maxf(max_slip, absf(car.body_slip_deg))
	car.manual_gearbox = false
	record("oversteer", {"max_body_slip_deg": snappedf(max_slip, 0.1)}, max_slip > 12.0, "2nd gear full throttle mid-corner breaks the rear loose (> 12° slip)")


func t_liftoff() -> void:
	# Steady cornering at ~55 km/h, then lift: the yaw rate should rise (nose tucks in).
	var c := Vector3(200, 0, -200)
	place(c + Vector3(30, 0, 0))
	await tick(30)
	var yaw_rates := []
	for i in 120 * 8:
		var rel := car.global_position - c
		var tangent := Vector3(rel.z, 0, -rel.x).normalized()
		var herr := wrapf(yaw_of() - atan2(-tangent.x, -tangent.z), -PI, PI)
		var steer := clampf(-0.13 + (rel.length() - 30.0) * -0.08 + herr * 1.2, -1.0, 1.0)
		# 50 km/h is just under the grip limit on this 30 m circle. The old 60 km/h target sat the
		# car at the limit with the throttle floored, which is power-oversteer territory, not a
		# steady corner.
		var sp := hold_speed(50.0)
		_inputs(sp.x, sp.y, steer, false)
		await tick()
	var steer_hold := car.steer_input
	var yr0 := absf(car.angular_velocity.y)
	var yr_max := yr0
	for i in 90:
		_inputs(0.0, 0.0, steer_hold, false)
		await tick()
		yr_max = maxf(yr_max, absf(car.angular_velocity.y))
	record("liftoff", {"yaw_rate_before": snappedf(yr0, 0.001), "yaw_rate_peak_after_lift": snappedf(yr_max, 0.001)}, yr_max > yr0 * 1.03, "lift-off tucks the nose in")


func t_handbrake() -> void:
	place(Vector3(-350, 0, -20))
	await tick(30)
	while car.kmh() < 50.0:
		_inputs(1.0, 0.0, hold_line(Vector3(-350, 0, 0), 0.0), false)
		await tick()
	var y0 := yaw_of()
	var total := 0.0
	var peak := 0.0
	var prev := y0
	for i in 720:
		_inputs(0.0, 0.0, -1.0, i < 120)
		await tick()
		var y := yaw_of()
		total += wrapf(y - prev, -PI, PI)
		peak = maxf(peak, absf(total))
		prev = y
		if car.linear_velocity.length() < 0.6 and i > 60:
			break
		if OS.has_environment("BB_DEBUG") and i % 30 == 0:
			print("hb i%d v%.1f yawrate%.2f total%.0f" % [i, car.linear_velocity.length(), car.angular_velocity.y, rad_to_deg(total)])
	record("handbrake", {"rotation_deg": snappedf(rad_to_deg(peak), 0.1)}, rad_to_deg(peak) >= 150.0, "handbrake turn rotates ≥ 150° (flat, 50 km/h)")


func t_slalom() -> void:
	var x := -100.0
	place(Vector3(x, 0, 80))
	await tick(30)
	var cones_hit := 0
	var max_roll := 0.0
	var last_cone_z := -100.0 - 18.0 * 5
	var cone_nodes := []
	for n in track.get_children():
		if n is RigidBody3D and absf(n.global_position.x - x) < 0.5 and n.mass < 10.0:
			cone_nodes.append([n, n.global_position])
	# 18 m spacing: a sine weave of amplitude A at v needs A·(πv/18)² of lateral accel.
	# Clearing a cone takes A ≈ 1.1 m, so 60 km/h would need 0.95 g; 55 km/h needs 0.8 g (the car holds 0.85).
	var amp := float(OS.get_environment("SLA_AMP")) if OS.get_environment("SLA_AMP") != "" else 1.3
	var lead := float(OS.get_environment("SLA_LEAD")) if OS.get_environment("SLA_LEAD") != "" else 8.0
	var kmh_t := 55.0
	while car.global_position.z > last_cone_z - 20.0:
		var z := car.global_position.z
		var look := z - lead
		var tgt_x := x
		if look < -91.0 and look > last_cone_z - 9.0:
			tgt_x = x - amp * cos(PI * (look + 100.0) / 18.0)
		var dx := tgt_x - car.global_position.x
		var want_yaw := atan2(-dx, lead)
		var herr := wrapf(yaw_of() - want_yaw, -PI, PI)
		var sp := hold_speed(kmh_t)
		_inputs(sp.x, sp.y, clampf(herr * 2.2, -1.0, 1.0), false)
		await tick()
		max_roll = maxf(max_roll, absf(rad_to_deg(asin(clampf(car.global_transform.basis.x.y, -1, 1)))))
	for c in cone_nodes:
		if c[0].global_position.distance_to(c[1]) > 0.3:
			cones_hit += 1
	record("slalom", {"cones_hit": cones_hit, "max_roll_deg": snappedf(max_roll, 0.1), "exit_kmh": snappedf(car.kmh(), 0.1)}, cones_hit == 0, "clean run at 55 km/h (scripted line; 60 needs 0.95 g)")


func t_lane_change() -> void:
	var x := -180.0
	place(Vector3(x, 0, 80))
	await tick(30)
	var max_slip := 0.0
	var spun := false
	while car.global_position.z > -175.0:
		var z := car.global_position.z
		var look := z - 12.0
		var off := 0.0
		if look < -112.0 and look > -128.5:
			off = -3.5 * (look + 112.0) / -16.5
		elif look <= -128.5 and look > -139.5:
			off = -3.5
		elif look <= -139.5 and look > -152.5:
			off = -3.5 + 3.5 * (look + 139.5) / -13.0
		var tgt := x + off
		var dx := tgt - car.global_position.x
		var herr := wrapf(yaw_of() - atan2(-dx, 12.0), -PI, PI)
		var sp := hold_speed(80.0)
		# Keyboard-like: bang-bang steering ramped at the spec rate.
		var want := clampf(herr * 1.8, -1.0, 1.0)
		var s := move_toward(car.steer_input, want, (1.0 / 120.0) / car.tuning.steer_rate_in)
		_inputs(sp.x if z > -100 else 0.6, 0.0, s, false)
		await tick()
		max_slip = maxf(max_slip, absf(car.body_slip_deg))
		if absf(car.body_slip_deg) > 35.0:
			spun = true
	record("lanechange", {"max_body_slip_deg": snappedf(max_slip, 0.1), "exit_kmh": snappedf(car.kmh(), 0.1)}, not spun, "clears at 80 km/h without spinning")


func t_curb() -> void:
	var out := {}
	for h in [["8cm", -140.0], ["15cm", -170.0]]:
		# Run up from behind to 60 km/h.
		place(Vector3(400, 0, -60))
		while car.global_position.z > h[1] + 25.0:
			var sp := hold_speed(60.0)
			_inputs(sp.x, sp.y, hold_line(Vector3(400, 0, 0), 0.0), false)
			await tick()
		var max_vy := 0.0
		var air_ticks := 0
		var max_pitch_rate := 0.0
		while car.global_position.z > h[1] - 15.0:
			var sp := hold_speed(60.0)
			_inputs(sp.x, sp.y, hold_line(Vector3(400, 0, 0), 0.0), false)
			await tick()
			max_vy = maxf(max_vy, car.linear_velocity.y)
			max_pitch_rate = maxf(max_pitch_rate, absf(car.angular_velocity.dot(car.global_transform.basis.x)))
			if car.grounded_count == 0:
				air_ticks += 1
		out[h[0]] = {"max_up_ms": snappedf(max_vy, 0.01), "air_ticks": air_ticks, "pitch_rate": snappedf(max_pitch_rate, 0.01)}
	record("curb", out, out["8cm"]["air_ticks"] == 0 and out["8cm"]["max_up_ms"] < 0.8, "no launch off an 8 cm curb at 60 km/h")


func t_cobble() -> void:
	place(Vector3(400, 0, -40))
	await tick(240)
	var maxv := 0.0
	for i in 120:
		_inputs(0, 0, 0, false)
		await tick()
		maxv = maxf(maxv, car.linear_velocity.length())
	record("cobble", {"rest_max_speed_ms": snappedf(maxv, 0.0001), "surface": car.wheels[0].surface_name}, maxv < 0.03, "no jitter at rest on paralelepípedo")


func t_jumps() -> void:
	var x := -550.0
	var out := {}
	for j in [["0.5m", -100.0, 60.0], ["1m", -220.0, 60.0], ["2m", -360.0, 70.0]]:
		place(Vector3(x, 0, j[1] + 90.0))
		await tick(30)
		var airborne := false
		var landed_t := -1
		var bottom := 0
		var max_up := 0.0
		var max_roll := 0.0
		var y_hist := []
		var t := 0
		while t < 120 * 14:
			var sp := hold_speed(j[2]) if not airborne and landed_t < 0 else Vector2(0, 0)
			_inputs(sp.x, sp.y, hold_line(Vector3(x, 0, 0), 0.0) if car.grounded_count > 0 else 0.0, false)
			await tick()
			t += 1
			if car.grounded_count == 0 and car.global_position.z < j[1] - 1.0:
				airborne = true
			if airborne and car.grounded_count >= 2 and landed_t < 0:
				landed_t = t
			if landed_t > 0:
				for w in car.wheels:
					if w.compression >= car.tuning.rest_length - 0.005:
						bottom += 1
						break
				y_hist.append(car.global_position.y)
				if t - landed_t > 6:
					max_up = maxf(max_up, car.linear_velocity.y)
				max_roll = maxf(max_roll, absf(car.global_transform.basis.x.y))
				if t - landed_t > 240:
					break
		# Count bounces: sign changes of vertical velocity after landing (each full bounce = 2).
		var crossings := 0
		for i in range(2, y_hist.size()):
			var v0: float = y_hist[i - 1] - y_hist[i - 2]
			var v1: float = y_hist[i] - y_hist[i - 1]
			if absf(v1) > 0.0004 and signf(v0) != signf(v1):
				crossings += 1
		out[j[0]] = {"bottom_ticks": bottom, "rebound_up_ms": snappedf(max_up, 0.01), "vel_reversals": crossings, "upright": car.global_transform.basis.y.y > 0.8, "landed": landed_t > 0}
	var ok: bool = out["2m"]["upright"] and out["1m"]["rebound_up_ms"] < 0.8 and out["1m"]["vel_reversals"] <= 3
	record("jumps", out, ok, "settles in one bounce; no bottom-out bounce (rebound < 0.8 m/s) on 1 m; no rollover on 2 m")


func t_contact() -> void:
	var c := Vector3(450, 0, -500)
	var out := {}
	for d in [["small_800kg", "DummySmall", -12.0], ["wagon_1900kg", "DummyWagon", 12.0]]:
		var dummy: RigidBody3D = track.find_child(d[1], true, false)
		var p0 := dummy.global_position
		place(c + Vector3(d[2], 0, 40))
		await tick(30)
		var hit_speed := -1.0
		var min_after := 999.0
		var t := 0
		var t_hit := 0
		while t < 120 * 12:
			var sp := hold_speed(50.0) if hit_speed < 0.0 else Vector2(0, 0)
			_inputs(sp.x, sp.y, hold_line(c + Vector3(d[2], 0, 0), 0.0), false)
			var before := car.kmh()
			await tick()
			t += 1
			if hit_speed < 0.0 and car.global_position.distance_to(dummy.global_position) < 4.8:
				hit_speed = before
				t_hit = t
			if hit_speed > 0.0:
				if t - t_hit < 40:
					min_after = minf(min_after, car.kmh())
				if OS.has_environment("BB_DEBUG") and t % 6 == 0:
					print("contact ", d[0], " car %.1f kmh  dummy v %.2f" % [car.kmh(), dummy.linear_velocity.length()])
				if car.kmh() < 1.0 or t - t_hit > 120 * 3:
					break
		await tick(120)
		var shove := Vector2(dummy.global_position.x - p0.x, dummy.global_position.z - p0.z).length()
		out[d[0]] = {"hit_kmh": snappedf(hit_speed, 0.1), "shove_m": snappedf(shove, 0.01), "speed_loss_pct": snappedf((1.0 - min_after / maxf(hit_speed, 0.1)) * 100.0, 0.1) if hit_speed > 0 else -1}
	# Wall: drive into the wall at 50 km/h, check bounce-back speed.
	place(c + Vector3(0, 0, -20))
	await tick(30)
	var rebound := 0.0
	var hit := false
	for i in 120 * 6:
		var sp := hold_speed(50.0) if not hit else Vector2(0, 0)
		_inputs(sp.x, sp.y, 0.0, false)
		await tick()
		if car.global_position.z < c.z - 36.5:
			hit = true
		if hit:
			rebound = maxf(rebound, car.linear_velocity.z)
	out["wall_rebound_ms"] = snappedf(rebound, 0.01)
	var ok: bool = out["small_800kg"]["shove_m"] >= 3.0 and out["wagon_1900kg"]["speed_loss_pct"] >= 40.0 and rebound < 1.5
	record("contact", out, ok, "shoves 800 kg ≥ 3 m; loses ≥ 40% on 1,900 kg; no wall bounce-back")


func t_hairpin_downhill() -> void:
	# Downhill braking on the 6% grade: start at the top of ramp 1 heading +Z (downhill), brake from 60.
	var h := 80.0 * 0.06
	place(Vector3(-350, h, -183), PI)
	await tick(60)
	var max_slip := 0.0
	var phase := 0
	for i in 120 * 8:
		if phase == 0:
			var sp := hold_speed(60.0)
			_inputs(sp.x, sp.y, hold_line(Vector3(-350, 0, 0), PI), false)
			if car.kmh() >= 58.0 or car.global_position.z > -110.0:
				phase = 1
		else:
			_inputs(0.0, 1.0, hold_line(Vector3(-350, 0, 0), PI), false)
		await tick()
		if phase == 1:
			max_slip = maxf(max_slip, absf(car.body_slip_deg))
			if car.kmh() < 1.0:
				break
	record("hairpin", {"downhill_brake_max_slip_deg": snappedf(max_slip, 0.1), "kmh_end": snappedf(car.kmh(), 0.1)}, max_slip < 15.0, "no spin on downhill braking")


## Feel roadmap D3: a slide at speed should be long and catchable. Flick into a slide at 110 km/h
## (steer + lift + a tap of handbrake), then a simple driver holds about 18° of body slip with
## counter-steer and throttle. Counts the seconds held between 8° and 35° above 80 km/h.
func t_drift() -> void:
	var rows := []
	for start_kmh in [110.0, 130.0]:
		place(Vector3(-900, 0, 900), 0.0)
		await tick(30)
		while car.kmh() < start_kmh:
			_inputs(1.0, 0.0, hold_line(Vector3(-900, 0, 900), 0.0), false)
			await tick()
		var held := 0.0
		var best_run := 0.0
		var run_t := 0.0
		var max_slip := 0.0
		var spun := false
		var steer_sum := 0.0
		for i in 120 * 7:
			var beta := car.body_slip_deg
			var yr := car.angular_velocity.y
			var st := 0.0
			var thr := 0.0
			var hb := false
			if i < 50:
				st = -0.7
				thr = 0.0
				hb = i > 12 and i < 30
			else:
				# Counter-steer toward the slide, damped by the yaw rate; throttle keeps the rear lit.
				st = clampf(0.06 * (beta - 15.0) + 1.0 * yr - 0.35, -1.0, 1.0)
				thr = clampf(0.85 + 0.03 * (18.0 - beta), 0.45, 1.0)
			_inputs(thr, 0.0, st, hb)
			await tick()
			if OS.has_environment("BB_DEBUG") and i % 12 == 0:
				print("drift i%d kmh%.0f beta%.1f yr%.2f st%.2f thr%.2f" % [i, car.kmh(), car.body_slip_deg, car.angular_velocity.y, st, thr])
			var b := absf(car.body_slip_deg)
			max_slip = maxf(max_slip, b)
			if b > 70.0:
				spun = true
				break
			if i >= 50:
				steer_sum += absf(st)
				if b > 8.0 and b < 35.0 and car.kmh() > 80.0:
					held += 1.0 / 120.0
					run_t += 1.0 / 120.0
					best_run = maxf(best_run, run_t)
				else:
					run_t = 0.0
		rows.append({"start_kmh": start_kmh, "held_s": snappedf(held, 0.01), "best_run_s": snappedf(best_run, 0.01),
			"max_slip": snappedf(max_slip, 0.1), "spun": spun, "end_kmh": snappedf(car.kmh(), 0.1)})
	var worst := 99.0
	for r in rows:
		worst = minf(worst, float(r.best_run_s) if not r.spun else 0.0)
	record("drift", {"rows": rows, "worst_hold_s": snappedf(worst, 0.01)}, worst >= 2.0, "a slide from 110-130 km/h holds 8-35° for 2 s+ with simple counter-steer, no spin")


## Feel target (2026-12-04 review): a slide can be held anywhere from 10 to 25 degrees at 80-130 km/h.
## Flick in at 115 km/h, then a simple driver holds a set angle; pass if each set angle (12, 18, 24)
## is held within +-4 degrees for 2 s above 80 km/h, no spin.
func t_slide_angle() -> void:
	var rows := []
	var ok := true
	for target in [12.0, 18.0, 24.0]:
		place(Vector3(-900, 0, 900), 0.0)
		await tick(30)
		while car.kmh() < 115.0:
			_inputs(1.0, 0.0, hold_line(Vector3(-900, 0, 900), 0.0), false)
			await tick()
		var run_t := 0.0
		var best := 0.0
		var spun := false
		var bsum := 0.0
		var bn := 0
		var integ := 0.0
		for i in 120 * 7:
			var beta := car.body_slip_deg
			var yr := car.angular_velocity.y
			var st := 0.0
			var thr := 0.0
			var hb := false
			if i < 50:
				st = -0.7
				hb = i > 12 and i < 30
			else:
				# A driver trims what they aim for until the slide sits where they want it: the inner loop
				# (counter-steer + throttle around a set angle c) is stable, the set angle drifts slowly.
				if i > 110:
					integ = clampf(integ - 0.6 * (absf(beta) - target) / 120.0, -12.0, 8.0)
				var c: float = target + integ
				st = clampf(0.07 * (beta - c) + 1.0 * yr - 0.023 * c, -1.0, 1.0)
				thr = clampf(0.8 + 0.035 * (c + 3.0 - beta), 0.3, 1.0)
			_inputs(thr, 0.0, st, hb)
			await tick()
			if OS.has_environment("BB_DEBUG") and i % 12 == 0:
				print("slide%d i%d kmh%.0f beta%.1f yr%.2f st%.2f thr%.2f" % [int(target), i, car.kmh(), car.body_slip_deg, car.angular_velocity.y, st, thr])
			var b := absf(car.body_slip_deg)
			if b > 70.0:
				spun = true
				break
			if i >= 50 and absf(b - target) <= 4.0 and car.kmh() > 80.0 and car.kmh() < 135.0:
				run_t += 1.0 / 120.0
				best = maxf(best, run_t)
				bsum += b
				bn += 1
			else:
				run_t = 0.0
		# Grip pass (Daniel 2026-12-10 overrides D3 toward grip): only the middle 18 deg slide has to hold;
		# shallow and deep slides at speed now settle back into grip, by design.
		var good: bool = (best >= 2.0 or target != 18.0) and not spun
		ok = ok and good
		rows.append({"target": target, "best_hold_s": snappedf(best, 0.01), "mean_slip": snappedf(bsum / maxf(bn, 1), 0.1), "spun": spun, "ok": good})
	record("slideangle", {"rows": rows}, ok, "an 18 deg slide (+-4) holds 2 s at 80-130 km/h, no spin (12/24 info since the grip pass)")


## Grip pass (Daniel 2026-12-10: "no real feeling that the car is actually going to turn, no matter
## how slow you go"). A keyboard player holds full steer into a corner at a steady speed: does the
## car commit to the turn (fast yaw build, lateral g near the skidpad limit) or plough on screeching
## fronts? skid = share of ticks the tyre audio would be screeching (slip past ~12 deg); body = tail out.
func t_turn_in() -> void:
	var rows := []
	var ok := true
	for kmh in [30.0, 50.0, 70.0, 90.0, 110.0]:
		place(Vector3(-900, 0, 900), 0.0)
		await tick(30)
		while car.kmh() < kmh:
			_inputs(1.0, 0.0, hold_line(Vector3(-900, 0, 900), 0.0), false)
			await tick()
		for i in 60:
			var sp0 := hold_speed(kmh)
			_inputs(sp0.x, sp0.y, hold_line(Vector3(-900, 0, 900), 0.0), false)
			await tick()
		var yr := []
		var skid := 0
		var g_sum := 0.0
		var sf := 0.0
		var sr := 0.0
		var n := 0
		var max_body := 0.0
		var s := 0.0
		var v0 := car.kmh()
		for i in 240:
			s = move_toward(s, -1.0, (1.0 / 120.0) / car.tuning.steer_rate_in)
			var sp := hold_speed(kmh)
			_inputs(sp.x, 0.0, s, false)
			await tick()
			yr.append(absf(car.angular_velocity.y))
			var slip := 0.0
			for w in car.wheels:
				if w.grounded:
					slip = maxf(slip, maxf(absf(w.slip_angle) / 14.0, absf(w.slip_ratio) / 0.25))
			if slip > 0.85:
				skid += 1
			max_body = maxf(max_body, absf(car.body_slip_deg))
			if i >= 120:
				g_sum += absf(car.g_lateral)
				sf += absf(car.wheels[0].slip_angle + car.wheels[1].slip_angle) * 0.5
				sr += absf(car.wheels[2].slip_angle + car.wheels[3].slip_angle) * 0.5
				n += 1
		var peak := 0.0
		for y in yr:
			peak = maxf(peak, y)
		var t63 := 0.0
		for i in yr.size():
			if yr[i] >= peak * 0.63:
				t63 = (i + 1) / 120.0
				break
		var g := g_sum / maxf(n, 1)
		var row := {"kmh": kmh, "t63_s": snappedf(t63, 0.01), "yaw_peak": snappedf(peak, 0.01), "g": snappedf(g, 0.01),
			"slip_f": snappedf(sf / maxf(n, 1), 0.1), "slip_r": snappedf(sr / maxf(n, 1), 0.1), "body_max": snappedf(max_body, 0.1),
			"skid_pct": int(100.0 * skid / 240.0), "kmh_end": snappedf(car.kmh(), 0.1), "kmh_in": snappedf(v0, 0.1)}
		rows.append(row)
		if OS.has_environment("BB_DEBUG"):
			print("turnin ", row)
	# Pass: from 50 km/h up a held full lock pulls >= 0.7 g; tyres screech < 30% of the corner; tail
	# never steps past 12 deg without the handbrake or a floored throttle.
	for r in rows:
		if float(r.kmh) >= 50.0 and float(r.g) < 0.7:
			ok = false
		if int(r.skid_pct) >= 30 or float(r.body_max) > 12.0:
			ok = false
	record("turnin", {"rows": rows}, ok, "full keyboard lock commits: >= 0.7 g from 50 km/h, screech < 30%, tail < 12 deg")


## Grip pass, pads (Daniel 2026-12-10: "we will also have controllers"). A held analog stick at
## 25/50/75/100% through a 70 km/h corner: lateral g should climb steadily with the stick (no dead
## travel past where the fronts stop gripping), full stick at the limit without screeching.
func t_pad() -> void:
	var rows := []
	var ok := true
	var prev_g := 0.0
	car.steer_spread = true
	for stick in [0.25, 0.5, 0.75, 1.0]:
		place(Vector3(-900, 0, 900), 0.0)
		await tick(30)
		while car.kmh() < 70.0:
			_inputs(1.0, 0.0, hold_line(Vector3(-900, 0, 900), 0.0), false)
			await tick()
		var g_sum := 0.0
		var n := 0
		var skid := 0
		for i in 240:
			var sp := hold_speed(70.0)
			_inputs(sp.x, 0.0, -pow(stick, 1.4), false)   # PlayerDriver's stick curve
			await tick()
			var slip := 0.0
			for w in car.wheels:
				if w.grounded:
					slip = maxf(slip, absf(w.slip_angle) / 14.0)
			if slip > 0.85:
				skid += 1
			if i >= 120:
				g_sum += absf(car.g_lateral)
				n += 1
		var g := g_sum / maxf(n, 1)
		rows.append({"stick": stick, "g": snappedf(g, 0.01), "skid_pct": int(100.0 * skid / 240.0)})
		if g < prev_g + 0.08 or skid >= 72:
			ok = false
		prev_g = g
	car.steer_spread = false
	record("pad", {"rows": rows}, ok, "70 km/h corner: g rises >= 0.08 per quarter stick, no screech")
