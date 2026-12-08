class_name CombatDirector
extends Node
## Turns combat beats (Feel.combat_event) into what the player sees and earns during a run:
## big pulp callouts, slow-mo and crash-cam cuts for the best moments, and takedown pay.
## Only beats the player caused (or suffered) show; the AI's own scrapes stay quiet.
##   takedown_*     TAKEDOWN!  pay (more for faster crashes, revenge and chains) + crash cam that
##                  starts in slow-mo, eases back to speed and glides home into your camera.
##                  Takedowns less than CHAIN_SECONDS apart chain: x2, x3... (pay multiplies,
##                  later links get a slow-mo dip instead of another cut).
##   capotou        CAPOTOU!   crash cam on the roll
##   explodiu       the holed tank goes up: crash cam
##   pneu           PNEU ESTOURADO! short slow-mo; now and then (fast car, rationed) an event cam
##   motorista      MOTORISTA ATINGIDO! hit-stop; now and then an event cam
##   motor / tanque / municao   callout + a hit-stop punch

const BIG_CALLOUTS := ["capotou", "explodiu", "pneu"]
const CALLOUTS := {
	"takedown_parede": ["DANÇOU!", "Beijou a mureta"],
	"takedown_trafego": ["DANÇOU!", "Mandou pro lotação"],
	"takedown_capotou": ["CAPOTOU!", "Virou tartaruga"],
	"takedown_destruiu": ["PRO FERRO-VELHO!", "Virou lata-velha"],
	"takedown_aereo": ["VOADORA!", "Pegou ele no ar"],
	"takedown_engavetamento": ["ENGAVETAMENTO!", "Um levou o outro"],
	"pneu": ["PNEU ESTOURADO!", "Rodou na pista"],
	"capotou": ["CAPOTOU!", "Pneu estourado a toda"],
	"motor": ["MOTOR FUNDIDO!", "Acertou o bloco"],
	"tanque": ["TANQUE FURADO!", "Vai pelos ares..."],
	"explodiu": ["BUUUM!", "Tanque estourado"],
	"motorista": ["PEGOU O BARBEIRO!", "Largou o volante"],
	"municao": ["MUNIÇÃO!", "Arma do inimigo foi pro saco"],
	"roda": ["RODA!", "Saiu rolando"],
}

var run: RunController
var takedowns := 0
var crits := 0                      ## criticals the player landed (blowouts, rolls, engine, tank, driver, ammo)
var takedown_cash := 0
var cinemas := 0                    ## crash-cam beats played (tests read it)
const CHAIN_SECONDS := 6.0
var chain := 0
var best_chain := 0
var _last_td := -100.0
var _clock := 0.0                   ## real seconds
const EVENT_CAM_GAP := 14.0         ## real seconds between event cams (blowouts, driver hits)
var event_cams := 0
var _event_cam_next := 0.0
## A few lines per kind so repeats don't read the same.
const SUBS := {
	"takedown_parede": ["Beijou a mureta", "Pregou no muro", "Tirou fino e não deu"],
	"takedown_trafego": ["Mandou pro lotação", "Entregou pro ônibus", "Foi costurar e se enrolou"],
	"takedown_capotou": ["Virou tartaruga", "Deu cambalhota", "Rodou de teto"],
	"takedown_destruiu": ["Virou lata-velha", "Desmanche na hora", "Na base da lataria"],
	"takedown_aereo": ["Pegou ele no ar", "Voou e não voltou"],
	"takedown_engavetamento": ["Um levou o outro", "Carambola!"],
}


# ---------------------------------------------------------------- nitro
## The nitro meter: driving on the edge fills it, Shift (pad L3) burns it for a shove along the nose.
##   Two sources only (feel pass Phase 3, systems diet): takedown +40% and raspão (near miss past
##   a car at speed) +8/12%. Slides and jumps are counted but no longer pay or pop text.
## A full bar lasts NITRO_BURN seconds.
const NITRO_BURN := 4.0
const NEAR_MIN := 1.95                ## centre-to-centre side gap: closer than this is contact
const NEAR_MAX := 3.3                 ## further than this is just passing
var nitro := 0.25
var near_misses := 0
var drifts := 0
var jumps := 0
var _near := {}                       ## car -> {side: closest side gap while alongside, along: was alongside}
var _drift_t := 0.0
var _air_was := 0.0
var _boost_fx := 0.0
var _was_boosting := false


