extends Node
## Autoload "Sfx": the audio director (rebuilt from scratch 2026-12-10; docs/AUDIO_MIX.md).
##
## What it owns
##   Buses   Master (true-peak limiter only) <- five groups, one Opções slider each:
##             Music  <- Score (the game's cues), Radio (car radio, tapes)
##             Cars   <- PlayerCar (your engine, tyres, road, wind), Traffic (every other car)
##             SFX    <- Weapons, Impacts, World (beds, rain, crowds)
##             Voice  (radio calls, cutscene voice, extras clips)
##             UI     (menus, HUD beeps, the phone)
##           A slider moves only its group's fader. Nothing sits ahead of a fader.
##   Catalogue  core/sound_catalogue.gd says, per sound: bus, level trim, voice limit, priority,
##           distance and loop. Call sites ask by name and pass only a per-event offset (a harder
##           hit is louder); levels are balanced in one place.
##   Voices  fixed pools per bus. A full pool steals the oldest lower-priority voice, never slot 0;
##           a sound past its voice limit replaces its own oldest copy.
##   Loops   play only through an emitter that a node owns (emitter / loop_player), so they stop
##           when that node leaves. at() on a looped sound plays a one-shot copy of it. This is
##           the fix for "audio that stays playing after a mission is done" (playtest 2026-12-10).
##   Scopes  end_scope() fades and stops every positional one-shot and the street beds; runs and
##           story scenes call it on exit, and every scene change calls it too.
##   States  set_state(menu / hub / run / cutscene / debrief) sets per-group offsets with a short
##           fade. Ducking: voice on air takes Music -8 dB and World -4 dB; a close explosion takes
##           Music -4 dB for a moment.
##   Dynamics  Opções > Áudio > Faixa dinâmica: Cinema (full range) or Noite (a gentle master
##           compressor with make-up, for headphones and late play).

const _Cat := preload("res://core/sound_catalogue.gd")
const DIR := "res://audio/"

## Group buses and their children. Order matters: children are created after their parent.
const GROUPS := ["Music", "Cars", "SFX", "Voice", "UI"]
const CHILDREN := {"Score": "Music", "Radio": "Music", "PlayerCar": "Cars", "Traffic": "Cars",
	"Weapons": "SFX", "Impacts": "SFX", "World": "SFX"}
## Settings key of each group's slider.
const SLIDER := {"Music": "music_volume", "Cars": "car_volume", "SFX": "sfx_volume",
	"Voice": "voice_volume", "UI": "ui_volume"}

## The designed mix with every slider at 100 % (measured with tools/mix_probe.gd, docs/AUDIO_MIX.md).
## Measured 2026-12-10 (aterro_intercept, porto_cais, lapa_pega autoplay): run ~-18 LUFS on Master.
const TRIM := {"Master": 0.0, "Music": 5.0, "Cars": -13.0, "SFX": -12.0, "Voice": 0.0, "UI": -2.0,
	"Score": 0.0, "Radio": 0.0, "PlayerCar": 0.0, "Traffic": -1.0, "Weapons": 0.0, "Impacts": 2.0, "World": 8.0}
var trim := TRIM.duplicate()

## Per-state offsets (dB) on top of the trims, faded in over STATE_FADE seconds.
const STATES := {
	"menu": {"Music": 4.0},
	"hub": {"SFX": -2.0},
	"run": {"Music": -3.0},
	"cutscene": {"Cars": 5.0, "Music": -3.0, "World": 6.0},   # chase cars level with the score (measured, opening)
	"debrief": {"Cars": -30.0, "SFX": -30.0},
}
const STATE_FADE := 0.4

## Pool sizes per bus (positional one-shots). 58 voices in all: well under the counts that raced
## the mixer before the signal-11 fix (2026-12-08).
const POOLS := {"Weapons": 20, "Impacts": 14, "World": 8, "Traffic": 12, "PlayerCar": 4}
const FLAT_POOL := 8                ## UI, Voice cues and slider auditions

