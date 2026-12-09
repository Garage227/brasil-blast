class_name CarAudio
extends Node3D
## Engine (on-throttle and off-throttle loops crossfaded, pitched by rpm), tyre squeal from
## slip, wind at speed, and a siren for police cars. The loops are recorded at 2,000 rpm.
## Each body has its own engine (six, V8, flat four, diesel, four); gear changes clunk, a
## lift at high revs (or a dying engine) backfires with a flash from the exhaust.
## Engine loops play on "Engines" (EQ, sends to Cars), the rest on "Cars" (Opções > Áudio > Carros).
## Civilian traffic runs "lite": one engine loop and the tyres, heard only close by.

const ENGINE := {"coupe": "engine", "wagon": "engine", "sedan": "engine", "rival": "v8", "cometa": "v8", "furacao": "v8", "viuva": "v8", "police_sedan": "v8",
	"beetle": "flat4", "besouro": "flat4", "besouro_civ": "flat4", "van": "flat4", "cab": "four",
	"bus": "diesel", "truck": "diesel", "pickup": "diesel"}

## Recorded engines (tools/make_engine_rec.py): layers rebuilt pulse by pulse at fixed rpm,
## crossfaded by rpm and pitched only a little around their own. Flat four, four and diesel are
## single recorded loops (tools/make_engine_loops.py); traffic sedans and wagons use the recorded six.
const REC := {"sedan": "sixrec", "wagon": "sixrec", "coupe": "v8rec", "rival": "v8rec", "cometa": "v8rec", "furacao": "v8rec", "viuva": "v8rec", "police_sedan": "v8rec"}
const REC_ON := [1000.0, 2200.0, 3800.0, 5600.0]
const REC_OFF := [900.0, 2500.0, 4800.0]

var vehicle: BBVehicle
var _rec_on: Array = []      ## [player, rpm] per on-throttle layer
var _rec_off: Array = []
var siren := false
var _on: AudioStreamPlayer3D
var _off: AudioStreamPlayer3D
var _tyre: AudioStreamPlayer3D
var _squeal := 0.0                ## smoothed squeal level 0..1
var _gravel: AudioStreamPlayer3D        ## tyres on dirt and cobbles (recorded)
var _wind: AudioStreamPlayer3D
var _siren: AudioStreamPlayer3D
var _load := 0.0
var _lights: Array[OmniLight3D] = []
var _flash_t := 0.0
var lite := false
var _gear := 1
var _lift_from := 0.0
var _pop_cd := 0.0
var _rng := RandomNumberGenerator.new()
## Other cars' engines sit 6 dB under the player's own: alongside you (inside the 10 m unit size)
## a cop's V8 measured as loud as your engine and buried it (mix review 2026-12-09).
var _own_db := 0.0


func _ready() -> void:
	name = "CarAudio"
	siren = siren or (vehicle.team == 2)
	lite = vehicle.team == 4
	_own_db = 0.0 if vehicle.team == 0 else -6.0
	_rng.randomize()
	var eng: String = ENGINE.get(vehicle.model_kind, "engine")
	var rec: String = REC.get(vehicle.model_kind, "")
	if vehicle.engine_sound.ends_with("rec"):
		rec = vehicle.engine_sound
	elif vehicle.engine_sound != "":
		eng = vehicle.engine_sound
		rec = ""
	if rec != "" and lite:
		_on = Sfx.loop_player(self, rec + "_on_2200", -80.0, "Engines")
	else:
		_on = Sfx.loop_player(self, eng + "_on", -80.0, "Engines")
	if rec != "" and not lite:
		_on.volume_db = -80.0
		for r in REC_ON:
			var p := Sfx.loop_player(self, "%s_on_%d" % [rec, int(r)], -80.0, "Engines")
			p.seek(randf() * 2.5)
			_rec_on.append([p, r])
		for r in REC_OFF:
			var p := Sfx.loop_player(self, "%s_off_%d" % [rec, int(r)], -80.0, "Engines")
			p.seek(randf() * 2.5)
			_rec_off.append([p, r])
	_tyre = Sfx.loop_player(self, "tyre_squeal", -80.0, "Cars")
	if lite:
		for p in [_on, _tyre]:
			p.max_distance = 90.0
			p.unit_size = 6.0
	else:
		_off = Sfx.loop_player(self, eng + "_off", -80.0, "Engines")
		_wind = Sfx.loop_player(self, "wind", -80.0, "Cars")
		_gravel = Sfx.loop_player(self, "skid_gravel", -80.0, "Cars")
	if siren:
		_siren = Sfx.loop_player(self, "siren", -10.0, "Cars")   # -10: under the engines (mix 2026-12-09)
		var g := -vehicle.tuning.com_height
		for c in [Color(1, 0.1, 0.05), Color(0.15, 0.3, 1.0)]:
			var l := OmniLight3D.new()
			l.light_color = c
			l.light_energy = 3.0
			l.omni_range = 9.0
			l.distance_fade_enabled = true
			l.distance_fade_begin = 120.0
			l.distance_fade_length = 30.0
			l.position = Vector3(-0.22 if _lights.is_empty() else 0.22, g + 1.7, 0.1)
			vehicle.add_child(l)
			_lights.append(l)
	# Desync identical cars.
	for p in [_on, _off, _tyre]:
		if p:
			p.seek(randf() * 0.9)


