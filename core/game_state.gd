extends Node
## Autoload "Game": the campaign state that survives between hub and runs, saved as JSON.
## Cash is in cruzeiros (Cr$). Part condition persists per part (damage carries over).

signal changed

var save_path := "user://save_1.json"   ## the current career slot; the loop test points this at its own file
const SLOT_COUNT := 3
const SETTINGS_PATH := "user://settings.json"
var slot := 1
var career_done := false             ## beat the Major
## Trampo avulso: a one-off job with a loaner build for its tier. Nothing is settled or saved.
var quick_mode := false
## The cold open: the player drives Chico's fully built fastback for one job. Nothing about it
## is saved; end_prologue() then leaves the new career broke, with the stripped, shot-up car.
var prologue := false
## Playtest career (own save file, never a numbered slot): every job, pega, landmark, the boss
## and the finale open in any order, everything owned, money for every upgrade, tier picked in
## the hub. Pegas don't move the tier; no debt.
var playtest := false
const PLAYTEST_PATH := "user://save_playtest.json"
const PLAYTEST_CASH := 999999
## Joy ride in progress: {district, tod, weather, back ("hub"/"menu"), slot, playtest}.
var joyride := {}
## A story scene the hub plays when it opens: {title, lines}.
var pending_story := {}
## Narrative state (core/story.gd): {flags: {name: true}, seen: {beat: day}, choices: {beat: key}}.
var story := {}
## Part slots (named-part garage, 2026-12-10): the 7 of the feel spec plus two equipment slots.
## Each holds one named part (core/parts.gd, data/parts/catalogue.tres).
const SLOTS := ["engine", "gearbox", "diff", "suspension", "tyres", "brakes", "armour", "ram", "nitro"]
const SLOT_NAMES := {
	"engine": "Motor", "gearbox": "Câmbio", "diff": "Diferencial", "suspension": "Suspensão",
	"tyres": "Pneus", "brakes": "Freios", "armour": "Chapa", "ram": "Para-choque", "nitro": "Garrafa",
}
## The parts catalogue, preloaded by path (no class cache needed when started from the .bat).
const Parts := preload("res://core/parts.gd")
## The Normal balance (prices, repairs, the tab, street money) is data: data/economy/economia.tres.
## These read through to it so callers keep the old names.
## Preloaded by path, not by class_name: a game started from the .bat (no editor scan) has no
## global class cache entry for a new class yet (grey screen, Daniel 2026-12-07).
const _EconomyDef := preload("res://core/economy_def.gd")
var econ: _EconomyDef = load("res://data/economy/economia.tres")
var UPGRADE_PRICE: Array:
	get: return econ.upgrade_price
var SALVAGE_DISCOUNT: float:
	get: return econ.salvage_discount
var REPAIR_PER_POINT: int:
	get: return econ.repair_per_point
var GAMBIARRA_FLOOR: float:
	get: return econ.gambiarra_floor

var cash := 2500
var reputation := 0
var tier := 1
var day := 1
## Seu Dito's tab: what Chico owed the workshop, now Juca's. Paid in instalments every few days;
## a missed one adds interest, an angry call and a collector on the next job. The car is never taken.
var DEBT_START: int:
	get: return econ.debt_start
var INSTALMENT: int:
	get: return econ.instalment
var DEBT_EVERY: int:
	get: return econ.debt_every
var DEBT_INTEREST: float:
	get: return econ.debt_interest
var debt := 0
var debt_due := 0          ## day the next instalment is due
var debt_missed := 0
var debt_collector := false   ## next job: a collector comes after you
var condition := {}                 ## part -> 0..100, same keys as BBVehicle.condition
var upgrades := {}                  ## slot -> grade 1..4 of the fitted part (kept in step by _sync_grades)
## Named-part garage (2026-12-10). The current car's fitted parts: slot -> {id, r (remendo)}.
var parts := {}
## O pátio: parts you own and aren't using, [{id, cond 0..100, r}]. Fitting is free.
var stash: Array = []
## Used stock at the ferro-velho, refreshed after each job: [{id, cond, r, price}].
var yard: Array = []
## Gun makes (Parts kind "weapon"): owned make ids, and the make on each gun kind ("" = factory).
var makes_owned: Array = []
var weapon_makes := {}
## Two saved loadouts per car: car id -> [{name, parts: {slot: id}, weapons: [], makes: {}}, ...].
var loadouts := {}
## Signature parts already won (pegas, bosses): a second win pays cash instead.
var signatures: Array = []
var tapes: Array[String] = ["fita_do_chico"]   ## cassette tapes owned (core/car_radio.gd)
var weapons_owned := ["mg"]
var weapons_fitted := ["mg"]
var weapon_levels := {}             ## weapon id -> Mk 1..3 (Arsenal.MK); missing = Mk I
var reinforce := {}                ## car id -> chassis reinforcement level 0..2 (Arsenal.REINFORCE)
var weapon_salvage := {}            ## weapon id -> guns of a kind you own, stripped from wrecks (60% off its next Mk)
## Running totals for this career (vanity unlocks, core/vanity.gd): jobs, pegas, side jobs,
## rain jobs, kills, takedowns, crits, near misses, best chain, totalled, debt_paid.
var stats := {}
## Vanity per car: car id -> {plate, plate_text, charm, mascot, decal, aero_front, aero_rear, aero_hood, aero_window}
var vanity := {}
var completed_jobs: Array[String] = []
var cars_owned: Array[String] = ["hero_coupe"]
var current_car := "hero_coupe"
var car_states := {}                ## car id -> {condition, upgrades, parts} for the cars not in use

## Every drivable car. Names and shapes are invented lookalikes; mods multiply (or add to, for
## keys ending in _add) the base tuning in data/tuning/hero_coupe.tres before upgrades.
## Each car is its own layout (feel pass D4, 2026-12-04): where the engine sits (weight_front),
## wheelbase, centre of mass, yaw inertia, gearing and voice. "mods" multiply (or add, for _add);
## "gears" replaces the ratios; "engine"/"pitch" pick the sound; "layout" is the garage line.
const CARS := {
	"hero_coupe": {"name": "Ventania SS", "desc": "Fastback de seis cilindros. Equilibrado e valente.",
		"model": "coupe", "colour": Color(0.86, 0.40, 0.07), "engine": "sixrec", "pitch": 1.0,
		"layout": "Seis em linha na frente · 55/45 · entre-eixos 2,67 m · solta a traseira no acelerador e volta na mão",
		"mods": {}},
	"cometa_gt": {"name": "Cometa GT", "desc": "O carro do Tião: mais motor, mais leve, traseira nervosa.",
		"model": "cometa", "colour": Color(0.85, 0.82, 0.10), "engine": "v8rec", "pitch": 1.08,
		"layout": "V8 pequeno recuado · 52/48 · entre-eixos curto 2,55 m · gira rápido, traseira viva, pede mão leve",
		"gears": [2.70, 1.90, 1.42, 1.12, 0.94],
		"mods": {"peak_torque": 1.12, "mass_stock_add": -70.0, "peak_mu": 0.97, "redline_rpm_add": 600.0,
			"weight_front_add": -0.03, "wheelbase_add": -0.12, "inertia": 0.88, "power_oversteer_add": 0.05,
			"final_drive": 1.10, "steer_rate_in": 0.85}},
	"furacao_v8": {"name": "Furacão V8", "desc": "O do Marcão: V8 de oito litros de ego. Voa no reto, pesa na curva.",
		"model": "furacao", "colour": Color(0.42, 0.12, 0.55), "engine": "v8rec", "pitch": 0.9,
		"layout": "V8 grande na frente · 58/42 · entre-eixos 2,75 m · marcha longa, empurra a frente, gira tudo no pé",
		"gears": [2.30, 1.55, 1.15, 0.90],
		"mods": {"peak_torque": 1.28, "mass_stock_add": 90.0, "peak_mu": 0.98, "redline_rpm_add": -400.0,
			"weight_front_add": 0.03, "wheelbase_add": 0.08, "com_height_add": 0.02, "inertia": 1.1,
			"power_oversteer_add": 0.06, "final_drive": 0.94}},
	"viuva_negra": {"name": "Viúva Negra", "desc": "O fastback blindado do Major. Pesado, bravo e à prova de quase tudo.",
		"model": "viuva", "colour": Color(0.07, 0.07, 0.08), "engine": "v8rec", "pitch": 0.96,
		"layout": "V8 na frente, chapa por todo lado · 56/44 · entre-eixos 2,80 m · lenta pra virar, impossível de tirar da linha",
		"mods": {"peak_torque": 1.22, "mass_stock_add": 140.0, "peak_mu": 1.02, "weight_front_add": 0.01,
			"wheelbase_add": 0.13, "com_height_add": 0.04, "inertia": 1.08, "steer_rate_in": 1.2,
			"impact_yaw_damping": 1.3}},
	"besouro_turbo": {"name": "Besouro Envenenado", "desc": "O da Sônia: leve, gruda nas curvas, pouco fôlego no reto.",
		"model": "besouro", "colour": Color(0.35, 0.72, 0.20), "engine": "flat4", "pitch": 1.1,
		"layout": "Boxer atrás do eixo · 40/60 · entre-eixos 2,40 m · tração ótima, frente leve; tirar o pé no meio da curva vira o rabo",
		"gears": [3.60, 2.10, 1.40, 1.04],
		"mods": {"peak_torque": 0.86, "mass_stock_add": -330.0, "peak_mu": 1.06, "arb_rear": 1.3,
			"weight_front_add": -0.15, "wheelbase_add": -0.27, "track_front_add": -0.10, "track_rear_add": -0.06,
			"com_height_add": 0.02, "inertia": 0.74, "redline_rpm_add": 800.0, "final_drive": 1.12,
			"power_oversteer_add": -0.05}},
	"lebre_1600": {"name": "Lebre 1600", "desc": "Sedãzinho de quatro portas. Barato, leve, honesto. Bom pra começar de novo.",
		"model": "sedan", "colour": Color(0.70, 0.78, 0.84), "price": 4500, "tier": 1, "engine": "four", "pitch": 1.0,
		"layout": "Quatro cilindros na frente · 57/43 · entre-eixos 2,50 m · sai de frente, perdoa tudo, gosta de giro",
		"gears": [3.20, 2.05, 1.40, 1.00],
		"mods": {"peak_torque": 0.84, "mass_stock_add": -180.0, "peak_mu": 1.02, "weight_front_add": 0.02,
			"wheelbase_add": -0.17, "inertia": 0.85, "redline_rpm_add": 600.0, "final_drive": 1.25,
			"power_oversteer_add": -0.08}},
	"perua_brava": {"name": "Perua Brava", "desc": "Perua de seis cilindros: comprida, pesada, aguenta pancada como ninguém.",
		"model": "wagon", "colour": Color(0.30, 0.42, 0.26), "price": 6000, "tier": 2, "engine": "sixrec", "pitch": 0.95,
		"layout": "Seis em linha na frente, porta-malas cheio · 53/47 · entre-eixos 2,85 m · comprida e calma: derrapa devagar e segura",
		"mods": {"peak_torque": 1.04, "mass_stock_add": 120.0, "peak_mu": 0.99, "weight_front_add": -0.02,
			"wheelbase_add": 0.18, "com_height_add": 0.05, "inertia": 1.10, "final_drive": 1.02}},
}

