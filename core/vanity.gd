class_name Vanity
extends RefCounted
## Garage vanity kit (Gun Art Bible v1, "Vanity customisation", 2026-12-06): plates, mirror
## charms, hood mascots, decals and aero. Looks only: no mass or grip, so the feel targets hold.
## Items unlock from jobs, side jobs and running totals (Game.stats). Once earned on this PC an
## item is open in every career (the Extras rule); each car keeps its own choices in Game.vanity.
## Period: 1969-1990 private plates are yellow with black letters, two letters and four digits.

const KINDS := ["paint", "plate", "charm", "mascot", "decal", "aero_front", "aero_rear", "aero_hood", "aero_window"]
const KIND_NAMES := {"paint": "Pintura", "plate": "Placa", "charm": "Retrovisor", "mascot": "Mascote de capô", "decal": "Decalque",
	"aero_front": "Aero · frente", "aero_rear": "Aero · traseira", "aero_hood": "Aero · capô", "aero_window": "Aero · vidro traseiro"}

## id -> {kind, name, unlock, plate?}. unlock: {} always; {"stat": [key, n]}; {"job": id};
## {"tier": n}; {"career_done": true}; {"owned": n} weapons owned.
const ITEMS := {
	# Paint (the hero Opala only, 2026-12-18): the SS in blue with black stripes, the Standard in copper.
	"paint_laranja": {"kind": "paint", "name": "Laranja Ventania, faixas pretas", "unlock": {}},
	"paint_azul": {"kind": "paint", "name": "Azul SS, faixas pretas", "unlock": {}},
	"paint_cobre": {"kind": "paint", "name": "Cobre (Standard)", "unlock": {}},
	"paint_cobre_metal": {"kind": "paint", "name": "Cobre metálico", "unlock": {}},
	# Plates
	"plate_stock": {"kind": "plate", "name": "De fábrica", "plate": "", "unlock": {}},
	"plate_ju": {"kind": "plate", "name": "JU-0001", "plate": "JU-0001", "unlock": {"stat": ["jobs", 1]}},
	"plate_fv": {"kind": "plate", "name": "FV-0071", "plate": "FV-0071", "unlock": {"stat": ["jobs", 5]}},
	"plate_tr": {"kind": "plate", "name": "TR-1970", "plate": "TR-1970", "unlock": {"stat": ["pegas", 1]}},
	"plate_dt": {"kind": "plate", "name": "DT-0400", "plate": "DT-0400", "unlock": {"stat": ["debt_paid", 1]}},
	"plate_ch": {"kind": "plate", "name": "CH-0005", "plate": "CH-0005", "unlock": {"stat": ["rain_jobs", 5]}},
	"plate_pc": {"kind": "plate", "name": "PC-0013", "plate": "PC-0013", "unlock": {"stat": ["side_jobs", 13]}},
	"plate_rj": {"kind": "plate", "name": "RJ-0040", "plate": "RJ-0040", "unlock": {"stat": ["kills", 40]}},
	"plate_ss": {"kind": "plate", "name": "SS-0069", "plate": "SS-0069", "unlock": {"stat": ["takedowns", 69]}},
	"plate_zz": {"kind": "plate", "name": "ZZ-9999", "plate": "ZZ-9999", "unlock": {"career_done": true}},
	"plate_custom": {"kind": "plate", "name": "Do despachante (sua)", "plate": "*", "unlock": {"tier": 3}},
	# Mirror charms
	"charm_figa": {"kind": "charm", "name": "Figa", "unlock": {}},
	"charm_bonfim": {"kind": "charm", "name": "Fitinha do Bonfim", "unlock": {"stat": ["jobs", 3]}},
	"charm_pimenta": {"kind": "charm", "name": "Pimentinha", "unlock": {"stat": ["side_jobs", 3]}},
	"charm_dados": {"kind": "charm", "name": "Dado de pelúcia", "unlock": {"stat": ["pegas", 1]}},
	"charm_chuteira": {"kind": "charm", "name": "Chuteirinha", "unlock": {"stat": ["best_chain", 5]}},
	"charm_coelho": {"kind": "charm", "name": "Pé de coelho", "unlock": {"stat": ["crits", 10]}},
	"charm_medalha": {"kind": "charm", "name": "Medalha de São Cristóvão", "unlock": {"stat": ["near_misses", 50]}},
	"charm_terco": {"kind": "charm", "name": "Terço", "unlock": {"stat": ["totalled", 3]}},
	# Hood mascots (chrome)
	"mascot_none": {"kind": "mascot", "name": "Nenhum", "unlock": {}},
	"mascot_estrela": {"kind": "mascot", "name": "Estrela", "unlock": {"stat": ["jobs", 8]}},
	"mascot_arara": {"kind": "mascot", "name": "Arara", "unlock": {"tier": 2}},
	"mascot_sereia": {"kind": "mascot", "name": "Sereia", "unlock": {"job": "porto_maua"}},
	"mascot_galo": {"kind": "mascot", "name": "Galo de briga", "unlock": {"stat": ["takedowns", 25]}},
	"mascot_foguete": {"kind": "mascot", "name": "Foguete", "unlock": {"owned": 5}},
	"mascot_caveira": {"kind": "mascot", "name": "Caveira", "unlock": {"stat": ["kills", 100]}},
	# Decals (painted into the car's own skin)
	"decal_none": {"kind": "decal", "name": "Nenhum", "unlock": {}},
	"decal_suingue": {"kind": "decal", "name": "Adesivo Rádio Suingue", "unlock": {"stat": ["jobs", 3]}},
	"decal_labaredas": {"kind": "decal", "name": "Labaredas", "unlock": {"stat": ["takedowns", 10]}},
	"decal_71": {"kind": "decal", "name": "Número 71", "unlock": {"stat": ["pegas", 1]}},
	"decal_tri": {"kind": "decal", "name": "TRI 70", "unlock": {"stat": ["jobs", 10]}},
	"decal_oficina": {"kind": "decal", "name": "Oficina do Dito", "unlock": {"stat": ["debt_paid", 1]}},
	"decal_xadrez": {"kind": "decal", "name": "Faixa xadrez", "unlock": {"stat": ["pegas", 2]}},
	# Aero (one per slot)
	"front_none": {"kind": "aero_front", "name": "Nenhum", "unlock": {}},
	"front_queixo": {"kind": "aero_front", "name": "Queixo", "unlock": {"tier": 2}},
	"rear_none": {"kind": "aero_rear", "name": "Nenhum", "unlock": {}},
	"rear_pato": {"kind": "aero_rear", "name": "Rabo-de-pato", "unlock": {"job": "aterro_pega"}},
	"rear_asa": {"kind": "aero_rear", "name": "Aerofólio", "unlock": {"tier": 3}},
	"hood_none": {"kind": "aero_hood", "name": "Nenhum", "unlock": {}},
	"hood_tomada": {"kind": "aero_hood", "name": "Tomada de ar", "unlock": {"stat": ["near_misses", 15]}},
	"window_none": {"kind": "aero_window", "name": "Nenhum", "unlock": {}},
	"window_persiana": {"kind": "aero_window", "name": "Persiana", "unlock": {"stat": ["jobs", 8]}},
}

