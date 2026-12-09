extends SceneTree
## Mix meter (audio review 2026-12-09). Plays a scene with the real mixer running (headless works:
## the dummy driver still mixes) and logs short-term loudness for every bus.
##   godot --headless -s res://tools/mix_probe.gd -- --scene=res://tools/loop_test.tscn [--only=aterro_intercept]
##        [--secs=60] [--set=k=v;k=v]   (settings overrides, e.g. sfx_volume=0.4;car_volume=1.0)
## Each bus gets an AudioEffectCapture at the END of its effect chain. Godot applies a bus's fader
## after its effects, so a group bus reads pre-fader; the meter adds the fader gain back to give what
## that group sends into Master. Master reads after the limiter (= what the player hears, before
## the "Volume geral" fader).
## Prints: MIX t | per bus: RMS dBFS over 0.5 s / peak dBFS. At exit, a summary per bus: median and
## 90th-percentile RMS of the windows where the bus was active (> -60 dBFS), max peak, and the
## share of Master windows whose peak hit the limiter ceiling (> -1.5 dBFS).

const BUSES := ["Master", "Music", "Score", "Radio", "SFX", "Cars", "UI", "Voice", "Engines", "PlayerCar"]
var caps := {}
var acc := {}          ## bus -> [sum_sq, n, peak]
var hist := {}         ## bus -> Array of [rms_db, peak_db]
var t := 0.0
var win := 0.0
var secs := 90.0


func _initialize() -> void:
	var scene := "res://tools/loop_test.tscn"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene = a.substr(8)
		elif a.begins_with("--secs="):
			secs = float(a.substr(7))
	_setup.call_deferred(scene)


## Autoloads (Game, Sfx: they make the buses) join the tree after _initialize.
func _setup(scene: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--set="):
			for kv in a.substr(6).split(";"):
				var p := kv.split("=")
				if p.size() == 2:
					root.get_node("Game").settings[p[0]] = float(p[1]) if p[1].is_valid_float() else p[1]
		elif a.begins_with("--job="):        # the real flow: --scene=res://mission/run.tscn --job=id --autoplay
			root.get_node("Game").reset_new_game()
			root.get_node("Game").current_job = a.substr(6)
		elif a.begins_with("--trim="):       # --trim=Cars=-6;Music=4: try a balance without editing sfx.gd
			for kv in a.substr(7).split(";"):
				var p := kv.split("=")
				if p.size() == 2:
					root.get_node("Sfx").trim[p[0]] = float(p[1])
	root.get_node("Sfx").apply_volumes()
	# Probe-only bus: the player's own engine loops are moved here (same EQ as Engines, sends to Cars),
	# so the player's engine shows on its own line.
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.bus_count - 1, "PlayerCar")
	AudioServer.set_bus_send(AudioServer.bus_count - 1, "Cars")
	var eng := AudioServer.get_bus_index("Engines")
	if eng >= 0 and AudioServer.get_bus_effect_count(eng) > 0:
		AudioServer.add_bus_effect(AudioServer.bus_count - 1, AudioServer.get_bus_effect(eng, 0).duplicate())
	for b in BUSES:
		var i := AudioServer.get_bus_index(b)
		if i < 0:
			continue
		var c := AudioEffectCapture.new()
		c.buffer_length = 0.5
		AudioServer.add_bus_effect(i, c, -1)
		caps[b] = c
		acc[b] = [0.0, 0, 0.0]
		hist[b] = []
	change_scene_to_file(scene)


func _process(delta: float) -> bool:
	t += delta
	win += delta
	for b in caps:
		var c: AudioEffectCapture = caps[b]
		var n := c.get_frames_available()
		if n <= 0:
			continue
		var f := c.get_buffer(n)
		var a: Array = acc[b]
		for v in f:
			var m := maxf(absf(v.x), absf(v.y))
			a[0] += (v.x * v.x + v.y * v.y) * 0.5
			a[2] = maxf(a[2], m)
		a[1] += f.size()
	if win >= 0.5:
		win = 0.0
		for ca in root.find_children("CarAudio", "", true, false):
			if ca.get("vehicle") and ca.vehicle.team == 0:
				for pl in ca.get_children():
					if pl is AudioStreamPlayer3D and pl.bus == &"Engines":
						pl.bus = &"PlayerCar"
		var line := "MIX t=%5.1f" % t
		for b in caps:
			var a: Array = acc[b]
			var g := 0.0 if b == "Master" else AudioServer.get_bus_volume_db(AudioServer.get_bus_index(b))
			if b == "PlayerCar" or b == "Engines":
				g += AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Cars"))
			var rms := linear_to_db(sqrt(a[0] / maxf(a[1], 1))) + g if a[1] > 0 and a[0] > 0 else -99.0
			var pk := linear_to_db(a[2]) + g if a[2] > 0 else -99.0
			hist[b].append([rms, pk])
			line += " | %s %5.1f/%5.1f" % [b, rms, pk]
			acc[b] = [0.0, 0, 0.0]
		print(line)
	if t > secs:
		_summary()
		quit()
	return false


var _done := false

func _finalize() -> void:
	if not _done:
		_summary()


func _summary() -> void:
	_done = true
	print("=== MIX SUMMARY (dBFS, group buses post-fader into Master) ===")
	for b in hist:
		var on: Array = hist[b].filter(func(h): return h[0] > -60.0)
		if on.is_empty():
			print("  %-7s silent" % b)
			continue
		var r: Array = on.map(func(h): return h[0])
		r.sort()
		var pk: float = on.map(func(h): return h[1]).max()
		var hot := 0
		for h in on:
			if h[1] > -1.5:
				hot += 1
		print("  %-7s active %3d%%  median %6.1f  p90 %6.1f  max peak %5.1f  limiter hits %d%%" % [b, 100 * on.size() / maxi(hist[b].size(), 1), r[r.size() / 2], r[int(r.size() * 0.9)], pk, 100 * hot / on.size()])
