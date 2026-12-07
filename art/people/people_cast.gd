class_name PeopleCast
extends RefCounted
## LOOK-DEV (characters): the cast of the story arc v0.1 plus the street, as specs for PeopleKit.
## Costume notes are proposals for the board, Rio 1974 pulp: flares, open collars, gold, sweat.

const SKIN := {
	"claro": Color(0.86, 0.68, 0.55), "moreno": Color(0.72, 0.50, 0.36), "pardo": Color(0.60, 0.40, 0.27),
	"escuro": Color(0.40, 0.25, 0.17), "retinto": Color(0.28, 0.17, 0.12), "oliva": Color(0.78, 0.60, 0.44),
}
const BLACK_HAIR := Color(0.06, 0.05, 0.05)
const GREY := Color(0.62, 0.61, 0.6)


static func all() -> Array:
	var c := []
	c.append_array(crew())
	c.append_array(opposition())
	c.append_array(street())
	return c


## Story cast ids (data/story/cast.json) -> look-dev names. Ids not here have no body (narrator, radio).
const IDS := {
	"juca": "Juca", "chico": "Chico", "seu_dito": "Seu Dito", "lia": "Lia Chave-de-Boca", "ademar": "Ademar do Caju",
	"zeze": "Dona Zezé", "sonia": "Sônia Faísca", "tiao": "Tião Cromado", "marcao": "Marcão Turbo", "coronel": "Major Sousa", "major_sousa": "Major Sousa",
	"bigode": "Bigode", "ze_agulha": "Zé Agulha", "mestre_surdo": "Mestre Surdo", "jornaleiro": "Jornaleiro", "tonhao": "Tonhão",
}


static func by_id(id: String) -> Dictionary:
	return by_name(str(IDS.get(id, ""))) if IDS.has(id) else {}


static func by_name(n: String) -> Dictionary:
	for s in all():
		if s.name == n:
			return s
	return {}


