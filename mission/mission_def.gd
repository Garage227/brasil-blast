class_name MissionDef
extends Resource
## One job on the board. Kept deliberately small for the slice; the full trigger toolkit
## (BB_MISSION_TOOLKIT_v1) can replace `type` + the runner's per-type logic later.

@export var id := ""
@export var title := ""
@export_enum("intercept", "getaway", "pega", "timed", "escort", "ambush", "pancadaria", "helicoptero", "passeio",
	"coleta", "caca", "rabo", "cerco", "postos", "sobrevivencia", "defesa", "demolicao", "chefe", "piloto", "teste", "carroforte", "isca", "lista", "subida", "engavetamento", "cadeia") var type := "intercept"
@export var tier := 1
@export var requires: PackedStringArray = []
@export var district := "aterro"
@export var time_of_day := ""                ## noon, dusk, night; "" = RunController.TIME_OF_DAY default
@export var final := false                    ## winning this closes the career
@export_multiline var phone_text := ""        ## what the caller says when the phone rings
@export_multiline var brief := ""             ## objective summary on the job card
@export var pay := 3000
@export var reputation := 10
@export var start_offset := 40.0              ## metres along the district path
@export var goal_offset := -1.0               ## -1 = end of the path
@export var weapons_allowed := true
@export var start_heat := 0
@export var enemies: Array[Dictionary] = []   ## {kind, offset, lane, role}
@export var rival_name := ""
@export var pink_slip := ""
@export var radio: Array[Dictionary] = []     ## {event, who, text}
@export var chapter := ""                     ## "Capítulo 1 — O Ventania": shown on a card before the first job of a chapter
@export var intro_scene: Array[Dictionary] = []   ## {who, text}: the scene played when you accept the job
@export var outro_scene: Array[Dictionary] = []   ## {who, text}: the scene after a win, before the debrief numbers
@export var time_limit := 0.0                 ## timed run: seconds to reach the goal
@export var ally: Dictionary = {}             ## escort: {kind, name, offset, lane, kmh} the car you protect
## Crew wingmen (mission/crew_wing.gd, Mission Builder Manual > Crew wingmen): the oficina crew driving with
## you. [{id (data/crew/crew.json), marker | offset+lane | side+behind, on_down auto|capture|die|fail, script}]
@export var crew: Array[Dictionary] = []
@export var landmark := ""                    ## set piece built beside the district (world/landmarks.gd)
@export var weather := ""                     ## clear, overcast, rain, storm; "" = rolled per day from the district climate (Weather.for_job)
@export var takedown_goal := 0                ## pancadaria: takedowns for the job (bronze); x1.6 prata, x2.2 ouro
## Mission zones (Mission Types and Level Layouts v1, 2026-12-07). layout = a ZoneDef id in
## data/zones/ ("" = the district's corridor). In a zone, enemies place by {marker} instead of
## {offset, lane}, and the job runs from `objectives` (see mission/zone_job.gd):
##   {kind: pickup, markers, seconds_each, kg_each} {kind: deliver, marker} {kind: destroy, role}
##   {kind: tail, marker, near, far} {kind: exit, markers, open} {kind: checkpoints, markers}
##   {kind: survive, spawn_markers, max_alive, bonus}
@export var layout := ""
@export var objectives: Array[Dictionary] = []
## Job modifiers (mission/job_mods.gd): discreet, fragile, hot_cargo, tape. Two at most per job.
@export var mods: Dictionary = {}

## DEV ONLY (Mission Builder Manual, 2026-12-08): planning measurements for tools and reports
## (tools/chapter_report.tscn). Never read by gameplay or UI; never shown to players.
@export_group("Dev planning (never player-facing)")
@export var dev_slot := ""                    ## chapter recipe slot: hook, first_fight, turn, escalation, set_piece, pega, landmark, bico, side, prologue
@export var dev_archetype := ""               ## manual archetype name, e.g. "Escolta", "Rabo > Cerco"
@export var dev_map_type := ""                ## Corredor, Trecho, Circuito, Grade, Patio
@export var dev_route_km := 0.0               ## linear: start to finish line (0 = area job)
@export var dev_area_km2 := 0.0               ## area: playable bounds (0 = linear job)
@export var dev_gap_m := 0.0                  ## area: longest street gap between objectives
@export var dev_minutes_min := 0.0            ## estimated first-clean-attempt job time, low
@export var dev_minutes_max := 0.0            ## ... and high (replace with playtest medians)
@export var dev_difficulty := 0               ## 5 dials x 1-3 (5-15)
@export var dev_story_weight := 0             ## S0-S4
@export_group("")

