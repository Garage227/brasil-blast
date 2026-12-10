extends RefCounted
## The named-part garage (Named-Part Garage Plan v1, approved by Daniel 2026-12-10:
## https://claude.ai/artifact/51S73jv2w7iZjUH7ySWfdp). Read-only catalogue helpers: the parts,
## gun makes and equipment in data/parts/catalogue.tres, the brands, the slots, prices, the caps
## that keep any loadout on top of the car's own feel, and the stat bars the garage shows.
## Career state (what is fitted, the stash, the pátio) lives in Game (core/game_state.gd).
## Preload this by path (const Parts := preload("res://core/parts.gd")): no class cache needed.
##
## Canon: pillar 2 (wrecks drop the parts their faction runs), pillar 3 and feel review D6 (every
## part has a cost), D4 (parts lean the car, never replace its layout).

const CATALOGUE := "res://data/parts/catalogue.tres"

## Part slots in garage order: the 7 of the feel spec plus the two equipment slots.
const SLOTS := ["engine", "gearbox", "diff", "suspension", "tyres", "brakes", "armour", "ram", "nitro"]
const SLOT_NAMES := {
	"engine": "Motor", "gearbox": "Câmbio", "diff": "Diferencial", "suspension": "Suspensão",
	"tyres": "Pneus", "brakes": "Freios", "armour": "Chapa", "ram": "Para-choque", "nitro": "Garrafa",
}
const GROUPS := [["Motor e trem de força", ["engine", "gearbox", "diff"]], ["Chão", ["suspension", "tyres", "brakes"]],
	["Chapa e equipamento", ["armour", "ram", "nitro"]]]
const GRADE_NAMES := ["", "De fábrica", "Preparada", "Competição", "Especial"]

## Invented period makers (no real brand names). Each has one strength and one cost.
const BRANDS := {
	"fabrica": {"name": "De fábrica", "short": "Fábrica", "colour": Color(0.62, 0.60, 0.56),
		"line": "O que veio no carro."},
	"faisca": {"name": "Faísca Competição", "short": "Faísca", "colour": Color(0.86, 0.14, 0.12),
		"line": "Oficina de corrida do paddock de Interlagos. \"Peça de corrida.\" Giro, leveza e resposta; gasta rápido e solta de repente."},
	"trovao": {"name": "Trovão Envenenamentos", "short": "Trovão", "colour": Color(0.98, 0.52, 0.10),
		"line": "Envenenador do subúrbio. \"Carro envenenado é Trovão.\" Torque bruto e derrapagem no pé; traseira solta e peso no nariz."},
	"ferrabras": {"name": "Ferrabrás Pesados", "short": "Ferrabrás", "colour": Color(0.95, 0.78, 0.10),
		"line": "Peça de caminhão e ônibus do ABC. \"Aguenta.\" Dura, segura e freia; pesada e lenta pra virar."},
	"gaivota": {"name": "Gaivota", "short": "Gaivota", "colour": Color(0.22, 0.56, 0.86),
		"line": "Conforto de bulevar, anúncio de Copacabana. \"Macio como a orla.\" Derrapagem calma e longa; rola, freia macio."},
	"intendencia": {"name": "Intendência (excedente)", "short": "Intendência", "colour": Color(0.40, 0.44, 0.24),
		"line": "Excedente militar com número de série raspado. Chapa, pneu e freio que não morrem; o mais pesado. Só de destroço de viatura, ou na muamba."},
	"assinatura": {"name": "Assinatura", "short": "Assinatura", "colour": Color(0.92, 0.70, 0.30),
		"line": "A peça de um rival ou de um chefão. Uma de cada, ganha na pista."},
}
## Remendo: a rebuilt part from the ferro-velho, any brand. Cheaper, wears faster.
const REMENDO_PRICE := 0.6
const REMENDO_WEAR := 1.5

