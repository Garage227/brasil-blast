class_name CarAudio
extends Node3D
## A car's sound (rebuilt 2026-12-10, docs/AUDIO_MIX.md): engine, tyres, road, wind, siren.
##
## Engine: recorded layers crossfaded by rpm (on-throttle and off-throttle sets, each pitched a
## little around the rpm it was built at). Each body has its own engine (V8, six, flat four, four,
## diesel: D4). Gear changes clunk; a lift at high revs or a dying engine backfires.
##
## Tyres, four layers driven by the physics every frame (Daniel 2026-12-10: "tires sound like
## rolling boxes"; tools/make_tyre_audio.py builds them from Sonniss recordings):
##   roll    road roar that rises in level and brightness with speed; on cobbles a coarse rumble
##           on top, on a wet road a hiss, on dirt a gravel crunch
##   scrub   rubber hum as the slip builds, before a slide
##   skid    the screech once the tyres let go (slip past ~14 degrees or 25 % wheelspin)
##   chirps  one-shots: wheelspin at a launch, a lock-up under braking, kerb and landing thumps
## Heavier cars skid lower and roll darker; lighter ones higher and thinner.
##
## Your car plays on the PlayerCar bus at full level wherever the camera is; every other car on
## Traffic, positional, with doppler. Civilian traffic runs "lite": one engine loop, roll and skid,
## heard only close by. Silent layers are stopped, not left playing at -80 dB (signal-11 note).

const ENGINE := {"coupe": "engine", "wagon": "engine", "sedan": "engine", "rival": "v8", "cometa": "v8", "furacao": "v8", "viuva": "v8", "police_sedan": "v8",
	"beetle": "flat4", "besouro": "flat4", "besouro_civ": "flat4", "van": "flat4", "cab": "four",
	"bus": "diesel", "truck": "diesel", "pickup": "diesel"}
const REC := {"sedan": "sixrec", "wagon": "sixrec", "coupe": "v8rec", "rival": "v8rec", "cometa": "v8rec", "furacao": "v8rec", "viuva": "v8rec", "police_sedan": "v8rec"}
const REC_ON := [1000.0, 2200.0, 3800.0, 5600.0]
const REC_OFF := [900.0, 2500.0, 4800.0]
## Layer levels at full effect (dB, before the bus trims). Measured into the -18 LUFS run mix.
const ENGINE_ON_DB := -2.0
const ENGINE_OFF_DB := -7.0
## Tyre layers -5..-7 dB from the 2026-12-10 rebuild (Daniel, same day: "tire sound still horrible
## and loud"), then -7 more the same afternoon ("still loud and like rolling rocks"): the roll is
## now a smooth library road-roar picked by tools/make_roll_loop.py, and barely there at low speed.
const ROLL_DB := -23.0
const COBBLE_DB := -19.0
const WET_DB := -18.0
const GRAVEL_DB := -17.0
const SCRUB_DB := -22.0
const SKID_DB := -15.0
const WIND_DB := -12.0
const SIREN_DB := -6.0
const GATE_DB := -50.0

