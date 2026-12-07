extends Node
## godot --headless --fixed-fps 120 res://tools/joyride_test.tscn
## Joy rides and extras: unlock rules, a joy ride driven by the AI to the end of Aterro (no debrief,
## nothing saved), and the extras page in the hub and the title menu.

func _ready() -> void:
	var ok := true
	Game.delete_playtest()
	Game.use_slot(3, true)
	var prog := {"jobs": [], "tier": 1, "done": false}
	if Extras.ride_open("aterro", prog):
		print("FAIL aterro open with nothing cleared")
		ok = false
	prog.jobs = ["aterro_intercept"]
	if not Extras.ride_open("aterro", prog) or Extras.ride_open("lapa", prog):
		print("FAIL ride rule")
		ok = false
	if not Extras.unlocked(Extras.item("foto_aterro"), prog) or Extras.unlocked(Extras.item("jornal_gaviao"), prog):
		print("FAIL item rule")
		ok = false
	print("items=", Extras.items().size(), " open_now=", Extras.unlocked_ids().size())
	Game.completed_jobs.assign(["aterro_intercept"])
	Game.save_game()
	var cash0 := Game.cash
	Game.start_joyride("aterro", "dusk", "rain", true)
	RunController.force_autoplay = true
	RunController.force_embedded = true
	var g: GameRoot = load("res://mission/run.tscn").instantiate()
	add_child(g)
	await get_tree().process_frame
	var r: RunController = g.world
	var done := [false]
	r.ended.connect(func(_res): done[0] = true)
	var t := 0.0
	while not done[0] and t < 200.0:
		await get_tree().physics_frame
		t += 1.0 / 120.0
	print("JOYRIDE done=", done[0], " t=%.1f" % r.t, " type=", r.def.type, " enemies=", r.enemies.size(), " weather=", r.weather_kind)
	if not done[0] or r.def.type != "passeio":
		ok = false
	g.queue_free()
	RunController.force_autoplay = false
	RunController.force_embedded = false
	var back := Game.end_joyride()
	if back != "res://ui/hub.tscn" or Game.quick_mode or Game.cash != cash0 or not "aterro_intercept" in Game.completed_jobs:
		print("FAIL back=", back, " quick=", Game.quick_mode, " cash=", Game.cash)
		ok = false
	var hub: Node = load("res://ui/hub.tscn").instantiate()
	add_child(hub)
	await get_tree().process_frame
	await get_tree().process_frame
	hub.queue_free()
	Game.delete_slot(3)
	Game.use_playtest(true)
	if Extras.unlocked_ids().size() != Extras.items().size():
		print("FAIL playtest doesn't open all")
		ok = false
	Game.delete_playtest()
	print("JOYRIDE_TEST ", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)
