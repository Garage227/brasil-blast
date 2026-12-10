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
const SLOTS := ["engine", "gearbox", "diff", "suspension", "tyres", "brakes", "armour"]
const SLOT_NAMES := {
	"engine": "Motor", "gearbox": "Câmbio", "diff": "Diferencial", "suspension": "Suspensão",
	"tyres": "Pneus", "brakes": "Freios", "armour": "Blindagem",
}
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
var upgrades := {}                  ## slot -> tier 1..4
var salvage := {}                   ## "slot:tier" -> count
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
var car_states := {}                ## car id -> {condition, upgrades} for the cars not in use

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

## What each upgrade costs in handling (feel pass D6): no part is free.
const UPGRADE_TRADE := {
	"engine": "+8% de torque por nível · traseira mais solta no acelerador, +15 kg na frente",
	"gearbox": "trocas mais rápidas, relação mais curta · arranca mais, perde final",
	"diff": "trava mais: sai de curva tracionando · entra pior, empurra a frente",
	"suspension": "mais firme e precisa · derrapagem chega sem aviso, pula no paralelepípedo",
	"tyres": "+3% de aderência por nível · pneu largo: arrasto maior, derrapa menos",
	"brakes": "+12% de freio por nível · disco mais pesado, +6 kg",
	"armour": "+40% de chapa por nível · +80 kg e centro de massa mais alto",
}

## One signature part per car, bought once from faixa 3. Multiplies (or adds, for _add) on top of upgrades.
const SPECIALS := {
	"hero_coupe": {"name": "Comando bravo", "desc": "+10% de torque e +300 rpm.", "mods": {"peak_torque": 1.10, "redline_rpm_add": 300.0}},
	"cometa_gt": {"name": "Diferencial curto", "desc": "Trava mais e sai de curva melhor.", "mods": {"diff_lock_add": 0.12, "peak_torque": 1.05}},
	"furacao_v8": {"name": "Pneus largos", "desc": "Mais aderência pra segurar o V8.", "mods": {"peak_mu": 1.06}},
	"viuva_negra": {"name": "Chapa dupla", "desc": "+30% de blindagem, sem perder fôlego.", "mods": {"peak_torque": 1.05}, "armour": 1.3},
	"besouro_turbo": {"name": "Turbo caseiro", "desc": "+18% de torque. Barulhento e feliz.", "mods": {"peak_torque": 1.18}},
	"lebre_1600": {"name": "Carburação dupla", "desc": "+15% de torque.", "mods": {"peak_torque": 1.15}},
	"perua_brava": {"name": "Para-choque de aço", "desc": "+25% de blindagem e frente mais firme.", "mods": {"arb_front": 1.15}, "armour": 1.25},
}
const SPECIAL_PRICE := 9000
const SPECIAL_TIER := 3
var current_job := ""
var last_result := {}               ## filled by the run, read by the debrief
## Player settings (user://settings.json). The picture is locked to the art bibles' look (GameRoot):
## only render_scale (Escala 3D), auto_res (Resolução dinâmica), dither_on (Pontilhado, midpoint strength), vsync and fps_cap touch it. Options lists every key a player sets.
var settings := {"radio_source": "trilha", "tape": "fita_do_chico", "weather": true, "camera": "cockpit", "chase_zoom": 0, "cam_orbit": true, "pad_glyphs": "auto",
	"render_scale": 1.0, "auto_res": true, "dither_on": false, "vsync": true, "fps_cap": 0, "mouse_sensitivity": 0.12, "master_volume": 1.0, "music_volume": 1.0, "sfx_volume": 1.0, "car_volume": 1.0, "voice_volume": 1.0, "ui_volume": 1.0, "dynamics": "cinema", "mirror": true,
	"window_mode": "borderless", "window_size": [1600, 900], "gearbox": "auto", "ui_scale": 1.0,
	"shake": 1.0, "rumble": true, "hitstop": true, "cinema": true, "difficulty": "normal", "assists": "standard"}
const SETTINGS_REV := 4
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
		for sl in SLOTS:
			upgrades[sl] = 4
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
	for sl in SLOTS:
		upgrades[sl] = 3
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
	for sl in SLOTS:
		upgrades[sl] = mini(def.tier, 4)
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
	upgrades = {}
	for s in SLOTS:
		upgrades[s] = 1
	salvage = {}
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
	var st := get_node_or_null("/root/Story")
	if st:
		st.queue.clear()
		st.on_air.clear()


# ---------------------------------------------------------------- car build

## The hero car's tuning with the fitted upgrade tiers applied (feel spec, "Upgrades").
## kg each fitted weapon adds (mounts, ammo). The starting kit's MG is inside armour_mass already.
const WEAPON_MASS := {"mg": 0.0, "ponto50": 55.0, "turret": 70.0, "mines": 40.0, "oil": 30.0, "smoke": 20.0, "cannon": 140.0, "rockets": 90.0, "estrepes": 25.0}