## How far one part may move a tuning key (x of the car's own value), and how far the whole loadout
## may (plan v1 "Caps"). Parts sit on the 2026-12-10 grip baseline and never undo the base feel.
const PART_CAP := {"peak_mu": 0.06, "peak_torque": 0.18, "brake_torque": 0.20, "ride_freq_front": 0.25,
	"ride_freq_rear": 0.25, "arb_front": 0.35, "arb_rear": 0.35, "zeta_bump": 0.25, "zeta_rebound": 0.25,
	"steer_rate_in": 0.15, "rear_grip": 0.08}
const LOADOUT_CAP := {"peak_mu": 0.10, "peak_torque": 0.35, "brake_torque": 0.30, "ride_freq_front": 0.40,
	"ride_freq_rear": 0.40, "arb_front": 0.45, "arb_rear": 0.45, "zeta_bump": 0.40, "zeta_rebound": 0.40,
	"steer_rate_in": 0.20, "rear_grip": 0.10}

## Where a part's weight sits along the car (1 = on the nose, 0 = on the tail). The engine follows
## the car's own layout (a Besouro's engine is behind the rear axle).
const NOSE := {"gearbox": 0.6, "diff": 0.1, "suspension": 0.5, "tyres": 0.5, "brakes": 0.6, "armour": 0.5,
	"ram": 1.0, "nitro": 0.15}

## The part a loaner build, a migrated save or the AI test driver gets for a slot at a grade.
const DEFAULTS := {
	"engine": ["", "fabrica_engine", "trovao_quatro_bocas", "trovao_envenenado", "trovao_bloco_bravo"],
	"gearbox": ["", "fabrica_gearbox", "faisca_relacao_curta", "faisca_cambio_close", "faisca_cambio_corrida"],
	"diff": ["", "fabrica_diff", "ferrabras_trava_mula", "ferrabras_trava_boi", "faisca_autoblocante_interlagos"],
	"suspension": ["", "fabrica_suspension", "faisca_firme_interlagos", "faisca_suspensao_pista", "faisca_suspensao_turismo"],
	"tyres": ["", "fabrica_tyres", "gaivota_faixa_branca", "faisca_radial_largo", "faisca_radial_corrida"],
	"brakes": ["", "fabrica_brakes", "ferrabras_tambor_reforcado", "ferrabras_disco_caminhao", "intendencia_freio_viatura"],
	"armour": ["", "fabrica_armour", "ferrabras_chapa_onibus", "ferrabras_chapa_caminhao", "intendencia_chapa_blindada"],
	"ram": ["", "fabrica_ram", "fabrica_ram", "fabrica_ram", "fabrica_ram"],
	"nitro": ["", "fabrica_nitro", "fabrica_nitro", "fabrica_nitro", "fabrica_nitro"],
}

## Signature parts: what a pega win (by the rival car it hands over) or a boss gives, once.
const SIGNATURE_BY_CAR := {"cometa_gt": "sig_diferencial_tiao", "besouro_turbo": "sig_compressor_sonia",
	"furacao_v8": "sig_pneus_marcao", "viuva_negra": "sig_chapa_major"}
## The old per-car specials (bought at faixa 3 before 2026-12-10) and the signature each became.
const SPECIAL_TO_SIGNATURE := {"hero_coupe": "sig_comando_bravo", "cometa_gt": "sig_diferencial_tiao",
	"furacao_v8": "sig_pneus_marcao", "viuva_negra": "sig_chapa_major", "besouro_turbo": "sig_compressor_sonia",
	"lebre_1600": "sig_carburacao_dupla", "perua_brava": "sig_parachoque_aco"}

## Which brands each wreck kind runs (run_controller SALVAGE): what you destroy is what you can fit.
const FACTION_BRANDS := {
	"sedan": ["faisca", "trovao"], "wagon": ["gaivota"], "taxi": ["gaivota"], "van": ["ferrabras"],
	"truck": ["ferrabras"], "bus": ["ferrabras"], "pickup": ["trovao"], "blindado": ["intendencia"],
	"patrol": ["intendencia"], "police": ["intendencia"], "rival": ["faisca", "trovao"], "coronel": ["intendencia", "trovao"],
}

static var _defs := {}
static var _order: Array = []


