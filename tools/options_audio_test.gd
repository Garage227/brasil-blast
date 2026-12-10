extends Node
## godot --headless --path . res://tools/options_audio_test.tscn
## Options tabs (six sliders: each moves only its own group, 0 % mutes, nothing above 100 %;
## Faixa dinâmica; Sfx.at() never loops; end_scope() leaves no voice) and (build, Q/E and LB/RB, inner Z/C and LT/RT) and the audio buses: Cars exists and
## follows car_volume on its own, and every audio player in the game's code goes to a bus that an
## Opções slider controls (source audit: a player made without a bus lands on Master, which only
## the "Volume geral" slider reaches).

var fails := 0
var SLIDER_BUSES: Array = Sfx.GROUPS + Sfx.CHILDREN.keys()


func _ok(cond: bool, what: String) -> void:
	print(("  ok   " if cond else "  FAIL ") + what)
	if not cond:
		fails += 1


func _key(k: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = k
	ev.pressed = true
	Input.parse_input_event(ev)


func _trigger(axis: int, v: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = v
	Input.parse_input_event(ev)


func _ready() -> void:
	var saved: Dictionary = Game.settings.duplicate(true)
	print("Buses:")
	for b in Sfx.GROUPS:
		_ok(AudioServer.get_bus_index(b) > 0 and AudioServer.get_bus_send(AudioServer.get_bus_index(b)) == &"Master", "%s -> Master" % b)
	for b in Sfx.CHILDREN:
		var i := AudioServer.get_bus_index(b)
		var parent := AudioServer.get_bus_index(Sfx.CHILDREN[b])
		_ok(i > parent and AudioServer.get_bus_send(i) == StringName(Sfx.CHILDREN[b]), "%s -> %s (right of it)" % [b, Sfx.CHILDREN[b]])
	_ok(AudioServer.get_bus_index("Engines") < 0, "old Engines bus gone")
	for b in Sfx.GROUPS + Sfx.CHILDREN.keys():
		var i := AudioServer.get_bus_index(b)
		for e in AudioServer.get_bus_effect_count(i):
			_ok(not AudioServer.get_bus_effect(i, e) is AudioEffectCompressor, "no compressor ahead of the %s fader" % b)
	print("Sliders:")
	for k in Sfx.SLIDER.values() + ["master_volume"]:
		Game.settings[k] = 1.0
	Game.settings["dynamics"] = "cinema"
	Sfx.apply_volumes()
	var full := {}
	for b in Sfx.GROUPS + ["Master"]:
		full[b] = AudioServer.get_bus_volume_db(AudioServer.get_bus_index(b))
	for g in Sfx.SLIDER:
		var key: String = Sfx.SLIDER[g]
		Game.settings[key] = 0.25
		Sfx.apply_volumes()
		var ok := true
		for b in Sfx.GROUPS:
			var want: float = full[b] + (linear_to_db(0.25) if b == g else 0.0)
			ok = ok and absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(b)) - want) < 0.05
		_ok(ok, "%s at 25%% moves %s by -12 dB and nothing else" % [key, g])
		Game.settings[key] = 0.0
		Sfx.apply_volumes()
		_ok(AudioServer.is_bus_mute(AudioServer.get_bus_index(g)), "%s at 0%% mutes %s" % [key, g])
		Game.settings[key] = 1.5
		Sfx.apply_volumes()
		_ok(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(g)) - full[g]) < 0.05, "%s above 100%% clamps to the designed mix" % key)
		Game.settings[key] = 1.0
		Sfx.apply_volumes()
	Game.settings["master_volume"] = 0.5
	Sfx.apply_volumes()
	_ok(absf(AudioServer.get_bus_volume_db(0) - linear_to_db(0.5)) < 0.05, "Volume geral 50% = -6 dB on Master")
	Game.settings["master_volume"] = 0.0
	Sfx.apply_volumes()
	_ok(AudioServer.is_bus_mute(0), "Volume geral 0% mutes")
	Game.settings["master_volume"] = 1.0
	Game.settings["dynamics"] = "noite"
	Sfx.apply_volumes()
	_ok(AudioServer.is_bus_effect_enabled(0, 0), "Noite turns the Master compressor on")
	Game.settings["dynamics"] = "cinema"
	Sfx.apply_volumes()
	_ok(not AudioServer.is_bus_effect_enabled(0, 0), "Cinema leaves it off")
	print("Music:")
	Sfx.music("music_pega")
	Sfx.music("music_chefe")
	Sfx.music_custom("story:x", Sfx.stream("music_oficina"))
	Sfx.music("music_menu")
	await get_tree().create_timer(2.0).timeout
	_ok(Sfx.music_voices().size() == 1, "four fast cue changes leave one track sounding %s" % [Sfx.music_voices()])
	CarRadio.set_source("suingue", true)
	await get_tree().create_timer(0.3).timeout
	_ok(AudioServer.is_bus_mute(AudioServer.get_bus_index("Score")), "a radio station silences the score (and stays so after the mixer runs)")
	CarRadio.set_source("trilha", true)
	await get_tree().process_frame
	_ok(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Score")), "Trilha brings the score back")
	_ok(not "colecao" in CarRadio.DIAL, "no mp3 collection on the dial")
	Sfx.music("")
	print("Lifecycle:")
	for n in ["wind", "tyre_skid", "siren", "explosion", "mg_shot"]:
		Sfx.at(n, Vector3.ZERO)
	await get_tree().process_frame
	var lv: Dictionary = Sfx.live_voices()
	var playing := 0
	for b in lv:
		playing += int(lv[b])
	_ok(playing > 0, "one-shots play (%d)" % playing)
	var loops_ok := true
	for b in Sfx._pools:
		for pl in Sfx._pools[b]:
			if pl.playing and pl.stream is AudioStreamWAV and (pl.stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED:
				loops_ok = false
	_ok(loops_ok, "Sfx.at() never plays a looping stream from the pool")
	Sfx.end_scope(0.1)
	await get_tree().create_timer(0.3).timeout
	lv = Sfx.live_voices()
	var left := 0
	for b in Sfx._pools:
		left += int(lv[b])
	_ok(left == 0, "end_scope() stops every pool voice (%d left)" % left)
	print("Audit:")
	_audit("res://")
	print("Tabs:")
	var op := OptionsPanel.new()
	add_child(op)
	await get_tree().process_frame
	for t in OptionsPanel.TABS:
		op.tab = t[0]
		op._build()
		await get_tree().process_frame
		_ok(op.get_child_count() > 2, "tab %s builds (%d rows)" % [t[0], op.get_child_count()])
	op.tab = "video"
	op._build()
	await get_tree().process_frame
	_ok(_has_text(op, "3440×1440"), "Vídeo lists 3440×1440")
	_ok(_has_text(op, "Tela cheia sem borda"), "Vídeo has the window modes")
	_key(KEY_E)
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(op.tab == "audio", "E opens Áudio")
	_ok(_has_text(op, "Carros  "), "Áudio has the Carros slider")
	_key(KEY_Q)
	await get_tree().process_frame
	_key(KEY_Q)
	await get_tree().process_frame
	_ok(op.tab == "controles", "Q wraps to Controles")
	op.inner = true
	_key(KEY_E)
	await get_tree().process_frame
	_ok(op.tab == "controles", "inner: E left to the hub")
	_key(KEY_C)
	await get_tree().process_frame
	_ok(op.tab == "video", "inner: C next tab")
	_trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await get_tree().process_frame
	_trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await get_tree().process_frame
	_ok(op.tab == "audio", "RT steps once per pull")
	_trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_trigger(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await get_tree().process_frame
	_ok(op.tab == "video", "LT back")
	op.queue_free()
	Game.settings = saved
	Sfx.apply_volumes()
	print("OPTIONS_AUDIO_TEST ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	get_tree().quit(1 if fails else 0)


func _has_text(n: Node, t: String) -> bool:
	if (n is Label or n is Button) and t in n.text:
		return true
	for c in n.get_children():
		if _has_text(c, t):
			return true
	return false


## Every "AudioStreamPlayer*.new()" / VideoStreamPlayer gets a .bus on a slider bus within a few
## lines; loop_player calls on "Cars" or the SFX default.
func _audit(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for sub in d.get_directories():
		if sub.begins_with(".") or sub in ["tools", "addons", "lookdev"]:
			continue
		_audit(dir + sub + "/")
	for f in d.get_files():
		if not f.ends_with(".gd"):
			continue
		var lines := FileAccess.get_file_as_string(dir + f).split("\n")
		for i in lines.size():
			var l: String = lines[i]
			if not ("StreamPlayer.new()" in l or "StreamPlayer3D.new()" in l):
				continue
			var bus := ""
			for j in range(i, mini(i + 8, lines.size())):
				var m := RegEx.create_from_string("\\.bus = (?:&)?\"(\\w+)\"").search(lines[j])
				if m:
					bus = m.get_string(1)
					break
				if ".bus = bus" in lines[j] or ".bus = str(" in lines[j] or ".bus = e.bus" in lines[j]:
					bus = "SFX"     # Sfx's own players take the catalogue bus
					break
			_ok(bus in SLIDER_BUSES, "%s%s:%d on %s" % [dir, f, i + 1, bus if bus != "" else "MASTER (no slider)"])