## The heroes and the crew.
static func crew() -> Array:
	return [
		{"name": "Juca", "head_shape": "block", "nose_shape": "broad", "role": "Hero. Chico's twin, heavier, short hair, the quiet one",
			"skin": SKIN.pardo, "height": 1.76, "girth": 1.22, "build": 1.04, "hair": "crop", "hair_col": BLACK_HAIR,
			"top": "shirt_open", "top_col": Color(0.55, 0.68, 0.78), "pattern": "plain", "sleeves": "short",
			"bottom": "jeans", "bottom_col": Color(0.20, 0.27, 0.45), "shoe_col": Color(0.85, 0.83, 0.78), "age": 0.3, "stubble": true,
			"extras": ["watch"]},
		{"name": "Chico", "head_shape": "wedge", "nose_shape": "pointy", "role": "The legend. Slimmer, longer hair, mustache, gold, Ray-Bans",
			"skin": SKIN.pardo, "height": 1.77, "girth": 0.92, "hair": "medium", "hair_col": BLACK_HAIR, "facial": "mustache",
			"sideburns": true, "glasses": "aviator", "lens_col": Color(0.2, 0.15, 0.08), "smile": true, "chest_hair": true,
			"top": "shirt_open", "top_col": Color(0.82, 0.70, 0.48), "top_col2": Color(0.42, 0.24, 0.12), "top_col3": Color(0.75, 0.35, 0.12), "pattern": "geo",
			"sleeves": "long", "bottom": "flares", "bottom_col": Color(0.92, 0.88, 0.80), "shoe_col": Color(0.35, 0.18, 0.08), "age": 0.3,
			"extras": ["chain", "watch"]},
		{"name": "Seu Dito", "head_shape": "pear", "nose_shape": "broad", "role": "Runs the oficina and ferro-velho. Grumbling mentor",
			"skin": SKIN.escuro, "height": 1.68, "girth": 1.18, "hair": "crop", "hair_col": GREY, "facial": "mustache", "beard_col": Color(0.5, 0.49, 0.47),
			"hat": "flat_cap", "hat_col": Color(0.32, 0.30, 0.26), "age": 0.85, "frown": true,
			"top": "overalls", "top_col": Color(0.85, 0.82, 0.74), "sleeves": "short", "bottom": "overalls", "bottom_col": Color(0.36, 0.42, 0.50),
			"shoe_col": Color(0.15, 0.1, 0.07), "shoes": "boots", "prop": "wrench", "extras": ["rag"]},
		{"name": "Lia Chave-de-Boca", "head_shape": "long", "nose_shape": "wedge", "role": "Young welder at the ferro-velho. Fits the guns",
			"sex": "f", "skin": SKIN.retinto, "height": 1.64, "girth": 0.95, "hair": "afro", "hair_col": BLACK_HAIR, "hat": "bandana", "hat_col": Color(0.85, 0.15, 0.12),
			"top": "tank", "top_col": Color(0.92, 0.90, 0.84), "sleeves": "none", "bottom": "overalls", "bottom_col": Color(0.30, 0.36, 0.22),
			"shoes": "boots", "shoe_col": Color(0.2, 0.13, 0.08), "age": 0.15, "smile": true,
			"extras": ["goggles", "gloves", "earrings"], "glove_col": Color(0.55, 0.38, 0.2), "prop": "torch"},
		{"name": "Sônia Faísca", "head_shape": "long", "nose_shape": "pointy", "role": "Ch.2 rival, Chico's old flame. Becomes the planner",
			"sex": "f", "skin": SKIN.oliva, "height": 1.70, "girth": 0.92, "hair": "long", "hair_col": Color(0.10, 0.06, 0.04),
			"glasses": "big", "lens_col": Color(0.25, 0.12, 0.08), "makeup": true, "lip_col": Color(0.62, 0.18, 0.16),
			"top": "jacket", "top_col": Color(0.95, 0.92, 0.85), "jacket_col": Color(0.45, 0.22, 0.10), "sleeves": "long",
			"bottom": "flares", "bottom_col": Color(0.16, 0.16, 0.2), "shoes": "boots", "shoe_col": Color(0.3, 0.15, 0.06), "age": 0.3,
			"extras": ["earrings"]},
		{"name": "Dona Zezé", "role": "Fixer with a line to the press. Ex-cabaret star of Lapa",
			"sex": "f", "skin": SKIN.moreno, "height": 1.66, "girth": 1.2, "hair": "none", "hat": "turban", "hat_col": Color(0.42, 0.12, 0.16),
			"makeup": true, "shadow_col": Color(0.2, 0.6, 0.55), "lip_col": Color(0.7, 0.1, 0.25), "smile": true, "age": 0.7,
			"top": "dress", "top_col": Color(0.42, 0.12, 0.16), "top_col2": Color(0.33, 0.09, 0.12), "pattern": "stripe", "sleeves": "long",
			"bottom": "dress", "bottom_col": Color(0.42, 0.12, 0.16), "shoes": "heels", "shoe_col": Color(0.9, 0.75, 0.3),
			"glasses": "round", "lens_col": Color(0.15, 0.3, 0.25), "extras": ["earrings", "chain"], "prop": "cigar_holder"},
		{"name": "Ademar do Caju", "role": "Bar owner at the Caju, smuggler, fences the salvage",
			"skin": SKIN.claro, "height": 1.70, "girth": 1.45, "hair": "bald", "hair_col": Color(0.25, 0.2, 0.18), "facial": "walrus",
			"beard_col": Color(0.2, 0.16, 0.14), "age": 0.65,
			"top": "tank", "top_col": Color(0.96, 0.95, 0.9), "sleeves": "none", "bottom": "suit", "bottom_col": Color(0.28, 0.26, 0.24),
			"shoe_col": Color(0.1, 0.08, 0.07), "extras": ["apron", "toothpick", "chain"], "apron_col": Color(0.9, 0.88, 0.8), "prop": "bottle"},
		{"name": "Tião Cromado", "head_shape": "wedge", "nose_shape": "pointy", "role": "Ch.1 rival, loudmouth, chrome everywhere",
			"skin": SKIN.moreno, "height": 1.80, "girth": 1.12, "build": 1.08, "hair": "pompadour", "hair_col": BLACK_HAIR, "facial": "mustache",
			"glasses": "aviator", "lens_col": Color(0.75, 0.78, 0.85), "smile": true, "chest_hair": true, "sideburns": true,
			"top": "shirt_open", "top_col": Color(0.48, 0.26, 0.12), "pattern": "plain", "sleeves": "long",
			"bottom": "flares", "bottom_col": Color(0.32, 0.23, 0.15), "shoe_col": Color(0.42, 0.24, 0.10), "age": 0.35,
			"extras": ["chain", "watch"]},
		{"name": "Marcão Turbo", "role": "Ch.3 rival, pure muscle and ego",
			"skin": SKIN.retinto, "height": 1.92, "girth": 1.1, "build": 1.28, "hair": "afro_big", "hair_col": BLACK_HAIR, "facial": "goatee",
			"top": "tank", "top_col": Color(0.95, 0.75, 0.10), "sleeves": "none", "bottom": "flares", "bottom_col": Color(0.12, 0.12, 0.14),
			"shoe_col": Color(0.9, 0.9, 0.9), "age": 0.3, "frown": true, "extras": ["sweatband", "chain"]},
		{"name": "Zé Agulha", "role": "Suingue 94,1 DJ, the chorus of the campaign",
			"skin": SKIN.escuro, "height": 1.74, "girth": 0.88, "hair": "afro_big", "hair_col": BLACK_HAIR, "glasses": "round",
			"lens_col": Color(0.6, 0.35, 0.1), "smile": true, "facial": "pencil",
			"top": "shirt_open", "top_col": Color(0.42, 0.20, 0.55), "top_col2": Color(0.95, 0.80, 0.2), "pattern": "floral", "sleeves": "long",
			"bottom": "flares", "bottom_col": Color(0.85, 0.72, 0.45), "shoe_col": Color(0.4, 0.2, 0.08), "age": 0.4,
			"extras": ["headphones", "chain"], "prop": "mic"},
		{"name": "Mestre Surdo", "role": "Leader of the Trovão Black sound crew",
			"skin": SKIN.retinto, "height": 1.78, "girth": 1.15, "hair": "afro", "hair_col": BLACK_HAIR, "facial": "beard",
			"glasses": "big", "lens_col": Color(0.05, 0.05, 0.05), "hat": "", "smile": true,
			"top": "jacket", "top_col": Color(0.95, 0.92, 0.85), "jacket_col": Color(0.95, 0.92, 0.85), "sleeves": "long",
			"bottom": "flares", "bottom_col": Color(0.95, 0.92, 0.85), "shoe_col": Color(0.85, 0.15, 0.1), "age": 0.5, "extras": ["chain"]},
	]