static func _load() -> void:
	if not _defs.is_empty():
		return
	var cat: Resource = load(CATALOGUE)
	if cat == null:
		push_error("Parts: %s did not load" % CATALOGUE)
		return
	for p in cat.get("parts"):
		if p != null and str(p.id) != "":
			_defs[str(p.id)] = p
			_order.append(str(p.id))


## The PartDef for `id` (null when unknown).
static func def(id: String) -> Resource:
	_load()
	return _defs.get(id)


static func has(id: String) -> bool:
	_load()
	return _defs.has(id)


static func all_ids() -> Array:
	_load()
	return _order


## Every car part for `slot`, in catalogue order.
static func for_slot(slot: String) -> Array:
	_load()
	return _order.filter(func(i): return _defs[i].kind == "car" and _defs[i].slot == slot)


## Every make of gun `gun` (WeaponSystem id), factory make not included.
static func makes_for(gun: String) -> Array:
	_load()
	return _order.filter(func(i): return _defs[i].kind == "weapon" and _defs[i].slot == gun)


static func stock(slot: String) -> String:
	return "fabrica_" + slot


static func default_for(slot: String, grade: int) -> String:
	var row: Array = DEFAULTS.get(slot, [])
	return str(row[clampi(grade, 1, 4)]) if row.size() == 5 else stock(slot)


static func brand(id: String) -> Dictionary:
	var d := def(id)
	return BRANDS.get(d.brand if d else "fabrica", BRANDS.fabrica)


static func brand_colour(id: String) -> Color:
	return brand(id).colour


static func name_of(id: String) -> String:
	var d := def(id)
	return str(d.name) if d else id


static func grade_name(id: String) -> String:
	var d := def(id)
	if d == null:
		return ""
	if d.brand == "assinatura":
		return "Assinatura"
	return GRADE_NAMES[clampi(int(d.grade), 1, 4)]


## A part's sell price at the ferro-velho: a quarter of new plus Cr$150, scaled by its condition.
static func sell_price(id: String, cond: float, remendo: bool) -> int:
	var d := def(id)
	if d == null:
		return 0
	var base: float = float(d.price) if int(d.price) > 0 else float([0, 300, 2500, 5000, 8500][clampi(int(d.grade), 1, 4)])
	var v: float = base * 0.25 * clampf(cond / 100.0, 0.3, 1.0) * (REMENDO_PRICE if remendo else 1.0) + 150.0
	return int(round(v / 10.0)) * 10


## The wear multiplier of a stash/fitted entry.
static func wear_of(id: String, remendo: bool) -> float:
	var d := def(id)
	return (float(d.wear) if d else 1.0) * (REMENDO_WEAR if remendo else 1.0)


## A part of `brand` for `slot` at or below `grade` (the closest one), "" when the brand makes none.
static func pick(brand_id: String, slot: String, grade: int, rng: RandomNumberGenerator = null) -> String:
	_load()
	var best: Array = []
	var best_g := 0
	for i in _order:
		var d: Resource = _defs[i]
		if d.kind != "car" or d.slot != slot or d.brand != brand_id or int(d.grade) > grade:
			continue
		if int(d.grade) > best_g:
			best = [i]
			best_g = int(d.grade)
		elif int(d.grade) == best_g:
			best.append(i)
	if best.is_empty():
		return ""
	return str(best[rng.randi() % best.size()]) if rng else str(best[0])


## Slots a brand makes parts for.
static func brand_slots(brand_id: String) -> Array:
	_load()
	var out: Array = []
	for i in _order:
		var d: Resource = _defs[i]
		if d.kind == "car" and d.brand == brand_id and not d.slot in out:
			out.append(d.slot)
	return out


# ---------------------------------------------------------------- applying to a car