const DIR := "res://data/missions/"
## Career order: a ten-job story campaign in four chapters (tiers), each closed by a
## pink-slip pega; the last one is the Major. Introduces the world the way a prologue does:
## one new idea per job, characters and the Major's story told over the radio and in scenes.
const IDS := ["prologo_entrega", "aterro_intercept", "lapa_comprador", "porto_furgao", "porto_cais", "aterro_pega",
	"lapa_getaway", "lapa_comboio", "lapa_teste", "santa_escolta", "lapa_banco", "lapa_pega",
	"porto_galpao_sete", "porto_brasa", "aterro_pega_marcao", "porto_carroforte", "madureira_subida", "aterro_noturno",
	"copa_concreto", "lapa_blindados", "copa_banco", "aterro_ultima_fuga", "ponte_gaviao", "final_coronel"]
## The cold open, played once when a new career starts: Chico's last night, in his built car.
const PROLOGUE := "prologo_chico"
const COLD_OPEN := [
	{"who": "Narrador", "text": "Meia-noite no Aterro do Flamengo. Chico Ventania acabou de ganhar o pega da vida dele, contra o fastback preto do Major."},
	{"who": "Narrador", "text": "O Major não paga aposta. Manda buscar."},
	{"who": "Chico Ventania", "text": "Motor feito, blindagem, foguete e mina. O Ventania tá no ponto. Até o túnel, ninguém me pega."},
]
## Played in the hub after the cold open, before the first phone call.
const AFTER_PROLOGUE := [
	{"who": "Narrador", "text": "Na boca do túnel, uma viatura sem placa fechou a pista. Ninguém viu o Chico sair do carro. Ninguém viu ele de novo."},
	{"who": "Narrador", "text": "Três semanas depois, o fastback laranja dele foi parar no ferro-velho do Seu Dito, em Madureira, todo furado de bala. Quem foi buscar foi o Juca, o irmão mais novo."},
	{"who": "Juca", "text": "A polícia diz que o Chico fugiu. Ninguém nessa rua acredita. Eu também não."},
	{"who": "Seu Dito", "text": "Voltou pelado, Juca: sem foguete, sem mina, motor de fábrica e a lataria uma peneira. O que prestava, os homens do Major arrancaram."},
	{"who": "Seu Dito", "text": "E o teu irmão me deixou uma conta de três meses de oficina. Agora a conta é tua: parcela a cada três dias, que eu também tenho boca pra alimentar."},
	{"who": "Seu Dito", "text": "O carro anda. Pra quem sabe dirigir, o telefone dessa oficina não para de tocar. Faz uns trampos, paga a conta e, quem sabe, descobre onde o Chico se meteu."},
]
## Seu Dito's calls after a missed instalment: first annoyed, then he sends someone, then worse.
const DEBT_CALLS := [
	[{"who": "Seu Dito", "text": "Juca, a parcela venceu e eu não vi a cor do dinheiro. Juros de dez por cento, que é pra aprender."},
		{"who": "Seu Dito", "text": "E eu mandei o Tonhão dar uma olhada em você no próximo trampo. Ele não é de conversa."}],
	[{"who": "Seu Dito", "text": "Outra parcela, garoto? O teu irmão pelo menos pagava atrasado. Mais juros."},
		{"who": "Seu Dito", "text": "O Tonhão vai de novo. E dessa vez leva o primo."}],
	[{"who": "Seu Dito", "text": "Eu não tomo carro de ninguém, Juca. Mas não respondo pelo Tonhão. Paga essa conta."}],
]
const DEBT_CLEARED := [
	{"who": "Seu Dito", "text": "Conta zerada. Quem diria, o caçula do Ventania honra o nome."},
	{"who": "Seu Dito", "text": "Agora vai ver o que o Major fez com teu irmão. E não me traz o carro desse jeito de novo."},
]
## Landmark jobs: optional calls on the hub phone in their tier, each with a set piece of the city.
const LANDMARK_IDS := ["porto_maua", "lapa_arcos", "porto_pedra_sal", "santa_corcovado", "aterro_bondinho", "porto_maracana",
	"ponte_comboio", "copa_reveillon", "lapa_turibio", "lapa_trovoada", "madureira_caveira", "copa_iara"]
