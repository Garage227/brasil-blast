class_name BossDef
extends Resource
## A boss or sub-boss (Mission Builder Manual, "Bosses and sub-bosses", approved 2026-12-08).
## A named character with a signature car, a weak point, one gimmick and phases. Run by
## mission/boss_runner.gd inside a zone job whose objectives hold {kind: "chefe", boss: <id>}.

const DIR := "res://data/bosses/"

@export var id := ""
@export var name := ""                      ## shown on the boss bar
@export var epithet := ""                   ## "o Rabecão": the intro card's second line
@export_enum("sub_chefe", "chefao", "final") var tier := "sub_chefe"
## The signature car: an enemy kind from RunController.ENEMY, a model and colour over it.
@export var kind := "patrol"
@export var model := ""
@export var colour := Color(0.05, 0.05, 0.06)
@export var armour := 120.0                 ## per facing
@export var chassis := 320.0
@export var top_kmh := 150.0
## Weak point: hits on this facing do extra chassis damage (I'76 facing armour lesson).
@export_enum("front", "rear", "left", "right", "top") var weak_facing := "rear"
@export var weak_mult := 2.0
@export var weak_name := ""                 ## "o estepe e o tanque": named once on the radio
## The gimmick, implemented in BossRunner:
##   stalk       lights off, hides, strikes from side streets (Brasa)
##   volley      drums warn, then a rocket volley and confetti smoke (Clóvis Caveira's float)
##   numbers     calls henchmen in by bicho number, each with its own trick (Seu Turíbio)
##   searchlight the beam blinds you when she faces you; smoke on the avenue (Dona Iara)
##   harpoon     a cable hooks your car and drags you to him (Mestre Arpão)
##   slabs       drops loads that close streets and pours wet cement (Doutor Concreto)
##   twins       two cars: one cuts you off ahead, the other rams (Irmãos Trovoada)
@export_enum("stalk", "volley", "numbers", "searchlight", "harpoon", "slabs", "twins") var gimmick := "stalk"
@export var every_s := 10.0                 ## non-stalk gimmicks: seconds between specials
## twins: the second car {name, colour}; numbers: the henchmen list [{num, animal, trick, kind}].
@export var opts: Dictionary = {}
@export var see_m := 110.0                  ## stalk: within this you see him on the radar
@export var strike_m := 70.0                ## stalk: he strikes when you come this close
@export var strike_s := 6.0                 ## ... for this long, then slips away again
## Phases by health fraction, highest first: {at, crew, crew_kind, flee}.
##   crew: dark cars that join at this phase; flee: run for an exit (escape = you lose).
@export var phases: Array[Dictionary] = []
@export var crew_colour := Color(0.12, 0.12, 0.13)
@export var reward: Dictionary = {}         ## signature part {id, cond} (core/parts.gd) on the win; old {slot, tier} still read


static func load_id(bid: String) -> BossDef:
	return load(DIR + bid + ".tres") as BossDef