func _process(delta: float) -> void:
	if vehicle == null:
		return
	_flash_t += delta
	for i in _lights.size():
		_lights[i].visible = not vehicle.is_wrecked and fmod(_flash_t * 3.0 + i * 0.5, 1.0) < 0.5
	if vehicle.is_wrecked:
		for p in [_on, _off, _tyre, _wind, _siren, _gravel]:
			if p:
				p.volume_db = move_toward(p.volume_db, -80.0, delta * 60.0)
		for l in _rec_on + _rec_off:
			l[0].volume_db = move_toward(l[0].volume_db, -80.0, delta * 60.0)
		_gate()
		return
	# Signal-11 hunt (2026-12-08): the cloud crashes were on the audio mixing thread. A NaN
	# pitch (a car whose physics went non-finite in a pile-up) passes clampf and the setter's
	# <= 0 check, and the WAV mixer turns it into a wild read position. Never hand it one.
	var rpm := clampf(vehicle.engine_rpm if is_finite(vehicle.engine_rpm) else 900.0, 500.0, 6200.0)
	var pitch := Sfx.safe_pitch(rpm / 2000.0 * vehicle.engine_pitch)
	var thr := vehicle.throttle_input
	_load = lerpf(_load, thr, clampf(delta * 8.0, 0.0, 1.0))
	_on.pitch_scale = pitch
	if lite:
		_on.pitch_scale = Sfx.safe_pitch(rpm / (2200.0 if not _rec_on.is_empty() or REC.has(vehicle.model_kind) else 2000.0))
		_on.volume_db = linear_to_db(0.3 + 0.7 * _load) - 10.0
	elif not _rec_on.is_empty():
		_on.volume_db = -80.0
		_off.volume_db = -80.0
		_rec_mix(_rec_on, rpm, linear_to_db(0.12 + 0.88 * _load) - 2.0 + _own_db)
		_rec_mix(_rec_off, rpm, linear_to_db(0.3 + 0.7 * (1.0 - _load)) - 6.0 + _own_db)
		_shift_and_pops(rpm, thr, delta)
	else:
		_off.pitch_scale = pitch * 0.98
		_on.volume_db = linear_to_db(0.08 + 0.92 * _load) - 4.0 + _own_db
		_off.volume_db = linear_to_db(0.25 + 0.75 * (1.0 - _load)) - 8.0 + _own_db
		_shift_and_pops(rpm, thr, delta)
	var slip := 0.0
	var rough := 0
	for w in vehicle.wheels:
		if w.grounded and w.surface_name in ["dirt", "cobble"]:
			rough += 1
		if w.grounded:
			slip = maxf(slip, maxf(absf(w.slip_angle) / 14.0, absf(w.slip_ratio) / 0.25))
	# Squeal only when the tyres are really sliding (past ~15° or 30% wheelspin), fade in and
	# out instead of chattering, and keep it under the engine: it is a cue, not a siren.
	var sq_target := clampf((slip - 1.05) * 1.4, 0.0, 1.0) * clampf((absf(vehicle.speed) - 4.0) / 8.0, 0.0, 1.0)
	_squeal = lerpf(_squeal, sq_target, clampf(delta * (3.0 if sq_target > _squeal else 6.0), 0.0, 1.0))
	_tyre.volume_db = linear_to_db(maxf(_squeal * _squeal, 0.0001)) - (20.0 if lite else 13.0)
	# Heavy bodies squeal lower.
	var heavy := clampf((vehicle.mass - 1500.0) / 6000.0, 0.0, 1.0)
	_tyre.pitch_scale = Sfx.safe_pitch((0.9 + 0.2 * clampf(absf(vehicle.speed) / 40.0, 0.0, 1.0)) * (1.0 - 0.35 * heavy))
	if _gravel:
		var gv := float(rough) / maxf(vehicle.wheels.size(), 1) * clampf(absf(vehicle.speed) / 15.0, 0.0, 1.0) * (0.5 + 0.5 * clampf(slip, 0.0, 1.0))
		_gravel.volume_db = linear_to_db(maxf(gv, 0.0001)) - 6.0
		_gravel.pitch_scale = Sfx.safe_pitch(0.85 + 0.3 * clampf(absf(vehicle.speed) / 30.0, 0.0, 1.0))
	if _wind:
		var spd := clampf(absf(vehicle.speed) / 50.0, 0.0, 1.0)
		_wind.volume_db = linear_to_db(maxf(spd * spd, 0.0001)) - 10.0
	_gate()


