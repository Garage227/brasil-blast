extends Resource
## One named part, gun make or piece of equipment for the garage loadout (Named-Part Garage Plan v1,
## approved by Daniel 2026-12-10: https://claude.ai/artifact/51S73jv2w7iZjUH7ySWfdp). Every part
## lives in data/parts/catalogue.tres; open it in the Inspector to tune a number.
##
## A car part fills one of Parts.SLOTS and leans the car's own tuning with capped `mods` (the same
## multiply / *_add keys Game._apply_mods reads). A gun make (kind "weapon") fills no slot: it leans
## one gun kind's WeaponSystem spec with `mods` (rate, damage, spread, ammo, range, turn_rate, size).
## Feel review D6: every part has a strength (`plus`) and a cost (`minus`).

@export var id := ""
@export_enum("car", "weapon") var kind := "car"
## Car parts: a Parts.SLOTS key. Gun makes: the WeaponSystem gun id (mg, ponto50, ...).
@export var slot := ""
## fabrica, faisca, trovao, ferrabras, gaivota, intendencia, assinatura (Parts.BRANDS).
@export var brand := "fabrica"
## 1 De fábrica, 2 Preparada, 3 Competição, 4 Especial (signature parts are 4).
@export_range(1, 4) var grade := 1
@export var name := ""
@export_multiline var desc := ""
@export var plus := ""                 ## the strength, one line, shown in green
@export var minus := ""                ## the cost, one line, shown in red
@export var kg := 0.0                  ## weight added (negative = lighter than stock)
@export var wear := 1.0                ## x the damage this part's components take
@export var armour := 1.0              ## Chapa: x armour per facing
@export var tyre_kind := ""            ## Pneus: radial / runflat / blindado (combat/tyres.gd)
@export var mods := {}
@export var price := 0                 ## new, in the shop; 0 = never sold new
@export var faixa := 1                 ## the shop sells it from this faixa
@export var shop := true               ## false: only the pátio, wrecks, pegas and bosses
@export var car := ""                  ## signature parts: the rival car they came off