var state := "menu"
var _state_off := {}                ## bus -> current offset (dB), eased towards STATES[state]
var _ducks: Array = []              ## [bus, db, until_s]
var _pools := {}                    ## bus -> Array[AudioStreamPlayer3D]
var _flat: Array[AudioStreamPlayer] = []
var _streams := {}
var _once := {}                     ## looped streams copied for one-shot use
var _takes := {}
var _last_take := {}
var _exists := {}
var _last_play := {}
var _warned := {}
var _amb: Array[AudioStreamPlayer] = []
## Music: two players crossfade; a cue with a _calm stem plays both in sync (feel pass Phase 3).
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_now := ""
var _calm: AudioStreamPlayer
var _layered := false
var _layer_vol := -6.0
var _layer_fade := 0.0
var _heat := 0.0
var _heat_target := 0.0
## Freeze-frame fix (perf 2026-12-09): every file under audio/ loads on background threads from boot.
var _warm := {}
var _warm_queue: Array[String] = []
var _warm_busy: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	for bus in POOLS:
		var arr: Array = []
		for i in int(POOLS[bus]):
			var p := AudioStreamPlayer3D.new()
			p.bus = bus
			p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
			add_child(p)
			arr.append(p)
		_pools[bus] = arr
	for i in FLAT_POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "UI"
		add_child(p)
		_flat.append(p)
	_music_a = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	for m in [_music_a, _music_b]:
		m.bus = "Score"
		add_child(m)
	apply_volumes()
	get_tree().scene_changed.connect(func(): end_scope(0.25, 1.0))
	_warm_queue = _audio_files(DIR) + _audio_files(DIR + "radio/")


func _make_buses() -> void:
	# Start from Master alone and add groups before their children: Godot only lets a bus send to
	# a bus on its left, so the order is the routing. An old layout (e.g. the "Engines" bus) is gone.
	while AudioServer.bus_count > 1:
		AudioServer.remove_bus(AudioServer.bus_count - 1)
	for bus in GROUPS + CHILDREN.keys():
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, CHILDREN.get(bus, "Master"))
	# Master: a gentle compressor (bypassed in Cinema), then the true-peak limiter.
	var master := AudioServer.get_bus_index("Master")
	while AudioServer.get_bus_effect_count(master) > 0:
		AudioServer.remove_bus_effect(master, 0)
	var c := AudioEffectCompressor.new()
	c.threshold = -22.0
	c.ratio = 3.0
	c.attack_us = 8000.0
	c.release_ms = 250.0
	c.gain = 6.0
	AudioServer.add_bus_effect(master, c)
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -1.0
	AudioServer.add_bus_effect(master, lim)
	# The street's short slap on weapons and impacts only (beds carry their own space).
	for b in ["Weapons", "Impacts"]:
		var i := AudioServer.get_bus_index(b)
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.3
		rv.damping = 0.6
		rv.spread = 0.8
		rv.wet = 0.1
		rv.dry = 1.0
		rv.predelay_msec = 18.0
		AudioServer.add_bus_effect(i, rv)
	# The score steps out of the engines' way in a run (set_state("run")): less sub, a dip at 1-3 kHz.
	var score := AudioServer.get_bus_index("Score")
	var eq := AudioEffectEQ6.new()
	for b in MUSIC_RUN_EQ.size():
		eq.set_band_gain_db(b, MUSIC_RUN_EQ[b])
	AudioServer.add_bus_effect(score, eq)
	AudioServer.set_bus_effect_enabled(score, 0, false)

## EQ6 bands 32, 100, 320, 1k, 3.2k, 10k Hz (dB), on only during a run.
const MUSIC_RUN_EQ := [-4.0, -2.0, 0.0, -3.0, -2.0, 0.0]


# --- Volumes, states, ducking ---------------------------------------------------------------------