var current_job := ""
var last_result := {}               ## filled by the run, read by the debrief
## Player settings (user://settings.json). The picture is locked to the art bibles' look (GameRoot):
## only render_scale (Escala 3D), auto_res (Resolução dinâmica), dither_on (Pontilhado, midpoint strength), vsync and fps_cap touch it. Options lists every key a player sets.
var settings := {"radio_source": "trilha", "tape": "fita_do_chico", "weather": true, "camera": "cockpit", "chase_zoom": 0, "cam_orbit": true, "pad_glyphs": "auto",
	"render_scale": 1.0, "auto_res": true, "dither_on": false, "vsync": true, "fps_cap": 0, "mouse_sensitivity": 0.12, "master_volume": 1.0, "music_volume": 1.0, "sfx_volume": 1.0, "car_volume": 1.0, "voice_volume": 1.0, "ui_volume": 1.0, "dynamics": "cinema", "mirror": true,
	"window_mode": "borderless", "window_size": [1600, 900], "gearbox": "auto", "ui_scale": 1.0,
	"shake": 1.0, "rumble": true, "hitstop": true, "cinema": true, "difficulty": "normal", "assists": "standard"}
const SETTINGS_REV := 5
## Keys from older builds that nothing reads any more (2026-12-07 options lockdown): the pixel
## look (pixel_scale, picture, picture_last, Clássico), dither, the grade switch and the old aspect.
const SETTINGS_RETIRED := ["pixel_scale", "picture", "picture_last", "picture_rev", "dither", "look", "aspect"]


## Developer hotkeys (F4 tuning, F6 car state, F7 wet road, F9 time of day): editor and debug
## builds, or the Playtest career. A release build of a normal career ignores them.
func dev_keys() -> bool:
	return OS.is_debug_build() or playtest


## Difficulty: how well enemies aim (metres of wander), how hard their hits land on you,
## and how much of the tyre the rival uses in a pega.
const DIFFICULTY := {
	"easy": {"aim": 2.6, "dmg": 0.7, "rival_grip": 0.94},
	"normal": {"aim": 1.6, "dmg": 1.0, "rival_grip": 1.0},
	"hard": {"aim": 0.9, "dmg": 1.3, "rival_grip": 1.04},
}


## Campaign options (Daniel 2026-12-07): picked when a career starts, changeable any time from the
## hub, each from easier to harder. Saved with the career. Normal = 1.0 everywhere = economia.tres.
## Each option: [label, help, [[value, step name], ...]] with the steps ordered easier -> harder.
const CAMPAIGN_OPTIONS := {
	"dano_recebido": ["Dano que você leva", "Tiro, mina e batida no seu carro.",
		[[0.5, "Metade"], [0.75, "Menos"], [1.0, "Normal"], [1.25, "Mais"], [1.5, "Muito mais"]]],
	"dano_causado": ["Dano que você causa", "Suas armas e suas batidas nos outros carros.",
		[[1.5, "Muito mais"], [1.25, "Mais"], [1.0, "Normal"], [0.85, "Menos"], [0.7, "Bem menos"]]],
	"dinheiro": ["Dinheiro na rua", "Pagamento dos trampos, bônus, sucata e quem dançou.",
		[[1.5, "Muito mais"], [1.25, "Mais"], [1.0, "Normal"], [0.85, "Menos"], [0.7, "Bem menos"]]],
	"conserto": ["Preço do conserto", "O que a oficina cobra acima da gambiarra grátis.",
		[[0.5, "Metade"], [0.75, "Menos"], [1.0, "Normal"], [1.25, "Mais"], [1.5, "Muito mais"]]],
	"inimigos": ["Inimigos", "Pontaria dos inimigos e quanto o rival aperta na pega.",
		[["easy", "Fácil"], ["normal", "Normal"], ["hard", "Difícil"]]],
}
const CAMPAIGN_PRESETS := {
	"passeio": {"dano_recebido": 0.5, "dano_causado": 1.5, "dinheiro": 1.5, "conserto": 0.5, "inimigos": "easy"},
	"normal": {"dano_recebido": 1.0, "dano_causado": 1.0, "dinheiro": 1.0, "conserto": 1.0, "inimigos": "normal"},
	"osso_duro": {"dano_recebido": 1.25, "dano_causado": 0.85, "dinheiro": 0.85, "conserto": 1.25, "inimigos": "hard"},
}
const CAMPAIGN_PRESET_NAMES := {"passeio": "Passeio", "normal": "Normal", "osso_duro": "Osso duro"}
var campaign := {}


## True while a career (numbered slot or playtest) is what's being played; quick jobs, joy rides
## and the menu use Normal plus the global difficulty setting.
func in_career() -> bool:
	return not quick_mode and joyride.is_empty()


func campaign_value(key: String) -> Variant:
	var def: Variant = CAMPAIGN_PRESETS.normal[key]
	if not in_career():
		return settings.get("difficulty", "normal") if key == "inimigos" else def
	return campaign.get(key, def)


func campaign_preset() -> String:
	for p in CAMPAIGN_PRESETS:
		var same := true
		for k in CAMPAIGN_PRESETS[p]:
			if str(campaign.get(k, CAMPAIGN_PRESETS.normal[k])) != str(CAMPAIGN_PRESETS[p][k]):
				same = false
		if same:
			return p
	return ""


func set_campaign(key: String, value: Variant) -> void:
	campaign[key] = value
	save_game()
	changed.emit()


func set_campaign_preset(p: String) -> void:
	campaign = CAMPAIGN_PRESETS[p].duplicate()
	save_game()
	changed.emit()


func _diff() -> Dictionary:
	return DIFFICULTY.get(str(campaign_value("inimigos")), DIFFICULTY.normal)


func enemy_aim_error() -> float:
	return _diff().aim


## Chapter 1 is the prologue: enemies hit a little softer while the player learns to shoot.
## In a career the campaign's "dano recebido" replaces the difficulty's damage factor.
func enemy_damage_mult() -> float:
	var dmg: float = float(campaign_value("dano_recebido")) if in_career() else float(_diff().dmg)
	if prologue:
		return dmg * 0.35          # the cold open is a power fantasy: Chico's car shrugs it off
	return dmg * (0.8 if tier <= 1 and not quick_mode else 1.0)


## The player's weapons and rams on other cars.
func player_damage_mult() -> float:
	return float(campaign_value("dano_causado"))


## Every cruzeiro the street pays: economia.tres's pay_mult times the campaign's "dinheiro".
func money_mult() -> float:
	return econ.pay_mult * float(campaign_value("dinheiro"))


## A job's pay after economia.tres and the campaign's money option, in steps of Cr$ 50.
func job_pay(def: MissionDef) -> int:
	return int(round(def.pay * money_mult() / 50.0)) * 50


## Street scrap after economia.tres and the campaign's money option, in steps of Cr$ 5 (never 0).
func scrap_value(base: int) -> int:
	if base <= 0:
		return 0
	return maxi(5, int(round(base * econ.scrap_mult * money_mult() / 5.0)) * 5)


func car_price(id: String) -> int:
	return int(round(float(CARS.get(id, {}).get("price", 0)) * econ.car_price_mult / 50.0)) * 50


func weapon_price(id: String) -> int:
	return int(round(float(Arsenal.WEAPONS.get(id, {}).get("price", 0)) * econ.weapon_price_mult / 50.0)) * 50


