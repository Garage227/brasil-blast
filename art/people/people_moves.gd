extends RefCounted
## How the cast moves (2026-12-08, "polish and animate the characters"). A library of procedural
## clips for the PeopleKit rig: each clip is a function of time and a persona that returns joint
## rotations (degrees, absolute, the same convention as PeopleKit.POSES) plus a hip drop.
##
## Movement references (film guide, Character Art Bible): 70s Rio body language.
##   ginga (Tião, Chico, malandros): hips lead, shoulders roll against them, head cocked, slow tempo
##   peso (Seu Dito, Ademar, Bigode): wide stance, waddle, hands find the hips or the belly
##   frio (Major Sousa and his men): upright, nearly still, hands clasped, small exact gestures
##   herói (Juca): grounded and reserved, weight on one leg, few gestures but heavy ones
##   elétrico (Lia, the jornaleiro): quick weight shifts, bounce, hands busy
##   diva (Dona Zezé): chin up, hand at the waist, the cigarette holder held high
## Clips: idle, talk, walk, run, phone, dial, smoke, cower, dive, knocked, getup, cheer, dance,
## drive, ride, gunner, wave, point_at.
## Joint axes: +x swings a limb forward (knees bend with -x) and, in these clips only, leans the trunk
## and head forward (sample() flips it for the rig, where +x tips them back); +y turns to the figure's own left,
## +z tilts toward its left (for sh_R/hip_R, +z swings the limb out; for the left side, -z).
## No class_name: preload("res://art/people/people_moves.gd").

const PERSONAS := {
	"heroi": {"swag": 0.15, "heavy": 0.1, "tense": 0.2, "energy": 0.4, "tempo": 1.05, "gest": ["beat", "palm", "chop", "point"]},
	"ginga": {"swag": 1.0, "heavy": 0.0, "tense": 0.0, "energy": 0.7, "tempo": 1.18, "gest": ["palm", "shrug", "point", "flick", "beat"]},
	"peso": {"swag": 0.2, "heavy": 1.0, "tense": 0.1, "energy": 0.35, "tempo": 1.25, "gest": ["point", "beat", "shrug", "wave_off"]},
	"frio": {"swag": 0.0, "heavy": 0.0, "tense": 1.0, "energy": 0.15, "tempo": 1.0, "gest": ["finger", "beat"]},
	"eletrico": {"swag": 0.35, "heavy": 0.0, "tense": 0.1, "energy": 1.0, "tempo": 0.92, "gest": ["palm", "point", "flick", "shrug", "beat"]},
	"diva": {"swag": 0.7, "heavy": 0.2, "tense": 0.0, "energy": 0.5, "tempo": 1.15, "gest": ["flick", "palm", "wave_off"]},
}
const CAST_PERSONA := {
	"Juca": "heroi", "Chico": "ginga", "Seu Dito": "peso", "Lia Chave-de-Boca": "eletrico", "Sônia Faísca": "diva",
	"Dona Zezé": "diva", "Ademar do Caju": "peso", "Tião Cromado": "ginga", "Marcão Turbo": "heroi", "Zé Agulha": "eletrico",
	"Mestre Surdo": "ginga", "Major Sousa": "frio", "Homem do Major (driver)": "frio", "Homem do Major (gunner)": "frio",
	"Rádio Patrulha cop": "frio", "Bigode": "peso", "Tonhão": "peso", "Jornaleiro": "eletrico", "Malandro": "ginga",
	"Black Rio dançarino": "ginga", "Black Rio dançarina": "diva", "Senhora": "peso", "Executivo": "frio", "Garçom": "heroi",
	"Surfista": "ginga", "Operário": "heroi", "Vendedor de mate": "eletrico", "Banhista": "diva", "Gang driver": "ginga",
}
const LOOP := {"idle": true, "talk": true, "walk": true, "run": true, "phone": true, "dial": true, "smoke": true,
	"cower": true, "cheer": true, "dance": true, "drive": true, "ride": true, "gunner": true, "wave": true, "point_at": true, "shrug": true,
	"dive": false, "knocked": false, "getup": false}
const LENGTH := {"dive": 2.9, "knocked": 1.6, "getup": 1.1}     ## one-shot clip lengths (s)
const SEATED := ["drive", "ride"]


