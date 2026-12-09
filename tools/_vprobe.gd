extends Node3D
func _ready() -> void:
	Game.save_path = "user://save_perf.json"
	Game.reset_new_game()
	for i in 3:
		var t := Time.get_ticks_usec()
		var v := BBVehicle.new()
		v.model_kind = "sedan"
		v.team = 0
		add_child(v)
		print("VTOTAL %.1f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
		await get_tree().process_frame
	get_tree().quit()
