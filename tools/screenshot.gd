extends Node3D
## xvfb-run godot --rendering-driver opengl3 res://tools/screenshot.tscn -- --out=/path
## Drives the car briefly in a few zones and saves PNGs.
var track: TestTrack
var out_dir := "user://shots"

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var root: GameRoot = load("res://render/game_root.tscn").instantiate()
	add_child(root)
	track = root.world
	await _frames(10)
	track.driver.set_physics_process(false)
	var car := track.car
	if "--only=hero" in OS.get_cmdline_user_args():
		track.overlay.visible = false
		track.teleport_to_zone(1)
		await _drive(car, 0.0, 0.0, 0.0, 120)
		track.cams.set_process(false)
		for v in [["07_hero_front", Vector3(4.0, 1.1, -5.0)], ["07_hero_rear", Vector3(-4.2, 1.3, 5.2)], ["07_hero_side", Vector3(6.5, 0.7, 0.2)]]:
			track.cams.chase_cam.global_position = car.global_position + v[1]
			track.cams.chase_cam.look_at(car.global_position + Vector3(0, 0.1, 0), Vector3.UP)
			await _frames(3)
			await _shot(v[0])
		get_tree().quit()
		return
	if "--only=render" in OS.get_cmdline_user_args():
		await _render_shots(root, car)
		get_tree().quit()
		return
	# 1: chase cam on the drag strip, accelerating.
	track.teleport_to_zone(1)
	await _drive(car, 1.0, 0.0, 0.0, 240)
	await _shot("01_chase_drag_strip")
	# 2: skidpad, cornering with overlay.
	track.teleport_to_zone(2)
	car.global_position = Vector3(230, 0.6, -200)
	for i in 600:
		var rel := car.global_position - Vector3(200, 0, -200)
		var tangent := Vector3(rel.z, 0, -rel.x).normalized()
		var f := -car.global_transform.basis.z
		var herr := wrapf(atan2(-f.x, -f.z) - atan2(-tangent.x, -tangent.z), -PI, PI)
		car.steer_input = clampf(-0.2 + (rel.length() - 30.0) * -0.08 + herr * 1.2, -1, 1)
		car.throttle_input = clampf((52.0 - car.kmh()) * 0.1, 0, 1)
		await get_tree().physics_frame
	await _shot("02_skidpad_telemetry")
	# 3: drift circle, power slide.
	track.teleport_to_zone(3)
	await _drive(car, 0.8, 0.0, 0.0, 200)
	await _drive(car, 1.0, 0.0, -0.8, 70)
	await _shot("03_power_slide")
	# 4: cockpit view.
	track.cams.mode = CarCameras.Mode.COCKPIT
	track.cams.chase_cam.current = false
	track.cams.cockpit_cam.current = true
	track.teleport_to_zone(6)
	await _drive(car, 0.6, 0.0, 0.0, 300)
	await _shot("04_cockpit_hairpins")
	track.cams.mode = CarCameras.Mode.CHASE
	track.cams.chase_cam.current = true
	track.cams.cockpit_cam.current = false
	# 5: jump.
	track.overlay.show_full = false
	track.teleport_to_zone(8)
	var t := 0
	while car.global_position.z > -365.0 and t < 2400:
		car.throttle_input = clampf((75.0 - car.kmh()) * 0.1, 0, 1)
		car.steer_input = clampf((car.global_position.x + 550.0) * -0.1, -1, 1)
		await get_tree().physics_frame
		t += 1
	await _frames(8)
	await _shot("05_jump_2m")
	# 6: contact pen.
	track.teleport_to_zone(9)
	car.global_position.x = 438.0
	t = 0
	while t < 520:
		car.throttle_input = clampf((50.0 - car.kmh()) * 0.1, 0, 1)
		car.steer_input = clampf((car.global_position.x - 438.0) * -0.1, -1, 1)
		await get_tree().physics_frame
		t += 1
	await _shot("06_contact_pen")
	# 7: low side view of the car at rest for the model.
	track.teleport_to_zone(1)
	await _drive(car, 0.0, 0.0, 0.0, 120)
	track.cams.chase_cam.global_position = car.global_position + Vector3(5.5, 0.6, -2.5)
	track.cams.set_process(false)
	track.cams.chase_cam.look_at(car.global_position, Vector3.UP)
	await _frames(3)
	await _shot("07_hero_coupe")
	await _render_shots(root, car)
	get_tree().quit()


func _render_shots(root: GameRoot, car: BBVehicle) -> void:
	track.cams.set_process(true)
	# 8-10: render pipeline: dusk, night with sodium lamps and headlights, PS1 dial.
	track.overlay.show_full = false
	track.set_time_of_day("dusk")
	track.teleport_to_zone(1)
	await _drive(car, 0.5, 0.0, 0.0, 200)
	await _shot("08_dusk_lowres")
	track.set_time_of_day("night")
	track.teleport_to_zone(1)
	await _drive(car, 0.45, 0.0, 0.0, 260)
	await _shot("09_night_sodium")
	root.ps1_dial = true
	root._apply_dial()
	track.set_time_of_day("noon")
	track.teleport_to_zone(6)
	await _drive(car, 0.5, 0.0, 0.0, 300)
	await _shot("10_ps1_dial")

func _drive(car: BBVehicle, thr: float, brk: float, steer: float, n: int) -> void:
	for i in n:
		car.throttle_input = thr
		car.brake_input = brk
		car.steer_input = steer
		await get_tree().physics_frame

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_tree().root.get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)