## The persona for a cast spec: spec "move", else the table, else from build and age.
static func persona(spec: Dictionary) -> Dictionary:
	var key := str(spec.get("move", CAST_PERSONA.get(str(spec.get("name", "")), "")))
	if key == "":
		if float(spec.get("girth", 1.0)) > 1.25 or float(spec.get("age", 0.3)) > 0.75:
			key = "peso"
		elif str(spec.get("top", "")) in ["suit_tie", "uniform", "farda"]:
			key = "frio"
		else:
			key = ["heroi", "ginga", "eletrico"][absi(hash(str(spec.get("name", "")))) % 3]
	var p: Dictionary = (PERSONAS[key] as Dictionary).duplicate()
	p["key"] = key
	p["seed"] = float(absi(hash(str(spec.get("name", "")))) % 997)
	p["smoker"] = "cigarette" in spec.get("extras", []) or str(spec.get("prop", "")) == "cigar_holder"
	p["fem"] = str(spec.get("sex", "m")) == "f"
	p["age"] = float(spec.get("age", 0.3))
	return p


static func is_loop(clip: String) -> bool:
	return bool(LOOP.get(clip, true))


static func length(clip: String) -> float:
	return float(LENGTH.get(clip, 0.0))


# ---- helpers ----------------------------------------------------------------------------------
static func _s(t: float, hz: float, ph := 0.0) -> float:
	return sin(TAU * hz * t + ph)


static func _rnd(i: float, seed: float) -> float:
	var v := sin(i * 12.9898 + seed * 78.233) * 43758.5453
	return v - floorf(v)


static func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


static func _add(o: Dictionary, k: String, v: Vector3) -> void:
	o[k] = (o.get(k, Vector3.ZERO) as Vector3) + v


static func _mix(o: Dictionary, pose: Dictionary, w: float) -> void:
	if w <= 0.0:
		return
	for k in pose:
		if k == "drop":
			o["drop"] = lerpf(float(o.get("drop", 0.0)), float(pose[k]), w)
		else:
			o[k] = (o.get(k, Vector3.ZERO) as Vector3).lerp(pose[k], w)


## Smooth random value in [-1, 1] that changes every `period` seconds (glances, weight shifts).
static func _drift(t: float, period: float, seed: float) -> float:
	var i := floorf(t / period)
	var f := _ease((t / period) - i)
	return lerpf(_rnd(i, seed) * 2.0 - 1.0, _rnd(i + 1.0, seed) * 2.0 - 1.0, f)


# ---- the clips --------------------------------------------------------------------------------
## Fill `o` with the pose of `clip` at time t (seconds). `extra` carries live inputs (steer, aim).
static func sample(clip: String, t: float, p: Dictionary, o: Dictionary, extra := {}) -> void:
	o.clear()
	match clip:
		"idle":
			_idle(t, p, o)
		"talk":
			_idle(t, p, o)
			_talk(t, p, o, "R")
		"shrug":
			_shrug(t, p, o)
		"walk":
			_walk(t, p, o, false)
		"run":
			_walk(t, p, o, true)
		"phone":
			_phone(t, p, o, false)
		"dial":
			_phone(t, p, o, true)
		"smoke":
			_idle(t, p, o)
			_smoke(t, p, o, 1.0)
		"cower":
			_cower(t, p, o)
		"dive":
			_dive(t, p, o)
		"knocked":
			_knocked(t, p, o)
		"getup":
			_getup(t, p, o)
		"cheer":
			_cheer(t, p, o)
		"dance":
			_dance(t, p, o)
		"drive":
			_drive(t, p, o, float(extra.get("steer", _drift(t, 2.2, p.seed) * 0.35)))
		"ride":
			_ride(t, p, o)
		"gunner":
			_gunner(t, p, o, float(extra.get("fire", 0.0)))
		"wave":
			_idle(t, p, o)
			_wave(t, p, o)
		"point_at":
			_idle(t, p, o)
			_mix(o, {"sh_R": Vector3(82, 0, 8), "el_R": Vector3(6, 0, 0), "chest": Vector3(2, 10, 0), "head": Vector3(-2, 8, 0)}, 1.0)
		_:
			_idle(t, p, o)
	# The clips above are written with +x = lean forward / look down for the trunk and head; the
	# rig's joints tip the top backward for +x, so flip those four.
	for k in ["hips", "chest", "neck", "head"]:
		if o.has(k):
			var v: Vector3 = o[k]
			o[k] = Vector3(-v.x, v.y, v.z)