## Side jobs: outside the story, playable from Trampo avulso.
const EXTRA_IDS := ["lapa_brasa", "lapa_piloto", "aterro_fuga", "lapa_cerco", "aterro_pancadaria", "lapa_pancadaria", "porto_pancadaria", "madureira_lista", "madureira_engavetamento",
	"porto_arpao", "lapa_lista", "copa_piloto", "copa_lista"]
## Bicos: repeatable side jobs on the hub phone from their tier on (pay, takedown cash; no story).
const SIDE_IDS := ["aterro_pancadaria", "lapa_lista", "lapa_pancadaria", "porto_pancadaria", "lapa_piloto", "madureira_lista", "madureira_engavetamento", "copa_piloto", "copa_lista"]
## The scene that opens a new career (before the first phone call).
const OPENING := [
	{"who": "Narrador", "text": "A ponte para Niterói acabou de abrir, o Aterro fervilha à noite e o porto não dorme."},
	{"who": "Narrador", "text": "Chico Ventania era o melhor piloto de rua da cidade. Três semanas atrás, sumiu depois de um pega no Aterro. A polícia diz que ele fugiu. Ninguém acredita."},
	{"who": "Narrador", "text": "O fastback laranja dele foi parar no ferro-velho do Seu Dito, em Madureira, todo furado de bala. Agora é seu."},
	{"who": "Seu Dito", "text": "Teu irmão me deve três meses de oficina, garoto. Mas o carro anda. E pra quem sabe dirigir, o telefone dessa oficina não para de tocar."},
	{"who": "Seu Dito", "text": "Faz uns trampos, paga a conta e, quem sabe, descobre onde o Chico se meteu. Só não chama atenção. Ainda."},
]
const TYPE_NAMES := {"intercept": "Interceptar", "getaway": "Fuga", "pega": "Pega", "timed": "Contra o relógio", "escort": "Escolta", "ambush": "Fuga", "pancadaria": "Pancadaria", "helicoptero": "Chefão: helicóptero",
	"coleta": "Coleta e entrega", "caca": "Caça", "rabo": "Rabo", "cerco": "Cerco", "postos": "Postos",
	"sobrevivencia": "Sobrevivência", "defesa": "Defesa", "demolicao": "Demolição", "chefe": "Chefão", "piloto": "Piloto de fuga", "teste": "Teste do piloto", "carroforte": "Carro-forte", "isca": "Isca", "lista": "Lista", "subida": "Subida", "engavetamento": "Engavetamento", "cadeia": "Golpe em etapas"}


static func all_with_extras() -> Array[MissionDef]:
	# Story jobs and landmark jobs together, tier by tier, story first.
	var out: Array[MissionDef] = []
	var pool := all() + landmarks()
	for t in range(1, 5):
		for d in pool:
			if d.tier == t:
				out.append(d)
	for f in EXTRA_IDS:
		var d := load_id(f)
		if d:
			out.append(d)
	return out


## Pancadaria medals: takedowns needed for bronze (the job), prata and ouro.
func medal_marks() -> Array:
	return [takedown_goal, ceili(takedown_goal * 1.6), ceili(takedown_goal * 2.2)]


static func sides() -> Array[MissionDef]:
	var out: Array[MissionDef] = []
	for f in SIDE_IDS:
		if ResourceLoader.exists(DIR + f + ".tres"):
			out.append(load_id(f))
	return out


## Joy ride (passeio): free drive down a district, traffic only, no job. Built on the fly.
static func joyride(dist: String, tod := "dusk", wx := "clear") -> MissionDef:
	var d := MissionDef.new()
	d.id = "passeio_" + dist
	d.title = "Passeio: " + str(District.DISPLAY_NAMES.get(dist, dist.capitalize()))
	d.type = "passeio"
	d.district = dist
	d.time_of_day = tod
	d.weather = wx
	d.pay = 0
	d.reputation = 0
	return d


static func load_id(mid: String) -> MissionDef:
	return load(DIR + mid + ".tres") as MissionDef


static func landmarks() -> Array[MissionDef]:
	var out: Array[MissionDef] = []
	for f in LANDMARK_IDS:
		if ResourceLoader.exists(DIR + f + ".tres"):
			out.append(load_id(f))
	return out


static func all() -> Array[MissionDef]:
	var out: Array[MissionDef] = []
	for f in IDS:
		var d := load_id(f)
		if d:
			out.append(d)
	return out


func radio_for(event: String) -> Array:
	var out := []
	for r in radio:
		if r.get("event", "") == event:
			out.append(r)
	return out
