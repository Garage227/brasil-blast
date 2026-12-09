extends Node
## Frame grabs of a cine-mode cutscene (the opening): plays the beat in real time and saves a
## picture every --every seconds of the music clock, named by time, plus a contact sheet list.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1920x1080x24" \
##     godot --resolution 1720x720 res://tools/cine_shots.tscn -- --beat=abertura_akira --out=/tmp/cine --every=1.0
## With Godot's movie writer (--write-movie out.avi --fixed-fps 30) it records the whole cut.

var beat := "abertura_akira"
var out := "/tmp/cine"
var every := 1.0
var at := PackedFloat32Array()
var prebuild := ""           ## --prebuild=aterro:night,lapa:night : build (and warm-draw) stages first, as cine mode does
var shot := ""                ## --shot="district=aterro tod=night cam=passenger chase=... " : one shot alone


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--beat="):
			beat = a.substr(7)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--every="):
			every = float(a.substr(8))
		elif a.begins_with("--prebuild="):
			prebuild = a.substr(11)
		elif a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--at="):
			for x in a.substr(5).split(",", false):
				at.append(float(x))
	Game.save_path = "user://save_cine_shots.json"
	Game.reset_new_game()
	Story.repeat_seen = true
	DirAccess.make_dir_recursive_absolute(out)
	if shot != "":
		await _one_shot()
		return
	var done := [false]
	var p: Node = Story.play_beat(beat, self, func(): done[0] = true)
	if p == null:
		print("no beat ", beat)
		get_tree().quit(1)
		return
	var next := 0.0
	var i := 0
	while not done[0]:
		await get_tree().process_frame
		var clock: float = p._now() if p.get("_clock0") != null and int(p._clock0) >= 0 else -1.0
		if clock < 0.0:
			continue
		var due := clock >= next if at.is_empty() else (i < at.size() and clock >= at[i])
		if due and every > 0.0:
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png(out.path_join("t%05.1f.png" % clock))
			i += 1
			next = clock + every
			if not at.is_empty() and i >= at.size():
				every = 0.0
	print("CINE SHOTS done: %d frames" % i)
	get_tree().quit()


func _one_shot() -> void:
	var kv: Dictionary = StoryParser.split_args(shot).kv
	var dur := float(kv.get("dur", 6.0))
	kv["dur"] = dur
	var st := StoryStage.new()
	get_tree().root.add_child.call_deferred(st)
	await get_tree().process_frame
	await get_tree().process_frame
	if prebuild != "":
		st.prebuild(prebuild)
	st.setup(kv)
	var t := 0.0                 # summed frame time, so --fixed-fps 30 gives true shot time on slow GPUs
	var times := at if not at.is_empty() else PackedFloat32Array([0.5, dur * 0.5, dur - 0.3])
	var i := 0
	while i < times.size():
		await get_tree().process_frame
		t += get_process_delta_time()
		if t >= times[i]:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out.path_join("s%02d_%04.1f.png" % [i, t]))
			i += 1
	print("CINE SHOTS one shot: %d frames" % i)
	get_tree().quit()