## Standing still, as each persona stands. Breath, weight shifts, glances; never frozen.
static func _stance(p: Dictionary) -> Dictionary:
	match str(p.get("key", "heroi")):
		"ginga":
			return {"hips": Vector3(0, 6, 5), "hip_R": Vector3(8, 0, 9), "kn_R": Vector3(-16, 0, 0), "an_R": Vector3(8, 0, 0),
				"hip_L": Vector3(-2, 0, -5), "chest": Vector3(-6, -8, -5), "neck": Vector3(0, 3, 0), "head": Vector3(-5, 5, 6),
				"sh_L": Vector3(-6, 0, -13), "el_L": Vector3(28, -10, 0), "sh_R": Vector3(4, 0, 17), "el_R": Vector3(34, 10, 0)}
		"peso":
			return {"hip_L": Vector3(0, -6, -7), "hip_R": Vector3(0, 6, 7), "an_L": Vector3(0, 0, 7), "an_R": Vector3(0, 0, -7),
				"chest": Vector3(-5, 0, 0), "head": Vector3(4, 0, 0),
				"sh_L": Vector3(-12, 0, -36), "el_L": Vector3(72, -42, 0), "sh_R": Vector3(-12, 0, 36), "el_R": Vector3(72, 42, 0)}
		"frio":
			return {"chest": Vector3(-2, 0, 0), "head": Vector3(3, 0, 0), "hip_L": Vector3(0, 0, -2), "hip_R": Vector3(0, 0, 2),
				"sh_L": Vector3(16, 0, 6), "el_L": Vector3(62, -38, 0), "sh_R": Vector3(16, 0, -6), "el_R": Vector3(62, 38, 0)}
		"eletrico":
			return {"hip_L": Vector3(-4, 0, -6), "kn_L": Vector3(-10, 0, 0), "an_L": Vector3(6, 0, 0), "hip_R": Vector3(2, 0, 4),
				"hips": Vector3(0, -4, -3), "chest": Vector3(2, 4, 2),
				"sh_L": Vector3(4, 0, -9), "el_L": Vector3(22, 0, 0), "sh_R": Vector3(2, 0, 10), "el_R": Vector3(26, 0, 0)}
		"diva":
			return {"hips": Vector3(0, -6, -6), "hip_L": Vector3(7, 0, -3), "kn_L": Vector3(-12, 0, 0), "an_L": Vector3(6, 0, 0),
				"hip_R": Vector3(-2, 0, 4), "chest": Vector3(-4, 6, 4), "head": Vector3(-8, -8, -4),
				"sh_L": Vector3(-8, 0, -30), "el_L": Vector3(78, -46, 0), "sh_R": Vector3(26, 0, 12), "el_R": Vector3(96, 12, 0)}
	# heroi
	return {"hips": Vector3(0, 3, 3), "hip_R": Vector3(4, 0, 5), "kn_R": Vector3(-7, 0, 0), "an_R": Vector3(3, 0, 0), "hip_L": Vector3(0, 0, -3),
		"chest": Vector3(0, -3, -2), "sh_L": Vector3(2, 0, -8), "el_L": Vector3(12, 0, 0), "sh_R": Vector3(-2, 0, 9), "el_R": Vector3(15, 0, 0)}


static func _idle(t: float, p: Dictionary, o: Dictionary) -> void:
	var st := _stance(p)
	for k in st:
		o[k] = st[k]
	var sd: float = p.seed
	var e := float(p.energy)
	var breath := _s(t, 1.0 / (4.4 - e * 1.2))
	var shift := _drift(t, 7.0 - e * 3.0, sd)                  # weight from leg to leg
	var look_x := _drift(t, 3.2 - e * 1.2, sd + 3.0) * (16.0 - 8.0 * float(p.tense))
	var look_y := _drift(t, 4.1, sd + 7.0) * 4.0
	_add(o, "chest", Vector3(breath * 1.5, -shift * 2.0, -shift * 1.4))
	_add(o, "hips", Vector3(0, shift * 2.5, shift * 2.2 * (1.0 + float(p.swag))))
	_add(o, "hip_L", Vector3(0, 0, -shift * 1.5))
	_add(o, "hip_R", Vector3(0, 0, -shift * 1.5))
	_add(o, "an_L", Vector3(0, 0, shift * 1.5))
	_add(o, "an_R", Vector3(0, 0, shift * 1.5))
	_add(o, "neck", Vector3(look_y * 0.4, look_x * 0.35, 0))
	_add(o, "head", Vector3(look_y * 0.6, look_x * 0.65, shift * 1.5))
	_add(o, "sh_L", Vector3(breath * 0.8, 0, -breath * 0.6))
	_add(o, "sh_R", Vector3(breath * 0.8, 0, breath * 0.6))
	if float(p.swag) > 0.5:
		# Ginga at rest: a slow sway through the hips, the shoulders answering half a beat later.
		var g := _s(t, 0.45, sd)
		_add(o, "hips", Vector3(0, g * 3.0, g * 2.5))
		_add(o, "chest", Vector3(0, -_s(t, 0.45, sd - 0.9) * 3.0, -_s(t, 0.45, sd - 0.9) * 2.0))
		_add(o, "head", Vector3(0, 0, _s(t, 0.9, sd) * 1.5))
	if float(p.energy) > 0.8:
		# Can't stand still: a small bounce in the knees and a foot that taps.
		var b := maxf(0.0, _s(t, 1.6, sd))
		_add(o, "kn_L", Vector3(-b * 6.0, 0, 0))
		_add(o, "hip_L", Vector3(b * 3.0, 0, 0))
		o["drop"] = b * 0.012
	if p.smoker:
		_smoke(t, p, o, 0.0)