func rival_grip_mult() -> float:
	return _diff().rival_grip


func _ready() -> void:
	reset_new_game()
	_migrate_old_save()
	load_settings()
	UIStyle.apply_style()
	apply_display.call_deferred()


static func slot_path(n: int) -> String:
	return "user://save_%d.json" % n


## The pre-slots single save becomes slot 1.
func _migrate_old_save() -> void:
	if FileAccess.file_exists("user://save.json") and not FileAccess.file_exists(slot_path(1)):
		DirAccess.rename_absolute("user://save.json", slot_path(1))


## {exists, tier, day, cash, car, done} for the slot picker.
func slot_summary(n: int) -> Dictionary:
	var d: Variant = read_json_safe(slot_path(n))
	if typeof(d) != TYPE_DICTIONARY:
		return {"exists": false}
	return {"exists": true, "tier": int(d.get("tier", 1)), "day": int(d.get("day", 1)), "cash": int(d.get("cash", 0)),
		"car": str(d.get("current_car", "hero_coupe")), "done": bool(d.get("career_done", false)),
		"jobs": (d.get("completed_jobs", []) as Array).size()}


## Pick a career slot: load it, or start it fresh.
func use_slot(n: int, fresh := false) -> void:
	quick_mode = false
	prologue = false
	playtest = false
	slot = n
	save_path = slot_path(n)
	settings["last_slot"] = n
	save_settings()
	reset_new_game()
	campaign = {}          # a fresh career starts Normal; the main menu applies the player's picks
	if fresh or not load_game():
		save_game()
	changed.emit()


## The playtest career: load it, or start it fresh with everything unlocked.
func use_playtest(fresh := false) -> void:
	quick_mode = false
	prologue = false
	slot = 0
	save_path = PLAYTEST_PATH
	reset_new_game()
	campaign = {}
	playtest = true
	if fresh or not load_game():
		_unlock_all()
		save_game()
	playtest = true
	changed.emit()


func _unlock_all() -> void:
	tier = 4
	cash = PLAYTEST_CASH
	debt = 0
	weapons_owned.assign(WEAPON_MASS.keys())
	weapons_fitted.assign(["mg", "mines", "rockets"])
	# Every part and gun make in the pátio, one of each (named-part garage).
	for id in Parts.all_ids():
		var d := Parts.def(id)
		if d.kind == "weapon":
			if not id in makes_owned:
				makes_owned.append(id)
		elif not str(id).begins_with("fabrica_") and not stash.any(func(e): return str(e.id) == id) and fitted_id(str(d.slot)) != id:
			stash.append({"id": id, "cond": 100.0, "r": false})
			if d.brand == "assinatura" and not id in signatures:
				signatures.append(id)
	for id in CARS:
		if not id in cars_owned:
			cars_owned.append(id)
	var cr := get_node_or_null("/root/CarRadio")
	if cr:
		for t in cr.get("tapes"):
			if not str(t) in tapes:
				tapes.append(str(t))


## Playtest: top the money back up (the hub button), so nothing is ever out of reach.
func playtest_refill() -> void:
	cash = maxi(cash, PLAYTEST_CASH)
	debt = 0
	save_game()
	changed.emit()


## Playtest: pick the reputation tier (shop stock, difficulty, the hub's radio).
func playtest_set_tier(t: int) -> void:
	tier = clampi(t, 1, 4)
	save_game()
	changed.emit()


## Joy ride: from the hub you drive your own car as it is (nothing is saved, damage included);
## from the title menu you get the tier-4 loaner build.
func start_joyride(dist: String, tod: String, wx: String, from_hub: bool) -> void:
	joyride = {"district": dist, "tod": tod, "weather": wx, "back": "hub" if from_hub else "menu", "slot": slot, "playtest": playtest}
	if not from_hub:
		reset_new_game()
		tier = 4
		set_loaner_grade(4)
		weapons_owned = ["mg", "mines", "oil", "smoke", "cannon", "rockets"]
		weapons_fitted = ["mg", "oil", "rockets"]
	else:
		save_game()
	quick_mode = true
	prologue = false
	current_job = "passeio_" + dist


## Back from a joy ride: reload the career it started from. Returns the scene to open.
func end_joyride() -> String:
	var j := joyride
	joyride = {}
	quick_mode = false
	if j.get("back", "menu") == "hub":
		if j.get("playtest", false):
			use_playtest(false)
		else:
			use_slot(int(j.get("slot", 1)), false)
		return "res://ui/hub.tscn"
	reset_new_game()
	return "res://ui/main_menu.tscn"


func playtest_exists() -> bool:
	return read_json_safe(PLAYTEST_PATH) != null


func delete_playtest() -> void:
	for p in [PLAYTEST_PATH, PLAYTEST_PATH + ".bak", PLAYTEST_PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func delete_slot(n: int) -> void:
	for p in [slot_path(n), slot_path(n) + ".bak", slot_path(n) + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


## Cold open of a new career: Chico's night, in his car as it was then (tier-3 build, rockets
## and mines). Career state underneath stays the fresh one and is not saved meanwhile.
func start_prologue() -> void:
	prologue = true
	set_loaner_grade(3)
	weapons_owned = ["mg", "mines", "rockets"]
	weapons_fitted = weapons_owned.duplicate()
	current_job = MissionDef.PROLOGUE


## After the cold open: three weeks later, the car comes back from the junkyard stripped,
## shot through and nearly worthless, and the new driver is broke.
func end_prologue() -> void:
	prologue = false
	reset_new_game()
	cash = 600
	for f in BBVehicle.FACINGS:
		condition["armour_" + f] = 45.0
	condition["chassis"] = 70.0
	condition["engine"] = 80.0
	debt = DEBT_START
	debt_due = day + DEBT_EVERY
	save_game()
	pending_story = {"title": "Três semanas depois", "lines": MissionDef.AFTER_PROLOGUE}
	_story_event("new_career")


## Pays one instalment (or what is left). Returns false when there isn't the cash.
func pay_instalment(all := false) -> bool:
	var amount := debt if all else mini(INSTALMENT, debt)
	if amount <= 0 or cash < amount:
		return false
	cash -= amount
	debt -= amount
	debt_due = day + DEBT_EVERY if all or debt == 0 else maxi(debt_due, day) + DEBT_EVERY
	if debt == 0:
		stats["debt_paid"] = 1
		pending_story = {"title": "Conta zerada", "lines": MissionDef.DEBT_CLEARED}
		_story_event("debt_paid")
	save_game()
	changed.emit()
	return true


## End of a day: an instalment not paid by its day turns into interest, a call and a collector.
func _debt_day() -> void:
	if playtest:
		debt = 0
	if debt <= 0 or day <= debt_due:
		return
	debt += int(round(debt * DEBT_INTEREST / 10.0)) * 10
	debt_missed += 1
	debt_due = day + DEBT_EVERY
	debt_collector = true
	var lines: Array = MissionDef.DEBT_CALLS[mini(debt_missed, MissionDef.DEBT_CALLS.size()) - 1]
	pending_story = {"title": "O telefone tocou", "lines": lines}
	_story_event("debt_missed:%d" % mini(debt_missed, 3))


## Trampo avulso: any job, with the stock-plus kit a player would have by its tier.
func start_quick(job_id: String) -> void:
	var def := MissionDef.load_id(job_id)
	quick_mode = true
	save_path = "user://quick.json"
	reset_new_game()
	tier = def.tier
	set_loaner_grade(mini(def.tier, 4))
	weapons_owned = ["mg", "mines", "oil", "smoke", "cannon", "rockets"].slice(0, 1 + def.tier)
	weapons_fitted = weapons_owned.duplicate()
	if def.tier >= 3:
		weapons_fitted = ["mg", "mines", "cannon"] if def.tier == 3 else ["mg", "oil", "rockets"]
	current_job = job_id


func save_settings() -> void:
	write_json_safe(SETTINGS_PATH, settings)


func load_settings() -> void:
	var d: Variant = read_json_safe(SETTINGS_PATH)
	if typeof(d) == TYPE_DICTIONARY:
		settings.merge(d, true)
	# 2026-12-07: the picture is locked to native res, Kodachrome, no dither; drop the old keys once.
	if int(settings.get("settings_rev", 0)) < SETTINGS_REV:
		for k in SETTINGS_RETIRED:
			settings.erase(k)
		# Until the ch1 phase 1 fix, the in-job C cycle overwrote the Options camera, so many saves
		# say chase without anyone picking it: back to the cockpit default once (D1).
		if int(settings.get("settings_rev", 0)) < 2:
			settings["camera"] = "cockpit"
		# Mix review 2026-12-09: 100 % on every group slider is now the designed balance (Sfx.trim),
		# so the old slider positions (set to fight the old, unbalanced mix) go back to 100 % once.
		if int(settings.get("settings_rev", 0)) < 3:
			for k in ["music_volume", "sfx_volume", "car_volume"]:
				settings[k] = 1.0
		# Audio rebuild 2026-12-10: new buses and sliders (0..100 %, no 150 %); every slider
		# starts from the designed mix once.
		if int(settings.get("settings_rev", 0)) < 4:
			for k in ["master_volume", "music_volume", "sfx_volume", "car_volume", "voice_volume", "ui_volume"]:
				settings[k] = 1.0
			settings["dynamics"] = "cinema"
		# 2026-12-10: Moderno moved the aimed guns to RB/LB. Old Moderno rebinds were made against
		# the A/B/X layout, so they go once.
		if int(settings.get("settings_rev", 0)) < 5:
			var pb: Dictionary = settings.get("pad_binds", {})
			pb.erase("moderno")
			settings["pad_binds"] = pb
		settings["settings_rev"] = SETTINGS_REV
		save_settings()


const WINDOW_SIZES := [[1280, 720], [1600, 900], [1920, 1080], [2560, 1080], [2560, 1440], [3440, 1440], [3840, 1600], [3840, 2160], [5120, 1440]]

signal display_changed


## Window mode, size and picture shape from the settings. "wide" fills any screen shape
## (21:9 ultrawide sees more road at the sides, nothing is stretched); "16:9" letterboxes.
func apply_display() -> void:
	display_changed.emit()
	TranslationServer.set_locale(str(settings.get("language", "pt_BR")))
	# Frame cap 0 = none. With VSync on the cap still applies below the refresh rate.
	Engine.max_fps = maxi(0, int(settings.get("fps_cap", 0)))
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if settings.get("vsync", true) else DisplayServer.VSYNC_DISABLED)
	var root := get_tree().root
	# Like any modern PC game: the 3D view and the menus always fill the window at its own aspect
	# (16:9, 21:9, 32:9...); the HUD keeps its corners in the hud_width frame (Options > Interface).
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	if not root.size_changed.is_connected(_on_window_resized):
		root.size_changed.connect(_on_window_resized)
	if not root.size_changed.is_connected(apply_ui_scale):
		root.size_changed.connect(apply_ui_scale)
	apply_ui_scale()
	# Running inside the editor's Game tab: the editor owns the window, so modes and sizes wait
	# for the standalone game (F5 with embedding off, or the exported .exe).
	if is_embedded():
		return
	var screen := DisplayServer.screen_get_size()
	match settings.get("window_mode", "borderless"):
		"fullscreen":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		"borderless":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_RESIZE_DISABLED, false)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			var ws: Array = settings.get("window_size", [1600, 900])
			var size := Vector2i(mini(int(ws[0]), screen.x), mini(int(ws[1]), screen.y))
			_applying_size = true
			DisplayServer.window_set_size(size)
			DisplayServer.window_set_position(DisplayServer.screen_get_position() + (screen - size) / 2)
			_applying_size = false


