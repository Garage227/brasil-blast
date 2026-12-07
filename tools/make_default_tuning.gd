extends SceneTree
## godot --headless -s res://tools/make_default_tuning.gd
## Writes data/tuning/hero_coupe.tres from the VehicleTuning defaults (the spec's numbers).
func _init() -> void:
	var t := VehicleTuning.new()
	var err := ResourceSaver.save(t, "res://data/tuning/hero_coupe.tres")
	print("saved hero_coupe.tres: ", err)
	quit()