func add_nitro(amount: float) -> void:
	var before := nitro
	nitro = clampf(nitro + amount, 0.0, 1.0)
	if before < 1.0 and nitro >= 1.0 and run and run.hud:
		run.hud.flair("NITRO CHEIO!")


func _physics_process(delta: float) -> void:
	if run == null or run.player == null or not is_instance_valid(run.player):
		return
	var p := run.player
	var live: bool = run.state == "live" and not p.is_wrecked
	# Burn.
	var want := live and Input.is_action_pressed("boost") and p.brake_input < 0.5
	p.boosting = want and nitro > 0.0
	if p.boosting:
		nitro = maxf(0.0, nitro - delta / NITRO_BURN)
		_boost_fx -= delta
		if _boost_fx <= 0.0:
			_boost_fx = 0.09
			for side in [-0.45, 0.45]:
				Effects.muzzle_flash(p, Vector3(side, 0.35, 2.35))
		if not _was_boosting:
			Sfx.at("backfire", p.global_position, 2.0)
			Feel.add_trauma(0.15)
			Feel.rumble(0.5, 0.3, 0.25)
	_was_boosting = p.boosting
	if not live:
		return
	var kmh := absf(p.kmh())
	# Raspão: track every car that comes alongside; the closest side gap decides it once it's behind.
	var inv := p.global_transform.affine_inverse()
	var cars: Array = run.enemies.duplicate()
	if run.traffic:
		cars.append_array(run.traffic.cars)
	var seen := {}
	for c in cars:
		if not is_instance_valid(c) or c.is_wrecked:
			continue
		var d: float = c.global_position.distance_to(p.global_position)
		if d > 14.0:
			continue
		seen[c] = true
		var l: Vector3 = inv * c.global_position
		var st: Dictionary = _near.get(c, {"side": INF, "along": false, "done": false})
		if absf(l.z) < 3.0:
			st.along = true
			st.side = minf(st.side, absf(l.x))
		elif st.along and absf(l.z) > 5.5 and not st.done:
			st.done = true
			var rel: float = (p.linear_velocity - (c as RigidBody3D).linear_velocity).length()
			if st.side >= NEAR_MIN and st.side <= NEAR_MAX and kmh > 70.0 and rel > 8.0:
				near_misses += 1
				add_nitro(0.08 + (0.04 if st.side < 2.4 else 0.0))
				run.hud.flair("TIROU FINO!" if st.side >= 2.4 else "NO FIO DA NAVALHA!")
		_near[c] = st
	for c in _near.keys():
		if not seen.has(c):
			_near.erase(c)
	# Derrapada: a held slide at speed, wheels down.
	var hv := p.linear_velocity
	hv.y = 0.0
	var fwd := -p.global_transform.basis.z
	var beta := rad_to_deg(absf(fwd.signed_angle_to(hv, Vector3.UP))) if hv.length() > 3.0 else 0.0
	if beta > 14.0 and beta < 100.0 and kmh > 60.0 and p.grounded_count >= 3:
		_drift_t += delta
	else:
		if _drift_t > 1.2:
			drifts += 1
		_drift_t = 0.0
	# Voo: landing after a proper jump.
	var air: float = p._air_time
	if air == 0.0 and _air_was > 0.6:
		jumps += 1
	_air_was = air


func _event_cam_ok(kind: String, kmh: float) -> bool:
	if _clock < _event_cam_next:
		return false
	if kind == "pneu" and kmh < 55.0:
		return false
	return event_cams == 0 or randf() < (0.55 if kind == "pneu" else 0.75)


func _process(delta: float) -> void:
	_clock += delta / maxf(Engine.time_scale, 0.01)