## UI SCALE (Daniel 2026-12-09: "too big UI scale, huge buttons, too much scrolling").
## The menus were laid out on a 1280x720 canvas stretched by the window height, so every screen
## showed only ~720 units of height: x2 at 1440p, x1.5 at 1080p. Now the canvas grows with the window:
## Auto targets ~960 units of height on 1080p and up (1.125 px/unit at 1080p, 1.5 at 1440p, ultrawide
## too: height decides, the width just gets more room), never less than the old 1280x720 canvas.
## Options > Interface > Escala da interface (ui_scale, 0.75..1.5) multiplies Auto; 1.5 is about the
## old size. Applied live through the root window's content_scale_factor, so every menu, the hub,
## the garage and the HUD follow, and the 3D views (GameRoot.native_fit) stay at native resolution.
const UI_SCALES := [0.75, 0.85, 1.0, 1.15, 1.3, 1.5]
const UI_BASE := Vector2(1280.0, 720.0)


## Screen pixels per canvas unit for a window of this size and a ui_scale.
static func ui_unit(win: Vector2, user_scale: float) -> float:
	if win.x <= 0.0 or win.y <= 0.0:
		return 1.0
	var target_h := clampf(win.y / 1.125, UI_BASE.y, 960.0) / clampf(user_scale, 0.5, 2.0)
	target_h = minf(target_h, 1600.0)
	return minf(win.y / target_h, minf(win.x / UI_BASE.x, win.y / UI_BASE.y))


func apply_ui_scale() -> void:
	var root := get_tree().root
	var win := Vector2(root.size)
	if win.x <= 0.0 or win.y <= 0.0:
		return
	var s0 := minf(win.x / UI_BASE.x, win.y / UI_BASE.y)
	var f := ui_unit(win, float(settings.get("ui_scale", 1.0))) / s0
	if absf(root.content_scale_factor - f) > 0.0005:
		root.content_scale_factor = f


static func is_embedded() -> bool:
	return Engine.has_method("is_embedded_in_editor") and Engine.call("is_embedded_in_editor")


var _applying_size := false
var _resize_t: SceneTreeTimer


## A window dragged to a new size is remembered (windowed mode only), saved half a second after
## the last change so a drag doesn't write the settings file every frame.
func _on_window_resized() -> void:
	if _applying_size or is_embedded() or DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return
	var sz := DisplayServer.window_get_size()
	settings["window_size"] = [sz.x, sz.y]
	_resize_t = get_tree().create_timer(0.5)
	var t := _resize_t
	t.timeout.connect(func():
		if t == _resize_t:
			save_settings())


func reset_new_game() -> void:
	cash = 2500
	reputation = 0
	tier = 1
	day = 1
	debt = 0
	debt_due = 0
	debt_missed = 0
	debt_collector = false
	condition = {}
	for id in BBVehicle.WHEEL_IDS:
		condition["tyre_" + id] = 100.0
		condition["susp_" + id] = 100.0
	for f in BBVehicle.FACINGS:
		condition["armour_" + f] = 100.0
	condition["engine"] = 100.0
	condition["brakes"] = 100.0
	condition["chassis"] = 100.0
	set_stock_parts()
	stash = []
	yard = []
	makes_owned = []
	weapon_makes = {}
	loadouts = {}
	signatures = []
	tapes = ["fita_do_chico"]
	weapons_owned = ["mg"]
	weapons_fitted = ["mg"]
	weapon_levels = {}
	weapon_salvage = {}
	reinforce = {}
	stats = {}
	vanity = {}
	completed_jobs = []
	cars_owned = ["hero_coupe"]
	current_car = "hero_coupe"
	car_states = {}
	current_job = ""
	last_result = {}
	career_done = false
	story = {"flags": {}, "seen": {}, "choices": {}}
	_refresh_yard()
	var st := get_node_or_null("/root/Story")
	if st:
		st.queue.clear()
		st.on_air.clear()


# ---------------------------------------------------------------- car build

## The hero car's tuning with the fitted upgrade tiers applied (feel spec, "Upgrades").
## kg each fitted weapon adds (mounts, ammo). The starting kit's MG is inside armour_mass already.
const WEAPON_MASS := {"mg": 0.0, "ponto50": 55.0, "turret": 70.0, "mines": 40.0, "oil": 30.0, "smoke": 20.0, "cannon": 140.0, "rockets": 90.0, "estrepes": 25.0}


## `over` previews a change without fitting it: {slot: part id} or {"make:<gun>": make id}.
func build_tuning(over := {}) -> VehicleTuning:
	var t: VehicleTuning = load("res://data/tuning/hero_coupe.tres").duplicate(true)
	var car: Dictionary = CARS.get(current_car, CARS.hero_coupe)
	_apply_mods(t, car.mods)
	if car.has("gears"):
		t.gear_ratios = PackedFloat32Array(car.gears)
	# Named parts (2026-12-10): every slot leans the car's own tuning, capped (core/parts.gd).
	var fitted := fitted_ids()
	for k in over:
		if str(k) in SLOTS:
			fitted[k] = over[k]
	Parts.apply(t, fitted)
	t.mass_stock += float(Tyres.spec(_tyre_kind_of(fitted)).mass)
	# Every gun has weight: a heavy loadout is a slower, softer-sprung car (no build clears everything).
	for w in weapons_fitted:
		var mk: String = str(over.get("make:" + str(w), weapon_makes.get(w, "")))
		t.armour_mass += WEAPON_MASS.get(w, 0.0) + Parts.make_kg(mk)
	for i in int(reinforce.get(current_car, 0)):
		t.armour_mass += float(Arsenal.REINFORCE[i][4])
	# Feel pass D3 (2026-12-04): driving assists only on Easy. Standard drives the bare car, which
	# the counter-steer allowance in BBVehicle keeps catchable; Pro also drops the impact damper.
	match settings.get("assists", "standard"):
		"easy":
			t.countersteer_assist = 0.5
			t.power_oversteer = 0.05
		"pro":
			t.countersteer_assist = 0.0
			t.power_oversteer += 0.08                # was a flat 0.2 (0.15 + 0.05) before the grip pass
			t.steer_slip_limit_deg = 11.0            # grip pass: Pro may turn the fronts past their peak
			t.impact_yaw_damping = 0.0
		_:
			t.countersteer_assist = 0.0
	t.upshift_rpm = t.redline_rpm - 200.0
	return t


func _apply_mods(t: VehicleTuning, mods: Dictionary) -> void:
	for k in mods:
		if k.ends_with("_add"):
			var key: String = k.trim_suffix("_add")
			t.set(key, t.get(key) + mods[k])
		else:
			t.set(k, t.get(k) * mods[k])


func armour_hp_per_facing(over := {}) -> float:
	var id := str(over.get("armour", fitted_id("armour")))
	var d := Parts.def(id)
	return 70.0 * (float(d.armour) if d else 1.0)