## Re-read the Opções sliders (0..1, 1 = the designed mix) and the dynamics setting.
func apply_volumes() -> void:
	var s: Dictionary = Game.settings
	var master := AudioServer.get_bus_index("Master")
	var mv := clampf(float(s.get("master_volume", 1.0)), 0.0, 1.0)
	AudioServer.set_bus_volume_db(master, linear_to_db(maxf(mv, 0.0001)))
	AudioServer.set_bus_mute(master, mv <= 0.001)
	AudioServer.set_bus_effect_enabled(master, 0, str(s.get("dynamics", "cinema")) == "noite")
	_apply_faders()


func slider(group: String) -> float:
	return clampf(float(Game.settings.get(SLIDER.get(group, ""), 1.0)), 0.0, 1.0)


func _apply_faders() -> void:
	for bus in GROUPS + CHILDREN.keys():
		var db := float(trim.get(bus, 0.0)) + float(_state_off.get(bus, 0.0)) + _duck_db(bus)
		var mute: bool = bus == "Score" and not score_on
		if bus in GROUPS:
			var v := slider(bus)
			db += linear_to_db(maxf(v, 0.0001))
			mute = v <= 0.001
		var i := AudioServer.get_bus_index(bus)
		AudioServer.set_bus_volume_db(i, db)
		AudioServer.set_bus_mute(i, mute)


## menu / hub / run / cutscene / debrief. Unknown names fall back to no offsets.
func set_state(s: String) -> void:
	state = s
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Score"), 0, s == "run")


## Kept for callers from before the rebuild: a run is on screen (or not).
func set_run_mix(on: bool) -> void:
	set_state("run" if on else "hub")


## Take `bus` down by `db` for `seconds` (eased in 0.15 s, out 0.6 s).
func duck(bus: String, db: float, seconds: float) -> void:
	_ducks.append([bus, db, Time.get_ticks_msec() / 1000.0 + seconds, 0.0])


## Radio chatter on screen: the music steps back for a moment.
func duck_music(seconds := 2.5, db := -6.0) -> void:
	duck("Music", db, seconds)


func _duck_db(bus: String) -> float:
	var out := 0.0
	for d in _ducks:
		if d[0] == bus:
			out += float(d[1]) * float(d[3])
	return out


func _ease_mix(delta: float) -> void:
	var want: Dictionary = STATES.get(state, {})
	for bus in GROUPS + CHILDREN.keys():
		var cur := float(_state_off.get(bus, 0.0))
		var w := float(want.get(bus, 0.0))
		_state_off[bus] = move_toward(cur, w, maxf(absf(w - cur), 1.0) * delta / STATE_FADE)
	var now := Time.get_ticks_msec() / 1000.0
	# Voice on air (a radio call, cutscene line): the music and the street make room.
	var vi := AudioServer.get_bus_index("Voice")
	if AudioServer.get_bus_peak_volume_left_db(vi, 0) > -45.0:
		_ducks.append(["Music", -8.0, now + 0.5, 1.0])
		_ducks.append(["World", -4.0, now + 0.5, 1.0])
	for i in range(_ducks.size() - 1, -1, -1):
		var d: Array = _ducks[i]
		if now < float(d[2]):
			d[3] = minf(1.0, float(d[3]) + delta / 0.15)
		else:
			d[3] = float(d[3]) - delta / 0.6
			if d[3] <= 0.0:
				_ducks.remove_at(i)
	# Two identical held ducks on one bus would double: keep the deepest per bus.
	var best := {}
	for d in _ducks:
		var k: String = d[0]
		if not best.has(k) or float(d[1]) * float(d[3]) < float(best[k][1]) * float(best[k][3]):
			best[k] = d
	_ducks = best.values()
	_apply_faders()


# --- Streams --------------------------------------------------------------------------------------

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