func build_tuning() -> VehicleTuning:
	var t: VehicleTuning = load("res://data/tuning/hero_coupe.tres").duplicate(true)
	var car: Dictionary = CARS.get(current_car, CARS.hero_coupe)
	_apply_mods(t, car.mods)
	if car.has("gears"):
		t.gear_ratios = PackedFloat32Array(car.gears)
	var e: int = upgrades.engine - 1
	t.peak_torque *= 1.0 + 0.08 * e
	t.redline_rpm += 200.0 * e
	# D6: every part costs something in the handling.
	t.power_oversteer += 0.025 * e
	t.mass_stock += 15.0 * e
	t.weight_front = clampf(t.weight_front + (0.004 if t.weight_front > 0.45 else -0.004) * e, 0.3, 0.7)
	var gb: int = upgrades.gearbox - 1
	t.shift_time = [0.25, 0.20, 0.15, 0.10][gb]
	t.final_drive *= 1.0 + 0.035 * gb
	t.diff_lock = [0.25, 0.40, 0.60, 0.75][upgrades.diff - 1]
	t.max_steer_deg -= 0.6 * (upgrades.diff - 1)
	var su: int = upgrades.suspension - 1
	t.tyre_relaxation *= 1.0 - 0.1 * su
	t.max_damper_speed *= 1.0 + 0.12 * su
	t.ride_freq_front += 0.15 * su
	t.ride_freq_rear += 0.15 * su
	t.zeta_bump *= 1.0 + 0.1 * su
	t.zeta_rebound *= 1.0 + 0.1 * su
	t.arb_front *= 1.0 + 0.15 * su
	t.arb_rear *= 1.0 + 0.15 * su
	t.peak_mu += 0.03 * (upgrades.tyres - 1)
	t.drag_coefficient *= 1.0 + 0.04 * (upgrades.tyres - 1)
	t.rolling_resistance *= 1.0 + 0.08 * (upgrades.tyres - 1)
	t.mass_stock += 6.0 * (upgrades.brakes - 1)
	t.mass_stock += float(Tyres.spec(tyre_kind()).mass)
	t.brake_torque *= 1.0 + 0.12 * (upgrades.brakes - 1)
	var ar: int = upgrades.armour - 1
	t.armour_mass += 80.0 * ar
	# Every gun has weight: a heavy loadout is a slower, softer-sprung car (no build clears everything).
	for w in weapons_fitted:
		t.armour_mass += WEAPON_MASS.get(w, 0.0)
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
			t.power_oversteer = 0.2
			t.impact_yaw_damping = 0.0
		_:
			t.countersteer_assist = 0.0
	t.com_height += 0.02 * ar
	if upgrades.get("special", 0) > 0:
		_apply_mods(t, SPECIALS.get(current_car, {}).get("mods", {}))
	t.upshift_rpm = t.redline_rpm - 200.0
	return t


func _apply_mods(t: VehicleTuning, mods: Dictionary) -> void:
	for k in mods:
		if k.ends_with("_add"):
			var key: String = k.trim_suffix("_add")
			t.set(key, t.get(key) + mods[k])
		else:
			t.set(k, t.get(k) * mods[k])


func armour_hp_per_facing() -> float:
	var sp: float = SPECIALS.get(current_car, {}).get("armour", 1.0) if upgrades.get("special", 0) > 0 else 1.0
	return 70.0 * (1.0 + 0.4 * (upgrades.armour - 1)) * sp


func special_available() -> bool:
	return SPECIALS.has(current_car) and upgrades.get("special", 0) == 0 and tier >= SPECIAL_TIER


func buy_special() -> bool:
	if not special_available() or cash < SPECIAL_PRICE:
		return false
	cash -= SPECIAL_PRICE
	upgrades["special"] = 1
	save_game()
	changed.emit()
	return true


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
	for k in v.condition:
		condition[k] = v.condition[k]


# ---------------------------------------------------------------- cars

func car_name(id := "") -> String:
	return CARS.get(current_car if id == "" else id, {}).get("name", id)


## Park the current car (its damage and parts stay with it) and take another one out.
func switch_car(id: String) -> void:
	if id == current_car or not id in cars_owned:
		return
	car_states[current_car] = {"condition": condition.duplicate(), "upgrades": upgrades.duplicate()}
	current_car = id
	if car_states.has(id):
		condition = car_states[id].condition.duplicate()
		upgrades = car_states[id].upgrades.duplicate()
	else:
		for k in condition:
			condition[k] = 100.0
		upgrades = {}            # a fresh car has none of the last one's special part or tyres
		for s in SLOTS:
			upgrades[s] = 1
	# Hardpoints differ per car (Arsenal.HARDPOINTS): what doesn't fit goes to storage.
	weapons_fitted.assign(Arsenal.fit_to(current_car, weapons_fitted))
	save_game()
	changed.emit()


# ---------------------------------------------------------------- tyres

