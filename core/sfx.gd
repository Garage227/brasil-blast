extends Node
## Autoload "Sfx": every sound in the game. Most is synthesised by tools/make_audio*.py; recorded
## sounds (explosions, metal, ambience, radio) are cut from the Sonniss bundle by tools/import_dev_audio.py.
## A sound with numbered takes (explosion, explosion_2, ...) plays a random take each time.
## Buses (Opções > Áudio has a slider for each): Master <- Music (Score + Radio), SFX (guns, crashes,
## world, UI), Cars (engines, tyres, wind, sirens, gear clunks, backfires, cabin noise, rotors). One-shots come from a small pool of
## 3D players (positional) and 2D players (UI, radio). Music crossfades between tracks.

const DIR := "res://audio/"
const LOOPS := ["sixrec_on_1000", "sixrec_on_2200", "sixrec_on_3800", "sixrec_on_5600", "sixrec_off_900", "sixrec_off_2500", "sixrec_off_4800", "v8rec_on_1000", "v8rec_on_2200", "v8rec_on_3800", "v8rec_on_5600", "v8rec_off_900", "v8rec_off_2500", "v8rec_off_4800", "engine_on", "engine_off", "v8_on", "v8_off", "flat4_on", "flat4_off", "diesel_on", "diesel_off", "four_on", "four_off", "tyre_squeal", "wind", "siren", "music_oficina", "music_perseguicao", "city_day", "traffic_bed", "skid_gravel", "cabin_road", "crowd", "fireworks_far", "rain_ext", "rain_window", "storm_bed", "radio_static", "sea_bed", "samba_bar", "fire_crackle"]

var _streams := {}
var _pool3d: Array[AudioStreamPlayer3D] = []
var _pool2d: Array[AudioStreamPlayer] = []
var _pool_car: Array[AudioStreamPlayer3D] = []   ## one-shots from a car's own drivetrain (Cars bus)
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_now := ""
## Intensity layers (feel pass Phase 3): a run cue that has a music_<cue>_calm.ogg plays both
## in sync; set_music_heat() crossfades them (equal power) so the band swells when a fight starts.
var _calm: AudioStreamPlayer
var _layered := false
var _layer_vol := -6.0
var _layer_fade := 0.0
var _heat := 0.0
var _heat_target := 0.0
var _last_play := {}
var _takes := {}                     ## name -> [name, name_2, ...] that exist
var _last_take := {}                 ## name -> index of the take played last
var _exists := {}                    ## alt(): name -> file exists
var _amb: Array[AudioStreamPlayer] = []
## Freeze-frame fix (perf 2026-12-09): the first play of a sound loaded it from disk on the spot
## (a 10 MB ambience bed or a music cue stalled a frame by 60-230 ms). Every file under audio/ and
## audio/radio/ now loads on background threads from boot; _warm keeps them in the resource cache,
## so load() in stream() and the car radio returns at once.
var _warm := {}
var _warm_queue: Array[String] = []
var _warm_busy: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX", "Score", "Cars", "UI", "Voice", "Engines"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, {"Score": "Music", "Engines": "Cars"}.get(bus, "Master"))
	_mix_chain()
	for i in 48:                       # 48 since twin barrels each fire their own report (2026-12-09)
		var p := AudioStreamPlayer3D.new()
		p.bus = "SFX"
		p.unit_size = 12.0
		p.max_distance = 400.0
		add_child(p)
		_pool3d.append(p)
	for i in 10:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Cars"
		p.unit_size = 12.0
		p.max_distance = 400.0
		add_child(p)
		_pool_car.append(p)
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "UI"              # flat cues: menus, HUD beeps, pickups, squelch, far thunder
		add_child(p)
		_pool2d.append(p)
	_music_a = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	for m in [_music_a, _music_b]:
		m.bus = "Score"           # the score; the car radio plays on "Radio" (core/car_radio.gd)
		add_child(m)
	apply_volumes()
	_warm_queue = _audio_files(DIR) + _audio_files(DIR + "radio/")


## Every .ogg/.wav under dir (exported builds list "x.wav.import" / ".remap": strip those).
static func _audio_files(dir: String) -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		var n := f.trim_suffix(".remap").trim_suffix(".import")
		if (n.ends_with(".ogg") or n.ends_with(".wav")) and not out.has(dir + n):
			out.append(dir + n)
	return out


## A few background loads at a time; finished ones are parked in _warm.
func _warm_step() -> void:
	for i in range(_warm_busy.size() - 1, -1, -1):
		var p := _warm_busy[i]
		var st := ResourceLoader.load_threaded_get_status(p)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			_warm[p] = ResourceLoader.load_threaded_get(p)
			_warm_busy.remove_at(i)
		elif st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_warm_busy.remove_at(i)
	while _warm_busy.size() < 3 and not _warm_queue.is_empty():
		var p: String = _warm_queue.pop_front()
		if _warm.has(p) or ResourceLoader.has_cached(p):
			continue
		if ResourceLoader.load_threaded_request(p, "", false) == OK:
			_warm_busy.append(p)