## Cars the ferro-velho sells (those with a price), once the career reaches their tier.
func cars_for_sale() -> Array[String]:
	var out: Array[String] = []
	for id in CARS:
		if CARS[id].has("price") and not id in cars_owned:
			out.append(id)
	return out


func buy_car(id: String) -> bool:
	var c: Dictionary = CARS.get(id, {})
	if not c.has("price") or id in cars_owned or cash < car_price(id) or tier < int(c.get("tier", 1)):
		return false
	cash -= car_price(id)
	cars_owned.append(id)
	save_game()
	changed.emit()
	return true


func apply_to_vehicle(v: BBVehicle) -> void:
	v.tyre_kind = tyre_kind()
	for k in condition:
		v.condition[k] = condition[k]
	v.armour_hp = armour_hp_per_facing()
	v.apply_tuning()
	v.update_wear()


func take_from_vehicle(v: BBVehicle) -> void:
	# Brand wear (named parts): a racing part loses condition faster, a truck part slower.
	var wear := {}
	for sl in SLOTS:
		var w := Parts.wear_of(fitted_id(sl), bool(parts.get(sl, {}).get("r", false)))
		for k in slot_keys(sl, condition):
			wear[k] = w
	for k in v.condition:
		var was := float(condition.get(k, v.condition[k]))
		var lost := maxf(0.0, was - float(v.condition[k]))
		condition[k] = clampf(was - lost * float(wear.get(k, 1.0)), 0.0, 100.0) if lost > 0.0 else float(v.condition[k])


# ---------------------------------------------------------------- cars

func car_name(id := "") -> String:
	return CARS.get(current_car if id == "" else id, {}).get("name", id)


## Park the current car (its damage and parts stay with it) and take another one out.
func switch_car(id: String) -> void:
	if id == current_car or not id in cars_owned:
		return
	car_states[current_car] = {"condition": condition.duplicate(), "upgrades": upgrades.duplicate(), "parts": parts.duplicate(true)}
	current_car = id
	if car_states.has(id):
		condition = car_states[id].condition.duplicate()
		parts = car_states[id].get("parts", {}).duplicate(true)
		if parts.is_empty():
			parts = _parts_from_grades(car_states[id].get("upgrades", {}))
		_fill_stock()
	else:
		for k in condition:
			condition[k] = 100.0
		set_stock_parts()        # a fresh car comes with its own factory parts
	_sync_grades()
	# Hardpoints differ per car (Arsenal.HARDPOINTS): what doesn't fit goes to storage.
	weapons_fitted.assign(Arsenal.fit_to(current_car, weapons_fitted))
	save_game()
	changed.emit()


# ---------------------------------------------------------------- tyres

## The tyre set on the current car (Tyres.KINDS): the fitted tyre part's kind.
func tyre_kind() -> String:
	return _tyre_kind_of(fitted_ids())


func _tyre_kind_of(fitted: Dictionary) -> String:
	var d := Parts.def(str(fitted.get("tyres", Parts.stock("tyres"))))
	return str(d.tyre_kind) if d and str(d.tyre_kind) != "" and Tyres.KINDS.has(str(d.tyre_kind)) else "radial"


## True when a tyre part of `kind` is fitted or waiting in the pátio.
func tyre_owned(kind: String) -> bool:
	if kind == "radial" or tyre_kind() == kind:
		return true
	return stash.any(func(e): return _is_tyre_kind(str(e.id), kind))


func _is_tyre_kind(id: String, kind: String) -> bool:
	var d := Parts.def(id)
	return d != null and d.slot == "tyres" and str(d.tyre_kind) == kind


func tyre_available(kind: String) -> bool:
	return playtest or tier >= int(Tyres.spec(kind).tier)


## Fit a tyre set of `kind`: from the pátio if you have one (free), else the shop's (Intendência
## run-flat / blindado, or a factory radial).
func fit_tyres(kind: String) -> bool:
	if tyre_kind() == kind:
		return true
	for i in stash.size():
		if _is_tyre_kind(str(stash[i].id), kind):
			return fit_from_stash(i)
	for id in Parts.for_slot("tyres"):
		var d := Parts.def(id)
		if str(d.tyre_kind) == kind and d.shop and (d.brand == "intendencia" or d.brand == "fabrica"):
			if not tyre_available(kind):
				return false
			return buy_part(id)
	return false


# ---------------------------------------------------------------- garage

func tow_fee() -> int:
	return econ.tow_fee + econ.tow_per_tier * tier


## The free gambiarra after every job: every part back to at least 60%.
func gambiarra() -> void:
	for k in condition:
		condition[k] = maxf(condition[k], GAMBIARRA_FLOOR)


func repair_cost(part: String) -> int:
	return int(ceil((100.0 - condition[part]) * REPAIR_PER_POINT * campaign_value("conserto")))


func repair_all_cost() -> int:
	var c := 0
	for k in condition:
		c += repair_cost(k)
	return c


func repair(part: String) -> bool:
	var c := repair_cost(part)
	if c <= 0 or c > cash:
		return false
	cash -= c
	condition[part] = 100.0
	save_game()
	changed.emit()
	return true


## No fiado on repairs (2026-12-10, Daniel: a rescue and a cop-out). A broke driver goes out on the
## free gambiarra and earns it back: takedowns and scrap pay job or no job, the tow never takes
## cash below zero, a wreck is capped at the job's pay, and the bicos repeat.
func repair_all() -> int:
	var spent := 0
	for k in condition.keys():
		var c := repair_cost(k)
		if c > 0 and c <= cash:
			cash -= c
			spent += c
			condition[k] = 100.0
	save_game()
	changed.emit()
	return spent


# ---------------------------------------------------------------- named parts (2026-12-10)

## Fitted part id in `slot` on the current car.
func fitted_id(slot: String) -> String:
	return str(parts.get(slot, {}).get("id", Parts.stock(slot)))


func fitted_ids() -> Dictionary:
	var out := {}
	for sl in SLOTS:
		out[sl] = fitted_id(sl)
	return out


## Factory parts in every slot (a fresh car).
func set_stock_parts() -> void:
	parts = {}
	_fill_stock()
	_sync_grades()


func _fill_stock() -> void:
	for sl in SLOTS:
		if not parts.has(sl) or not Parts.has(str(parts[sl].get("id", ""))):
			parts[sl] = {"id": Parts.stock(sl), "r": false}


## upgrades[slot] mirrors the fitted grade, for code that only wants a number (loaner checks, AI).
func _sync_grades() -> void:
	for k in upgrades.keys():
		if not k in SLOTS:
			upgrades.erase(k)
	for sl in SLOTS:
		var d := Parts.def(fitted_id(sl))
		upgrades[sl] = int(d.grade) if d else 1


## Loaner builds (quick jobs, the prologue, the menu's joy ride, test drivers): the default part
## of `grade` in every slot. Nothing goes to the pátio.
func set_loaner_grade(grade: int) -> void:
	parts = {}
	for sl in SLOTS:
		parts[sl] = {"id": Parts.default_for(sl, grade), "r": false}
	_sync_grades()


## Old saves: a slot -> tier table becomes default parts of the same grade.
func _parts_from_grades(u: Dictionary) -> Dictionary:
	var out := {}
	for sl in SLOTS:
		out[sl] = {"id": Parts.default_for(sl, clampi(int(u.get(sl, 1)), 1, 4)), "r": false}
	var tk := clampi(int(u.get("tyre_kind", 1)), 1, 3)
	if tk == 2:
		out["tyres"] = {"id": "intendencia_runflat", "r": false}
	elif tk == 3:
		out["tyres"] = {"id": "intendencia_blindado", "r": false}
	return out


## The car's condition keys that belong to a slot's part.
static func slot_keys(slot: String, cond: Dictionary) -> Array:
	match slot:
		"engine":
			return ["engine"]
		"brakes":
			return ["brakes"]
		"suspension":
			return cond.keys().filter(func(k): return str(k).begins_with("susp_"))
		"tyres":
			return cond.keys().filter(func(k): return str(k).begins_with("tyre_"))
		"armour":
			return cond.keys().filter(func(k): return str(k).begins_with("armour_"))
	return []


func _slot_cond(slot: String) -> float:
	var ks := slot_keys(slot, condition)
	if ks.is_empty():
		return 100.0
	var sum := 0.0
	for k in ks:
		sum += float(condition[k])
	return sum / ks.size()


## Moves the fitted part of `slot` to the pátio (with the condition it's in) and fits `entry`.
func _swap_in(slot: String, entry: Dictionary) -> void:
	var old: Dictionary = parts.get(slot, {"id": Parts.stock(slot), "r": false})
	stash.append({"id": str(old.id), "cond": snappedf(_slot_cond(slot), 0.1), "r": bool(old.get("r", false))})
	parts[slot] = {"id": str(entry.id), "r": bool(entry.get("r", false))}
	for k in slot_keys(slot, condition):
		condition[k] = clampf(float(entry.get("cond", 100.0)), 0.0, 100.0)
	_sync_grades()


## Fit stash entry `i` (free). The part it replaces goes to the pátio.
func fit_from_stash(i: int) -> bool:
	if i < 0 or i >= stash.size():
		return false
	var e: Dictionary = stash[i]
	var d := Parts.def(str(e.id))
	if d == null or d.kind != "car":
		return false
	stash.remove_at(i)
	_swap_in(str(d.slot), e)
	save_game()
	changed.emit()
	return true