## Talking: the head nods on the words, the free hand makes the persona's gestures.
static func _talk(t: float, p: Dictionary, o: Dictionary, hand: String) -> void:
	var sd: float = p.seed
	var nod := _s(t, 1.7, sd) * 2.4 + _s(t, 0.6, sd) * 1.6
	_add(o, "head", Vector3(nod, 0, 0))
	_add(o, "neck", Vector3(nod * 0.4, 0, 0))
	var seg := 1.9 + (1.0 - float(p.energy)) * 1.0
	var i := floorf(t / seg)
	var u := t / seg - i
	var list: Array = p.get("gest", ["beat"])
	var g: String = list[int(_rnd(i, sd + 11.0) * list.size()) % list.size()]
	if _rnd(i, sd + 5.0) < 0.22 + float(p.tense) * 0.35:
		g = "rest"
	var w := _ease(u / 0.22) * (1.0 - _ease((u - 0.72) / 0.28))
	var gp := _gesture(g, t, hand, p)
	_mix(o, gp, w)


static func _gesture(g: String, t: float, hand: String, p: Dictionary) -> Dictionary:
	var sg := 1.0 if hand == "R" else -1.0
	var sh := "sh_" + hand
	var el := "el_" + hand
	var amp := 0.6 + float(p.energy) * 0.6
	match g:
		"beat":
			return {sh: Vector3(26, 0, sg * 12), el: Vector3(78 + _s(t, 2.6) * 10.0 * amp, sg * 20, 0), "chest": Vector3(3, -sg * 4, 0)}
		"palm":
			return {"sh_R": Vector3(30, 0, 14), "el_R": Vector3(62, 25, 0), "sh_L": Vector3(30, 0, -14), "el_L": Vector3(62, -25, 0),
				"chest": Vector3(-3, 0, 0), "head": Vector3(-4, 0, 0)}
		"chop":
			var c := absf(_s(t, 1.4))
			return {sh: Vector3(36 + c * 14.0, 0, sg * 10), el: Vector3(70 + c * 20.0, sg * 15, 0), "chest": Vector3(6, -sg * 6, 0)}
		"point":
			return {sh: Vector3(74, 0, sg * 6), el: Vector3(10, 0, 0), "chest": Vector3(2, -sg * 10, 0), "head": Vector3(0, -sg * 6, 0)}
		"shrug":
			return {"sh_R": Vector3(10, 0, 30), "el_R": Vector3(88, 40, 0), "sh_L": Vector3(10, 0, -30), "el_L": Vector3(88, -40, 0),
				"chest": Vector3(-6, 0, 0), "neck": Vector3(-4, 0, 0), "head": Vector3(-4, 0, sg * 10), "drop": -0.01}
		"flick":
			# The malandro's flick of the wrist: hand up beside the face, then out.
			var f := _ease(fmod(t, 1.2) / 0.3)
			return {sh: Vector3(40, 0, sg * (20 + 16 * f)), el: Vector3(120 - 50 * f, sg * 20, 0), "head": Vector3(-4, sg * 8, sg * 6), "chest": Vector3(-4, -sg * 8, 0)}
		"wave_off":
			return {sh: Vector3(28, 0, sg * (18 + _s(t, 1.8) * 12.0)), el: Vector3(66, sg * 10, 0), "head": Vector3(2, -sg * 14, 0)}
		"finger":
			# Cold: one raised finger at chest height, the rest of him still.
			return {sh: Vector3(22, 0, sg * 4), el: Vector3(96, sg * 10, 0)}
		"rest":
			return {}
	return {}