## The mix (docs/AUDIO_MIX.md has the targets and the measured levels). Each group bus has a fixed
## trim (TRIM) that sets the designed balance with every Opções slider at 100 %; a slider only takes
## its group down from there. No compressor sits on a group bus: ahead of the fader it squashed the
## cars by ~9 dB at 100 % (Daniel 2026-12-09: "car volume is way lower even on 100%"). The master
## carries one gentle glue compressor (only the loudest moments: guns over an engine, explosions)
## and the limiter, so nothing clips. Effects keep their short street slap.
## Measured 2026-12-09 with tools/mix_probe.gd (sliders 100 %): raw, cars sat at -10.5 dBFS RMS
## and a gunfight at -7, while the score sat at -28. Targets into Master: cars -19 (player engine, cockpit), gunfight -16,
## score -24, UI and voices as recorded. "UI" and "Voice" follow the Efeitos slider.
const TRIM := {"Master": 0.0, "Music": 4.0, "SFX": -9.0, "Cars": -7.0, "UI": 0.0, "Voice": 0.0, "Engines": 0.0}
var trim := TRIM.duplicate()

func _mix_chain() -> void:
	var sfx := AudioServer.get_bus_index("SFX")
	if AudioServer.get_bus_effect_count(sfx) == 0:
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.3
		rv.damping = 0.6
		rv.spread = 0.8
		rv.wet = 0.09
		rv.dry = 1.0
		rv.predelay_msec = 18.0
		AudioServer.add_bus_effect(sfx, rv)
	# Engines: the recorded loops carry almost all their energy under 320 Hz (mids 20 dB down), a
	# rumble that guns and music mask and small speakers drop: "cars too low even at 150 %"
	# (Daniel 2026-12-09). The EQ cuts the sub, lifts the 500 Hz-4 kHz snarl so the engine cuts
	# through, and the trim puts the player's engine at ~-15 dBFS in the cockpit.
	# Only the engine loops get it ("Engines" -> "Cars"): sirens, tyres and wind are bright already.
	var eng := AudioServer.get_bus_index("Engines")
	if AudioServer.get_bus_effect_count(eng) == 0:
		var eq := AudioEffectEQ10.new()
		for b in CARS_EQ.size():
			eq.set_band_gain_db(b, CARS_EQ[b])
		AudioServer.add_bus_effect(eng, eq)
	# The score in a run steps out of the engine's way (set_run_mix): less sub, a dip at 1-3 kHz.
	var music := AudioServer.get_bus_index("Music")
	if AudioServer.get_bus_effect_count(music) == 0:
		var meq := AudioEffectEQ6.new()
		for b in MUSIC_RUN_EQ.size():
			meq.set_band_gain_db(b, MUSIC_RUN_EQ[b])
		AudioServer.add_bus_effect(music, meq)
		AudioServer.set_bus_effect_enabled(music, 0, false)
	var master := AudioServer.get_bus_index("Master")
	if AudioServer.get_bus_effect_count(master) == 0:
		var c := AudioEffectCompressor.new()
		c.threshold = -8.0      # only the loudest moments; -10 pulled the whole run down ~4 dB
		c.ratio = 2.5
		c.attack_us = 10000.0
		c.release_ms = 220.0
		c.gain = 0.0
		AudioServer.add_bus_effect(master, c)
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		AudioServer.add_bus_effect(master, lim)


## EQ10 bands 31, 62, 125, 250, 500, 1k, 2k, 4k, 8k, 16k Hz (dB).
const CARS_EQ := [-6.0, -2.0, 0.0, 0.0, 5.0, 8.0, 8.0, 5.0, 2.0, 0.0]
## EQ6 bands 32, 100, 320, 1k, 3.2k, 10k Hz (dB), on only during a run.
const MUSIC_RUN_EQ := [-4.0, -2.0, 0.0, -3.0, -2.0, 0.0]


## A run is on screen: the score makes room for the engines. Menus, hub and story get it whole.
func set_run_mix(on: bool) -> void:
	var m := AudioServer.get_bus_index("Music")
	if m >= 0 and AudioServer.get_bus_effect_count(m) > 0:
		AudioServer.set_bus_effect_enabled(m, 0, on)


## Radio chatter on screen: the band steps back for a moment, under a squelch.
func duck_music(seconds := 2.5, db := -6.0) -> void:
	var bus := AudioServer.get_bus_index("Music")
	var base := _bus_db("Music", float(Game.settings.get("music_volume", 1.0)))
	var tw := create_tween()
	tw.tween_method(func(v): AudioServer.set_bus_volume_db(bus, v), base, base + db, 0.15)
	tw.tween_interval(seconds)
	tw.tween_method(func(v): AudioServer.set_bus_volume_db(bus, v), base + db, base, 0.6)


