class_name Arsenal
extends RefCounted
## The player's weapons as a shop and a loadout (Gun Art Bible v1, 2026-12-06,
## https://claude.ai/artifact/7E6MhKdmVjfcMaBmu8cyzM): which hardpoint each weapon takes, how
## many each car's hardpoints hold, the tier that opens it in the shop, and its Mk II / Mk III
## steps. Ballistics live in WeaponSystem.SPECS; this file only says what the garage sells and
## how a Mk scales those numbers. Interstate '76 gave the mechanics (hardpoints, droppers), nothing else.

const _Parts := preload("res://core/parts.gd")

## Hardpoints in garage order. Trigger groups are WeaponSystem's (primary / secondary / heavy).
const MOUNTS := ["hood", "roof", "side", "rear"]
const MOUNT_NAMES := {"hood": "Capô", "roof": "Teto", "side": "Laterais", "rear": "Traseira"}

## Shop names (the HUD uses WeaponSystem.SPECS' short names).
const NAMES := {"mg": "Metralhadora de capô", "ponto50": "Ponto 50", "turret": "Torre no teto", "mines": "Minas traseiras",
	"oil": "Tanque de óleo", "smoke": "Cortina de fumaça", "estrepes": "Estrepes", "cannon": "Canhões laterais",
	"rockets": "Casulo de foguetes"}
## Shop data per weapon: mount, price and the tier that opens it in the shop.
## A weapon stripped from a wreck or found in a crate is yours at any tier.
const WEAPONS := {
	"mg": {"mount": "hood", "price": 0, "tier": 1,
		"desc": "Par de metralhadoras refrigeradas a ar no capô. Cadência alta, boa pra pneu de longe."},
	"ponto50": {"mount": "hood", "price": 5200, "tier": 2,
		"desc": "Um cano pesado só. Bate duas vezes e meia mais forte por tiro: fura pneu e arranca chapa. Arco mais curto."},
	"turret": {"mount": "roof", "price": 3500, "tier": 2,
		"desc": "Torre de anel feita na oficina: atira pra qualquer lado enquanto você foge. Gira mais devagar que o mouse."},
	"rockets": {"mount": "roof", "price": 6000, "tier": 2,
		"desc": "Casulo de seis tubos. Rajada pesada e a única arma que trava no alvo: a resposta pro helicóptero."},
	"cannon": {"mount": "side", "price": 4500, "tier": 3,
		"desc": "Par de canhões curtos nas soleiras. Tiro de lado com empurrão de verdade; o coice empurra você também."},
	"mines": {"mount": "rear", "price": 1500, "tier": 1,
		"desc": "Calha sob o para-choque. Mina arma em 0,6 s e explode num raio de 8 m."},
	"oil": {"mount": "rear", "price": 1200, "tier": 1,
		"desc": "Tambor no porta-malas com registro. A mancha tira quase toda a aderência por 45 s."},
	"smoke": {"mount": "rear", "price": 1000, "tier": 1,
		"desc": "Latas dos dois lados do escape. Parede cinza que cega a mira de quem vem atrás."},
	"estrepes": {"mount": "rear", "price": 1400, "tier": 2,
		"desc": "Corrente de estrepes de vergalhão atravessada na pista. Cada pneu que passa leva 85 pontos."},
}

## Mk II and Mk III per weapon: [tier, price, {spec key: multiplier}, garage line].
## Keys ending in _add add instead of multiplying. "size" scales the dropped device.
const MK := {
	"mg": [[1, 1800, {"rate": 1.18, "ammo": 1.333}, "+18% cadência, 1.200 tiros"],
		[2, 4200, {"damage": 1.15, "spread": 0.71}, "+15% de dano, dispersão menor"]],
	"ponto50": [[3, 3500, {"rate": 1.18}, "+18% cadência"],
		[4, 6000, {"damage": 1.15, "ammo": 1.25}, "+15% de dano, 500 tiros"]],
	"turret": [[2, 2400, {"ammo": 1.5, "turn_rate": 1.36}, "450 tiros, gira 300°/s"],
		[3, 4800, {"damage": 1.15}, "+15% de dano"]],
	"rockets": [[3, 3000, {"ammo": 1.5}, "18 foguetes"],
		[4, 5500, {"damage": 1.2}, "+20% de dano"]],
	"cannon": [[3, 3500, {"ammo": 1.5, "rate": 1.25}, "45 granadas, 1 tiro/s"],
		[4, 6000, {"damage": 1.18}, "+18% de dano"]],
	"mines": [[2, 1600, {"ammo": 1.5}, "9 minas"],
		[3, 3200, {"damage": 1.21}, "explosão 95 → 115"]],
	"oil": [[2, 1200, {"ammo": 1.6}, "8 manchas"],
		[3, 2400, {"size": 1.3}, "mancha 1,3× maior"]],
	"smoke": [[2, 1000, {"ammo": 1.667}, "5 nuvens"],
		[3, 2000, {"size": 1.5}, "nuvem 1,5× mais longa"]],
	"estrepes": [[3, 1400, {"ammo": 1.5}, "6 correntes"],
		[4, 2800, {"size": 1.4}, "corrente 1,4× mais larga"]],
}

