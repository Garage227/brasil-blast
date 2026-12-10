extends SceneTree
## Mix meter (audio rebuild 2026-12-10). Plays a scene with the real mixer running (headless works:
## the dummy driver still mixes in real time) and measures what every bus sends toward Master.
##   godot --headless -s res://tools/mix_probe.gd -- --scene=res://mission/run.tscn --job=porto_cais --autoplay
##        [--secs=90] [--set=k=v;k=v] [--trim=Bus=dB;Bus=dB] [--dump=/tmp/mix] [--after=8]
## Each bus gets an AudioEffectCapture at the END of its effect chain, which Godot reads before the
## bus fader: the meter adds the bus fader (and its group's fader for a child bus) to show what reaches
## Master. Master reads after the limiter (= what the player hears, before "Volume geral").
## --dump writes a mono float32 file per bus (<dir>/<Bus>.f32, 44.1 kHz, gains included) for
## tools/loudness.py, which gives BS.1770 LUFS (integrated, short-term max, loudness range).
## When the run scene leaves (debrief), the probe keeps listening --after seconds and reports every
## voice and bus still sounding: the leak check (nothing from a job may follow the player out).

var BUSES: Array = []
var caps := {}
var acc := {}          ## bus -> [sum_sq, n, peak]
var hist := {}         ## bus -> Array of [rms_db, peak_db]
var dumps := {}        ## bus -> FileAccess
var t := 0.0
var win := 0.0
var secs := 90.0
var after := 8.0
var dump_dir := ""
var first_scene: Node
var left_at := -1.0
var leak := {}         ## bus -> loudest RMS after the run left


func _initialize() -> void:
	var scene := "res://tools/loop_test.tscn"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene = a.substr(8)
		elif a.begins_with("--secs="):
			secs = float(a.substr(7))
		elif a.begins_with("--after="):
			after = float(a.substr(8))
		elif a.begins_with("--dump="):
			dump_dir = a.substr(7)
	_setup.call_deferred(scene)


## Autoloads (Game, Sfx: they make the buses) join the tree after _initialize.
func _setup(scene: String) -> void:
	var sfx := root.get_node("Sfx")
	var game := root.get_node("Game")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--set="):
			for kv in a.substr(6).split(";"):
				var p := kv.split("=")
				if p.size() == 2:
					game.settings[p[0]] = float(p[1]) if p[1].is_valid_float() else p[1]
		elif a.begins_with("--job="):
			game.reset_new_game()
			game.current_job = a.substr(6)
		elif a.begins_with("--trim="):
			for kv in a.substr(7).split(";"):
				var p := kv.split("=")
				if p.size() == 2:
					sfx.trim[p[0]] = float(p[1])
	sfx.apply_volumes()
	BUSES = ["Master"] + sfx.GROUPS + sfx.CHILDREN.keys()
	if dump_dir != "":
		DirAccess.make_dir_recursive_absolute(dump_dir)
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
		if dump_dir != "":
			dumps[b] = FileAccess.open(dump_dir.path_join(b + ".f32"), FileAccess.WRITE)
	change_scene_to_file(scene)


## dB this bus's capture must be raised by to read as "what reaches Master".
func _gain(b: String) -> float:
	if b == "Master":
		return 0.0
	var sfx := root.get_node("Sfx")
	var g := AudioServer.get_bus_volume_db(AudioServer.get_bus_index(b))
	if sfx.CHILDREN.has(b):
		g += AudioServer.get_bus_volume_db(AudioServer.get_bus_index(sfx.CHILDREN[b]))
	return g