## Shop price of a new part (Intendência under the counter costs half again).
func part_price(id: String) -> int:
	var d := Parts.def(id)
	if d == null:
		return 0
	var p := float(d.price)
	if not d.shop:
		p *= 1.5
	return int(round(p * econ.weapon_price_mult / 50.0)) * 50


## What the shop sells new: shop parts up to one faixa above yours (grade 2 from faixa 1, grade 3
## from faixa 2, never Especial); from faixa 3 a few Intendência parts come under the counter.
func shop_parts(slot: String) -> Array:
	var out: Array = []
	for id in Parts.for_slot(slot):
		if part_on_sale(id):
			out.append(id)
	return out


func part_on_sale(id: String) -> bool:
	var d := Parts.def(id)
	if d == null or d.kind != "car" or d.brand == "assinatura" or int(d.grade) > 3 or d.price <= 0:
		return false
	if d.shop:
		return playtest or int(d.faixa) <= tier
	return d.brand == "intendencia" and (playtest or tier >= 3)      # a muamba


## Buy a new part from the shop and fit it in one press (the old part goes to the pátio).
func buy_part(id: String) -> bool:
	var p := part_price(id)
	if not part_on_sale(id) or p > cash:
		return false
	cash -= p
	_swap_in(str(Parts.def(id).slot), {"id": id, "cond": 100.0, "r": false})
	save_game()
	changed.emit()
	return true


## Buy used part `i` from the pátio stock and fit it.
func buy_yard(i: int) -> bool:
	if i < 0 or i >= yard.size():
		return false
	var e: Dictionary = yard[i]
	if int(e.price) > cash:
		return false
	cash -= int(e.price)
	yard.remove_at(i)
	_swap_in(str(Parts.def(str(e.id)).slot), e)
	save_game()
	changed.emit()
	return true


## Sell stash entry `i` to the ferro-velho.
func sell_stash(i: int) -> int:
	if i < 0 or i >= stash.size():
		return 0
	var e: Dictionary = stash[i]
	var price := Parts.sell_price(str(e.id), float(e.get("cond", 100.0)), bool(e.get("r", false)))
	stash.remove_at(i)
	cash += price
	save_game()
	changed.emit()
	return price


## The ferro-velho's used stock after each job (Racer's junkyard): one part from each street brand,
## worn 60-85%, at 40-60% of new; sometimes above your faixa; one of them a Remendo rebuild.
func _refresh_yard() -> void:
	yard = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%d:%d" % [save_path, day, tier])
	var brands := ["faisca", "trovao", "ferrabras", "gaivota"]
	var remendo := rng.randi() % brands.size()
	for bi in brands.size():
		var b: String = brands[bi]
		var slots := Parts.brand_slots(b)
		if slots.is_empty():
			continue
		var g := clampi(tier + (1 if rng.randf() < 0.3 else 0) + (1 if tier >= 3 and rng.randf() < 0.4 else 0), 2, 4)
		var id := Parts.pick(b, str(slots[rng.randi() % slots.size()]), g, rng)
		if id == "":
			continue
		var d := Parts.def(id)
		var cond := snappedf(rng.randf_range(60.0, 85.0), 1.0)
		var r := bi == remendo
		var base := float(d.price) if d.price > 0 else float(UPGRADE_PRICE[clampi(int(d.grade), 1, 4) - 1])
		var price := base * rng.randf_range(0.4, 0.6) * (Parts.REMENDO_PRICE if r else 1.0)
		yard.append({"id": id, "cond": cond, "r": r, "price": maxi(200, int(round(price / 50.0)) * 50)})


## A salvage line from a run as a stash entry ({id, cond, r}; old {slot, tier} lines too).
static func salvage_entry(s: Dictionary) -> Dictionary:
	if s.has("id"):
		return {"id": str(s.id), "cond": float(s.get("cond", 70.0)), "r": bool(s.get("r", false))}
	return {"id": Parts.default_for(str(s.get("slot", "engine")), clampi(int(s.get("tier", 2)), 1, 4)), "cond": 70.0, "r": true}


## A signature part goes to the pátio once; a second win of the same one pays its worth instead.
func give_signature(id: String) -> bool:
	if not Parts.has(id):
		return false
	if id in signatures:
		cash += 3000
		return false
	signatures.append(id)
	stash.append({"id": id, "cond": 100.0, "r": false})
	return true


## Weight of gun `id` with its make (hardpoint payload and the car's mass).
func weapon_kg(id: String, make := "-") -> float:
	var mk := str(weapon_makes.get(id, "")) if make == "-" else make
	return float(WEAPON_MASS.get(id, 0.0)) + Parts.make_kg(mk)


## The make on gun `id` ("" = factory). Quick jobs and the prologue run factory guns.
func weapon_make(id: String) -> String:
	if quick_mode or prologue:
		return ""
	var mk := str(weapon_makes.get(id, ""))
	return mk if mk in makes_owned else ""


func make_price(make: String) -> int:
	var d := Parts.def(make)
	if d == null:
		return 0
	return int(round(float(d.price) * (1.5 if not d.shop else 1.0) * econ.weapon_price_mult / 50.0)) * 50


func make_on_sale(make: String) -> bool:
	var d := Parts.def(make)
	if d == null or d.kind != "weapon" or make in makes_owned:
		return false
	if d.shop:
		return playtest or tier >= int(d.faixa)
	return playtest or tier >= 3


## Buy a gun make and put it on that gun.
func buy_make(make: String) -> bool:
	var p := make_price(make)
	if not make_on_sale(make) or p > cash:
		return false
	cash -= p
	makes_owned.append(make)
	return fit_make(str(Parts.def(make).slot), make)


## Put make `make` on gun `gun` ("" back to factory). Free; refused when the payload can't take it.
func fit_make(gun: String, make: String) -> bool:
	if make != "" and not make in makes_owned:
		return false
	var was := str(weapon_makes.get(gun, ""))
	weapon_makes[gun] = make
	if gun in weapons_fitted and Arsenal.load_kg(weapons_fitted) > Arsenal.payload(current_car) + 0.01:
		weapon_makes[gun] = was
		return false
	save_game()
	changed.emit()
	return true


## Colours of the brands on the parts you can see on the car (CarUnder tints the engine's air
## cleaner, the springs and the calipers with them).
func brand_tints() -> Dictionary:
	var out := {}
	for sl in ["engine", "suspension", "brakes"]:
		var id := fitted_id(sl)
		if not id.begins_with("fabrica_"):
			out[sl] = Parts.brand_colour(id)
	return out


## Saved loadouts (two per car): store what is fitted now.
func save_loadout(i: int, label := "") -> void:
	var list: Array = loadouts.get(current_car, [{}, {}])
	while list.size() < 2:
		list.append({})
	var ps := {}
	for sl in SLOTS:
		ps[sl] = fitted_id(sl)
	list[i] = {"name": label if label != "" else ["Briga", "Corrida"][clampi(i, 0, 1)], "parts": ps,
		"weapons": weapons_fitted.duplicate(), "makes": weapon_makes.duplicate()}
	loadouts[current_car] = list
	save_game()
	changed.emit()


func loadout(i: int) -> Dictionary:
	var list: Array = loadouts.get(current_car, [])
	return list[i] if i < list.size() and typeof(list[i]) == TYPE_DICTIONARY else {}


## Put saved loadout `i` back on: parts from the pátio (the best one of each), guns and makes you
## own. Returns the slots it could not fill (part no longer in the pátio).
func apply_loadout(i: int) -> Array:
	var lo := loadout(i)
	var missing: Array = []
	if lo.is_empty():
		return missing
	for sl in SLOTS:
		var want := str(lo.get("parts", {}).get(sl, ""))
		if want == "" or want == fitted_id(sl):
			continue
		var best := -1
		for j in stash.size():
			if str(stash[j].id) == want and (best < 0 or float(stash[j].cond) > float(stash[best].cond)):
				best = j
		if best < 0:
			missing.append(sl)
			continue
		var e: Dictionary = stash[best]
		stash.remove_at(best)
		_swap_in(sl, e)
	var mk: Dictionary = lo.get("makes", {})
	for g in mk:
		if str(mk[g]) == "" or str(mk[g]) in makes_owned:
			weapon_makes[g] = str(mk[g])
	var ws: Array = (lo.get("weapons", []) as Array).filter(func(w): return w in weapons_owned)
	weapons_fitted.assign(Arsenal.fit_to(current_car, ws))
	save_game()
	changed.emit()
	return missing


## The stat bars for the current build, or with one change previewed (see build_tuning's `over`).
func loadout_stats(over := {}) -> Dictionary:
	var t := build_tuning(over)
	var fitted := fitted_ids()
	for k in over:
		if str(k) in SLOTS:
			fitted[k] = over[k]
	return Parts.stats(t, armour_hp_per_facing(over), _tyre_kind_of(fitted))


## The shop opens a weapon at its tier (Arsenal.WEAPONS); a fitted weapon takes its
## hardpoint, storing the oldest weapon already there if the hardpoint is full.
func weapon_available(id: String) -> bool:
	return playtest or tier >= int(Arsenal.WEAPONS.get(id, {}).get("tier", 1))


## Chassis reinforcement for the current car: next step [tier, price, payload, rear slot, kg] or [].
func reinforce_step() -> Array:
	var lv := int(reinforce.get(current_car, 0))
	return Arsenal.REINFORCE[lv] if lv < Arsenal.REINFORCE.size() else []


