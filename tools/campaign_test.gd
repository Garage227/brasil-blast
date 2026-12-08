extends Node
## Campaign options + economia.tres (Ch1 polish phase 2, 2026-12-07): presets, multipliers,
## save/load, old saves default to Normal, quick jobs ignore the career's options.
## Run: godot --headless res://tools/campaign_test.tscn

var fails := []


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails.append(what)


func _ready() -> void:
	Game.save_path = "user://campaign_test.json"
	Game.quick_mode = false
	Game.joyride = {}
	Game.reset_new_game()
	Game.campaign = {}
	var entrega := MissionDef.load_id("prologo_entrega")
	_check(Game.campaign_preset() == "normal", "empty campaign reads as Normal")
	_check(Game.job_pay(entrega) == int(round(entrega.pay * Game.econ.pay_mult / 50.0)) * 50, "Normal pay = list pay x economia")
	Game.set_campaign_preset("passeio")
	_check(is_equal_approx(Game.enemy_damage_mult(), 0.5 * 0.8), "Passeio halves damage taken (tier 1 x0.8)")
	_check(is_equal_approx(Game.player_damage_mult(), 1.5), "Passeio: damage dealt x1.5")
	_check(Game.job_pay(entrega) > entrega.pay, "Passeio pays more")
	Game.condition["engine"] = 50.0
	var cheap := Game.repair_cost("engine")
	Game.set_campaign("conserto", 1.5)
	_check(Game.campaign_preset() == "", "one changed option = custom")
	_check(Game.repair_cost("engine") == cheap * 3, "repair price follows the option (0.5 -> 1.5)")
	Game.set_campaign("inimigos", "hard")
	_check(is_equal_approx(Game.enemy_aim_error(), Game.DIFFICULTY.hard.aim), "enemies option drives aim")
	Game.save_game()
	Game.campaign = {}
	Game.load_game()
	_check(str(Game.campaign.get("inimigos", "")) == "hard" and is_equal_approx(float(Game.campaign.conserto), 1.5), "campaign saved with the career")
	# An old save without the key: Normal, enemies from the old global difficulty.
	var d: Dictionary = Game.read_json_safe(Game.save_path)
	d.erase("campaign")
	var f := FileAccess.open(Game.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	Game.settings["difficulty"] = "easy"
	Game.load_game()
	_check(str(Game.campaign_value("inimigos")) == "easy" and is_equal_approx(float(Game.campaign_value("dinheiro")), 1.0), "old save -> Normal + old difficulty")
	Game.settings["difficulty"] = "normal"
	Game.set_campaign_preset("osso_duro")
	Game.quick_mode = true
	_check(is_equal_approx(Game.player_damage_mult(), 1.0) and is_equal_approx(Game.money_mult(), Game.econ.pay_mult), "quick job ignores career options")
	Game.quick_mode = false
	_check(Game.scrap_value(40) > 0 and Game.scrap_value(0) == 0, "scrap scaled, never zero")
	_check(Game.weapon_price("ponto50") == int(round(5200 * Game.econ.weapon_price_mult / 50.0)) * 50, "weapon price from Arsenal x economia")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	print("CAMPAIGN_TEST " + ("PASS" if fails.is_empty() else "FAIL %s" % str(fails)))
	get_tree().quit(0 if fails.is_empty() else 1)