## Kinds only the hero car offers.
const HERO_ONLY := ["paint"]

const DEFAULTS := {"paint": "paint_laranja", "plate": "plate_stock", "charm": "charm_figa", "mascot": "mascot_none", "decal": "decal_none",
	"aero_front": "front_none", "aero_rear": "rear_none", "aero_hood": "hood_none", "aero_window": "window_none"}

const STAT_LINES := {"jobs": "Termine %d trampos", "pegas": "Ganhe %d pega(s)", "side_jobs": "Termine %d bicos (Pancadaria)",
	"rain_jobs": "Termine %d trampos na chuva", "kills": "Destrua %d carros", "takedowns": "%d carros dançaram (todas as carreiras)",
	"best_chain": "Dançaram %d em sequência", "crits": "%d acertos críticos", "near_misses": "%d raspões",
	"totalled": "Tenha o carro destruído %d vezes", "debt_paid": "Quite a conta do Seu Dito"}


static func items_of(kind: String) -> Array:
	return ITEMS.keys().filter(func(k): return ITEMS[k].kind == kind)


## Totals of every career on this PC (stats summed, best chain and flags maxed, jobs joined),
## counting the career in memory once. Quick jobs and the playtest save don't count.
static func progress() -> Dictionary:
	var stats := {}
	var jobs := {}
	var best_tier := 1
	var done := false
	var owned := 1
	var sources: Array = []
	var live := not Game.quick_mode and not Game.playtest and not Game.prologue
	for n in range(1, Game.SLOT_COUNT + 1):
		var path := Game.slot_path(n)
		if live and path == Game.save_path:
			continue
		var d: Variant = Game.read_json_safe(path)
		if typeof(d) == TYPE_DICTIONARY:
			sources.append(d)
	if live:
		sources.append({"stats": Game.stats, "completed_jobs": Game.completed_jobs, "tier": Game.tier,
			"career_done": Game.career_done, "weapons_owned": Game.weapons_owned})
	for d in sources:
		var st: Dictionary = d.get("stats", {})
		for k in st:
			if k in ["best_chain", "debt_paid"]:
				stats[k] = maxi(int(stats.get(k, 0)), int(st[k]))
			else:
				stats[k] = int(stats.get(k, 0)) + int(st[k])
		for j in d.get("completed_jobs", []):
			jobs[str(j)] = true
		best_tier = maxi(best_tier, int(d.get("tier", 1)))
		done = done or bool(d.get("career_done", false))
		owned = maxi(owned, (d.get("weapons_owned", []) as Array).size())
	return {"stats": stats, "jobs": jobs, "tier": best_tier, "done": done, "owned": owned}