## The tyre set on the current car (Tyres.KINDS). Stored per car in its upgrades as an index
## (1 radial, 2 run-flat, 3 blindado), with "tyre_kit_N" marking the kits it owns.
func tyre_kind() -> String:
	return Tyres.ORDER[clampi(int(upgrades.get("tyre_kind", 1)), 1, Tyres.ORDER.size()) - 1]


func tyre_owned(kind: String) -> bool:
	var i := Tyres.ORDER.find(kind) + 1
	return i == 1 or upgrades.has("tyre_kit_%d" % i)


func tyre_available(kind: String) -> bool:
	return tier >= int(Tyres.spec(kind).tier)


## Buy a set (if not owned) and fit it. Owned sets swap for free.
func fit_tyres(kind: String) -> bool:
	var i := Tyres.ORDER.find(kind) + 1
	if i <= 0:
		return false
	if not tyre_owned(kind):
		var price := int(Tyres.spec(kind).price)
		if not tyre_available(kind) or cash < price:
			return false
		cash -= price
		upgrades["tyre_kit_%d" % i] = 1
		# A new set goes on new: all four tyres at 100%.
		for id in BBVehicle.WHEEL_IDS:
			condition["tyre_" + id] = 100.0
	upgrades["tyre_kind"] = i
	save_game()
	changed.emit()
	return true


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


## Broke after a bad job: Seu Dito puts the rest of the repair on his tab, with his 20% on top,
## so a lost job never leaves you driving a 60% car into the next one with no way out
## (systems polish 2026-12-08: a career bot spiralled at Cr$ 0 after three tows in a row).
const TAB_MARKUP := 1.2

func repair_on_tab_cost() -> int:
	var need := repair_all_cost() - cash
	return 0 if need <= 0 or playtest else int(ceil(need * TAB_MARKUP / 50.0)) * 50


func repair_on_tab() -> int:
	var add := repair_on_tab_cost()
	if add <= 0:
		return 0
	var spent := cash
	cash = 0
	for k in condition.keys():
		condition[k] = 100.0
	if debt <= 0:
		debt_due = day + DEBT_EVERY
	debt += add
	stats["tab_repairs"] = int(stats.get("tab_repairs", 0)) + 1
	save_game()
	changed.emit()
	return spent + add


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


func upgrade_price(slot: String) -> int:
	var next: int = upgrades[slot] + 1
	if next > 4:
		return -1
	var p: int = UPGRADE_PRICE[next - 1]
	if has_salvage(slot, next):
		p = int(p * (1.0 - SALVAGE_DISCOUNT))
	return p


## Higher tiers come from the ferro-velho (stock gated by reputation tier) or from salvage.
func upgrade_available(slot: String) -> bool:
	var next: int = upgrades[slot] + 1
	if next > 4:
		return false
	return next <= tier + 1 or has_salvage(slot, next)


func buy_upgrade(slot: String) -> bool:
	if not upgrade_available(slot):
		return false
	var p := upgrade_price(slot)
	if p < 0 or p > cash:
		return false
	var next: int = upgrades[slot] + 1
	if has_salvage(slot, next):
		salvage["%s:%d" % [slot, next]] -= 1
		if salvage["%s:%d" % [slot, next]] <= 0:
			salvage.erase("%s:%d" % [slot, next])
	cash -= p
	upgrades[slot] = next
	save_game()
	changed.emit()
	return true


func has_salvage(slot: String, t: int) -> bool:
	return salvage.get("%s:%d" % [slot, t], 0) > 0


func add_salvage(slot: String, t: int) -> void:
	var key := "%s:%d" % [slot, t]
	salvage[key] = salvage.get(key, 0) + 1


## Sell a salvaged part to the ferro-velho.
func sell_salvage(key: String) -> int:
	if salvage.get(key, 0) <= 0:
		return 0
	var t := int(key.split(":")[1])
	var price := int(UPGRADE_PRICE[t - 1] * 0.25) + 150
	salvage[key] -= 1
	if salvage[key] <= 0:
		salvage.erase(key)
	cash += price
	save_game()
	changed.emit()
	return price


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
		add_salvage(s.slot, s.tier)
	for w in result.get("salvage_weapons", []):
		if not w in weapons_owned:
			weapons_owned.append(w)
		elif Arsenal.WEAPONS.has(w):
			weapon_salvage[w] = int(weapon_salvage.get(w, 0)) + 1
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
		"condition": condition, "upgrades": upgrades, "salvage": salvage,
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
	for k in d.get("upgrades", {}):
		upgrades[k] = int(d.upgrades[k])
	salvage = {}
	for k in d.get("salvage", {}):
		salvage[k] = int(d.salvage[k])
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
		car_states[id] = {"condition": c, "upgrades": u}
	_sanitize()
	return true


## Whatever a damaged or hand-edited save says, the career stays playable.
func _sanitize() -> void:
	tier = clampi(tier, 1, 4)
	cash = maxi(cash, 0)
	debt = maxi(debt, 0)
	for k in condition:
		condition[k] = clampf(float(condition[k]), 0.0, 100.0)
	for k in upgrades:
		upgrades[k] = clampi(int(upgrades[k]), 1, 4)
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