## Applies the fitted parts to tuning `t` (already carrying the car's own mods). `fitted` is
## slot -> part id. Per-part and whole-loadout caps hold on the keys in PART_CAP. Returns
## {armour: x armour per facing, tyre_kind: String}.
static func apply(t: Resource, fitted: Dictionary) -> Dictionary:
	_load()
	var base := {}
	for k in LOADOUT_CAP:
		base[k] = float(t.get(k))
	var armour := 1.0
	var tyre_kind := "radial"
	var front_engine := float(t.weight_front) > 0.45
	for slot in SLOTS:
		var d := def(str(fitted.get(slot, stock(slot))))
		if d == null:
			continue
		for k in d.mods:
			var v: float = float(d.mods[k])
			if k.ends_with("_add"):
				var key: String = k.trim_suffix("_add")
				t.set(key, t.get(key) + v)
			else:
				if PART_CAP.has(k):
					v = clampf(v, 1.0 - PART_CAP[k], 1.0 + PART_CAP[k])
				t.set(k, t.get(k) * v)
		var kg := float(d.kg)
		if kg != 0.0:
			if slot == "armour":
				t.armour_mass += kg
			else:
				var m0: float = t.mass_stock + t.armour_mass
				var nose: float = (0.9 if front_engine else 0.1) if slot == "engine" else float(NOSE.get(slot, 0.5))
				t.weight_front = clampf((t.weight_front * m0 + nose * kg) / maxf(1.0, m0 + kg), 0.3, 0.7)
				t.mass_stock += kg
		armour *= float(d.armour)
		if slot == "tyres" and str(d.tyre_kind) != "":
			tyre_kind = str(d.tyre_kind)
	for k in LOADOUT_CAP:
		var lo: float = base[k] * (1.0 - LOADOUT_CAP[k])
		var hi: float = base[k] * (1.0 + LOADOUT_CAP[k])
		t.set(k, clampf(float(t.get(k)), minf(lo, hi), maxf(lo, hi)))
	t.diff_lock = clampf(t.diff_lock, 0.0, 0.9)
	t.shift_time = maxf(0.06, t.shift_time)
	t.brake_bias_front = clampf(t.brake_bias_front, 0.5, 0.85)
	return {"armour": armour, "tyre_kind": tyre_kind}


## Spec multipliers of gun make `make` ("" = factory): merged by WeaponSystem with the Mk's.
static func make_mods(make: String) -> Dictionary:
	var d := def(make)
	return d.mods if d and d.kind == "weapon" else {}


static func make_kg(make: String) -> float:
	var d := def(make)
	return float(d.kg) if d and d.kind == "weapon" else 0.0


# ---------------------------------------------------------------- stat bars

## The straight-line estimate runs ~7% quick of the real car (no clutch slip, ideal launch):
## tools/parts_test holds it to the autotest drag strip.
const ACCEL_CAL := 1.07
const STAT_KEYS := ["speed", "accel", "grip", "response", "slide", "brake", "armour", "weight"]
const STAT_NAMES := {"speed": "Velocidade", "accel": "Arrancada", "grip": "Aderência", "response": "Resposta",
	"slide": "Derrapagem", "brake": "Freio", "armour": "Chapa", "weight": "Peso"}
## Each bar's range (raw value at 0 and at 1). Weight reads "more is more", shown in red when it grows.
const STAT_RANGE := {"speed": [140.0, 240.0], "accel": [14.0, 5.0], "grip": [0.70, 1.10], "response": [0.5, 1.6],
	"slide": [0.0, 1.0], "brake": [60.0, 30.0], "armour": [50.0, 220.0], "weight": [1000.0, 1900.0]}
const STAT_UNITS := {"speed": "%d km/h", "accel": "0–100 em %.1f s", "grip": "%.2f g", "response": "%.2f",
	"slide": "%.2f", "brake": "100–0 em %d m", "armour": "%d por lado", "weight": "%d kg"}