## The Major's side, the police, the bicho, the gangs.
static func opposition() -> Array:
	return [
		{"name": "Major Sousa", "head_shape": "long", "nose_shape": "hook", "role": "Major Sousa, Army intelligence (E2, Comando Militar do Leste), racketeer on the side. Seen only at the finale",
			"skin": SKIN.claro, "height": 1.82, "girth": 1.05, "hair": "slick", "hair_col": Color(0.42, 0.41, 0.39), "facial": "mustache",
			"beard_col": Color(0.36, 0.35, 0.33), "glasses": "big", "lens_col": Color(0.52, 0.48, 0.40), "age": 0.7, "frown": true,
			# Look revision 2026-12-06 (Daniel: no banana-republic villains; O Agente Secreto is the target):
			# E2 works in plain clothes. A tergal suit in grey-brown, cream shirt, narrow brown tie, thick
			# tortoiseshell glasses with clear lenses, a cigarette. A man from an office, not a parade.
			"top": "suit_tie", "top_col": Color(0.80, 0.76, 0.66), "jacket_col": Color(0.36, 0.33, 0.28), "tie_col": Color(0.24, 0.17, 0.12),
			"sleeves": "long", "bottom": "suit", "bottom_col": Color(0.36, 0.33, 0.28), "shoe_col": Color(0.10, 0.07, 0.05),
			"extras": ["watch", "cigarette"]},
		{"name": "Homem do Major (driver)", "head_shape": "block", "nose_shape": "wedge", "role": "Plainclothes off-duty cop, red sedans",
			"skin": SKIN.moreno, "height": 1.78, "girth": 1.1, "hair": "short", "hair_col": BLACK_HAIR, "facial": "mustache", "glasses": "aviator",
			"lens_col": Color(0.06, 0.06, 0.06), "frown": true, "top": "shirt", "top_col": Color(0.66, 0.58, 0.42), "sleeves": "short",
			"bottom": "suit", "bottom_col": Color(0.18, 0.18, 0.2), "shoe_col": Color(0.08, 0.06, 0.05), "age": 0.45, "extras": ["holster"], "prop": "revolver"},
		{"name": "Homem do Major (gunner)", "head_shape": "wedge", "nose_shape": "hook", "role": "Shotgun man in the back seat and the black pickup bed",
			"skin": SKIN.claro, "height": 1.80, "girth": 1.2, "hair": "crop", "hair_col": Color(0.3, 0.2, 0.12), "facial": "mustache", "glasses": "aviator",
			"lens_col": Color(0.06, 0.06, 0.06), "frown": true, "top": "jacket", "top_col": Color(0.9, 0.88, 0.85), "jacket_col": Color(0.12, 0.12, 0.13),
			"sleeves": "long", "bottom": "suit", "bottom_col": Color(0.12, 0.12, 0.13), "shoe_col": Color(0.06, 0.05, 0.05), "age": 0.4,
			"prop": "shotgun"},
		{"name": "Rádio Patrulha cop", "role": "Police: patrol cars and the tall wagon",
			"skin": SKIN.pardo, "height": 1.76, "girth": 1.08, "hair": "crop", "hair_col": BLACK_HAIR, "facial": "mustache", "hat": "quepe",
			"hat_col": Color(0.55, 0.52, 0.42), "hat_band": Color(0.1, 0.1, 0.1), "frown": true,
			"top": "uniform", "top_col": Color(0.62, 0.58, 0.46), "sleeves": "short", "tie": false,
			"bottom": "suit", "bottom_col": Color(0.30, 0.30, 0.28), "shoe_col": Color(0.05, 0.05, 0.05), "shoes": "boots", "age": 0.4,
			"extras": ["holster"], "belt_col": Color(0.1, 0.08, 0.06), "prop": "revolver"},
		{"name": "Bigode", "head_shape": "pear", "nose_shape": "hook", "role": "The bicho banker's man. Pays by the head",
			"skin": SKIN.moreno, "height": 1.72, "girth": 1.3, "hair": "slick", "hair_col": BLACK_HAIR, "facial": "walrus", "smile": true, "age": 0.55,
			"top": "shirt_open", "top_col": Color(0.52, 0.36, 0.20), "pattern": "plain", "sleeves": "short",
			"bottom": "trousers", "bottom_col": Color(0.26, 0.23, 0.20), "shoe_col": Color(0.30, 0.17, 0.08),
			"extras": ["chain", "watch", "cigarette"]},
		{"name": "Tonhão", "head_shape": "block", "nose_shape": "broad", "role": "Seu Dito's collector. Big, slow, polite until he isn't",
			"skin": SKIN.escuro, "height": 1.90, "girth": 1.45, "build": 1.15, "hair": "crop", "hair_col": BLACK_HAIR, "facial": "mustache",
			"frown": true, "age": 0.5, "top": "shirt_open", "top_col": Color(0.30, 0.42, 0.30), "pattern": "plain", "sleeves": "short",
			"bottom": "trousers", "bottom_col": Color(0.22, 0.20, 0.18), "shoe_col": Color(0.10, 0.07, 0.05), "extras": ["chain", "watch"]},
		{"name": "Banca do Bigode (gang)", "role": "Bicho gang in samba-school colours",
			"skin": SKIN.escuro, "height": 1.76, "girth": 1.0, "hair": "short", "hair_col": BLACK_HAIR, "hat": "cap", "hat_col": Color(0.1, 0.55, 0.3),
			"top": "tshirt", "top_col": Color(0.55, 0.58, 0.45), "pattern": "plain", "sleeves": "short",
			"bottom": "jeans", "bottom_col": Color(0.24, 0.28, 0.38), "shoe_col": Color(0.15, 0.12, 0.10), "age": 0.25, "prop": "smg"},
		{"name": "Ferro-velho dealer", "role": "Sells parts across the yard. Sweat and a pencil behind the ear",
			"skin": SKIN.oliva, "height": 1.72, "girth": 1.3, "hair": "short", "hair_col": Color(0.25, 0.2, 0.16), "facial": "", "stubble": true,
			"top": "shirt", "top_col": Color(0.78, 0.75, 0.55), "top_col2": Color(0.55, 0.5, 0.3), "pattern": "check", "sleeves": "short",
			"bottom": "suit", "bottom_col": Color(0.4, 0.33, 0.24), "shoe_col": Color(0.2, 0.12, 0.08), "age": 0.6, "extras": ["cigarette", "watch"]},
		{"name": "Gang driver", "role": "Street racer, a Major's hireling or a rival's wingman",
			"skin": SKIN.claro, "height": 1.78, "girth": 0.95, "hair": "long", "hair_col": Color(0.35, 0.22, 0.1), "facial": "beard",
			"glasses": "", "top": "jacket", "top_col": Color(0.95, 0.9, 0.7), "jacket_col": Color(0.08, 0.08, 0.08), "sleeves": "long",
			"bottom": "jeans", "bottom_col": Color(0.22, 0.28, 0.45), "shoes": "boots", "shoe_col": Color(0.1, 0.08, 0.06), "age": 0.3,
			"extras": ["bandolier"]},
	]