static func _walk(t: float, p: Dictionary, o: Dictionary, run: bool) -> void:
	var sw := float(p.swag)
	var hv := float(p.heavy)
	var tn := float(p.tense)
	var period := float(p.tempo) * (0.68 if run else 1.08)
	var ph := TAU * t / period
	var s := sin(ph)
	var c := cos(ph)
	var stride := (40.0 if run else 23.0) * (1.0 - hv * 0.25)
	o["hip_L"] = Vector3(stride * s, 0, -2.0 - hv * 4.0)
	o["hip_R"] = Vector3(-stride * s, 0, 2.0 + hv * 4.0)
	var bend := 70.0 if run else 42.0
	o["kn_L"] = Vector3(-6.0 - bend * pow(maxf(0.0, c), 1.6) - (12.0 if run else 0.0), 0, 0)
	o["kn_R"] = Vector3(-6.0 - bend * pow(maxf(0.0, -c), 1.6) - (12.0 if run else 0.0), 0, 0)
	# Feet stay flat on the ground in stance and point the toe in the swing.
	o["an_L"] = Vector3(-stride * s * 0.35 + maxf(0.0, -s * c) * 18.0, 0, 0)
	o["an_R"] = Vector3(stride * s * 0.35 + maxf(0.0, s * c) * 18.0, 0, 0)
	var lean := (14.0 if run else 2.0) - sw * 5.0 + tn * 1.0
	o["hips"] = Vector3(0, s * (5.0 + sw * 7.0), (c * (2.0 + hv * 4.0)) if not run else 0.0)
	o["chest"] = Vector3(lean, -s * (7.0 + sw * 6.0) * (1.0 - tn * 0.6), -c * (1.5 + hv * 3.0 + sw * 2.0))
	o["neck"] = Vector3(-lean * 0.4, s * 2.0, 0)
	o["head"] = Vector3(-lean * 0.4 + (abs(s) * -2.0 if sw > 0.5 else 0.0), s * 2.0 * sw, c * 2.0 * sw)
	var arm := (38.0 if run else 22.0) * (1.0 - tn * 0.55) * (1.0 + sw * 0.25)
	var out := 8.0 + sw * 6.0 + hv * 10.0
	o["sh_L"] = Vector3(-arm * s, 0, -out)
	o["sh_R"] = Vector3(arm * s, 0, out)
	var elb := 85.0 if run else 14.0 + sw * 10.0
	o["el_L"] = Vector3(elb + maxf(0.0, -s) * (20.0 if run else 14.0), 0, 0)
	o["el_R"] = Vector3(elb + maxf(0.0, s) * (20.0 if run else 14.0), 0, 0)
	if tn > 0.8 and not run:
		# Frio: the right hand stays in the pocket.
		o["sh_R"] = Vector3(4, 0, 12)
		o["el_R"] = Vector3(22, 30, 0)
	# Bob: lowest at the double support, highest over the planted leg.
	o["drop"] = (s * s) * (0.05 if run else 0.022) + (0.06 if run else 0.0) + hv * absf(c) * 0.008


## On the phone (orelhão or a wall phone): handset at the left ear, head tipped into it, weight
## shifting, the free hand talking or on the hip; `dial` reaches to the dial first.
static func _phone(t: float, p: Dictionary, o: Dictionary, dial: bool) -> void:
	_idle(t, p, o)
	o["sh_L"] = Vector3(78, -15, -8)
	o["el_L"] = Vector3(146, -30, 0)
	o["head"] = Vector3(8, 8, 9)
	o["neck"] = Vector3(4, 4, 4)
	_add(o, "chest", Vector3(4, 6, 3))
	if dial:
		var d := _s(t, 0.9)
		o["sh_R"] = Vector3(58, 0, 4)
		o["el_R"] = Vector3(38 + d * 6.0, 0, 0)
		o["wr_R"] = Vector3(0, 0, d * 30.0)
		_add(o, "head", Vector3(10, -6, -6))
		return
	# Free hand: a phrase of gestures, then back to the hip or the booth.
	var sd: float = p.seed
	var talk_w := _ease(_drift(t, 3.0, sd + 21.0) * 1.5 + 0.2)
	_mix(o, {"sh_R": Vector3(-8, 0, 34), "el_R": Vector3(70, 40, 0)}, 1.0 - talk_w)
	var tmp := {}
	_talk(t, p, tmp, "R")
	var gp := {}
	for k in ["sh_R", "el_R"]:
		if tmp.has(k):
			gp[k] = tmp[k]
	_mix(o, gp, talk_w)
	_add(o, "head", Vector3(_s(t, 1.7, sd) * 2.0, 0, 0))


## A drag on the cigarette every few seconds: hand to the mouth, hold, down, head lifts to exhale.
## weight 0 = only when it is due (layered on idle), 1 = the main business (clip "smoke").
static func _smoke(t: float, p: Dictionary, o: Dictionary, busy: float) -> void:
	var period := 9.0 - busy * 3.5
	var u := fmod(t + float(p.seed) * 0.37, period)
	var w := _ease(u / 0.5) * (1.0 - _ease((u - 1.7) / 0.5))
	var exhale := _ease((u - 2.0) / 0.4) * (1.0 - _ease((u - 3.4) / 0.6))
	_mix(o, {"sh_R": Vector3(38, 0, -6), "el_R": Vector3(138, 34, 0), "head": Vector3(2, -4, 0)}, w)
	_add(o, "head", Vector3(-10.0 * exhale, 0, 0))
	_add(o, "neck", Vector3(-4.0 * exhale, 0, 0))