## Price of the next reinforcement step after economia.tres's weapon_price_mult (0 when maxed).
func reinforce_price() -> int:
	var st := reinforce_step()
	return 0 if st.is_empty() else int(round(int(st[1]) * econ.weapon_price_mult / 50.0)) * 50


func buy_reinforce() -> bool:
	var st := reinforce_step()
	var p := reinforce_price()
	if st.is_empty() or (not playtest and tier < int(st[0])) or p > cash:
		return false
	cash -= p
	reinforce[current_car] = int(reinforce.get(current_car, 0)) + 1
	save_game()
	changed.emit()
	return true


func buy_weapon(id: String) -> bool:
	if id in weapons_owned or not weapon_available(id):
		return false
	var p := weapon_price(id)
	if p > cash:
		return false
	cash -= p
	weapons_owned.append(id)
	weapons_fitted.assign(Arsenal.fit(current_car, weapons_fitted, id))
	save_game()
	changed.emit()
	return true


func toggle_weapon(id: String) -> void:
	if not id in weapons_owned:
		return
	if id in weapons_fitted:
		weapons_fitted.erase(id)
	else:
		weapons_fitted.assign(Arsenal.fit(current_car, weapons_fitted, id))
	save_game()
	changed.emit()


## Garage Mk of a weapon (1..3). Quick jobs and the prologue run Mk I.
func weapon_level(id: String) -> int:
	if quick_mode or prologue:
		return 1
	return clampi(int(weapon_levels.get(id, 1)), 1, 3)


## Price of the next Mk, after the 60% salvage discount when a stripped gun of the kind is in the yard.
func mk_price(id: String) -> int:
	var step := Arsenal.mk_step(id, weapon_level(id) + 1)
	if step.is_empty():
		return 0
	var p := int(round(int(step[1]) * econ.weapon_price_mult / 50.0)) * 50
	if int(weapon_salvage.get(id, 0)) > 0:
		p = int(p * (1.0 - SALVAGE_DISCOUNT))
	return p


func mk_available(id: String) -> bool:
	var step := Arsenal.mk_step(id, weapon_level(id) + 1)
	return id in weapons_owned and not step.is_empty() and (playtest or tier >= int(step[0]))


func buy_mk(id: String) -> bool:
	if not mk_available(id):
		return false
	var p := mk_price(id)
	if p > cash:
		return false
	cash -= p
	if int(weapon_salvage.get(id, 0)) > 0:
		weapon_salvage[id] = int(weapon_salvage[id]) - 1
		if weapon_salvage[id] <= 0:
			weapon_salvage.erase(id)
	weapon_levels[id] = weapon_level(id) + 1
	save_game()
	changed.emit()
	return true


## A stripped gun you already own sells for a quarter of its next Mk (Cr$ 300 when maxed).
func weapon_salvage_value(id: String) -> int:
	var step := Arsenal.mk_step(id, weapon_level(id) + 1)
	return int(int(step[1]) * 0.25) if not step.is_empty() else 300


func sell_weapon_salvage(id: String) -> int:
	if int(weapon_salvage.get(id, 0)) <= 0:
		return 0
	var price := weapon_salvage_value(id)
	weapon_salvage[id] = int(weapon_salvage[id]) - 1
	if weapon_salvage[id] <= 0:
		weapon_salvage.erase(id)
	cash += price
	save_game()
	changed.emit()
	return price


func stat(key: String) -> int:
	return int(stats.get(key, 0))


func _add_stat(key: String, n: int) -> void:
	if n != 0:
		stats[key] = stat(key) + n


## The running totals behind the vanity unlocks, from one settled run.
func _count_run(def: MissionDef, result: Dictionary) -> void:
	if quick_mode or prologue or playtest:
		return
	_add_stat("kills", int(result.get("kills", 0)))
	_add_stat("takedowns", int(result.get("takedowns", 0)))
	_add_stat("crits", int(result.get("crits", 0)))
	_add_stat("near_misses", int(result.get("near_misses", 0)))
	stats["best_chain"] = maxi(stat("best_chain"), int(result.get("best_chain", 0)))
	if result.get("totalled", false):
		_add_stat("totalled", 1)
	if result.success:
		_add_stat("jobs", 1)
		if def.type == "pega":
			_add_stat("pegas", 1)
		if def.id in MissionDef.SIDE_IDS:
			_add_stat("side_jobs", 1)
		if Weather.is_wet(str(result.get("weather", ""))):
			_add_stat("rain_jobs", 1)


# ---------------------------------------------------------------- jobs

func job_unlocked(def: MissionDef) -> bool:
	if playtest:
		return true
	if def.id in MissionDef.SIDE_IDS:
		return def.tier <= tier
	if def.tier != tier:
		return false
	for req in def.requires:
		if not req in completed_jobs:
			return false
	return true


## Called by the debrief once: pay, reputation, salvage, tow, gambiarra, tier-ups.
func settle_run(result: Dictionary) -> void:
	var def: MissionDef = MissionDef.load_id(result.job)
	if quick_mode:
		return
	if result.success:
		cash += job_pay(def) + int(result.get("bonus", 0))    # the bonus is scaled when the run ends
		reputation += def.reputation
		if not def.id in completed_jobs:
			completed_jobs.append(def.id)
		if def.type == "pega":
			if def.pink_slip != "" and not def.pink_slip in cars_owned:
				cars_owned.append(def.pink_slip)
			if not playtest:
				var was := tier
				tier = mini(tier + 1, 4)
				if tier != was:
					_story_event("tier:%d" % tier)
			if def.final:
				career_done = true
				_story_event("career_end")
	cash += int(result.get("scrap_cash", 0))         # scrap and takedowns are scaled where they are earned
	cash += int(result.get("takedown_cash", 0))      # takedowns pay on the spot, job or no job
	for s in result.get("salvage", []):
		var e := salvage_entry(s)
		if not Parts.has(str(e.id)):
			continue
		if Parts.def(str(e.id)).brand == "assinatura":
			give_signature(str(e.id))
		else:
			stash.append(e)
	for w in result.get("salvage_weapons", []):
		if Parts.has(str(w)):
			if not str(w) in makes_owned:        # a gun make stripped from a wreck
				makes_owned.append(str(w))
			continue
		if not w in weapons_owned:
			weapons_owned.append(w)
		elif Arsenal.WEAPONS.has(w):
			weapon_salvage[w] = int(weapon_salvage.get(w, 0)) + 1
	# Pega win: the rival's signature part comes with the pink slip (once).
	if result.success and def.type == "pega" and Parts.SIGNATURE_BY_CAR.has(def.pink_slip):
		give_signature(Parts.SIGNATURE_BY_CAR[def.pink_slip])
	_count_run(def, result)
	if result.get("totalled", false):
		cash = maxi(0, cash - tow_fee())
		for k in condition:
			condition[k] = 0.0
	gambiarra()
	if result.get("totalled", false) and def and not def.final:
		# A wreck never costs more to put right than the job would have paid (ch1 review
		# 2026-12-08: losing lapa_comprador put Cr$4,950 on Seu Dito's tab and ended a career).
		var full := 0
		for k in condition:
			full += repair_cost(k)
		var cap := maxi(job_pay(def), 800)
		if full > cap:
			var keep := 1.0 - float(cap) / float(full)      # repair cost is linear in missing points
			for k in condition:
				condition[k] = 100.0 - (100.0 - condition[k]) * (1.0 - keep)
	day += 1
	_debt_day()
	_refresh_yard()
	current_job = ""
	save_game()
	changed.emit()


# ---------------------------------------------------------------- save

func save_game() -> void:
	save_settings()
	if quick_mode or prologue:
		return
	var data := {
		"version": 1, "cash": cash, "reputation": reputation, "tier": tier, "day": day,
		"condition": condition, "upgrades": upgrades, "parts": parts, "stash": stash, "yard": yard,
		"makes_owned": makes_owned, "weapon_makes": weapon_makes, "loadouts": loadouts, "signatures": signatures,
		"weapons_owned": weapons_owned, "weapons_fitted": weapons_fitted,
		"weapon_levels": weapon_levels, "weapon_salvage": weapon_salvage, "reinforce": reinforce, "stats": stats, "vanity": vanity,
		"completed_jobs": completed_jobs, "cars_owned": cars_owned,
		"current_car": current_car, "car_states": car_states, "career_done": career_done,
		"debt": debt, "debt_due": debt_due, "debt_missed": debt_missed, "debt_collector": debt_collector,
		"tapes": tapes, "playtest": playtest, "story": story, "campaign": campaign,
	}
	write_json_safe(save_path, data)