func apply_volumes() -> void:
	var s: Dictionary = Game.settings
	_set_bus("Master", float(s.get("master_volume", 1.0)))
	_set_bus("Music", float(s.get("music_volume", 1.0)))
	_set_bus("SFX", float(s.get("sfx_volume", 1.0)))
	_set_bus("UI", float(s.get("sfx_volume", 1.0)))
	_set_bus("Voice", float(s.get("sfx_volume", 1.0)))
	_set_bus("Cars", float(s.get("car_volume", 1.0)))
	_set_bus("Engines", 1.0)            # fixed: under Cars, so the Carros slider moves it


## A slider's fader in dB: the group's trim plus the slider (100 % = the designed mix).
func _bus_db(bus: String, v: float) -> float:
	return float(trim.get(bus, 0.0)) + linear_to_db(maxf(v, 0.0001))


func _set_bus(bus: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(i, _bus_db(bus, v))
	AudioServer.set_bus_mute(i, v <= 0.001)


func stream(name: String) -> AudioStream:
	if not _streams.has(name):
		# The score is 44.1 kHz stereo Ogg (tools/make_music.py); everything else is wav.
		if ResourceLoader.exists(DIR + name + ".ogg"):
			var o := load(DIR + name + ".ogg") as AudioStreamOggVorbis
			if o and (name in LOOPS or name.begins_with("music_")):
				o.loop = true
			_streams[name] = o
			return o
		var s := load(DIR + name + ".wav") as AudioStreamWAV
		if s and name in LOOPS:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = int(s.get_length() * s.mix_rate)
		_streams[name] = s
	return _streams[name]


func _take(name: String) -> String:
	if not _takes.has(name):
		var t: Array[String] = [name]
		for i in range(2, 9):
			if ResourceLoader.exists(DIR + name + "_%d.wav" % i):
				t.append(name + "_%d" % i)
		_takes[name] = t
	var list: Array = _takes[name]
	if list.size() == 1:
		return list[0]
	# Never the same take twice in a row: a burst or a pile-up shouldn't sound looped.
	var i := randi() % list.size()
	if i == int(_last_take.get(name, -1)):
		i = (i + 1 + randi() % (list.size() - 1)) % list.size()
	_last_take[name] = i
	return list[i]


## `name` if that sound exists, else `fallback` (lets new library sounds drop in without code edits).
func alt(name: String, fallback: String) -> String:
	if not _exists.has(name):
		_exists[name] = ResourceLoader.exists(DIR + name + ".wav") or ResourceLoader.exists(DIR + name + ".ogg")
	return name if _exists[name] else fallback


## Beds were set 35+ dB under the engines (measured 2026-12-09: a night run had no street at all);
## the lift puts the street at -34..-40 dBFS, 15-20 dB under the player's engine. Callers keep their
## relative levels (city, traffic, sea, botequim, rain).
const AMB_LIFT := 12.0

## Street ambience under a run: a flat stereo bed (city, traffic). Empty list stops it.
func ambience(names: Array, volumes_db: Array = []) -> void:
	for a in _amb:
		var tw := create_tween()
		tw.tween_property(a, "volume_db", -60.0, 1.0)
		tw.tween_callback(a.queue_free)
	_amb.clear()
	for i in names.size():
		var a := AudioStreamPlayer.new()
		a.bus = "SFX"
		a.stream = stream(names[i])
		if a.stream == null:
			a.free()                 # a bed with no file yet: skip it instead of erroring
			continue
		a.volume_db = -50.0
		add_child(a)
		a.play(randf() * maxf(a.stream.get_length() - 1.0, 0.0))
		var tw2 := create_tween()
		tw2.tween_property(a, "volume_db", (float(volumes_db[i]) if i < volumes_db.size() else -12.0) + AMB_LIFT, 2.0)
		_amb.append(a)


func _free_player(pool: Array) -> Node:
	for p in pool:
		if not p.playing:
			return p
	return pool[0]


## Positional one-shot. min_gap stops machine-gun sounds from stacking into noise; gap_key
## (default: the name) lets each barrel of a twin gun keep its own gap, so both hits are heard.
func at(name: String, pos: Vector3, volume_db := 0.0, pitch_jitter := 0.06, min_gap := 0.0, pitch := 1.0, gap_key := "") -> void:
	_at(_pool3d, name, pos, volume_db, pitch_jitter, min_gap, pitch, gap_key)


## Same, on the Cars bus: a car's own drivetrain (gear clunks, backfires). Its own pool, so no
## player ever changes bus while it plays (see car_audio's signal-11 note).
func car_at(name: String, pos: Vector3, volume_db := 0.0, pitch_jitter := 0.06, min_gap := 0.0, pitch := 1.0) -> void:
	_at(_pool_car, name, pos, volume_db, pitch_jitter, min_gap, pitch)


func _at(pool: Array, name: String, pos: Vector3, volume_db: float, pitch_jitter: float, min_gap: float, pitch: float, gap_key := "") -> void:
	if not pos.is_finite():
		return
	var now := Time.get_ticks_msec() / 1000.0
	var gk := gap_key if gap_key != "" else name
	if min_gap > 0.0 and now - float(_last_play.get(gk, -10.0)) < min_gap:
		return
	_last_play[gk] = now
	var p: AudioStreamPlayer3D = _free_player(pool)
	p.stream = stream(_take(name))
	p.volume_db = volume_db
	p.pitch_scale = safe_pitch(pitch * (1.0 + randf_range(-pitch_jitter, pitch_jitter)))
	p.global_position = pos
	p.play()


## Flat (UI, radio, pickups).
## A pitch the mixer can always take: finite and inside 0.05-4 (see car_audio's signal-11 note).
static func safe_pitch(p: float) -> float:
	return clampf(p, 0.05, 4.0) if is_finite(p) else 1.0


func ui(name: String, volume_db := 0.0) -> void:
	var p: AudioStreamPlayer = _free_player(_pool2d)
	p.stream = stream(name)
	p.volume_db = volume_db
	p.pitch_scale = 1.0
	p.play()


func music(name: String, volume_db := -6.0) -> void:
	if name == _music_now:
		return
	_music_now = name
	var old := _music_a
	_music_a = _music_b
	_music_b = old
	if old.playing:
		var tw := create_tween()
		tw.tween_property(old, "volume_db", -60.0, 1.2)
		tw.tween_callback(old.stop)
	if _calm:
		var c := _calm
		_calm = null
		var tw3 := create_tween()
		tw3.tween_property(c, "volume_db", -60.0, 1.2)
		tw3.tween_callback(c.queue_free)
	_layered = false
	if name != "" and ResourceLoader.exists(DIR + name + "_calm.ogg"):
		_layered = true
		_layer_vol = volume_db
		_layer_fade = 0.0
		_heat = 0.0
		_heat_target = 0.0
		_calm = AudioStreamPlayer.new()
		_calm.bus = "Score"
		add_child(_calm)
		_calm.stream = stream(name + "_calm")
		_music_a.stream = stream(name)
		_layer_mix()
		_music_a.play()
		_calm.play()
		create_tween().tween_property(self, "_layer_fade", 1.0, 1.5)
		return
	if name != "":
		_music_a.stream = stream(name)
		_music_a.volume_db = -40.0
		_music_a.play()
		var tw2 := create_tween()
		tw2.tween_property(_music_a, "volume_db", volume_db, 1.5)


## A score cue from a stream that isn't one of ours by name (story cues, real-song slots in the
## dev build). Same crossfade as music(); `key` stops the same cue restarting.
func music_custom(key: String, s: AudioStream, volume_db := -6.0, loop := true, fade := 1.2) -> void:
	if key == _music_now:
		return
	music("", volume_db)
	_music_now = key
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = loop
	elif s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = loop
	_music_a.stream = s
	_music_a.volume_db = -40.0 if fade > 0.05 else volume_db
	_music_a.play()
	if fade > 0.05:
		create_tween().tween_property(_music_a, "volume_db", volume_db, fade)


## 0 = calm stem only, 1 = the full band. Rises fast, settles slowly.
func set_music_heat(h: float) -> void:
	_heat_target = clampf(h, 0.0, 1.0)


func _process(delta: float) -> void:
	if not _warm_queue.is_empty() or not _warm_busy.is_empty():
		_warm_step()
	if not _layered:
		return
	var rate := 0.9 if _heat_target > _heat else 0.18
	_heat = move_toward(_heat, _heat_target, delta * rate)
	_layer_mix()


func _layer_mix() -> void:
	var a := _heat * PI * 0.5
	_music_a.volume_db = _layer_vol + linear_to_db(maxf(_layer_fade * sin(a), 0.001))
	if _calm:
		_calm.volume_db = _layer_vol - 2.0 + linear_to_db(maxf(_layer_fade * cos(a), 0.001))


## A looping 3D player (a car's engine layers, tyres, siren on "Cars"; crowds on "SFX").
func loop_player(parent: Node3D, name: String, volume_db := 0.0, bus := "SFX") -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = bus
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP   # cars whoosh past
	p.unit_size = 10.0
	p.max_distance = 300.0
	p.volume_db = volume_db
	parent.add_child(p)
	p.stream = stream(name)
	p.play()
	return p