static func _cower(t: float, p: Dictionary, o: Dictionary) -> void:
	var shake := _s(t, 7.0) * 1.5
	o["drop"] = 0.26
	o["hips"] = Vector3(6, 0, 0)
	o["hip_L"] = Vector3(62, 0, -10)
	o["hip_R"] = Vector3(62, 0, 10)
	o["kn_L"] = Vector3(-100, 0, 0)
	o["kn_R"] = Vector3(-100, 0, 0)
	o["an_L"] = Vector3(36, 0, 0)
	o["an_R"] = Vector3(36, 0, 0)
	o["chest"] = Vector3(30 + shake, 0, 0)
	o["neck"] = Vector3(20, 0, 0)
	o["head"] = Vector3(16, _s(t, 0.7) * 10.0, 0)
	o["sh_L"] = Vector3(150, 0, 18)
	o["el_L"] = Vector3(70, -20, 0)
	o["sh_R"] = Vector3(150, 0, -18)
	o["el_R"] = Vector3(70, 20, 0)


## Out of a car's way: crouch, launch forward (the figure faces the dive), land on the chest and
## forearms, lie a beat with the arms over the head, push up. 2.9 s, then idle.
static func _dive(t: float, p: Dictionary, o: Dictionary) -> void:
	var a := _ease(t / 0.14)                 # anticipation crouch
	var fly := _ease((t - 0.12) / 0.36)      # launch to horizontal
	var land := _ease((t - 0.48) / 0.14)
	var up := _ease((t - 2.0) / 0.85)        # getting up
	var tilt := fly * 84.0
	o["hips"] = Vector3(tilt * (1.0 - up), 0, 0)
	o["drop"] = lerpf(a * 0.18, 0.76, fly) * (1.0 - up)
	if t < 0.12:
		o["drop"] = a * 0.18
	o["hip_L"] = Vector3(lerpf(40.0 * a, -22.0, fly) * (1.0 - up), 0, -6)
	o["hip_R"] = Vector3(lerpf(40.0 * a, -8.0, fly) * (1.0 - up), 0, 6)
	o["kn_L"] = Vector3(lerpf(-60.0 * a, -20.0, fly) * (1.0 - up), 0, 0)
	o["kn_R"] = Vector3(lerpf(-60.0 * a, -48.0, fly) * (1.0 - up), 0, 0)
	o["an_L"] = Vector3(lerpf(20.0 * a, 30.0, fly) * (1.0 - up), 0, 0)
	o["an_R"] = Vector3(lerpf(20.0 * a, 30.0, fly) * (1.0 - up), 0, 0)
	o["chest"] = Vector3(lerpf(20.0 * a, -12.0, fly) * (1.0 - up), 0, 0)
	o["neck"] = Vector3(-16.0 * fly * (1.0 - up), 0, 0)
	o["head"] = Vector3(-14.0 * fly * (1.0 - land * 0.5) * (1.0 - up), 0, 0)
	var arms := lerpf(-30.0 * a, 165.0, fly)
	var cover := land * (1.0 - up)
	o["sh_L"] = Vector3(lerpf(arms, 150.0, cover) * (1.0 - up), 0, -12.0 - 10.0 * cover)
	o["sh_R"] = Vector3(lerpf(arms, 150.0, cover) * (1.0 - up), 0, 12.0 + 10.0 * cover)
	o["el_L"] = Vector3(lerpf(10.0, 95.0, cover) * (1.0 - up), -30.0 * cover, 0)
	o["el_R"] = Vector3(lerpf(10.0, 95.0, cover) * (1.0 - up), 30.0 * cover, 0)
	if up > 0.0:
		# Push up through a kneel.
		var k := sin(up * PI)
		o["drop"] = float(o.drop) + k * 0.32
		_add(o, "hip_L", Vector3(k * 70.0, 0, 0))
		_add(o, "kn_L", Vector3(-k * 100.0, 0, 0))
		_add(o, "hip_R", Vector3(-k * 10.0, 0, 0))
		_add(o, "kn_R", Vector3(-k * 90.0, 0, 0))
		_add(o, "chest", Vector3(k * 30.0, 0, 0))
		_add(o, "sh_R", Vector3(k * 30.0, 0, 0))


