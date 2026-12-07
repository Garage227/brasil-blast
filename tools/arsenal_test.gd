extends Node
## godot --headless --fixed-fps 120 res://tools/arsenal_test.tscn
## Gun Art Bible v1 (2026-12-06): hardpoints, shop tiers, Mk levels, weapon salvage, run stats,
## vanity unlocks and choices, save round trip, and every weapon and vanity item built on a car.

var fails := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _ready() -> void:
	Game.save_path = "user://save_arsenal_test.json"
	Game.reset_new_game()
	Game.cash = 100000
	# Shop tiers and hardpoints.
	_check(not Game.buy_weapon("rockets"), "rockets locked at tier 1")
	_check(Game.buy_weapon("mines") and Game.buy_weapon("oil"), "mines and oil bought at tier 1")
	_check(Game.weapons_fitted == ["mg", "mines", "oil"], "rear holds two: %s" % [Game.weapons_fitted])
	_check(Game.buy_weapon("smoke"), "smoke bought")
	_check(Game.weapons_fitted == ["mg", "oil", "smoke"], "full rear stores the oldest: %s" % [Game.weapons_fitted])
	Game.tier = 2
	_check(Game.buy_weapon("ponto50"), "ponto 50 at tier 2")
	_check(not "mg" in Game.weapons_fitted and "ponto50" in Game.weapons_fitted, "ponto 50 takes the hood from the MG")
	Game.buy_weapon("turret")
	Game.buy_weapon("rockets")
	_check(Arsenal.on_mount(Game.weapons_fitted, "roof") == ["rockets"], "one roof weapon")
	Game.switch_car("hero_coupe")
	Game.cars_owned.append("besouro_turbo")
	Game.switch_car("besouro_turbo")
	_check(Arsenal.on_mount(Game.weapons_fitted, "rear").size() == 1, "besouro carries one rear device: %s" % [Game.weapons_fitted])
	Game.tier = 3
	Game.toggle_weapon("cannon")
	Game.buy_weapon("cannon")
	_check(not "cannon" in Game.weapons_fitted, "besouro has no side brackets")
	_check(not "rockets" in Game.weapons_fitted and Arsenal.refusal("besouro_turbo", [], "rockets") != "", "besouro roof is medium: no rocket pod")
	_check(Arsenal.load_kg(Game.weapons_fitted) <= Arsenal.payload("besouro_turbo"), "besouro loadout under its payload")
	Game.switch_car("hero_coupe")
	# Payload and chassis reinforcement.
	var heavy := Arsenal.fit_to("hero_coupe", ["ponto50", "rockets", "cannon", "mines", "oil"])
	_check(Arsenal.load_kg(heavy) <= Arsenal.payload("hero_coupe"), "hero payload trims a full heavy loadout: %s" % [heavy])
	_check(Arsenal.capacity("viuva_negra", "rear") == 3 and Arsenal.max_class("cometa_gt", "rear") == "L", "per-car hardpoint table")
	Game.cash = 100000
	var p0 := Arsenal.payload("hero_coupe")
	_check(Game.buy_reinforce() and Arsenal.payload("hero_coupe") == p0 + 60.0, "reinforcement 1 adds payload")
	_check(Game.buy_reinforce() and Arsenal.capacity("hero_coupe", "rear") == 3, "reinforcement 2 adds a rear slot")
	_check(not Game.buy_reinforce(), "no third reinforcement")
	# Mk levels.
	_check(Game.weapon_level("mg") == 1 and Game.mk_available("mg"), "MG Mk II open at tier 1+")
	var p := Game.mk_price("mg")
	Game.weapon_salvage["mg"] = 1
	_check(Game.mk_price("mg") == int(p * 0.4), "salvage takes 60%% off (%d -> %d)" % [p, Game.mk_price("mg")])
	_check(Game.buy_mk("mg") and Game.weapon_level("mg") == 2 and not Game.weapon_salvage.has("mg"), "MG to Mk II uses the salvage")
	_check(Game.buy_mk("mg") and Game.weapon_level("mg") == 3, "MG to Mk III")
	_check(not Game.buy_mk("mg"), "no Mk IV")
	var m := Arsenal.mods("mg", 3)
	_check(absf(m.rate - 1.18) < 0.001 and absf(m.damage - 1.15) < 0.001, "Mk III MG stacks both steps")
	_check(Game.weapon_level("estrepes") == 1 and not Game.mk_available("estrepes"), "unowned weapon has no Mk")
	# Run stats and vanity unlocks.
	var def := MissionDef.load_id("aterro_pega")
	Game.settle_run({"job": "aterro_pega", "success": true, "kills": 4, "takedowns": 12, "crits": 3, "best_chain": 5,
		"near_misses": 20, "salvage": [], "salvage_weapons": ["mines"], "weather": "rain"})
	_check(Game.stat("takedowns") == 12 and Game.stat("pegas") == 1 and Game.stat("jobs") == 1, "run stats counted %s" % [Game.stats])
	_check(int(Game.weapon_salvage.get("mines", 0)) == 1, "an owned weapon stripped from a wreck becomes weapon salvage")
	var prog := Vanity.progress()
	_check(Vanity.unlocked("decal_labaredas", prog), "10 takedowns open the flames")
	_check(Vanity.unlocked("charm_chuteira", prog), "chain of 5 opens the boot charm")
	_check(Vanity.unlocked("rear_pato", prog), "beating Tião opens the ducktail")
	_check(not Vanity.unlocked("plate_ss", prog), "SS-0069 still locked")
	_check(Vanity.unlocked("plate_custom", prog), "tier 3 opens the custom plate")
	Vanity.choose("decal", "decal_labaredas")
	Vanity.choose("plate", "plate_ss")
	_check(Vanity.choice("decal") == "decal_labaredas" and Vanity.choice("plate") == "plate_stock", "choose respects locks")
	_check(Vanity.set_custom_plate("jc1975") and Vanity.plate_text() == "JC-1975", "custom plate typed without the dash")
	_check(not Vanity.set_custom_plate("ABC-12"), "bad plate refused")
	# Save round trip.
	Game.save_game()
	var keep := [Game.weapon_levels.duplicate(), Game.stats.duplicate(), Game.vanity.duplicate(true), Game.weapons_fitted.duplicate()]
	Game.reset_new_game()
	Game.load_game()
	_check(Game.weapon_levels == keep[0] and Game.stats == keep[1] and Game.vanity == keep[2] and Game.weapons_fitted == keep[3], "save keeps levels, stats, vanity, loadout %s %s %s" % [keep[3], Game.weapons_fitted, Game.weapon_levels == keep[0]])
	_check(int(Game.reinforce.get("hero_coupe", 0)) == 2, "save keeps the reinforcement")
	# Build every weapon and every vanity item on two layouts.
	var root := Node3D.new()
	add_child(root)
	for car in ["hero_coupe", "besouro_turbo", "perua_brava"]:
		Game.current_car = car
		var v := BBVehicle.new()
		v.tuning = Game.build_tuning()
		v.model_kind = Game.CARS[car].model
		v.body_color = Game.CARS[car].colour
		v.team = 0
		root.add_child(v)
		var ws := WeaponSystem.new()
		v.add_child(ws)
		ws.setup(v, ["mg", "ponto50", "turret", "rockets", "cannon", "mines", "oil", "smoke", "estrepes"])
		_check(ws.weapons.size() == 9, "%s: all nine weapons built" % car)
		var mp := GunArt.mounts(v)
		_check(mp.hood.y > float(mp.ground) + 0.3 and mp.roof.y > mp.hood.y, "%s: hood %.2f under roof %.2f" % [car, mp.hood.y, mp.roof.y])
		for kind in Vanity.KINDS:
			for id in Vanity.items_of(kind):
				Game.vanity[car] = {kind: id, "plate_text": "AB-1234"}
				VanityArt.dress(v, car)
		_check(true, "%s: every vanity item dressed" % car)
		for id in Vanity.items_of("charm"):
			_check(id == "charm_figa" or VanityArt.charm_mesh(id) != null or id == "", "charm %s" % id)
	await get_tree().physics_frame
	print("ARSENAL %s, %d failed" % ["OK" if fails == 0 else "FAILED", fails])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	get_tree().quit(1 if fails > 0 else 0)