var vehicle: BBVehicle
var siren := false
## A rádio-patrulha on its beat runs dark and quiet (launch review, telegraphed patrol): no siren,
## no beacons, only its engine. It lights up when it sees you (ZoneJob) or the heat comes on.
var siren_quiet := false
var lite := false
var own := false
var _bus := "Traffic"
var _rec_on: Array = []
var _rec_off: Array = []
var _on: AudioStreamPlayer3D
var _off: AudioStreamPlayer3D
var _roll: AudioStreamPlayer3D
var _cobble: AudioStreamPlayer3D
var _wet: AudioStreamPlayer3D
var _gravel: AudioStreamPlayer3D
var _scrub: AudioStreamPlayer3D
var _skid: AudioStreamPlayer3D
var _wind: AudioStreamPlayer3D
var _siren: AudioStreamPlayer3D
var _load := 0.0
var _slip := 0.0                  ## smoothed slip, 1 = the tyres let go
var _skid_l := 0.0
var _scrub_l := 0.0
var _heavy := 0.0                 ## 0 light car .. 1 bus
var _prev_ratio := 0.0
var _chirp_cd := 0.0
var _thump_cd := 0.0
var _prev_comp: Array = []
var _was_air := false
var _lights: Array[OmniLight3D] = []
var _flash_t := 0.0
var _gear := 1
var _lift_from := 0.0
var _pop_cd := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "CarAudio"
	siren = siren or (vehicle.team == 2)
	lite = vehicle.team == 4
	own = vehicle.team == 0
	_bus = "PlayerCar" if own else "Traffic"
	_rng.randomize()
	_heavy = clampf((vehicle.mass - 1300.0) / 7000.0, 0.0, 1.0)
	var eng: String = ENGINE.get(vehicle.model_kind, "engine")
	var rec: String = REC.get(vehicle.model_kind, "")
	if vehicle.engine_sound.ends_with("rec"):
		rec = vehicle.engine_sound
	elif vehicle.engine_sound != "":
		eng = vehicle.engine_sound
		rec = ""
	if lite:
		_on = _emit(rec + "_on_2200" if rec != "" else eng + "_on")
	elif rec != "":
		for r in REC_ON:
			_rec_on.append([_emit("%s_on_%d" % [rec, int(r)]), r])
		for r in REC_OFF:
			_rec_off.append([_emit("%s_off_%d" % [rec, int(r)]), r])
	else:
		_on = _emit(eng + "_on")
		_off = _emit(eng + "_off")
	_roll = _emit("road_roll" if own else "road_roll_ext")
	_skid = _emit("tyre_skid")
	if not lite:
		_cobble = _emit("road_cobble")
		_wet = _emit("road_wet")
		_gravel = _emit("skid_gravel")
		_scrub = _emit("tyre_scrub")
	if own:
		_wind = _emit("wind")
	if siren:
		_siren = _emit("siren", SIREN_DB)
		_siren.bus = "Traffic"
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
	if lite:
		for p in [_on, _roll, _skid]:
			p.max_distance = 90.0
			p.unit_size = minf(p.unit_size, 5.0)
	for w in vehicle.wheels:
		_prev_comp.append(w.compression)


## One looping layer, silent until the mix raises it. Your car: no distance roll-off to speak of,
## centred, no doppler (the camera rides with it).
func _emit(snd: String, db := -80.0) -> AudioStreamPlayer3D:
	var p := Sfx.emitter(self, snd, db, _bus)
	if own:
		p.unit_size = 30.0
		p.max_distance = 400.0
		p.panning_strength = 0.35
	else:
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	p.seek(randf() * maxf(p.stream.get_length() - 0.1, 0.0) if p.stream else 0.0)
	p.set_meta("base", float(p.volume_db - db))      # the catalogue's gain
	return p


func _level(p: AudioStreamPlayer3D, lin: float, db: float) -> void:
	if p:
		p.volume_db = (linear_to_db(maxf(lin, 0.0001)) + db + float(p.get_meta("base", 0.0))) if lin > 0.0005 else -80.0


func _process(delta: float) -> void:
	if vehicle == null:
		return
	_flash_t += delta
	for i in _lights.size():
		_lights[i].visible = not vehicle.is_wrecked and not siren_quiet and fmod(_flash_t * 3.0 + i * 0.5, 1.0) < 0.5
	if _siren:
		_siren.volume_db = -80.0 if siren_quiet else SIREN_DB + float(_siren.get_meta("base", 0.0))
	if vehicle.is_wrecked:
		for p in _all():
			p.volume_db = move_toward(p.volume_db, -80.0, delta * 60.0)
		_gate()
		return
	_engine(delta)
	_tyres(delta)
	if _wind:
		var w := clampf(absf(vehicle.speed) / 55.0, 0.0, 1.0)
		_level(_wind, w * w, WIND_DB)
		_wind.pitch_scale = Sfx.safe_pitch(0.85 + 0.35 * w)
	_gate()


func _all() -> Array:
	var out := []
	for p in [_on, _off, _roll, _cobble, _wet, _gravel, _scrub, _skid, _wind, _siren]:
		if p:
			out.append(p)
	for l in _rec_on + _rec_off:
		out.append(l[0])
	return out


# --- Engine ---------------------------------------------------------------------------------------