## Hit by a car: thrown back, limbs loose, down. 1.6 s, stays on the last frame.
static func _knocked(t: float, p: Dictionary, o: Dictionary) -> void:
	var f := _ease(t / 0.55)
	var fl := sin(minf(t, 0.8) * 18.0) * (1.0 - _ease(t / 0.9))
	o["hips"] = Vector3(-88.0 * f, fl * 10.0, fl * 14.0)
	o["drop"] = 0.78 * f
	o["hip_L"] = Vector3(40.0 * f + fl * 20.0, 0, -18.0 * f)
	o["hip_R"] = Vector3(18.0 * f - fl * 20.0, 0, 14.0 * f)
	o["kn_L"] = Vector3(-50.0 * f, 0, 0)
	o["kn_R"] = Vector3(-14.0 * f, 0, 0)
	o["chest"] = Vector3(-10.0 * f, fl * 12.0, 0)
	o["head"] = Vector3(-20.0 * f + fl * 15.0, 20.0 * f, 0)
	o["sh_L"] = Vector3(-30.0 * f + fl * 40.0, 0, -70.0 * f)
	o["sh_R"] = Vector3(40.0 * f - fl * 30.0, 0, 85.0 * f)
	o["el_L"] = Vector3(40.0 * f, 0, 0)
	o["el_R"] = Vector3(20.0 * f, 0, 0)


static func _getup(t: float, p: Dictionary, o: Dictionary) -> void:
	_dive(2.0 + t * 0.77, p, o)


## Baile and Maracanã crowds.
static func _cheer(t: float, p: Dictionary, o: Dictionary) -> void:
	_idle(t, p, o)
	var sd: float = p.seed
	var pump := maxf(0.0, _s(t, 1.3, sd))
	o["sh_R"] = Vector3(150 + pump * 20.0, 0, 20)
	o["el_R"] = Vector3(20 + pump * 30.0, 0, 0)
	if _rnd(floorf(t / 2.5), sd) > 0.4:
		o["sh_L"] = Vector3(150 + pump * 20.0, 0, -20)
		o["el_L"] = Vector3(20 + pump * 30.0, 0, 0)
	o["drop"] = -pump * 0.03
	_add(o, "head", Vector3(-12, 0, 0))
	_add(o, "kn_L", Vector3(-pump * 12.0, 0, 0))
	_add(o, "kn_R", Vector3(-pump * 12.0, 0, 0))


## Black Rio soul: the step-touch, hips and shoulders on the off-beat, arms swung low and wide.
static func _dance(t: float, p: Dictionary, o: Dictionary) -> void:
	var bpm := 104.0
	var b := t * bpm / 60.0
	var ph := TAU * b * 0.5
	var s := sin(ph)
	var c := cos(ph)
	var sw := 0.6 + float(p.swag) * 0.4
	o["hips"] = Vector3(0, s * 12.0 * sw, -c * 8.0 * sw)
	o["hip_L"] = Vector3(maxf(0.0, s) * 24.0, 0, -6.0 - maxf(0.0, -s) * 10.0)
	o["hip_R"] = Vector3(maxf(0.0, -s) * 24.0, 0, 6.0 + maxf(0.0, s) * 10.0)
	o["kn_L"] = Vector3(-12.0 - maxf(0.0, s) * 30.0, 0, 0)
	o["kn_R"] = Vector3(-12.0 - maxf(0.0, -s) * 30.0, 0, 0)
	o["chest"] = Vector3(6, -s * 14.0 * sw, c * 6.0)
	o["head"] = Vector3(_s(b, 1.0) * 6.0, s * 8.0, -c * 6.0)
	o["sh_L"] = Vector3(30 + c * 24.0, 0, -30 - s * 14.0)
	o["el_L"] = Vector3(70 + s * 20.0, -20, 0)
	o["sh_R"] = Vector3(30 - c * 24.0, 0, 30 - s * 14.0)
	o["el_R"] = Vector3(70 - s * 20.0, 20, 0)
	o["drop"] = 0.02 + absf(_s(b, 0.5)) * 0.025


## At the wheel: hands at ten and two turning with the steer, head into the turn, road bump.
static func _drive(t: float, p: Dictionary, o: Dictionary, steer: float) -> void:
	var st := clampf(steer, -1.0, 1.0)
	o["hip_L"] = Vector3(82, 0, -6)
	o["hip_R"] = Vector3(82, 0, 6)
	o["kn_L"] = Vector3(-78, 0, 0)
	o["kn_R"] = Vector3(-74, 0, 0)
	o["chest"] = Vector3(-8 + _s(t, 2.3) * 0.8, st * 4.0, -st * 3.0)
	o["sh_L"] = Vector3(58 + st * 12.0, 0, 12 - st * 8.0)
	o["el_L"] = Vector3(38 - st * 14.0, 0, 0)
	o["sh_R"] = Vector3(58 - st * 12.0, 0, -12 - st * 8.0)
	o["el_R"] = Vector3(38 + st * 14.0, 0, 0)
	var glance := _drift(t, 3.6, float(p.seed)) * 6.0
	o["head"] = Vector3(-2, st * 18.0 + glance, -st * 3.0)
	o["neck"] = Vector3(0, st * 6.0, 0)


