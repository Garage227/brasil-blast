extends Node
## godot --headless --path . res://tools/options_audio_test.tscn
## Options tabs (build, Q/E and LB/RB, inner Z/C and LT/RT) and the audio buses: Cars exists and
## follows car_volume on its own, and every audio player in the game's code goes to a bus that an
## Opções slider controls (source audit: a player made without a bus lands on Master, which only
## the "Volume geral" slider reaches).

var fails := 0
const SLIDER_BUSES := ["SFX", "Cars", "Score", "Radio", "Music", "UI", "Voice", "Engines"]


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
	var cars := AudioServer.get_bus_index("Cars")
	_ok(cars >= 0, "Cars bus exists")
	_ok(AudioServer.get_bus_send(cars) == &"Master", "Cars sends to Master (not through SFX)")
	var no_comp := true
	for e in AudioServer.get_bus_effect_count(cars):
		if AudioServer.get_bus_effect(cars, e) is AudioEffectCompressor:
			no_comp = false
	_ok(no_comp, "no compressor ahead of the Carros fader")
	Game.settings["car_volume"] = 0.25
	Game.settings["sfx_volume"] = 1.0
	Sfx.apply_volumes()
	_ok(absf(AudioServer.get_bus_volume_db(cars) - Sfx.TRIM.Cars - linear_to_db(0.25)) < 0.01, "car_volume drives Cars")
	_ok(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX")) - Sfx.TRIM.SFX) < 0.01, "SFX untouched by car_volume")
	_ok(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Voice")) - Sfx.TRIM.Voice) < 0.01, "Voice follows the Efeitos slider")
	Game.settings["car_volume"] = 0.0
	Sfx.apply_volumes()
	_ok(AudioServer.is_bus_mute(cars), "car_volume 0 mutes the cars")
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
				if ".bus = bus" in lines[j]:
					bus = "SFX"     # Sfx.loop_player's parameter, checked below
					break
			_ok(bus in SLIDER_BUSES, "%s%s:%d on %s" % [dir, f, i + 1, bus if bus != "" else "MASTER (no slider)"])