func _engine(delta: float) -> void:
	# Signal-11 hunt (2026-12-08): never hand the mixer a NaN pitch.
	var rpm := clampf(vehicle.engine_rpm if is_finite(vehicle.engine_rpm) else 900.0, 500.0, 6200.0)
	var thr := vehicle.throttle_input
	_load = lerpf(_load, thr, clampf(delta * 8.0, 0.0, 1.0))
	if lite:
		_on.pitch_scale = Sfx.safe_pitch(rpm / 2200.0 * vehicle.engine_pitch if REC.has(vehicle.model_kind) else rpm / 2000.0)
		_level(_on, 0.3 + 0.7 * _load, ENGINE_ON_DB - 6.0)
		return
	if not _rec_on.is_empty():
		_rec_mix(_rec_on, rpm, linear_to_db(0.15 + 0.85 * _load) + ENGINE_ON_DB)
		_rec_mix(_rec_off, rpm, linear_to_db(0.3 + 0.7 * (1.0 - _load)) + ENGINE_OFF_DB)
	else:
		var pitch := Sfx.safe_pitch(rpm / 2000.0 * vehicle.engine_pitch)
		_on.pitch_scale = pitch
		_off.pitch_scale = pitch * 0.98
		_level(_on, 0.12 + 0.88 * _load, ENGINE_ON_DB)
		_level(_off, 0.3 + 0.7 * (1.0 - _load), ENGINE_OFF_DB)
	_shift_and_pops(rpm, thr, delta)


## Crossfade recorded layers in log-rpm: each peaks at its own rpm and fades out by its neighbours.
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
		p.volume_db = (vol_db + linear_to_db(maxf(sin(w * PI * 0.5), 0.0001)) + float(p.get_meta("base", 0.0))) if w > 0.0 else -80.0


func _shift_and_pops(rpm: float, thr: float, delta: float) -> void:
	_pop_cd -= delta
	var red: float = vehicle.tuning.redline_rpm
	if vehicle.gear != _gear:
		if _gear >= 1 and vehicle.gear >= 1:
			Sfx.car_at("shift", global_position, -6.0 if own else -10.0, 0.08, 0.0, 1.0, own)
			if vehicle.gear > _gear and rpm > red * 0.8 and _rng.randf() < 0.35:
				_pop()
		_gear = vehicle.gear
	if thr > 0.7:
		_lift_from = rpm
	elif thr < 0.15 and _lift_from > red * 0.7:
		if _rng.randf() < 0.55:
			_pop()
		_lift_from = 0.0
	if vehicle.condition.get("engine", 100.0) < 25.0 and _rng.randf() < delta * 0.6:
		_pop()


var _tips := PackedVector3Array()     ## tailpipe ends (Nitro.tips_of), found on the first pop


func _pop() -> void:
	if _pop_cd > 0.0:
		return
	_pop_cd = 0.35
	if _tips.is_empty():
		_tips = Nitro.tips_of(vehicle)
	var exhaust := _tips[_rng.randi() % _tips.size()] + Vector3(0, 0, 0.08)
	Sfx.car_at("backfire", vehicle.global_transform * exhaust, -2.0 if own else -4.0, 0.15, 0.0, 1.0, own)
	Effects.muzzle_flash(vehicle, exhaust)


# --- Tyres ----------------------------------------------------------------------------------------