## The stream for `name`, looping exactly as the catalogue says (whole file, seam checked by
## tools/fix_loops.py).
func stream(name: String) -> AudioStream:
	if not _streams.has(name):
		var loop := _Cat.is_loop(name)
		var s: AudioStream = null
		if ResourceLoader.exists(DIR + name + ".ogg"):
			var o := load(DIR + name + ".ogg") as AudioStreamOggVorbis
			if o:
				o.loop = loop
			s = o
		elif ResourceLoader.exists(DIR + name + ".wav"):
			var w := load(DIR + name + ".wav") as AudioStreamWAV
			if w:
				if loop:
					w.loop_mode = AudioStreamWAV.LOOP_FORWARD
					w.loop_begin = 0
					w.loop_end = int(w.get_length() * w.mix_rate)
				else:
					w.loop_mode = AudioStreamWAV.LOOP_DISABLED
			s = w
		_streams[name] = s
	return _streams[name]


## A looped sound asked for as a one-shot: a copy with looping off, so it ends by itself.
func _one_shot_stream(name: String) -> AudioStream:
	if not _Cat.is_loop(name):
		return stream(name)
	if not _once.has(name):
		var s := stream(name)
		var c: AudioStream = s.duplicate() if s else null
		if c is AudioStreamWAV:
			(c as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
		elif c is AudioStreamOggVorbis:
			(c as AudioStreamOggVorbis).loop = false
		_once[name] = c
	return _once[name]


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
	var i := randi() % list.size()
	if i == int(_last_take.get(name, -1)):
		i = (i + 1 + randi() % (list.size() - 1)) % list.size()
	_last_take[name] = i
	return list[i]


## `name` if that sound exists, else `fallback`.
func alt(name: String, fallback: String) -> String:
	if not _exists.has(name):
		_exists[name] = ResourceLoader.exists(DIR + name + ".wav") or ResourceLoader.exists(DIR + name + ".ogg")
	return name if _exists[name] else fallback


## A pitch the mixer can always take: finite and inside 0.05-4 (car_audio's signal-11 note).
static func safe_pitch(p: float) -> float:
	return clampf(p, 0.05, 4.0) if is_finite(p) else 1.0


# --- One-shots ------------------------------------------------------------------------------------

## Positional one-shot. `volume_db` is this event's offset (a harder hit, a closer gun); the level
## itself comes from the catalogue. min_gap stops machine-gun sounds stacking into noise; gap_key
## (default: the name) lets each barrel of a twin gun keep its own gap.
func at(name: String, pos: Vector3, volume_db := 0.0, pitch_jitter := 0.06, min_gap := 0.0, pitch := 1.0, gap_key := "") -> void:
	_play3d(name, pos, volume_db, pitch_jitter, min_gap, pitch, gap_key, "")


## A car's own drivetrain and tyres (gear clunks, backfires, chirps): your car on PlayerCar,
## the rest on Traffic.
func car_at(name: String, pos: Vector3, volume_db := 0.0, pitch_jitter := 0.06, min_gap := 0.0, pitch := 1.0, own := false) -> void:
	_play3d(name, pos, volume_db, pitch_jitter, min_gap, pitch, "", "PlayerCar" if own else "Traffic")


func _play3d(name: String, pos: Vector3, volume_db: float, pitch_jitter: float, min_gap: float, pitch: float, gap_key: String, bus_override: String) -> void:
	if not pos.is_finite():
		return
	var e := _Cat.entry(name)
	if not _Cat.SOUNDS.has(name) and not _Cat.SOUNDS.has(_Cat._base(name)) and not _warned.has(name):
		_warned[name] = true
		push_warning("Sfx: '%s' is not in core/sound_catalogue.gd (plays on Impacts)" % name)
	var bus: String = bus_override if bus_override != "" else str(e.bus)
	if not _pools.has(bus):
		bus = "Impacts"
	var cam := _listener()
	var far := float(e.far)
	if cam and cam.global_position.distance_to(pos) > far:
		return                                   # out of earshot: don't spend a voice
	var now := Time.get_ticks_msec() / 1000.0
	var gk := gap_key if gap_key != "" else name
	if min_gap > 0.0 and now - float(_last_play.get(gk, -10.0)) < min_gap:
		return
	_last_play[gk] = now
	var prio := int(e.prio)
	var p := _voice(_pools[bus], name, int(e.voices), prio)
	if p == null:
		return
	_cancel_fade(p)
	p.stream = _one_shot_stream(_take(name))
	if p.stream == null:
		return
	p.volume_db = volume_db + float(e.gain)
	p.unit_size = float(e.near)
	p.max_distance = far
	p.pitch_scale = safe_pitch(pitch * (1.0 + randf_range(-pitch_jitter, pitch_jitter)))
	p.global_position = pos
	p.set_meta("snd", name)
	p.set_meta("prio", prio)
	p.set_meta("t", now)
	p.play()
	if name == "explosion" and cam and cam.global_position.distance_to(pos) < 60.0:
		duck("Music", -4.0, 1.2)


## A voice for a new sound: a free one; else this sound's own oldest copy when it is at its limit;
## else the oldest voice of a lower priority. null = drop the new sound (everything is busier).
func _voice(pool: Array, name: String, limit: int, prio: int) -> AudioStreamPlayer3D:
	var free: AudioStreamPlayer3D = null
	var same: Array = []
	var victim: AudioStreamPlayer3D = null
	for p in pool:
		if not p.playing:
			if free == null:
				free = p
			continue
		if p.get_meta("snd", "") == name:
			same.append(p)
		if int(p.get_meta("prio", 0)) <= prio:
			if victim == null or _older_or_lower(p, victim):
				victim = p
	if same.size() >= limit:
		same.sort_custom(func(a, b): return float(a.get_meta("t", 0.0)) < float(b.get_meta("t", 0.0)))
		return same[0]
	return free if free else victim


static func _older_or_lower(a: Node, b: Node) -> bool:
	var pa := int(a.get_meta("prio", 0))
	var pb := int(b.get_meta("prio", 0))
	if pa != pb:
		return pa < pb
	return float(a.get_meta("t", 0.0)) < float(b.get_meta("t", 0.0))


## GameRoot hands over its world SubViewport (the one that hears); the root viewport otherwise.
var listener_vp: Viewport

func _listener() -> Camera3D:
	var vp: Viewport = listener_vp if is_instance_valid(listener_vp) else get_viewport()
	return vp.get_camera_3d() if vp else null


## Flat cue (menus, HUD, phone, radio squelch). Plays on the catalogue's bus (UI or Voice).
func ui(name: String, volume_db := 0.0) -> void:
	var e := _Cat.entry(name)
	var bus := str(e.bus) if str(e.bus) in ["UI", "Voice", "World", "Impacts", "Weapons", "PlayerCar"] else "UI"
	_flat_play(name, volume_db + float(e.gain), bus)


func _flat_play(name: String, volume_db: float, bus: String) -> void:
	var p: AudioStreamPlayer = null
	for f in _flat:
		if not f.playing:
			p = f
			break
	if p == null:
		p = _flat[0]
		for f in _flat:
			if f.get_playback_position() > p.get_playback_position():
				p = f
	p.bus = bus
	_cancel_fade(p)
	p.stream = _one_shot_stream(_take(name))
	if p.stream == null:
		return
	p.volume_db = volume_db
	p.pitch_scale = 1.0
	p.play()


## Opções: a sample of the group whose slider just moved, so the change is heard at once.
const AUDITION := {"Cars": ["backfire", "PlayerCar", -4.0], "SFX": ["crash_heavy", "Impacts", -6.0],
	"Voice": ["radio_squelch", "Voice", -2.0], "UI": ["ui_click", "UI", 0.0]}

func audition(group: String) -> void:
	var a: Array = AUDITION.get(group, [])
	if a.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_play.get("audition", -10.0)) < 0.35:
		return
	_last_play["audition"] = now
	_flat_play(a[0], a[2], a[1])


