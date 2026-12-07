class_name ZoneLogger
extends Node
## Times each zone between its start and end triggers and appends a row to
## user://telemetry/track_runs.csv, so tuning passes are compared run against run.
## Also runs the always-on performance meter (0–100, top speed, 100–0, sustained lateral g).

const CSV_PATH := "user://telemetry/track_runs.csv"
const HEADER := "timestamp,zone,zone_name,car_state,wet,tuning,result_s,entry_kmh,exit_kmh,max_kmh,max_lat_g,max_body_slip_deg,zero_100_s,brake_100_0_m,notes"

var active_zone := 0
var t0 := 0.0
var entry_kmh := 0.0
var max_kmh := 0.0
var max_lat_g := 0.0
var max_slip := 0.0
var last_result := ""

# Performance meter.
var zero_100 := -1.0
var best_zero_100 := -1.0
var brake_dist := -1.0
var best_brake := -1.0
var top_kmh := 0.0
var sustained_lat_g := 0.0
var _z100_t := -1.0
var _brake_start := Vector3.ZERO
var _braking := false
var _lat_window: Array[float] = []
var _time := 0.0


func reset_run() -> void:
	active_zone = 0
	_z100_t = -1.0
	_braking = false
	_lat_window.clear()


func tick(car: BBVehicle, dt: float) -> void:
	_time += dt
	var kmh := car.kmh()
	top_kmh = maxf(top_kmh, kmh)
	# 0–100: starts when leaving a standstill.
	if absf(kmh) < 0.5:
		_z100_t = 0.0
	elif _z100_t >= 0.0:
		_z100_t += dt
		if kmh >= 100.0:
			zero_100 = _z100_t
			best_zero_100 = zero_100 if best_zero_100 < 0.0 else minf(best_zero_100, zero_100)
			_z100_t = -1.0
	# 100–0: starts when the brake is pressed at 100 km/h or more.
	if not _braking and kmh >= 100.0 and car.brake_input > 0.5:
		_braking = true
		_brake_start = car.global_position
	elif _braking:
		if car.brake_input < 0.2 and kmh > 5.0:
			_braking = false
		elif kmh < 1.0:
			brake_dist = car.global_position.distance_to(_brake_start)
			best_brake = brake_dist if best_brake < 0.0 else minf(best_brake, brake_dist)
			_braking = false
	# Sustained lateral g: 1 s rolling mean.
	_lat_window.append(absf(car.g_lateral))
	if _lat_window.size() > 120:
		_lat_window.pop_front()
	var s := 0.0
	for v in _lat_window:
		s += v
	sustained_lat_g = maxf(sustained_lat_g * 0.9995, s / maxf(1.0, _lat_window.size()))
	if active_zone > 0:
		max_kmh = maxf(max_kmh, absf(kmh))
		max_lat_g = maxf(max_lat_g, absf(car.g_lateral))
		max_slip = maxf(max_slip, absf(car.body_slip_deg))


func _physics_process(delta: float) -> void:
	var track := get_parent() as TestTrack
	if track and track.car:
		tick(track.car, delta)


func on_trigger(zone: int, kind: String, car: BBVehicle, track: TestTrack) -> void:
	if kind == "start" or (kind == "lap" and active_zone != zone):
		_begin(zone, car)
	elif kind == "lap" and active_zone == zone:
		if _time - t0 > 3.0:
			_finish(zone, car, track, "lap")
			_begin(zone, car)
	elif kind == "end" and active_zone == zone:
		_finish(zone, car, track, "")


func _begin(zone: int, car: BBVehicle) -> void:
	active_zone = zone
	t0 = _time
	entry_kmh = car.kmh()
	max_kmh = absf(entry_kmh)
	max_lat_g = 0.0
	max_slip = 0.0


func _finish(zone: int, car: BBVehicle, track: TestTrack, notes: String) -> void:
	var dur := _time - t0
	var row := [
		Time.get_datetime_string_from_system(), zone, TestTrack.ZONE_NAMES[zone], track.car_state_name(),
		track.wet, car.tuning.resource_path.get_file(), "%.2f" % dur, "%.1f" % entry_kmh, "%.1f" % car.kmh(),
		"%.1f" % max_kmh, "%.3f" % max_lat_g, "%.1f" % max_slip, "%.2f" % zero_100, "%.1f" % brake_dist, notes]
	last_result = "Zone %d %s: %.2f s, max %.0f km/h, %.2f g, slip %.0f°" % [zone, TestTrack.ZONE_NAMES[zone], dur, max_kmh, max_lat_g, max_slip]
	_append(row)
	active_zone = 0


func _append(row: Array) -> void:
	DirAccess.make_dir_recursive_absolute("user://telemetry")
	var exists := FileAccess.file_exists(CSV_PATH)
	var f := FileAccess.open(CSV_PATH, FileAccess.READ_WRITE if exists else FileAccess.WRITE)
	if f == null:
		return
	if not exists:
		f.store_line(HEADER)
	f.seek_end()
	var parts := PackedStringArray()
	for v in row:
		parts.append(str(v))
	f.store_line(",".join(parts))
	f.close()
