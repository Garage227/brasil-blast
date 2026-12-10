extends Node
## godot --headless res://tools/parts_test.tscn
## Named-Part Garage Plan v1 (approved 2026-12-10, https://claude.ai/artifact/51S73jv2w7iZjUH7ySWfdp):
## the catalogue, feel review D6 (every part costs something), the caps, the pátio, saved loadouts,
## the save round trip, migration from the tier ladder, and the stat bars against the real car.

const Parts := preload("res://core/parts.gd")

## 0-100 of the stock hero on the autotest drag strip (tools/autotest.tscn --only=drag
## --car=hero_coupe, 2026-12-10). The bar's estimate must stay within 12% of it.
const AUTOTEST_T100 := 9.03
## The same strip with one part fitted (--parts=slot:id), 2026-12-10: 0-100 in seconds.
const AUTOTEST_PARTS := {"engine:trovao_bloco_bravo": 7.63, "engine:faisca_motor_interlagos": 7.02,
	"armour:ferrabras_chapa_caminhao": 9.75, "gearbox:trovao_marcha_longa": 9.28}

var fails := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _ready() -> void:
	Game.save_path = "user://save_parts_test.json"
	Game.reset_new_game()
	_catalogue()
	_costs()
	_caps()
	_stash_and_shop()
	_loadouts()
	_save_round_trip()
	_migration()
	_calibration()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
	print("PARTS %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit(1 if fails else 0)


func _catalogue() -> void:
	var ids := Parts.all_ids()
	_check(ids.size() >= 90, "catalogue loads: %d entries" % ids.size())
	var bad: Array = []
	for id in ids:
		var d := Parts.def(id)
		if d.kind == "car" and not d.slot in Parts.SLOTS:
			bad.append(id)
		if d.kind == "weapon" and not Arsenal.WEAPONS.has(d.slot):
			bad.append(id)
		if d.brand != "fabrica" and not Parts.BRANDS.has(d.brand):
			bad.append(id)
	_check(bad.is_empty(), "every part has a real slot / gun and brand %s" % [bad])
	for sl in Parts.SLOTS:
		_check(Parts.has(Parts.stock(sl)) and Parts.def(Parts.stock(sl)).slot == sl, "stock part for %s" % sl)
	for g in Arsenal.WEAPONS:
		_check(not Parts.makes_for(g).is_empty(), "gun %s has at least one make" % g)


## D6: every non-stock part is good at something and costs something real.
func _costs() -> void:
	var base := Game.loadout_stats()
	var free: Array = []
	var no_text: Array = []
	for id in Parts.all_ids():
		var d := Parts.def(id)
		if d.brand == "fabrica":
			continue
		if str(d.plus).strip_edges() == "" or str(d.minus).strip_edges() == "":
			no_text.append(id)
		if d.kind == "weapon":
			var cost := float(d.kg) > 0.0 or float(d.mods.get("spread", 1.0)) > 1.0
			for k in d.mods:
				if k != "spread" and float(d.mods[k]) < 1.0:
					cost = true
			if not cost:
				free.append(id)
			continue
		var s := Game.loadout_stats({d.slot: id})
		var cost := float(d.wear) > 1.0 or float(d.kg) > 0.0 or float(d.armour) < 1.0
		for k in Parts.STAT_KEYS:
			if k != "weight" and float(s[k]) < float(base[k]) - 0.004:
				cost = true
		if d.slot == "nitro":
			for k in ["nitro_capacity_s", "nitro_fill", "nitro_thrust", "nitro_kick"]:
				if d.mods.has(k) and float(d.mods[k]) < 1.0:
					cost = true
			if float(d.mods.get("nitro_heat_s_add", 0.0)) < 0.0 or float(d.mods.get("nitro_heat_s", 1.0)) < 1.0:
				cost = true
		if d.slot == "ram" and float(d.mods.get("ram_taken", 1.0)) > 1.0:
			cost = true
		if not cost:
			free.append(id)
	_check(no_text.is_empty(), "every part says its strength and its cost %s" % [no_text])
	_check(free.is_empty(), "no part is a free upgrade (D6) %s" % [free])


## The best-of-everything build stays inside the loadout caps of the car's own tuning.
func _caps() -> void:
	var t0 := Game.build_tuning()
	var over := {}
	for sl in Parts.SLOTS:
		var best := ""
		var best_mu := -1.0
		for id in Parts.for_slot(sl):
			var mu := float(Parts.def(id).mods.get("peak_mu", 1.0)) * float(Parts.def(id).mods.get("peak_torque", 1.0))
			if mu > best_mu:
				best_mu = mu
				best = id
		over[sl] = best
	var t1 := Game.build_tuning(over)
	var stock_t: VehicleTuning = load("res://data/tuning/hero_coupe.tres").duplicate(true)
	Game._apply_mods(stock_t, Game.CARS.hero_coupe.mods)
	for k in Parts.LOADOUT_CAP:
		var lim: float = float(Parts.LOADOUT_CAP[k]) + 0.001
		var r: float = float(t1.get(k)) / maxf(0.0001, float(stock_t.get(k)))
		_check(r >= 1.0 - lim and r <= 1.0 + lim, "cap holds on %s: x%.3f" % [k, r])
	_check(t1.peak_torque > t0.peak_torque, "a stacked build is still stronger than stock")


func _stash_and_shop() -> void:
	Game.reset_new_game()
	Game.cash = 50000
	var on_sale := Game.shop_parts("brakes")
	_check(not on_sale.is_empty(), "the shop sells brakes at faixa 1: %s" % [on_sale])
	var g3 := on_sale.filter(func(id): return int(Parts.def(id).grade) >= 3)
	_check(g3.is_empty(), "no Competição parts at faixa 1")
	var id: String = on_sale.filter(func(p): return not p.begins_with("fabrica_"))[0]
	var cash0 := Game.cash
	_check(Game.buy_part(id), "buy %s" % id)
	_check(Game.cash == cash0 - Game.part_price(id), "paid %d" % Game.part_price(id))
	_check(Game.fitted_id("brakes") == id, "bought part is fitted")
	_check(Game.stash.any(func(e): return e.id == "fabrica_brakes"), "the stock brakes went to the pátio")
	var n := Game.stash.size()
	var i := Game.stash.find(Game.stash.filter(func(e): return e.id == "fabrica_brakes")[0])
	_check(Game.fit_from_stash(i), "refit the stock brakes for free")
	_check(Game.fitted_id("brakes") == "fabrica_brakes" and Game.stash.size() == n, "swap keeps the pátio whole")
	_check(Game.cash == cash0 - Game.part_price(id), "swapping is free")
	# Signatures: one copy, second win pays.
	_check(Game.give_signature("sig_diferencial_tiao"), "signature goes to the pátio")
	var c := Game.cash
	Game.give_signature("sig_diferencial_tiao")
	_check(Game.cash > c and Game.stash.filter(func(e): return e.id == "sig_diferencial_tiao").size() == 1, "second win pays cash, no copy")
	# Gun make: buy and fit.
	Game.tier = 4
	var mk: String = Parts.makes_for("mg").filter(func(m): return Game.make_on_sale(m))[0]
	_check(Game.buy_make(mk) and Game.fit_make("mg", mk) and Game.weapon_make("mg") == mk, "buy and fit gun make %s" % mk)
	var spec_mods := Arsenal.mods("mg", 1, mk)
	_check(not spec_mods.is_empty(), "the make leans the MG's spec %s" % [spec_mods])


func _loadouts() -> void:
	Game.reset_new_game()
	Game.cash = 50000
	Game.save_loadout(0)
	var id: String = Game.shop_parts("engine").filter(func(p): return p != "fabrica_engine")[0]
	Game.buy_part(id)
	Game.save_loadout(1)
	var missing := Game.apply_loadout(0)
	_check(missing.is_empty() and Game.fitted_id("engine") == "fabrica_engine", "loadout 1 puts the stock engine back")
	Game.apply_loadout(1)
	_check(Game.fitted_id("engine") == id, "loadout 2 puts %s back" % id)


func _save_round_trip() -> void:
	Game.reset_new_game()
	Game.cash = 50000
	var id: String = Game.shop_parts("suspension").filter(func(p): return p != "fabrica_suspension")[0]
	Game.buy_part(id)
	Game.give_signature("sig_freio_caveira")
	Game.save_loadout(0, "Teste")
	Game.save_game()
	var stash := Game.stash.duplicate(true)
	Game.reset_new_game()
	_check(Game.load_game(), "save loads")
	_check(Game.fitted_id("suspension") == id, "fitted part survives the save")
	_check(Game.stash.size() == stash.size(), "pátio survives the save (%d)" % Game.stash.size())
	_check("sig_freio_caveira" in Game.signatures, "signatures survive the save")
	_check(str(Game.loadout(0).get("name", "")) == "Teste", "saved loadout survives the save")


func _migration() -> void:
	var old := {"version": 3, "cash": 4000, "tier": 2, "current_car": "hero_coupe", "cars_owned": ["hero_coupe"],
		"upgrades": {"engine": 3, "gearbox": 2, "tyres": 1, "tyre_kind": 2, "tyre_kit_2": true, "tyre_kit_3": true, "special": 1},
		"salvage": {"brakes:2": 2}, "weapons_owned": ["mg"], "weapons_fitted": ["mg"]}
	var f := FileAccess.open(Game.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	FileAccess.open(Game.save_path + ".bak", FileAccess.WRITE).store_string(JSON.stringify(old))
	Game.reset_new_game()
	_check(Game.load_game(), "old tier-ladder save loads")
	_check(int(Parts.def(Game.fitted_id("engine")).grade) == 3 or Game.fitted_id("engine").begins_with("sig_"), "T3 engine became a grade 3 part: %s" % Game.fitted_id("engine"))
	_check(Game.fitted_id("tyres") == "intendencia_runflat", "run-flat kit fitted: %s" % Game.fitted_id("tyres"))
	_check(Game.stash.any(func(e): return e.id == "intendencia_blindado"), "blindado kit went to the pátio")
	_check(not Game.signatures.is_empty(), "old special became a signature part %s" % [Game.signatures])
	_check(Game.stash.filter(func(e): return Parts.def(e.id).slot == "brakes" and e.r).size() == 2, "old salvage became two rebuilt brake parts")
	_check(Game.upgrades.get("engine", 0) >= 3, "upgrades[slot] still reads the grade (%s)" % Game.upgrades.get("engine"))


## The bars move the way the car does (tools/autotest drag strip).
func _calibration() -> void:
	Game.reset_new_game()
	var s := Game.loadout_stats()
	var t100: float = s.raw.accel
	_check(absf(t100 - AUTOTEST_T100) / AUTOTEST_T100 < 0.05, "stock 0-100 estimate %.2f s vs autotest %.2f s" % [t100, AUTOTEST_T100])
	var hot: float = Game.loadout_stats({"engine": "trovao_bloco_bravo"}).raw.accel
	var heavy: float = Game.loadout_stats({"armour": "ferrabras_chapa_caminhao"}).raw.accel
	print("  estimates: stock %.2f  bloco_bravo %.2f  chapa_caminhao %.2f  marcha_longa %.2f  interlagos %.2f" % [t100, hot, heavy,
		Game.loadout_stats({"gearbox": "trovao_marcha_longa"}).raw.accel, Game.loadout_stats({"engine": "faisca_motor_interlagos"}).raw.accel])
	_check(hot < t100, "a hotter engine reads quicker")
	for k in AUTOTEST_PARTS:
		var kv: PackedStringArray = k.split(":")
		var est: float = Game.loadout_stats({kv[0]: kv[1]}).raw.accel
		var real: float = AUTOTEST_PARTS[k]
		_check(absf(est / t100 - real / AUTOTEST_T100) < 0.04, "%s: bar says x%.3f, strip says x%.3f" % [kv[1], est / t100, real / AUTOTEST_T100])
	_check(heavy > t100, "truck plate reads slower")
	var soft: float = Game.loadout_stats({"brakes": "gaivota_servo_macio"}).raw.brake
	_check(soft > s.raw.brake, "soft brakes read a longer stop (%.0f vs %.0f m)" % [soft, s.raw.brake])