func _tyres(delta: float) -> void:
	var spd := absf(vehicle.speed)
	var n := maxi(vehicle.wheels.size(), 1)
	var grounded := 0
	var cobble := 0
	var loose := 0
	var slip := 0.0
	var ratio := 0.0
	for i in vehicle.wheels.size():
		var w = vehicle.wheels[i]
		if w.grounded:
			grounded += 1
			if w.surface_name == "cobble":
				cobble += 1
			elif w.surface_name in ["dirt", "sand", "grass", "gravel"]:
				loose += 1
			slip = maxf(slip, maxf(absf(w.slip_angle) / 14.0, absf(w.slip_ratio) / 0.25))
			if absf(w.slip_ratio) > absf(ratio):
				ratio = w.slip_ratio
		if not lite and i < _prev_comp.size():
			_bump(w, i, delta, spd)
	var on_ground := float(grounded) / n
	var air := grounded == 0
	if _was_air and not air and not lite:
		_thump(1.0 + clampf(spd / 30.0, 0.0, 1.0))       # landing
	_was_air = air
	_chirp_cd -= delta
	_thump_cd -= delta
	# Slip rises fast and settles a touch slower, so a slide fades out instead of chattering.
	_slip = lerpf(_slip, slip if not air else 0.0, clampf(delta * (10.0 if slip > _slip else 5.0), 0.0, 1.0))
	var moving := clampf((spd - 1.5) / 6.0, 0.0, 1.0)
	var sp := clampf(spd / 45.0, 0.0, 1.0)
	# Roll: level and brightness follow speed. Heavy cars roll darker.
	_level(_roll, on_ground * moving * (0.12 + 0.88 * pow(sp, 1.3)), ROLL_DB - (3.0 if lite else 0.0))
	_roll.pitch_scale = Sfx.safe_pitch((0.7 + 0.6 * sp) * (1.0 - 0.18 * _heavy))
	if _cobble:
		_level(_cobble, float(cobble) / n * moving * (0.35 + 0.65 * sp), COBBLE_DB)
		_cobble.pitch_scale = Sfx.safe_pitch(0.55 + 1.0 * clampf(spd / 30.0, 0.0, 1.0))
	if _wet:
		var wet := clampf((1.0 - vehicle.surface_multiplier) / 0.18, 0.0, 1.0)
		_level(_wet, wet * on_ground * moving * (0.3 + 0.7 * sp), WET_DB)
		_wet.pitch_scale = Sfx.safe_pitch(0.8 + 0.4 * sp)
	if _gravel:
		_level(_gravel, float(loose) / n * moving * (0.35 + 0.65 * clampf(_slip, 0.0, 1.0)), GRAVEL_DB)
		_gravel.pitch_scale = Sfx.safe_pitch(0.85 + 0.3 * clampf(spd / 30.0, 0.0, 1.0))
	# Scrub builds from ~5 degrees, the skid takes over past the limit. On loose ground the
	# gravel layer is the slide; asphalt and cobbles screech.
	var paved := 1.0 - float(loose) / n
	var fast := clampf((spd - 3.0) / 8.0, 0.0, 1.0)
	_scrub_l = smoothstep(0.35, 0.9, _slip) * (1.0 - 0.6 * smoothstep(0.9, 1.4, _slip))
	_skid_l = smoothstep(0.85, 1.5, _slip)
	if _scrub:
		_level(_scrub, _scrub_l * fast * paved * on_ground, SCRUB_DB)
		_scrub.pitch_scale = Sfx.safe_pitch((0.9 + 0.2 * sp) * (1.0 - 0.25 * _heavy))
	_level(_skid, _skid_l * fast * paved * on_ground * (0.6 + 0.4 * sp), SKID_DB - (6.0 if lite else 0.0))
	_skid.pitch_scale = Sfx.safe_pitch((0.94 + 0.12 * sp + 0.05 * clampf(_slip - 1.0, 0.0, 1.0)) * (1.0 - 0.3 * _heavy))
	# Chirps: a launch that spins the wheels, a stamp on the brakes that locks them.
	if not lite and _chirp_cd <= 0.0 and paved > 0.5:
		var spin := ratio > 0.35 and _prev_ratio < 0.2 and spd < 15.0
		var lock := ratio < -0.35 and _prev_ratio > -0.2 and spd > 6.0
		if spin or lock:
			_chirp_cd = 1.2
			Sfx.car_at("tyre_chirp", global_position, -8.0 if own else -9.0, 0.05, 0.0, 1.0 - 0.25 * _heavy, own)
	_prev_ratio = ratio


## A wheel hitting a kerb, a pothole or a tram rail: the suspension compresses fast.
func _bump(w, i: int, delta: float, spd: float) -> void:
	var v: float = (float(w.compression) - float(_prev_comp[i])) / maxf(delta, 0.001)
	_prev_comp[i] = w.compression
	if w.grounded and v > 1.4 and spd > 4.0:
		_thump(clampf(v / 3.0, 0.4, 1.3))


func _thump(strength: float) -> void:
	if _thump_cd > 0.0:
		return
	_thump_cd = 0.22
	Sfx.car_at("kerb_thump", global_position + Vector3.DOWN * 0.4, linear_to_db(strength) - (7.0 if own else 10.0), 0.08, 0.0, 1.0 - 0.2 * _heavy, own)


## Signal-11 hunt (2026-12-08): stop silent layers and restart them when they come back up, and
## stop everything out of earshot. Far fewer live playbacks, same sound.
func _gate() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var far := not own and cam != null and global_position.distance_to(cam.global_position) > 280.0
	for p in _all():
		if p == _siren:
			continue
		if far or p.volume_db < GATE_DB:
			if p.playing:
				p.stop()
		elif not p.playing and p.is_inside_tree():
			p.play(randf() * maxf((p.stream.get_length() if p.stream else 0.5) - 0.1, 0.0))
