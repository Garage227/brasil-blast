class_name Tyres
extends RefCounted
## Tyres as a hit zone and as a garage choice. Every car has four; bullets that land on a wheel
## (or the arch around it) chew the tyre instead of the plates. A tyre goes through three states:
##   inteiro  (100..35)  grip slips from 100% to 85%
##   murcho   (35..1)    leaking: grip ~72%, the car pulls toward that corner, the AI wobbles
##   estourado (0)       blown: what happens depends on the kind below
## Kinds (one set per car, chosen in the garage; civilians and basic enemies run radials):
##   radial    street tyre. Blows out at 0: bang, spin, maybe a roll, then it runs on the rim
##             (sparks, scraping, 38% grip, sits lower on that corner).
##   runflat   stiff sidewall: takes 30% less from hits, never blows (at 0 it still grips 78%),
##             but it is heavier and gives up a little grip and rolls a little harder.
##   blindado  solid tyre with steel bands: takes a quarter of the damage, spikes barely hurt it,
##             never drops below 35%. Heavy, hard and slippery: -7% grip, much more rolling drag.

const HP := 40.0                 ## condition points: a hit of `amount` takes amount / HP * 100 %
const LEAK := 35.0               ## below this the tyre is murcho
const RIM_MU := 0.38
const RIM_RADIUS := 0.78         ## a blown radial rolls on the rim: wheel radius x this

const KINDS := {
	"radial": {"name": "Radial de rua", "short": "Radial", "hit": 1.0, "floor": 0.0, "blow": true, "flat_mu": RIM_MU,
		"mu": 0.0, "mass": 0.0, "rr": 1.0, "spike": 1.0, "price": 0, "tier": 1,
		"desc": "O pneu de fábrica. Leve e com boa aderência, mas estoura: rodopio, capotada e roda no aro."},
	"runflat": {"name": "Run-flat", "short": "Run-flat", "hit": 0.7, "floor": 0.0, "blow": false, "flat_mu": 0.78,
		"mu": -0.03, "mass": 24.0, "rr": 1.15, "spike": 0.6, "price": 2800, "tier": 1,
		"desc": "Parede dura: aguenta 30% mais tiro e, furado, ainda roda firme. Não estoura. +24 kg, -3% de aderência."},
	"blindado": {"name": "Blindado maciço", "short": "Blindado", "hit": 0.25, "floor": LEAK, "blow": false, "flat_mu": 0.72,
		"mu": -0.07, "mass": 70.0, "rr": 1.6, "spike": 0.15, "price": 5500, "tier": 2,
		"desc": "Borracha maciça com cinta de aço: quase não sente bala nem prego e nunca passa de murcho. +70 kg, -7% de aderência, mais arrasto."},
}
const ORDER := ["radial", "runflat", "blindado"]


static func spec(kind: String) -> Dictionary:
	return KINDS.get(kind, KINDS.radial)


static func state_of(cond: float) -> String:
	if cond <= 0.0:
		return "estourado"
	if cond < LEAK:
		return "murcho"
	return "inteiro"