static func unlocked(id: String, prog := {}) -> bool:
	if not ITEMS.has(id):
		return false
	var u: Dictionary = ITEMS[id].unlock
	if u.is_empty() or Game.playtest:
		return true
	if prog.is_empty():
		prog = progress()
	if u.has("stat") and int(prog.stats.get(str(u.stat[0]), 0)) < int(u.stat[1]):
		return false
	if u.has("job") and not prog.jobs.has(str(u.job)):
		return false
	if u.has("tier") and int(prog.tier) < int(u.tier):
		return false
	if u.has("career_done") and not prog.done:
		return false
	if u.has("owned") and int(prog.owned) < int(u.owned):
		return false
	return true


## How to earn an item, in PT-BR, with progress where there's a count.
static func condition_text(id: String, prog := {}) -> String:
	var u: Dictionary = ITEMS[id].unlock
	if u.is_empty():
		return "sempre"
	if prog.is_empty():
		prog = progress()
	if u.has("stat"):
		var k := str(u.stat[0])
		var n := int(u.stat[1])
		var line := str(STAT_LINES.get(k, k + " %d")) % n if "%d" in str(STAT_LINES.get(k, "%d")) else str(STAT_LINES.get(k, k))
		return "%s (%d/%d)" % [line, mini(int(prog.stats.get(k, 0)), n), n] if n > 1 else line
	if u.has("job"):
		var path := MissionDef.DIR + str(u.job) + ".tres"
		var title := str(u.job)
		if ResourceLoader.exists(path):
			var def := load(path) as MissionDef
			if def and def.get("title"):
				title = str(def.title)
		return "Termine \"%s\"" % title
	if u.has("tier"):
		return "Chegue à faixa %d" % int(u.tier)
	if u.has("career_done"):
		return "Termine a carreira"
	if u.has("owned"):
		return "Tenha %d armas (%d/%d)" % [int(u.owned), mini(int(prog.owned), int(u.owned)), int(u.owned)]
	return ""


## The chosen item of a kind on a car (current car by default), falling back to the default
## when the choice is unknown or no longer open.
static func choice(kind: String, car := "") -> String:
	if car == "":
		car = Game.current_car
	if Game.prologue:
		return DEFAULTS[kind]
	var d: Dictionary = Game.vanity.get(car, {})
	var id := str(d.get(kind, DEFAULTS[kind]))
	return id if ITEMS.has(id) and ITEMS[id].kind == kind else DEFAULTS[kind]


static func choose(kind: String, id: String) -> void:
	if not ITEMS.has(id) or ITEMS[id].kind != kind or not unlocked(id):
		return
	var d: Dictionary = Game.vanity.get(Game.current_car, {})
	d[kind] = id
	Game.vanity[Game.current_car] = d
	Game.save_game()
	Game.changed.emit()


## The registration to paint on the car ("" keeps the car's own).
static func plate_text(car := "") -> String:
	var id := choice("plate", car)
	var p := str(ITEMS[id].get("plate", ""))
	if p == "*":
		var d: Dictionary = Game.vanity.get(car if car != "" else Game.current_car, {})
		return str(d.get("plate_text", "BB-1971"))
	return p


static func valid_plate(t: String) -> bool:
	var r := RegEx.create_from_string("^[A-Z]{2}-[0-9]{4}$")
	return r.search(t.to_upper()) != null


static func set_custom_plate(t: String) -> bool:
	t = t.to_upper().strip_edges()
	if t.length() == 6 and not "-" in t:
		t = t.substr(0, 2) + "-" + t.substr(2)
	if not valid_plate(t) or not unlocked("plate_custom"):
		return false
	var d: Dictionary = Game.vanity.get(Game.current_car, {})
	d["plate_text"] = t
	d["plate"] = "plate_custom"
	Game.vanity[Game.current_car] = d
	Game.save_game()
	Game.changed.emit()
	return true


## Ids open now that the debrief or hub can announce: everything unlocked minus `seen`.
static func unlocked_ids(prog := {}) -> Array:
	if prog.is_empty():
		prog = progress()
	return ITEMS.keys().filter(func(k): return not ITEMS[k].unlock.is_empty() and unlocked(k, prog))