## The garage's driving words from a finished tuning. Raw values are physics estimates (a straight-line
## run with the car's gears, drag and traction; grip and braking from the tyre); tools/parts_test
## checks they move the same way as the real car on the autotest strip.
static func stats(t: Resource, armour_hp: float, tyre_kind := "radial") -> Dictionary:
	var g := 9.81
	var m: float = t.mass_stock + t.armour_mass
	var r: float = t.wheel_radius
	var mu: float = (t.peak_mu + float(Tyres.spec(tyre_kind).get("mu", 0.0))) * (1.0 - t.load_sensitivity * clampf(m / 1400.0 - 1.0, -0.5, 0.8))
	var run := _straight_run(t, m, mu)
	var raw := {
		"speed": run.top,
		"accel": run.t100 * ACCEL_CAL,
		"grip": mu * 0.86,
		"response": (0.18 / maxf(0.05, t.steer_rate_in)) * sqrt(1400.0 / m) * (1.0 + 0.35 * (t.ride_freq_front / 1.45 - 1.0))
			* (1.0 + 0.15 * (t.arb_front / 11000.0 - 1.0)) / sqrt(maxf(0.3, t.inertia.y / 3300.0)) * (t.max_steer_deg / 34.0),
		"slide": clampf(0.35 + t.power_oversteer * 1.4 + (1.15 - t.rear_grip) * 2.0 + t.diff_lock * 0.25
			+ (t.rear_grip_slide_deg - 11.0) * 0.05 - (t.ride_freq_rear / 1.55 - 1.0) * 0.3, 0.0, 1.0),
		"brake": _stop_m(t, m, mu, r),
		"armour": armour_hp,
		"weight": m,
	}
	var out := {}
	for k in STAT_KEYS:
		var rg: Array = STAT_RANGE[k]
		out[k] = clampf((float(raw[k]) - rg[0]) / (rg[1] - rg[0]), 0.0, 1.0)
	out["raw"] = raw
	return out


static func stat_text(key: String, raw: float) -> String:
	# Feel bars read in plain words, not a coefficient (plan v1: "plain-word stat bars").
	if key == "response":
		return ["preguiçosa", "mansa", "na mão", "afiada", "nervosa"][clampi(int((raw - 0.6) / 0.25), 0, 4)]
	if key == "slide":
		return ["presa", "comportada", "solta", "bem solta", "selvagem"][clampi(int(raw / 0.2), 0, 4)]
	var f: String = STAT_UNITS[key]
	return f % (int(round(raw)) if f.contains("%d") else raw)


static func _engine_torque(t: Resource, rpm: float) -> float:
	var share := 1.0
	if t.torque_curve:
		share = t.torque_curve.sample_baked(clampf(rpm / t.redline_rpm, 0.0, 1.0))
	return t.peak_torque * share


## Full-throttle straight-line run from rest: 0–100 km/h time and top speed (km/h).
static func _straight_run(t: Resource, m: float, mu: float) -> Dictionary:
	var g := 9.81
	var v := 0.0
	var gear := 0
	var dt := 0.02
	var time := 0.0
	var t100 := 60.0
	var shift := 0.0
	var ratios: PackedFloat32Array = t.gear_ratios
	var rear_share: float = 1.0 - t.weight_front
	var traction: float = mu * g * m * clampf(rear_share + 0.08, 0.3, 0.8) * t.rear_grip
	var top := 0.0
	var still := 0
	while time < 60.0:
		var ratio: float = ratios[gear] * t.final_drive
		var rpm := maxf(t.idle_rpm * 1.6, v / t.wheel_radius * ratio * 60.0 / TAU)
		if rpm > t.upshift_rpm and gear < ratios.size() - 1:
			gear += 1
			shift = t.shift_time
			continue
		var drive := 0.0
		if shift > 0.0:
			shift -= dt
		elif rpm < t.redline_rpm:
			drive = minf(traction, _engine_torque(t, rpm) * ratio * t.driveline_efficiency / t.wheel_radius)
		var resist: float = t.drag_coefficient * v * v + t.rolling_resistance * m * g
		var a := (drive - resist) / m
		v = maxf(0.0, v + a * dt)
		time += dt
		if t100 >= 60.0 and v >= 27.78:
			t100 = time
		if v > top + 0.01:
			top = v
			still = 0
		else:
			still += 1
			if still > 150 and t100 < 60.0:
				break
	return {"top": top * 3.6, "t100": minf(t100, 20.0)}


static func _stop_m(t: Resource, m: float, mu: float, r: float) -> float:
	var g := 9.81
	var v := 27.78
	var a := minf(t.brake_torque / (r * m), mu * g * 0.92)
	return v * v / (2.0 * maxf(1.0, a)) + v * t.brake_build_time * 0.5