## Signal-11 hunt (2026-12-08): the crash is in the engine's audio mixer, copying a playback's
## bus details while the main thread swaps them (every playing 3D player re-sends its bus volumes
## each physics tick, 120 Hz). Most of a car's loops sit at -80 dB (the rec layers away from the
## current rpm, squeal and gravel at rest, the synth pair under the rec layers), so stop the
## silent ones and restart them when they come back up: far fewer live playbacks, same sound.
const GATE_DB := -50.0

func _gate() -> void:
	# Out of earshot (past the players' 300 m max distance, with margin): all of them off.
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var far := cam != null and global_position.distance_to(cam.global_position) > 280.0
	for p in [_on, _off, _tyre, _gravel, _wind]:
		_gate_one(p, far)
	for l in _rec_on + _rec_off:
		_gate_one(l[0], far)


func _gate_one(p: AudioStreamPlayer3D, far: bool) -> void:
	if p == null:
		return
	if far or p.volume_db < GATE_DB:
		if p.playing:
			p.stop()
	elif not p.playing and p.is_inside_tree():
		p.play(randf() * 0.5)


func _shift_and_pops(rpm: float, thr: float, delta: float) -> void:
	_pop_cd -= delta
	var red: float = vehicle.tuning.redline_rpm
	if vehicle.gear != _gear:
		if _gear >= 1 and vehicle.gear >= 1:
			Sfx.car_at("shift", global_position, -8.0 if vehicle.team == 0 else -14.0, 0.08)
			# Upshift at high revs: a pop as the throttle closes.
			if vehicle.gear > _gear and rpm > red * 0.8 and _rng.randf() < 0.35:
				_pop()
		_gear = vehicle.gear
	# Lift-off from a high-rev pull.
	if thr > 0.7:
		_lift_from = rpm
	elif thr < 0.15 and _lift_from > red * 0.7:
		if _rng.randf() < 0.55:
			_pop()
		_lift_from = 0.0
	# A dying engine coughs.
	if vehicle.condition.get("engine", 100.0) < 25.0 and _rng.randf() < delta * 0.6:
		_pop()


func _pop() -> void:
	if _pop_cd > 0.0:
		return
	_pop_cd = 0.35
	var t := vehicle.tuning
	var exhaust := Vector3(0.45, -t.com_height + 0.35, t.size.z * 0.5 + 0.1)
	Sfx.car_at("backfire", vehicle.global_transform * exhaust, -2.0 if vehicle.team == 0 else -6.0, 0.15)
	Effects.muzzle_flash(vehicle, exhaust)


## Crossfade recorded layers in log-rpm: each layer peaks at its own rpm and fades out by its
## neighbours, pitched by rpm / its rpm so the beat tracks the engine exactly.
func _rec_mix(layers: Array, rpm: float, vol_db: float) -> void:
	var x := log(rpm)
	for i in layers.size():
		var p: AudioStreamPlayer3D = layers[i][0]
		var r: float = layers[i][1]
		var w := 0.0
		var lo: float = log(layers[i - 1][1]) if i > 0 else -1e9
		var hi: float = log(layers[i + 1][1]) if i < layers.size() - 1 else 1e9
		var c := log(r)
		if x <= c:
			w = 1.0 if i == 0 else clampf((x - lo) / (c - lo), 0.0, 1.0)
		else:
			w = 1.0 if i == layers.size() - 1 else clampf((hi - x) / (hi - c), 0.0, 1.0)
		p.pitch_scale = Sfx.safe_pitch(clampf(rpm / r * vehicle.engine_pitch, 0.5, 2.0))
		# Equal-power crossfade.
		p.volume_db = vol_db + linear_to_db(maxf(sin(w * PI * 0.5), 0.0001)) if w > 0.0 else -80.0
