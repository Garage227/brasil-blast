extends SceneTree
## Music overlap probe (Daniel 2026-12-10: "radio still playing ... or something is playing"). Goes
## hub -> run with a radio source and prints, every second, every Score/Radio/Voice player that is
## sounding, the Score mute flag and the radio's source, so two music sources at once show up.
##   godot --headless -s res://tools/music_overlap_probe.gd -- --source=suingue --job=aterro_intercept
var t := 0.0
var win := 0.0
var src := "suingue"
var job := "aterro_intercept"
var phase := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--source="):
			src = a.substr(9)
		elif a.begins_with("--job="):
			job = a.substr(6)
	_go.call_deferred()


func _go() -> void:
	root.get_node("Game").reset_new_game()
	change_scene_to_file("res://ui/hub.tscn")


func _process(delta: float) -> bool:
	t += delta
	win += delta
	if phase == 0 and t > 2.0:
		phase = 1
		root.get_node("CarRadio").set_source(src)
	if phase == 1 and t > 10.0:
		phase = 2
		root.get_node("Game").current_job = job
		change_scene_to_file("res://mission/run.tscn")
	if win >= 1.0:
		win = 0.0
		var on: Array = []
		for n in root.find_children("*", "", true, false):
			if (n is AudioStreamPlayer) and n.playing and str(n.bus) in ["Score", "Radio", "Voice"]:
				on.append("%s:%s@%.0f" % [n.bus, n.stream.resource_path.get_file() if n.stream else "?", n.volume_db])
		print("MUSIC t=%4.0f phase %d src %s score_muted %s | %s" % [t, phase, root.get_node("CarRadio").source,
			AudioServer.is_bus_mute(AudioServer.get_bus_index("Score")), ", ".join(on)])
	return t > 30.0