## Pavement life: beach, bar, bus stop, baile.
static func street() -> Array:
	return [
		{"name": "Jornaleiro", "head_shape": "wedge", "nose_shape": "pointy", "role": "Newspaper boy shouting the headlines",
			"skin": SKIN.pardo, "height": 1.52, "girth": 0.85, "hair": "short", "hair_col": BLACK_HAIR, "hat": "flat_cap", "hat_col": Color(0.45, 0.40, 0.32),
			"age": 0.05, "smile": true, "top": "shirt", "top_col": Color(0.88, 0.86, 0.80), "sleeves": "short",
			"bottom": "shorts", "bottom_col": Color(0.30, 0.30, 0.35), "shoe_col": Color(0.20, 0.14, 0.10), "prop": "bag", "bag_col": Color(0.55, 0.45, 0.30)},
		{"name": "Banhista", "role": "Beachgoer on the Atlântica", "sex": "f", "skin": SKIN.oliva, "height": 1.66, "girth": 0.9,
			"hair": "long_wavy", "hair_col": Color(0.35, 0.22, 0.1), "top": "bikini", "top_col": Color(0.95, 0.55, 0.1), "sleeves": "none",
			"bottom": "trunks", "bottom_col": Color(0.95, 0.55, 0.1), "shoes": "bare", "glasses": "big", "lens_col": Color(0.1, 0.1, 0.1), "makeup": true},
		{"name": "Vendedor de mate", "role": "Beach mate seller with the two barrels", "skin": SKIN.escuro, "height": 1.72, "girth": 1.0,
			"hair": "short", "hair_col": BLACK_HAIR, "hat": "cap", "hat_col": Color(0.95, 0.95, 0.9), "top": "tshirt", "top_col": Color(0.95, 0.62, 0.15),
			"sleeves": "short", "bottom": "shorts", "bottom_col": Color(0.95, 0.95, 0.9), "shoes": "bare", "prop": "keg", "smile": true},
		{"name": "Malandro", "role": "Lapa samba man in white", "skin": SKIN.pardo, "height": 1.75, "girth": 0.95, "hair": "slick", "hair_col": BLACK_HAIR,
			"facial": "pencil", "hat": "panama", "hat_col": Color(0.74, 0.70, 0.60), "hat_band": Color(0.12, 0.10, 0.08), "smile": true,
			"top": "shirt_open", "top_col": Color(0.22, 0.24, 0.30), "top_col2": Color(0.68, 0.64, 0.56), "pattern": "stripe", "sleeves": "long",
			"bottom": "flares", "bottom_col": Color(0.70, 0.64, 0.50), "shoe_col": Color(0.30, 0.18, 0.10)},
		{"name": "Executivo", "role": "Downtown office man", "skin": SKIN.claro, "height": 1.76, "girth": 1.05, "hair": "slick",
			"hair_col": Color(0.3, 0.22, 0.15), "glasses": "", "top": "suit_tie", "top_col": Color(0.9, 0.88, 0.82), "jacket_col": Color(0.42, 0.32, 0.20),
			"tie_col": Color(0.75, 0.4, 0.1), "sleeves": "long", "bottom": "suit", "bottom_col": Color(0.42, 0.32, 0.20), "shoe_col": Color(0.12, 0.07, 0.04), "prop": "bag"},
		{"name": "Senhora", "role": "Older lady with the shopping", "sex": "f", "skin": SKIN.claro, "height": 1.58, "girth": 1.25, "hair": "bun",
			"hair_col": Color(0.72, 0.7, 0.68), "age": 0.9, "top": "dress", "top_col": Color(0.35, 0.45, 0.65), "top_col2": Color(0.95, 0.95, 0.9), "pattern": "dots",
			"sleeves": "short", "bottom": "dress", "bottom_col": Color(0.35, 0.45, 0.65), "shoe_col": Color(0.2, 0.15, 0.1), "prop": "bag", "bag_col": Color(0.6, 0.45, 0.3)},
		{"name": "Black Rio dançarina", "role": "Baile crowd, Black Rio soul", "sex": "f", "skin": SKIN.escuro, "height": 1.70, "girth": 0.92,
			"hair": "afro_big", "hair_col": BLACK_HAIR, "makeup": true, "lip_col": Color(0.55, 0.12, 0.25), "shadow_col": Color(0.9, 0.7, 0.2),
			"top": "dress_sleeveless", "top_col": Color(0.95, 0.80, 0.15), "pattern": "sequins", "sleeves": "none", "bottom": "minidress",
			"bottom_col": Color(0.95, 0.80, 0.15), "shoes": "heels", "shoe_col": Color(0.95, 0.80, 0.15), "extras": ["earrings"], "smile": true},
		{"name": "Black Rio dançarino", "role": "Baile crowd", "skin": SKIN.retinto, "height": 1.80, "girth": 0.95, "hair": "afro_big", "hair_col": BLACK_HAIR,
			"top": "shirt_open", "top_col": Color(0.15, 0.55, 0.6), "top_col2": Color(0.95, 0.95, 0.9), "pattern": "geo", "sleeves": "long",
			"bottom": "flares", "bottom_col": Color(0.95, 0.95, 0.9), "shoe_col": Color(0.85, 0.2, 0.15), "extras": ["chain"], "smile": true, "glasses": "big"},
		{"name": "Surfista", "role": "Arpoador surfer", "skin": SKIN.oliva, "height": 1.78, "girth": 0.9, "hair": "long_wavy", "hair_col": Color(0.62, 0.48, 0.25),
			"top": "tank", "top_col": Color(0.95, 0.95, 0.9), "sleeves": "none", "bottom": "shorts", "bottom_col": Color(0.15, 0.4, 0.7),
			"shoes": "bare", "extras": ["chain"]},
		{"name": "Operário", "role": "Building worker from the obras", "skin": SKIN.pardo, "height": 1.72, "girth": 1.0, "hair": "short", "hair_col": BLACK_HAIR,
			"hat": "helmet", "hat_col": Color(0.95, 0.75, 0.1), "top": "tshirt", "top_col": Color(0.72, 0.68, 0.6), "sleeves": "short",
			"bottom": "jeans", "bottom_col": Color(0.3, 0.32, 0.38), "shoes": "boots", "shoe_col": Color(0.3, 0.2, 0.1), "stubble": true},
		{"name": "Garçom", "role": "Boteco waiter", "skin": SKIN.claro, "height": 1.70, "girth": 1.1, "hair": "slick", "hair_col": BLACK_HAIR,
			"facial": "mustache", "top": "shirt", "top_col": Color(0.96, 0.96, 0.94), "sleeves": "short", "bottom": "suit", "bottom_col": Color(0.1, 0.1, 0.1),
			"shoe_col": Color(0.05, 0.05, 0.05), "prop": "tray"},
	]