static func _ride(t: float, p: Dictionary, o: Dictionary) -> void:
	o["hip_L"] = Vector3(82, 0, -8)
	o["hip_R"] = Vector3(82, 0, 8)
	o["kn_L"] = Vector3(-80, 0, 0)
	o["kn_R"] = Vector3(-80, 0, 0)
	var look := _drift(t, 3.0, float(p.seed)) * 30.0
	o["chest"] = Vector3(-10 + _s(t, 2.1) * 0.8, 10 + look * 0.2, 0)
	o["head"] = Vector3(-4, 20 + look, 0)
	o["sh_L"] = Vector3(36, 0, 16)
	o["el_L"] = Vector3(64, 0, 0)
	o["sh_R"] = Vector3(18, 0, 28)
	o["el_R"] = Vector3(52, 0, 0)


## A gunner behind a mounted gun: braced, hands at the grips, the body shakes when it fires.
static func _gunner(t: float, p: Dictionary, o: Dictionary, fire: float) -> void:
	# Bed gunner (2026-12-10, Daniel: "make dude in the back of the truck animated"). Idle loops in
	# 2.0 s (0.5/1/1.5 Hz): breathing, knees riding the bed's bumps, hips swaying, the head
	# scanning past the gun. Firing loops in 0.6 s (5/10 Hz): the recoil hammers shoulders and
	# chest, the head shakes, knees brace lower. The car's own lean comes from WeaponSystem.
	var idle := 1.0 - fire
	var bob := _s(t, 1.5) * idle + _s(t, 5.0) * fire * 0.5
	var kick := fire * (0.5 + 0.5 * _s(t, 10.0)) * 7.0
	o["hips"] = Vector3(0, 4.0 * _s(t, 0.5) * idle, 3.0 * _s(t, 0.5, 1.2) * idle)
	o["hip_L"] = Vector3(-6 - 4.0 * fire + 3.0 * bob, 0, -8)
	o["hip_R"] = Vector3(12 + 4.0 * fire + 3.0 * bob, 0, 8)
	o["kn_L"] = Vector3(-10 - 8.0 * fire - 5.0 * bob, 0, 0)
	o["kn_R"] = Vector3(-18 - 8.0 * fire - 5.0 * bob, 0, 0)
	o["an_L"] = Vector3(4.0 * fire + 2.5 * bob, 0, 0)
	o["an_R"] = Vector3(4.0 * fire + 2.5 * bob, 0, 0)
	o["chest"] = Vector3(12 + 1.8 * _s(t, 0.5) * idle + 4.0 * fire - kick, -5.0 * _s(t, 0.5) * idle, 0)
	o["neck"] = Vector3(0, 6.0 * _s(t, 0.5, 0.6) * idle, 0)
	o["head"] = Vector3(-6 + kick * 0.6 + 3.0 * _s(t, 1.0) * idle, 14.0 * _s(t, 0.5, 0.6) * idle + 3.0 * _s(t, 5.0) * fire, 0)
	o["sh_L"] = Vector3(62 + kick * 1.3 + 2.0 * _s(t, 1.0) * idle, 0, 14)
	o["el_L"] = Vector3(30 - kick * 0.8, 0, 0)
	o["sh_R"] = Vector3(62 + kick * 1.3 + 2.0 * _s(t, 1.0, 0.4) * idle, 0, -14)
	o["el_R"] = Vector3(30 - kick * 0.8, 0, 0)
	o["drop"] = 0.03 + 0.015 * fire + 0.012 * (bob * 0.5 + 0.5)


## "And what do you want me to do about it?": shoulders and open palms up, a tilt of the head,
## down again, every three seconds (Chico and the unpaid tab, opening montage).
static func _shrug(t: float, p: Dictionary, o: Dictionary) -> void:
	_idle(t, p, o)
	var u := fmod(t, 3.0)
	var w := _ease(u / 0.3) * (1.0 - _ease((u - 1.5) / 0.45))
	_mix(o, {"sh_L": Vector3(14, 0, -38), "sh_R": Vector3(14, 0, 38), "el_L": Vector3(82, 42, 0), "el_R": Vector3(82, -42, 0),
		"head": Vector3(-4, 0, 13), "neck": Vector3(-6, 0, 4)}, w)


static func _wave(t: float, p: Dictionary, o: Dictionary) -> void:
	o["sh_R"] = Vector3(20, 0, 120)
	o["el_R"] = Vector3(0, 0, 30 + _s(t, 1.8) * 24.0)