## Weapon size class (Interstate '76-style hardpoints, given our own rule): a hardpoint takes
## weapons up to its class. L leve, M média, P pesada.
const CLASS := {"mg": "L", "smoke": "L", "oil": "L", "estrepes": "L", "mines": "M", "turret": "M",
	"ponto50": "P", "rockets": "P", "cannon": "P"}
const CLASS_RANK := {"L": 1, "M": 2, "P": 3}
const CLASS_NAMES := {"L": "leve", "M": "média", "P": "pesada"}

## Hardpoints per car, after wheeled military vehicles: light fast scouts carry little and light,
## heavy cars carry more and bigger. Each mount is [slots, max class]; payload is the total weapon
## weight (WEAPON_MASS) the chassis takes. Weapon weight also costs handling (D6) through
## armour_mass, so a full heavy loadout is always a slower car.
## Daniel 2026-12-07: hardpoints are the gameplay logic behind the upgrades, varied per car;
## empty hardpoints are just paint (no modelled mount).
const DEFAULT_HARDPOINTS := {"hood": [1, "P"], "roof": [1, "P"], "side": [1, "P"], "rear": [2, "M"]}
const HARDPOINTS := {
	"lebre_1600": {"role": "Batedor", "payload": 130.0,
		"hood": [1, "M"], "roof": [1, "M"], "side": [0, ""], "rear": [1, "M"]},
	"besouro_turbo": {"role": "Batedor", "payload": 110.0,
		"hood": [1, "M"], "roof": [1, "M"], "side": [0, ""], "rear": [1, "M"]},
	"cometa_gt": {"role": "Caçador", "payload": 170.0,
		"hood": [1, "P"], "roof": [1, "M"], "side": [0, ""], "rear": [2, "L"]},
	"hero_coupe": {"role": "Ataque", "payload": 230.0,
		"hood": [1, "P"], "roof": [1, "P"], "side": [1, "P"], "rear": [2, "M"]},
	"furacao_v8": {"role": "Ataque", "payload": 250.0,
		"hood": [1, "M"], "roof": [1, "P"], "side": [1, "P"], "rear": [2, "M"]},
	"perua_brava": {"role": "Transporte", "payload": 300.0,
		"hood": [1, "M"], "roof": [1, "P"], "side": [1, "P"], "rear": [3, "M"]},
	"viuva_negra": {"role": "Blindado", "payload": 330.0,
		"hood": [1, "P"], "roof": [1, "P"], "side": [1, "P"], "rear": [3, "M"]},
}
const ROLE_LINES := {
	"Batedor": "Leve e rápido: poucas vagas, só armas leves e médias.",
	"Caçador": "Rápido com uma arma pesada no capô; teto e traseira leves.",
	"Ataque": "Equilibrado: uma pesada em cada ponto, traseira média.",
	"Transporte": "Comprido e pesado: carga alta e três vagas atrás.",
	"Blindado": "O mais carregado: tudo pesado, três vagas atrás. Paga em arrancada.",
}

## Chassis reinforcement (reforço de chassi), bought per car at the garage: [tier, price,
## payload add, extra rear slot, own mass kg]. The welding adds weight of its own (D6).
const REINFORCE := [[2, 2500, 60.0, 0, 25.0], [3, 5000, 60.0, 1, 25.0]]


static func _hp(car: String) -> Dictionary:
	return HARDPOINTS.get(car, {})


## Reinforcement level of `car` (0..2): `rf` if given, else the career's.
static func _rf(car: String, rf: int) -> int:
	if rf >= 0:
		return rf
	return int(Game.reinforce.get(car, 0)) if Game else 0


static func role(car: String) -> String:
	return str(_hp(car).get("role", "Ataque"))


static func weapon_class(id: String) -> String:
	return str(CLASS.get(id, "L"))


static func max_class(car: String, mount: String) -> String:
	return str(_hp(car).get(mount, DEFAULT_HARDPOINTS[mount])[1])


static func payload(car: String, rf := -1) -> float:
	var p := float(_hp(car).get("payload", 230.0))
	for i in _rf(car, rf):
		p += float(REINFORCE[i][2])
	return p


