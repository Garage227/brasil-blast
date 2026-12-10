extends SceneTree
## Tyre audio probe (audio rebuild 2026-12-10): plays a job on autoplay and prints, every 0.5 s, the
## player's speed, slip and the volume of each tyre/road layer (CarAudio), so the layers can be seen
## following the physics: roll with speed, scrub then skid with slip, cobble/wet/gravel by surface.
##   godot --headless -s res://tools/tyre_audio_probe.gd -- --job=aterro_intercept [--secs=60]
var t := 0.0
var win := 0.0
var secs := 60.0
var ca: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--secs="):
			secs = float(a.substr(7))
	_go.call_deferred()


func _go() -> void:
	var game := root.get_node("Game")
	game.reset_new_game()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--job="):
			game.current_job = a.substr(6)
	change_scene_to_file("res://mission/run.tscn")


func _db(p) -> String:
	return "%5.0f" % (p.volume_db if p and p.playing else -99.0)


func _process(delta: float) -> bool:
	t += delta
	win += delta
	if ca == null or not is_instance_valid(ca):
		for c in root.find_children("*", "", true, false):
			if c.get_script() and c.get_script().resource_path.ends_with("car_audio.gd") and c.get("own"):
				ca = c
				break
	if win >= 0.5 and ca:
		win = 0.0
		var v = ca.vehicle
		print("TYRE t=%5.1f kmh %5.0f slip %4.2f | roll %s cobble %s wet %s gravel %s scrub %s skid %s wind %s" % [t, v.linear_velocity.length() * 3.6, ca._slip,
			_db(ca._roll), _db(ca._cobble), _db(ca._wet), _db(ca._gravel), _db(ca._scrub), _db(ca._skid), _db(ca._wind)])
	if t > secs:
		quit()
	return false
