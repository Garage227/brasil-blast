extends Control
## LOOK-DEV SAMPLES (not final art): renders the look-dev scenes through the game's real
## pipeline (low-res viewport + Kodachrome grade) to PNGs for the art board.
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 res://lookdev/lookdev_render.tscn -- --out=DIR [--only=cars]

var out_dir := "user://lookdev"
var only := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7)
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.settings["look"] = 1
	if only == "" or only == "cars":
		await _cars()
	if only == "" or only == "city":
		await _city()
	get_tree().quit()


func _stage(scene: String) -> GameRoot:
	var gr := GameRoot.new()
	gr.content = load(scene)
	add_child(gr)
	gr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 4:
		await get_tree().process_frame
	return gr


func _snap(gr: GameRoot, name: String, looks := [1]) -> void:
	for lk in looks:
		gr.set_look(lk)
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var f := name if looks.size() == 1 else "%s_%d" % [name, lk]
		get_viewport().get_texture().get_image().save_png(out_dir.path_join(f + ".png"))
		print("shot ", f)


func _cars() -> void:
	var gr := await _stage("res://lookdev/car_studio.tscn")
	var s = gr.world
	for tod in ["noon", "dusk"]:
		s.set_tod(tod)
		s.layout("hero")
		s.look(Vector3(-4.2, 1.1, -5.0), Vector3(0, 0.6, -0.3), 42.0)
		await _snap(gr, "car_hero_front_" + tod)
		s.look(Vector3(3.8, 1.5, 5.2), Vector3(0, 0.6, 0.2), 42.0)
		await _snap(gr, "car_hero_rear_" + tod)
	s.set_tod("noon")
	s.look(Vector3(-7.5, 0.9, 0.0), Vector3(0, 0.65, 0.15), 40.0)
	await _snap(gr, "car_hero_side")
	s.look(Vector3(-1.0, 2.8, -4.6), Vector3(0, 0.9, -1.2), 45.0)
	await _snap(gr, "car_hero_guns")
	s.layout("compare")
	s.look(Vector3(-3.0, 1.6, -7.5), Vector3(0, 0.6, 0), 45.0)
	await _snap(gr, "car_compare")
	s.layout("line")
	s.look(Vector3(-9.0, 2.2, -8.0), Vector3(0.0, 0.6, 0.0), 45.0)
	await _snap(gr, "car_lineup_front")
	s.look(Vector3(8.5, 1.8, 8.5), Vector3(0.0, 0.7, 0.0), 45.0)
	await _snap(gr, "car_lineup_rear")
	gr.queue_free()
	await get_tree().process_frame


func _city() -> void:
	var gr := await _stage("res://lookdev/city_block.tscn")
	var s = gr.world
	var shots := [
		["city_street", Vector3(3.0, 1.7, -24.0), Vector3(-14.0, 7.0, 36.0), 58.0],
		["city_chase", Vector3(-1.8, 2.3, 37.5), Vector3(-1.8, 1.0, 22.0), 62.0],
		["city_facade", Vector3(-7.2, 1.6, -2.0), Vector3(-22.0, 7.5, 14.0), 60.0],
		["city_heli", Vector3(30.0, 42.0, 95.0), Vector3(-12.0, 4.0, 10.0), 55.0],
		["city_beach", Vector3(30.0, 1.6, -10.0), Vector3(-10.0, 9.0, 30.0), 60.0],
	]
	for tod in ["dusk", "noon", "night"]:
		s.set_tod(tod)
		for sh in shots:
			if tod != "dusk" and not sh[0] in ["city_street", "city_chase"]:
				continue
			s.look(sh[1], sh[2], sh[3])
			await _snap(gr, "%s_%s" % [sh[0], tod])
	gr.queue_free()
	await get_tree().process_frame