static func load_kg(fitted: Array) -> float:
	var kg := 0.0
	for w in fitted:
		kg += Game.weapon_kg(str(w))
	return kg


## True when `id` is small enough for its hardpoint on `car` (and the car has that hardpoint).
static func class_fits(car: String, id: String) -> bool:
	var m := mount_of(id)
	if capacity(car, m) <= 0:
		return false
	var mc := max_class(car, m)
	return int(CLASS_RANK.get(weapon_class(id), 1)) <= int(CLASS_RANK.get(mc, 0))


static func mount_of(id: String) -> String:
	return str(WEAPONS.get(id, {}).get("mount", "rear"))


static func capacity(car: String, mount: String, rf := -1) -> int:
	var n := int(_hp(car).get(mount, DEFAULT_HARDPOINTS[mount])[0])
	if n > 0:
		for i in _rf(car, rf):
			if mount == "rear":
				n += int(REINFORCE[i][3])
	return n


## Fitted weapons on one hardpoint, oldest first.
static func on_mount(fitted: Array, mount: String) -> Array:
	return fitted.filter(func(w): return mount_of(str(w)) == mount)


## `fitted` trimmed to what `car` can carry: class, slots, then payload (oldest weapons go to
## storage first; the hood gun is dropped last).
static func fit_to(car: String, fitted: Array) -> Array:
	var out: Array = []
	for m in MOUNTS:
		var on := on_mount(fitted, m).filter(func(w): return class_fits(car, str(w)))
		var cap := capacity(car, m)
		out.append_array(on.slice(maxi(0, on.size() - cap)))
	var order := fitted.filter(func(w): return w in out)
	while load_kg(order) > payload(car) + 0.01:
		var drop := ""
		for w in order:
			if mount_of(str(w)) != "hood" and Game.weapon_kg(str(w)) > 0.0:
				drop = str(w)
				break
		if drop == "":
			break
		order.erase(drop)
	if on_mount(order, "hood").is_empty() and capacity(car, "hood") > 0:
		order.push_front("mg")             # the MG is never dropped for nothing
	return order


## Why `id` can't go on `car` ("" when it can, maybe storing others): class or payload.
static func refusal(car: String, fitted: Array, id: String) -> String:
	var m := mount_of(id)
	if capacity(car, m) <= 0:
		return "sem ponto de fixação: %s" % MOUNT_NAMES[m]
	if not class_fits(car, id):
		return "%s só leva arma %s" % [MOUNT_NAMES[m], CLASS_NAMES.get(max_class(car, m), "")]
	if Game.weapon_kg(id) > payload(car) + 0.01:
		return "pesada demais pra este chassi"
	return ""


## Adds `id` to `fitted`: refuses a weapon above the hardpoint's class; on a full hardpoint the
## oldest weapon goes to storage; over the payload, the oldest other weapons go to storage.
static func fit(car: String, fitted: Array, id: String) -> Array:
	if refusal(car, fitted, id) != "":
		return fitted
	var out := fitted.duplicate()
	out.erase(id)
	var m := mount_of(id)
	var cap := capacity(car, m)
	var on := on_mount(out, m)
	while on.size() >= cap:
		out.erase(on.pop_front())
	out.append(id)
	while load_kg(out) > payload(car) + 0.01:
		var drop := ""
		for w in out:
			if w != id and Game.weapon_kg(str(w)) > 0.0:
				drop = str(w)
				break
		if drop == "":
			return fitted
		out.erase(drop)
	return out


## Spec multipliers for weapon `id` at Mk `level` (1..3), merged over the steps below it.
## `make` (a Parts gun make, "" = factory) leans the gun on top of its Mk (named-part garage).
static func mods(id: String, level: int, make := "") -> Dictionary:
	var out := {}
	var mk: Dictionary = _Parts.make_mods(make) if make != "" else {}
	for k in mk:
		out[k] = float(mk[k])
	var steps: Array = MK.get(id, [])
	for i in mini(level - 1, steps.size()):
		var d: Dictionary = steps[i][2]
		for k in d:
			out[k] = float(out.get(k, 1.0)) * float(d[k])
	return out


## The step that takes a weapon to Mk `level` (2 or 3): [tier, price, mods, line]; [] past Mk III.
static func mk_step(id: String, level: int) -> Array:
	var steps: Array = MK.get(id, [])
	return steps[level - 2] if level >= 2 and level - 2 < steps.size() else []


static func mk_label(level: int) -> String:
	return ["Mk I", "Mk II", "Mk III"][clampi(level, 1, 3) - 1]