## Crash-safe write: the new file goes to .tmp first, the last good copy is kept as .bak, and
## only then is the real file replaced. A power cut mid-save leaves either the old or the new.
static func write_json_safe(path: String, data: Variant) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("save: cannot write %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	if typeof(JSON.parse_string(FileAccess.get_file_as_string(tmp))) != typeof(data):
		push_warning("save: %s did not read back, keeping the old file" % tmp)
		return false
	var dir := DirAccess.open(path.get_base_dir())
	if dir == null:
		return false
	if FileAccess.file_exists(path):
		dir.copy(path, path + ".bak")
	return dir.rename(tmp, path) == OK


## The save, or its backup if the save is missing or unreadable (null when neither works).
static func read_json_safe(path: String) -> Variant:
	for p in [path, path + ".bak"]:
		if FileAccess.file_exists(p):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
			if typeof(d) == TYPE_DICTIONARY:
				if p != path:
					push_warning("save: %s unreadable, loaded the backup" % path)
				return d
	return null


func load_game() -> bool:
	var d: Variant = read_json_safe(save_path)
	if typeof(d) != TYPE_DICTIONARY:
		return false
	cash = int(d.get("cash", cash))
	reputation = int(d.get("reputation", reputation))
	tier = int(d.get("tier", tier))
	day = int(d.get("day", day))
	debt = int(d.get("debt", 0))
	debt_due = int(d.get("debt_due", day + DEBT_EVERY))
	debt_missed = int(d.get("debt_missed", 0))
	debt_collector = bool(d.get("debt_collector", false))
	for k in d.get("condition", {}):
		condition[k] = float(d.condition[k])
	var old_u := {}
	for k in d.get("upgrades", {}):
		old_u[k] = int(d.upgrades[k])
	_load_parts(d, old_u)
	tapes.assign(d.get("tapes", ["fita_do_chico"]))
	weapons_owned.assign(d.get("weapons_owned", weapons_owned))
	weapons_fitted.assign(d.get("weapons_fitted", weapons_fitted))
	weapon_levels = {}
	for k in d.get("weapon_levels", {}):
		weapon_levels[str(k)] = clampi(int(d.weapon_levels[k]), 1, 3)
	reinforce = {}
	for k in d.get("reinforce", {}):
		reinforce[str(k)] = clampi(int(d.reinforce[k]), 0, Arsenal.REINFORCE.size())
	weapon_salvage = {}
	for k in d.get("weapon_salvage", {}):
		weapon_salvage[str(k)] = maxi(0, int(d.weapon_salvage[k]))
	stats = {}
	for k in d.get("stats", {}):
		stats[str(k)] = int(d.stats[k])
	var vd: Variant = d.get("vanity", {})
	vanity = vd if typeof(vd) == TYPE_DICTIONARY else {}
	completed_jobs.assign(d.get("completed_jobs", []))
	cars_owned.assign(d.get("cars_owned", cars_owned))
	current_car = str(d.get("current_car", "hero_coupe"))
	career_done = bool(d.get("career_done", false))
	var sd: Variant = d.get("story", {})
	story = sd if typeof(sd) == TYPE_DICTIONARY else {}
	# Careers saved before the campaign options: Normal, with the old global difficulty for the enemies.
	var cd: Variant = d.get("campaign", null)
	campaign = cd if typeof(cd) == TYPE_DICTIONARY else {"inimigos": str(settings.get("difficulty", "normal"))}
	for k in ["flags", "seen", "choices"]:
		if typeof(story.get(k)) != TYPE_DICTIONARY:
			story[k] = {}
	car_states = {}
	var cs: Dictionary = d.get("car_states", {})
	for id in cs:
		var c := {}
		var u := {}
		for k in cs[id].get("condition", {}):
			c[k] = float(cs[id].condition[k])
		for k in cs[id].get("upgrades", {}):
			u[k] = int(cs[id].upgrades[k])
		var ps: Variant = cs[id].get("parts", null)
		var pd: Dictionary = _clean_fitted(ps) if typeof(ps) == TYPE_DICTIONARY else _parts_from_grades(u)
		if typeof(ps) != TYPE_DICTIONARY and int(u.get("special", 0)) > 0:
			_fit_old_special(pd, str(id))
		car_states[id] = {"condition": c, "upgrades": u, "parts": pd}
	_sanitize()
	return true


## Named parts from a save; a save from before 2026-12-10 converts: each slot's tier becomes a
## default part of that grade, a bought special becomes its signature part, tyre kits and salvage
## go to the pátio (salvage as Remendo rebuilds).
func _load_parts(d: Dictionary, old_u: Dictionary) -> void:
	stash = []
	yard = []
	makes_owned = []
	weapon_makes = {}
	loadouts = {}
	signatures = []
	if typeof(d.get("parts")) == TYPE_DICTIONARY:
		parts = _clean_fitted(d.parts)
		for e in d.get("stash", []):
			if typeof(e) == TYPE_DICTIONARY and Parts.has(str(e.get("id", ""))):
				stash.append({"id": str(e.id), "cond": clampf(float(e.get("cond", 100.0)), 0.0, 100.0), "r": bool(e.get("r", false))})
		for e in d.get("yard", []):
			if typeof(e) == TYPE_DICTIONARY and Parts.has(str(e.get("id", ""))):
				yard.append({"id": str(e.id), "cond": float(e.get("cond", 70.0)), "r": bool(e.get("r", false)), "price": int(e.get("price", 1000))})
		makes_owned.assign((d.get("makes_owned", []) as Array).map(func(m): return str(m)))
		var wm: Variant = d.get("weapon_makes", {})
		if typeof(wm) == TYPE_DICTIONARY:
			for g in wm:
				weapon_makes[str(g)] = str(wm[g])
		var lo: Variant = d.get("loadouts", {})
		if typeof(lo) == TYPE_DICTIONARY:
			loadouts = lo
		signatures.assign((d.get("signatures", []) as Array).map(func(m): return str(m)))
		if yard.is_empty():
			_refresh_yard()
		return
	# --- migration from the tier ladder
	parts = _parts_from_grades(old_u)
	for i in range(2, 4):
		if old_u.has("tyre_kit_%d" % i) and int(old_u.get("tyre_kind", 1)) != i:
			stash.append({"id": ["", "", "intendencia_runflat", "intendencia_blindado"][i], "cond": 100.0, "r": false})
	if int(old_u.get("special", 0)) > 0:
		_fit_old_special(parts, str(d.get("current_car", current_car)))
	for k in d.get("salvage", {}):
		var bits := str(k).split(":")
		if bits.size() == 2:
			for n in int(d.salvage[k]):
				stash.append({"id": Parts.default_for(bits[0], clampi(int(bits[1]), 2, 4)), "cond": 70.0, "r": true})
	_refresh_yard()


func _clean_fitted(src: Dictionary) -> Dictionary:
	var out := {}
	for sl in SLOTS:
		var e: Variant = src.get(sl)
		var id := str(e.get("id", "")) if typeof(e) == TYPE_DICTIONARY else ""
		var d := Parts.def(id)
		out[sl] = {"id": id if d and d.kind == "car" and d.slot == sl else Parts.stock(sl), "r": bool(e.get("r", false)) if typeof(e) == TYPE_DICTIONARY else false}
	return out


## A special bought before the named parts becomes its signature part, fitted in its slot; the
## part it displaces goes to the pátio.
func _fit_old_special(fitted: Dictionary, car_id: String) -> void:
	var sig := str(Parts.SPECIAL_TO_SIGNATURE.get(car_id, ""))
	var d := Parts.def(sig)
	if d == null:
		return
	var old: Dictionary = fitted.get(d.slot, {"id": Parts.stock(d.slot)})
	if not str(old.id).begins_with("fabrica_"):
		stash.append({"id": str(old.id), "cond": 100.0, "r": false})
	fitted[d.slot] = {"id": sig, "r": false}
	if not sig in signatures:
		signatures.append(sig)


## Whatever a damaged or hand-edited save says, the career stays playable.
func _sanitize() -> void:
	tier = clampi(tier, 1, 4)
	cash = maxi(cash, 0)
	debt = maxi(debt, 0)
	for k in condition:
		condition[k] = clampf(float(condition[k]), 0.0, 100.0)
	_fill_stock()
	_sync_grades()
	stash = stash.filter(func(e): return typeof(e) == TYPE_DICTIONARY and Parts.has(str(e.get("id", ""))))
	makes_owned = makes_owned.filter(func(m): return Parts.has(str(m)))
	for g in weapon_makes.keys():
		if str(weapon_makes[g]) != "" and not str(weapon_makes[g]) in makes_owned:
			weapon_makes[g] = ""
	weapons_owned.assign(weapons_owned.filter(func(w): return Arsenal.WEAPONS.has(w)))
	if not "mg" in weapons_owned:
		weapons_owned.push_front("mg")
	weapons_fitted.assign(weapons_fitted.filter(func(w): return w in weapons_owned))
	if not "mg" in weapons_fitted and Arsenal.on_mount(weapons_fitted, "hood").is_empty():
		weapons_fitted.push_front("mg")
	weapons_fitted.assign(Arsenal.fit_to(current_car, weapons_fitted))
	if not CARS.has(current_car):
		current_car = "hero_coupe"
	cars_owned.assign(cars_owned.filter(func(c): return CARS.has(c)))
	if not current_car in cars_owned:
		cars_owned.push_front(current_car)


## A story trigger fired by career state (a payment, a tier-up): the hub plays it when it opens.
## Legacy pending_story scenes give way when the roteiro has a beat for the same moment.
func _story_event(trigger: String) -> void:
	var st := get_node_or_null("/root/Story")
	if st == null:
		return
	if st.has(trigger, ["scene", "phone", "news", "card"]):
		pending_story = {}
	st.enqueue(trigger)


func new_game() -> void:
	reset_new_game()
	save_game()
	changed.emit()


func money(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + "Cr$ " + s + out
