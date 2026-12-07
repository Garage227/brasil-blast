extends Node
## godot --headless res://tools/playtest_test.tscn
## The playtest career: everything open, money for everything, its own save, pegas keep the tier.

func _ready() -> void:
	var ok := true
	Game.use_playtest(true)
	for d in MissionDef.all() + MissionDef.landmarks() + MissionDef.sides():
		if not Game.job_unlocked(d):
			print("FAIL locked ", d.id)
			ok = false
	if Game.cash < Game.PLAYTEST_CASH or Game.tier != 4 or Game.cars_owned.size() < Game.CARS.size():
		print("FAIL kit cash=", Game.cash, " tier=", Game.tier, " cars=", Game.cars_owned.size())
		ok = false
	print("weapons=", Game.weapons_owned, " tapes=", Game.tapes.size(), " cars=", Game.cars_owned.size())
	Game.playtest_set_tier(2)
	Game.settle_run({"job": "aterro_pega", "success": true})
	if Game.tier != 2:
		print("FAIL pega moved tier to ", Game.tier)
		ok = false
	Game.playtest = false
	Game.use_playtest(false)
	if not Game.playtest or Game.tier != 2 or not "aterro_pega" in Game.completed_jobs:
		print("FAIL reload playtest=", Game.playtest, " tier=", Game.tier)
		ok = false
	if Game.save_path == Game.slot_path(1):
		print("FAIL wrote slot 1")
		ok = false
	var hub: Node = load("res://ui/hub.tscn").instantiate()
	add_child(hub)
	await get_tree().process_frame
	await get_tree().process_frame
	if not hub.get_script() or hub.get_child_count() == 0:
		print("FAIL hub did not build")
		ok = false
	hub.queue_free()
	Game.use_slot(3, true)
	if Game.playtest or Game.job_unlocked(MissionDef.load_id("final_coronel")):
		print("FAIL normal slot sees playtest unlocks")
		ok = false
	Game.delete_slot(3)
	Game.delete_playtest()
	print("PLAYTEST_TEST ", "PASS" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)