func _ready() -> void:
	Feel.combat_event.connect(_on_event)
	# Races have few takedowns to earn nitro from since slides stopped paying (Phase 3), so a
	# pega starts with a fuller bottle; raspões past traffic still top it up.
	if run and run.def and run.def.type == "pega":
		nitro = 0.6


func _exit_tree() -> void:
	if run and run.player and is_instance_valid(run.player):
		run.player.boosting = false
	if Feel.combat_event.is_connected(_on_event):
		Feel.combat_event.disconnect(_on_event)
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0


func _on_event(kind: String, victim: Node, attacker: Node) -> void:
	if run == null or run.hud == null or victim == null or not is_instance_valid(victim):
		return
	if run.state == "done":
		return
	var by_you := Feel.is_player(attacker)
	var on_you := Feel.is_player(victim)
	if on_you:
		match kind:
			"pneu":
				run.hud.callout("PNEU ESTOURADO!", "Rodando no aro: vai puxar", false)
			"motor":
				run.hud.callout("MOTOR ATINGIDO!", "Perdeu força", false)
		return
	if not by_you or kind == "pneu_murcho":
		return
	var v := victim as Node3D
	var c: Array = CALLOUTS.get(kind, [])
	if kind.begins_with("takedown_"):
		takedowns += 1
		chain = chain + 1 if _clock - _last_td < CHAIN_SECONDS else 1
		_last_td = _clock
		best_chain = maxi(best_chain, chain)
		var kmh: float = float(v.get_meta("td_kmh", 60.0))
		var revenge: bool = v.get_meta("td_revanche", false)
		# Faster crashes pay more (up to double at 150 km/h); revenge +50%; each chain link multiplies.
		var pay := float(Game.econ.takedown_pay + 50 * maxi(1, run.def.tier if run.def else 1)) * Game.money_mult()
		pay *= clampf(1.0 + (kmh - 50.0) / 100.0, 1.0, 2.0) * (1.5 if revenge else 1.0) * mini(chain, 5)
		takedown_cash += int(pay)
		var subs: Array = SUBS.get(kind, [c[1]])
		var title: String = c[0] if chain < 2 else "%s x%d!" % [c[0].trim_suffix("!"), chain]
		var sub: String = subs[randi() % subs.size()]
		if revenge:
			sub = "Revanche! " + sub
		elif chain >= 3:
			sub = ["Brabo! ", "Fera! ", "Uma brasa! "][randi() % 3] + sub
		run.hud.callout(title, "%s  +%s" % [sub, Game.money(int(pay))], true)
		add_nitro(0.4)
		Sfx.ui("pickup", -2.0 + minf(chain, 4) )
		Feel.add_trauma(0.35)
		# First link gets the crash cam; links inside a chain get a slow-mo dip so you keep driving.
		if Feel.cinema(v, 1.4 if chain < 2 else 0.8, 0.25, chain < 2, chain < 2):
			cinemas += 1
		return
	if kind != "explodiu":
		crits += 1
	# Big centre callouts are kept for the beats that change the fight (a roll, a blow-up, a
	# blowout); the rest is a small flair line so the screen stays on the road.
	if not c.is_empty():
		if kind in BIG_CALLOUTS:
			run.hud.callout(c[0], c[1], true)
		else:
			run.hud.flair(c[0])
	match kind:
		"capotou", "explodiu":
			if Feel.cinema(v, 1.2, 0.28, true, true):
				cinemas += 1
		"pneu", "motorista":
			# Event cam, rationed: the first one of a run always plays (on a fast enough car), then
			# one at most every EVENT_CAM_GAP seconds, with some luck, so it stays a treat.
			var kmh := absf((v as BBVehicle).kmh()) if v is BBVehicle else 0.0
			if _event_cam_ok(kind, kmh) and Feel.cinema(v, 1.0 if kind == "pneu" else 1.1, 0.3):
				cinemas += 1
				event_cams += 1
				_event_cam_next = _clock + EVENT_CAM_GAP
			elif kind == "pneu":
				Feel.cinema(v, 0.45, 0.4, false)
			else:
				Feel.hit_stop(0.07, 0.15)
		_:
			Feel.hit_stop(0.07, 0.15)