func _process(delta: float) -> bool:
	t += delta
	win += delta
	if first_scene == null and current_scene:
		first_scene = current_scene
	elif left_at < 0.0 and first_scene and current_scene != first_scene:
		left_at = t
		print("PROBE scene left at t=%.1f -> %s" % [t, current_scene.scene_file_path if current_scene else "?"])
	for b in caps:
		var c: AudioEffectCapture = caps[b]
		var n := c.get_frames_available()
		if n <= 0:
			continue
		var f := c.get_buffer(n)
		var a: Array = acc[b]
		var lin := db_to_linear(_gain(b))
		var mono := PackedFloat32Array()
		if dumps.has(b):
			mono.resize(f.size())
		var k := 0
		for v in f:
			a[0] += (v.x * v.x + v.y * v.y) * 0.5
			a[2] = maxf(a[2], maxf(absf(v.x), absf(v.y)))
			if dumps.has(b):
				mono[k] = (v.x + v.y) * 0.5 * lin
				k += 1
		a[1] += f.size()
		if dumps.has(b):
			dumps[b].store_buffer(mono.to_byte_array())
	if win >= 0.5:
		win = 0.0
		var line := "MIX t=%5.1f" % t
		for b in caps:
			var a: Array = acc[b]
			var g := _gain(b)
			var rms := linear_to_db(sqrt(a[0] / maxf(a[1], 1))) + g if a[1] > 0 and a[0] > 0 else -99.0
			var pk := linear_to_db(a[2]) + g if a[2] > 0 else -99.0
			hist[b].append([rms, pk, left_at >= 0.0])
			if left_at >= 0.0 and t - left_at > 1.5 and b != "Master" and b not in ["Music", "Score", "Radio", "UI"]:
				leak[b] = maxf(float(leak.get(b, -99.0)), rms)
			line += " | %s %5.1f/%5.1f" % [b, rms, pk]
			acc[b] = [0.0, 0, 0.0]
		print(line)
		if (left_at >= 0.0 and "--list" in OS.get_cmdline_user_args()) or "--listall" in OS.get_cmdline_user_args():
			for n in root.find_children("*", "", true, false):
				if (n is AudioStreamPlayer or n is AudioStreamPlayer3D) and n.playing:
					print("  PLAYING t=%.1f %s bus=%s %s vol=%.0f" % [t, str(n.get_path()).right(70), n.bus, n.stream.resource_path.get_file() if n.stream else "?", n.volume_db])
	if t > secs or (left_at >= 0.0 and t - left_at > after):
		_summary()
		quit()
	return false


var _done := false

func _finalize() -> void:
	if not _done:
		_summary()


func _summary() -> void:
	_done = true
	for b in dumps:
		dumps[b].close()
	print("=== MIX SUMMARY (dBFS RMS / peak, what each bus sends toward Master, during the run) ===")
	for b in hist:
		var on: Array = hist[b].filter(func(h): return h[0] > -60.0 and not h[2])
		var all_run: Array = hist[b].filter(func(h): return not h[2])
		if on.is_empty():
			print("  %-9s silent" % b)
			continue
		var r: Array = on.map(func(h): return h[0])
		r.sort()
		var pk: float = on.map(func(h): return h[1]).max()
		var hot := 0
		for h in on:
			if h[1] > -1.5:
				hot += 1
		print("  %-9s active %3d%%  median %6.1f  p90 %6.1f  max peak %5.1f  limiter hits %d%%" % [b, 100 * on.size() / maxi(all_run.size(), 1), r[r.size() / 2], r[int(r.size() * 0.9)], pk, 100 * hot / on.size()])
	if left_at >= 0.0:
		var bad: Array = []
		for b in leak:
			if float(leak[b]) > -60.0:
				bad.append("%s %.1f" % [b, leak[b]])
		var lv: Dictionary = root.get_node("Sfx").live_voices()
		var still: Array = []
		for n in root.find_children("*", "", true, false):
			if (n is AudioStreamPlayer or n is AudioStreamPlayer3D or n is AudioStreamPlayer2D) and n.playing and str(n.bus) not in ["Score", "Radio", "UI"] and not "/Cutscene_" in str(n.get_path()):
				still.append("%s bus=%s stream=%s" % [n.get_path(), n.bus, n.stream.resource_path if n.stream else "?"])
		print("=== LEAK CHECK after the run: %s (buses still sounding: %s; story-scene beds excluded) ===" % ["CLEAN" if still.is_empty() else "LEAK", ", ".join(bad) if bad else "none"])
		for l in still:
			print("  still playing: " + l)
	else:
		print("=== LEAK CHECK skipped: the scene never left within --secs ===")