func _cancel_fade(p: Node) -> void:
	if not p.has_meta("fade"):
		return
	var tw: Variant = p.get_meta("fade")
	if tw is Tween and (tw as Tween).is_valid():
		(tw as Tween).kill()
	p.remove_meta("fade")


## Stop every positional one-shot and the street beds, with a short fade. Runs, story scenes and
## every scene change call it, so nothing from a job follows the player into the debrief.
## `keep_newer` (s): beds started that recently stay (the new scene's _ready lays its beds before
## SceneTree.scene_changed fires).
func end_scope(fade := 0.25, keep_newer := 0.0) -> void:
	for bus in _pools:
		for p in _pools[bus]:
			if p.playing:
				_cancel_fade(p)
				var tw := create_tween()
				tw.tween_property(p, "volume_db", p.volume_db - 40.0, fade)
				tw.tween_callback(p.stop)
				p.set_meta("fade", tw)
	var now := Time.get_ticks_msec() / 1000.0
	var keep: Array[AudioStreamPlayer] = []
	for a in _amb:
		if now - float(a.get_meta("t0", 0.0)) < keep_newer:
			keep.append(a)
		else:
			var tw := create_tween()
			tw.tween_property(a, "volume_db", -60.0, maxf(fade, 0.05))
			tw.tween_callback(a.queue_free)
	_amb = keep


# --- Beds and emitters ----------------------------------------------------------------------------

## Street ambience under a run: flat stereo beds on World. `volumes_db` are each bed's offset.
## An empty list fades them out.
func ambience(names: Array, volumes_db: Array = []) -> void:
	for a in _amb:
		var tw := create_tween()
		tw.tween_property(a, "volume_db", -60.0, 1.0)
		tw.tween_callback(a.queue_free)
	_amb.clear()
	for i in names.size():
		var a := AudioStreamPlayer.new()
		a.bus = "World"
		a.stream = stream(names[i])
		if a.stream == null:
			a.free()
			continue
		a.volume_db = -50.0
		a.set_meta("t0", Time.get_ticks_msec() / 1000.0)
		add_child(a)
		a.play(randf() * maxf(a.stream.get_length() - 1.0, 0.0))
		var target := (float(volumes_db[i]) if i < volumes_db.size() else -12.0) + AMB_LIFT + float(_Cat.entry(names[i]).gain)
		create_tween().tween_property(a, "volume_db", target, 2.0)
		_amb.append(a)

## Bed callers keep their relative levels (city -14 day, sea -21, rain -13...); this lifts the
## set to the World reference (docs/AUDIO_MIX.md).
const AMB_LIFT := 12.0


## A looping positional player owned by `parent`: it stops and frees with it. The catalogue sets
## its bus and distance; `bus` overrides the bus (CarAudio puts your car on PlayerCar).
func emitter(parent: Node3D, name: String, volume_db := 0.0, bus := "") -> AudioStreamPlayer3D:
	var e := _Cat.entry(name)
	var p := AudioStreamPlayer3D.new()
	p.bus = bus if bus != "" else str(e.bus)
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.unit_size = float(e.near)
	p.max_distance = float(e.far)
	p.volume_db = volume_db + float(e.gain)
	parent.add_child(p)
	p.stream = stream(name)
	p.play()
	return p


## Old name for emitter(); the bus argument "Engines"/"Cars"/"SFX" from before the rebuild maps
## to the catalogue's bus.
func loop_player(parent: Node3D, name: String, volume_db := 0.0, bus := "") -> AudioStreamPlayer3D:
	if bus in ["Engines", "Cars", "SFX"]:
		bus = ""
	var p := emitter(parent, name, volume_db, bus)
	if p.bus == &"Traffic":
		p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	return p


# --- Music ----------------------------------------------------------------------------------------

## One piece of music at a time (Daniel 2026-12-10: two tracks played over each other). The score
## owns two players for a 1.2 s crossfade and nothing else; a third cue arriving mid-fade cuts the
## outgoing one at once. The car radio never mutes the Score bus itself: it calls set_score(), which
## _apply_faders() honours every frame (it used to unmute the bus under the radio each frame).
var score_on := true
var _calm_out: AudioStreamPlayer

func set_score(on: bool) -> void:
	score_on = on
	_apply_faders()


func _fade_out(p: AudioStreamPlayer, seconds: float) -> void:
	_cancel_fade(p)
	if not p.playing:
		return
	var tw := create_tween()
	tw.tween_property(p, "volume_db", -60.0, seconds)
	tw.tween_callback(p.stop)
	p.set_meta("fade", tw)


## Stop the outgoing pair hard and fade the current one out; the score slot is then free.
func _score_clear(fade: float) -> void:
	_cancel_fade(_music_b)
	_music_b.stop()                                  # a cue still fading from the last switch
	if is_instance_valid(_calm_out):
		_calm_out.queue_free()
	_calm_out = null
	var old := _music_a
	_music_a = _music_b
	_music_b = old
	_fade_out(old, fade)
	if _calm:
		_calm_out = _calm
		_calm = null
		var tw3 := create_tween()
		tw3.tween_property(_calm_out, "volume_db", -60.0, fade)
		tw3.tween_callback(_calm_out.queue_free)
	_layered = false


func music(name: String, volume_db := -6.0) -> void:
	if name == _music_now:
		return
	_music_now = name
	_score_clear(1.2)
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
		var tw := create_tween()
		tw.tween_property(_music_a, "volume_db", volume_db, 1.5)
		_music_a.set_meta("fade", tw)


## A score cue from a stream that isn't one of ours by name (story cues). Same crossfade as
## music(); `key` stops the same cue restarting.
func music_custom(key: String, s: AudioStream, volume_db := -6.0, loop := true, fade := 1.2) -> void:
	if key == _music_now:
		return
	_music_now = key
	_score_clear(maxf(fade, 0.3))
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = loop
	_music_a.stream = s
	_music_a.volume_db = -40.0 if fade > 0.05 else volume_db
	_music_a.play()
	if fade > 0.05:
		var tw := create_tween()
		tw.tween_property(_music_a, "volume_db", volume_db, fade)
		_music_a.set_meta("fade", tw)


## How many music voices are sounding (score players, calm stems, radio): a test hook.
func music_voices() -> Array:
	var out: Array = []
	for p in [_music_a, _music_b, _calm]:
		if p and p.playing and p.volume_db > -35.0:
			out.append(str(p.stream.resource_path if p.stream else "?"))
	return out


## 0 = calm stem only, 1 = the full band. Rises fast, settles slowly.
func set_music_heat(h: float) -> void:
	_heat_target = clampf(h, 0.0, 1.0)


func _layer_mix() -> void:
	var a := _heat * PI * 0.5
	_music_a.volume_db = _layer_vol + linear_to_db(maxf(_layer_fade * sin(a), 0.001))
	if _calm:
		_calm.volume_db = _layer_vol - 2.0 + linear_to_db(maxf(_layer_fade * cos(a), 0.001))


func _process(delta: float) -> void:
	if not _warm_queue.is_empty() or not _warm_busy.is_empty():
		_warm_step()
	_ease_mix(delta)
	if _layered:
		var rate := 0.9 if _heat_target > _heat else 0.18
		_heat = move_toward(_heat, _heat_target, delta * rate)
		_layer_mix()


## Live voices right now (the --audio-report and tests read it).
func live_voices() -> Dictionary:
	var out := {}
	for bus in _pools:
		var n := 0
		for p in _pools[bus]:
			n += int(p.playing)
		out[bus] = n
	var f := 0
	for p in _flat:
		f += int(p.playing)
	out["flat"] = f
	out["beds"] = _amb.size()
	return out
