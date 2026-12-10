extends Node
## The enemy brain and the squad director (AI plan phases 3 and 4, 2026-12-10).
##
## Every hostile driver gets a faction style and a persona, and four times a second (staggered)
## it scores its tactics and keeps the best, with a bonus for the current one and a short commit,
## so it changes its mind like a driver, not a switch. The brain only writes AIDriver's fields
## (mode, tactic, ram, top speed, grip, aim, goal); AIDriver still does all the driving.
##
## Squad director: at most 2 hostiles attack the player at once (1 on Easy, 3 at tier 4, one fewer
## when the player's chassis is below 30%). Turns go to cars in front of the cockpit first (D1:
## the fight stays where you can see it). The rest wait in a role: shadow (30-50 m back, in the
## mirror), gunner (armed and patient: flank at range) or cutter (zones: go to a junction ahead).
## Box-ins take two turns and always leave a lane open (one car ahead, one beside).
##
## Perception: on corridors everyone knows where the player is. In zones, a hostile sees in a
## 110 degree cone (ray, twice a second, 150 m, 90 at night) and hears the stimulus bus (the
## player's guns at 120 m, any blast at 160, the engine at 30). Lost: it searches the last spot.
##
## Canon: plan v1 approved 2026-12-10 ("Approve, telemetry first"); Story Bible factions
## (Os Homens do Major, Radio Patrulha, the bicho capangas); D1 cockpit (front-first turns).
## One per run (RunController adds it). Preloaded, no class_name.

const _STIM := preload("res://mission/stimuli.gd")

const THINK_HZ := 4.0
const CONTACT := ["ram", "pit", "block", "box_side"]   ## moves that need the target to themselves
const MATE_COPY := 0.3            ## a contact move a mate within 70 m is already doing scores this much
var mate_blocks := 0              ## thinks where a mate stood between the car and its target
const HYSTERESIS := 1.2
const COMMIT := Vector2(1.5, 3.0)
const ROLES := ["escort", "hunter", "chaser", "police", "brawler"]
const SIGHT_DEG := 55.0                ## half of the 110 degree cone
const SIGHT_M := 150.0
const HEAR_GUN_M := 120.0
const HEAR_ENGINE_M := 30.0
const LOST_S := 2.5                    ## seconds unseen before a zone hostile goes searching

## faction -> dial ranges and favourite tactics (weights multiply the utility).
const FACTIONS := {
	"major": {"aggr": Vector2(0.5, 0.8), "nerve": Vector2(0.7, 0.95), "mist": Vector2(0.02, 0.06),
		"like": {"box_lead": 1.4, "box_side": 1.4, "pit": 1.3, "flank": 1.1}, "bark": "Homens do Major"},
	"patrulha": {"aggr": Vector2(0.3, 0.6), "nerve": Vector2(0.5, 0.8), "mist": Vector2(0.04, 0.10),
		"like": {"pit": 1.4, "block": 1.2, "chase": 1.2, "ram": 0.8}, "bark": "Rádio Patrulha"},
	"capanga": {"aggr": Vector2(0.6, 1.0), "nerve": Vector2(0.2, 0.6), "mist": Vector2(0.08, 0.2),
		"like": {"ram": 1.3, "flank": 1.2, "box_lead": 0.6, "box_side": 0.6}, "bark": "capangas"},
}
const SKILL := {"facil": Vector2(0.93, 0.96), "normal": Vector2(0.98, 1.01), "dificil": Vector2(1.01, 1.04)}

var run: Node
var squads := true                     ## phase 4 director on (tests turn it off to see the brain alone)
var brains := {}                       ## BBVehicle -> Dictionary (persona + state)
var turns_max := 2
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _sight_t := 0.0

## Tallies (tests, trace).
var picks := 0                         ## tactic changes
var pits := 0
var boxes := 0
var searches := 0


var enabled := true                    ## off: hostiles keep their spawn mode (A/B tests, --no-brain)


func _ready() -> void:
	name = "EnemyBrain"
	_rng.randomize()
	enabled = not ("--no-brain" in OS.get_cmdline_user_args()) and bool(Game.settings.get("ai_brain", true))
	_STIM.listen(_hear)


func _exit_tree() -> void:
	_STIM.unlisten(_hear)


# ------------------------------------------------------------------ registry

func _faction_of(v: BBVehicle, role: String) -> String:
	if role == "police":
		return "patrulha"
	if v.has_meta("major_man") or role == "chaser":
		return "major"
	var id: String = str(run.def.id) if run and run.get("def") else ""
	for k in ["major", "coronel", "blindados", "ponte", "final"]:
		if k in id:
			return "major"
	return "capanga"


func _band() -> Vector2:
	var d := str(Game.campaign_value("inimigos")) if Game.has_method("campaign_value") else "normal"
	return SKILL.get(d, SKILL.normal)


func _register(v: BBVehicle, a: AIDriver, role: String) -> void:
	var f := _faction_of(v, role)
	var fd: Dictionary = FACTIONS[f]
	var band := _band()
	var b := {
		"faction": f, "role": role,
		"skill": _rng.randf_range(band.x, band.y),
		"aggr": _rng.randf_range(fd.aggr.x, fd.aggr.y),
		"nerve": _rng.randf_range(fd.nerve.x, fd.nerve.y),
		"mist": _rng.randf_range(fd.mist.x, fd.mist.y),
		"bio_phase": _rng.randf() * TAU,
		"grudge": 0.0,
		"tactic": "", "commit": 0.0, "next": _t + _rng.randf() / THINK_HZ,
		"grip0": a.corner_grip, "top0": a.top_kmh, "mist_t": 0.0,
		"known": true, "seen_t": _t, "last": Vector3.INF, "turn": false, "wait_role": "",
	}
	brains[v] = b
	var cb := _on_hit.bind(v)
	if not v.hit_taken.is_connected(cb):    # re-registered after a rogue moment hands the car back
		v.hit_taken.connect(cb)


func _on_hit(amount: float, _facing: String, attacker: Node, v: BBVehicle) -> void:
	if not brains.has(v) or attacker == null or not Feel.is_player(attacker):
		return
	var b: Dictionary = brains[v]
	b.grudge = minf(1.0, float(b.grudge) + amount / 60.0)
	b.known = true
	b.seen_t = _t
	b.last = (attacker as Node3D).global_position


## Stimulus bus: hostiles in zones hear the player's guns and any blast.
func _hear(kind: String, pos: Vector3, _r: float, source: Node) -> void:
	if run == null or run.get("zone") == null:
		return
	var reach := 0.0
	if kind == "gun" and source != null and Feel.is_player(source):
		reach = HEAR_GUN_M
	elif kind in ["blast", "wreck"]:
		reach = 160.0 if kind == "blast" else 80.0
	if reach <= 0.0:
		return
	var pp: Vector3 = run.player.global_position
	for v in brains:
		if is_instance_valid(v) and v.global_position.distance_to(pos) < reach:
			var b: Dictionary = brains[v]
			b.known = true
			b.seen_t = _t
			b.last = pp if source != null and Feel.is_player(source) else pos


# ------------------------------------------------------------------ tick

func _physics_process(delta: float) -> void:
	if not enabled or run == null or run.get("player") == null or not is_instance_valid(run.player):
		return
	_t += delta
	var ai: Dictionary = run.ai
	for v in ai:
		if not brains.has(v) and is_instance_valid(v) and not v.is_wrecked:
			var role: String = run.roles.get(v, "")
			if role in ROLES and not v.has_meta("boss") and not v.has_meta("rogue") and not v.has_meta("surrendered") \
					and not v.has_meta("deserted") and v.team != 4 and v.team != run.player.team:
				_register(v, ai[v], role)
	for v in brains.keys():
		if not is_instance_valid(v) or v.is_wrecked or not ai.has(v):
			brains.erase(v)
	if brains.is_empty():
		return
	if run.get("zone") != null:
		_sight_t -= delta
		if _sight_t <= 0.0:
			_sight_t = 0.5
			_perceive()
	_rivals(delta)
	if squads:
		_direct()
	for v: BBVehicle in brains:
		var b: Dictionary = brains[v]
		var a: AIDriver = ai[v]
		_persona(v, a, b, delta)
		if _t >= float(b.next):
			b.next = _t + 1.0 / THINK_HZ
			_think(v, a, b)


## Grip and top speed from skill, the 100 s biorhythm and the odd mistake (overcooking a bend).
func _persona(v: BBVehicle, a: AIDriver, b: Dictionary, delta: float) -> void:
	var bio := 1.0 + 0.015 * sin(_t * TAU / 100.0 + float(b.bio_phase))
	var k: float = float(b.skill) * bio
	b.mist_t = maxf(0.0, float(b.mist_t) - delta)
	if b.mist_t <= 0.0 and _rng.randf() < float(b.mist) * delta / 6.0:
		b.mist_t = 1.4                      # goes into the next bend too hot
	var over := 1.14 if float(b.mist_t) > 0.0 else 1.0
	a.corner_grip = float(b.grip0) * k * over
	# A mate radioed that he's holding the player up: the ones behind put their foot down.
	a.top_kmh = float(b.top0) * k * (RUSH_TOP if float(b.get("rush_t", 0.0)) > _t else 1.0)
	# Nerve under fire: a shaky hand. Skill sharpens it.
	a.aim_mult = (1.0 + (1.0 - float(b.nerve)) * 0.6 * float(b.get("under_fire", 0.0))) / maxf(0.9, float(b.skill))
	b.under_fire = maxf(0.0, float(b.get("under_fire", 0.0)) - delta * 0.5)


# ------------------------------------------------------------------ rivals (phase 6)
# Racers with pride (Story Bible): they keep the racing line, block the inside when you come
# up behind them, and hold a grudge into the next job. A rival you rammed or shot hard gets the
# flag rixa_<id>: next time it blocks more often and says so at the start. Speed and grip are
# untouched (the pega band is tuned, Pillar 3); only the line and the attitude change.

const RIVAL_BLOCK_S := 2.2
const RIVAL_GAP := 6.0
var _rival := {}                       ## BBVehicle -> {cd, until, hits, said}


func _rivals(delta: float) -> void:
	var p: BBVehicle = run.player
	for v in run.ai:
		if not is_instance_valid(v) or v.is_wrecked or run.roles.get(v, "") != "rival":
			continue
		var a: AIDriver = run.ai[v]
		if a.mode != "race" or a.hold:
			continue
		var id := str(v.get_meta("driver_id", ""))
		if not _rival.has(v):
			var grudge := id != "" and Story.flag("rixa_" + id)
			_rival[v] = {"cd": 3.0, "until": 0.0, "lane0": a.lane, "hits": 0.0, "grudge": grudge}
			v.hit_taken.connect(func(amount, _f, by):
				if Feel.is_player(by) and _rival.has(v):
					_rival[v].hits += amount
					if _rival[v].hits > 25.0 and id != "":
						Story.set_flag("rixa_" + id))
			if grudge and run.get("hud") and run.hud.has_method("radio"):
				run.hud.radio(str(run.def.rival_name), "Lembra de mim? Hoje você não passa.")
		var r: Dictionary = _rival[v]
		r.cd = float(r.cd) - delta
		if float(r.until) > 0.0:
			r.until = float(r.until) - delta
			var pl: float = a.district.lateral_of(p.global_position, a.district.offset_of(p.global_position))
			a.lane = clampf(pl, -District.ROAD_HALF + 1.6, District.ROAD_HALF - 1.6)
			if float(r.until) <= 0.0:
				a.lane = float(r.lane0)
			continue
		if float(r.cd) > 0.0:
			continue
		var gap: float = a.district.offset_of(v.global_position) - a.district.offset_of(p.global_position)
		var closing: float = p.linear_velocity.length() - v.linear_velocity.length()
		if gap > 3.0 and gap < 25.0 and closing > 1.0:
			r.until = RIVAL_BLOCK_S
			r.cd = RIVAL_GAP * (0.6 if r.grudge else 1.0)
			_note_rival(v)


func _note_rival(v: BBVehicle) -> void:
	var tr = run.get("ai_trace")
	if tr and tr.has_method("note"):
		tr.note({"k": "rival", "what": "block", "id": tr._id(v)})


# ------------------------------------------------------------------ perception (zones)

func _perceive() -> void:
	var p: BBVehicle = run.player
	var pp := p.global_position
	var night: bool = run.has_method("lights_on") and run.lights_on()
	var reach := SIGHT_M * (0.6 if night else 1.0)
	var space := p.get_world_3d().direct_space_state
	for v: BBVehicle in brains:
		var b: Dictionary = brains[v]
		var to := pp - v.global_position
		var d := to.length()
		var seen := d < HEAR_ENGINE_M
		if not seen and d < reach:
			var fwd := -v.global_transform.basis.z
			if fwd.dot(to / maxf(d, 0.01)) > cos(deg_to_rad(SIGHT_DEG)):
				var q := PhysicsRayQueryParameters3D.create(v.global_position + Vector3.UP * 1.2, pp + Vector3.UP * 0.8, 1)
				q.exclude = [v.get_rid(), p.get_rid()]
				seen = space.intersect_ray(q).is_empty()
		if seen:
			b.known = true
			b.seen_t = _t
			b.last = pp
		elif _t - float(b.seen_t) > LOST_S:
			b.known = false


# ------------------------------------------------------------------ squad director (phase 4)

func _direct() -> void:
	var p: BBVehicle = run.player
	var pp := p.global_position
	var pf := -p.global_transform.basis.z
	turns_max = 2
	var diff := str(Game.campaign_value("inimigos")) if Game.has_method("campaign_value") else "normal"
	if diff == "facil":
		turns_max = 1
	elif int(run.def.tier) >= 4:
		turns_max = 3
	if float(p.condition.get("chassis", 100.0)) < float(run.PACE_MERCY):
		turns_max = maxi(1, turns_max - 1)
	# Candidates: engaged hostiles within 160 m. Front first, then nearest; a holder keeps its turn
	# while it is still close (no flicker), a full grudge jumps the queue once.
	var cand := []
	for v: BBVehicle in brains:
		var b: Dictionary = brains[v]
		var a: AIDriver = run.ai[v]
		var d := v.global_position.distance_to(pp)
		if not _engaged(a) or d > 160.0:
			b.turn = false
			continue
		var front := pf.dot((v.global_position - pp).normalized()) > 0.2
		var score := d - (60.0 if front else 0.0) - (40.0 if b.turn and d < 90.0 else 0.0)
		if float(b.grudge) >= 1.0 and not b.get("jumped", false):
			score -= 200.0
		cand.append([score, v])
	cand.sort_custom(func(x, y): return x[0] < y[0])
	for i in cand.size():
		var v: BBVehicle = cand[i][1]
		var b: Dictionary = brains[v]
		var had: bool = b.turn
		b.turn = i < turns_max
		if b.turn and not had and float(b.grudge) >= 1.0:
			b.jumped = true


func turns_now() -> int:
	var n := 0
	for v: BBVehicle in brains:
		if brains[v].turn:
			n += 1
	return n


## The brain only drives hostiles that are out hunting (not parked, guarding, scripted or tailing).
func _engaged(a: AIDriver) -> bool:
	return is_instance_valid(a) and not a.hold and a.protect == null and a.mode in ["pursue", "escort"] \
		and a.target != null and is_instance_valid(a.target) and not a.target.is_wrecked


# ------------------------------------------------------------------ the brain

func _think(v: BBVehicle, a: AIDriver, b: Dictionary) -> void:
	if not _engaged(a):
		return
	var tgt: BBVehicle = a.target
	var tp := tgt.global_position
	var d := v.global_position.distance_to(tp)
	var dist_node: Node = a.district
	var s: float = dist_node.offset_of(v.global_position)
	var ts: float = dist_node.offset_of(tp)
	var gap_s := ts - s                                  # > 0: target ahead of us
	var tv := tgt.linear_velocity.length()
	var hp := v.health_fraction()
	var armed := a.can_shoot and a.weapons != null
	var heavy := v.tuning.mass_stock >= 1500.0 or v.model_kind in ["pickup", "van", "truck"]
	var aggr: float = clampf(float(b.aggr) + float(b.grudge) * 0.3, 0.0, 1.3)
	var nerve: float = b.nerve
	var turn: bool = b.turn or not squads or not Feel.is_player(tgt)
	var zone: bool = run.get("zone") != null
	var like: Dictionary = FACTIONS[b.faction].like
	var tf := -tgt.global_transform.basis.z
	var in_cone := d < 90.0 and tf.dot((v.global_position - tp) / maxf(d, 0.01)) > cos(deg_to_rad(14.0))
	if in_cone and Feel.is_player(tgt):
		b.under_fire = 1.0
	var sc := {}
	sc.chase = clampf((d - 50.0) / 80.0, 0.0, 1.0) + 0.15
	sc.flank = (1.0 if armed else 0.0) * (1.0 if tv > 14.0 else 0.4) * (0.6 + 0.4 * (1.0 - aggr)) * (1.0 if d < 120.0 else 0.3)
	sc.ram = (0.3 + 0.7 * aggr) * (1.0 if heavy else 0.6) * (1.0 if d < 70.0 else 0.4) * (1.0 if b.role != "police" or run.heat >= 2 or not zone else 0.5)
	sc.pit = (0.4 + 0.6 * aggr) * (1.0 if tv > 15.0 and tv < 40.0 else 0.0) * (1.0 if gap_s > 0.0 and gap_s < 28.0 else 0.15) * (1.0 if not zone else 0.5)
	sc.block = (1.0 if gap_s < 4.0 and gap_s > -45.0 and tv > 12.0 else 0.0) * (1.0 if heavy else 0.7) * 0.8
	sc.evade = (1.0 if in_cone and gap_s < 0.0 else 0.0) * (1.5 - nerve) * (1.3 if hp < 0.7 else 1.0)
	sc.retreat = 2.0 if hp < 0.12 + 0.3 * (1.0 - nerve) else 0.0
	sc.box_lead = 0.0
	sc.box_side = 0.0
	var mate := _box_mate(v, b) if squads and turn and not zone and tv > 14.0 else null
	if mate:
		var mine_ahead := gap_s < float(brains[mate].get("gap", 0.0))
		sc["box_lead" if mine_ahead else "box_side"] = (0.5 + 0.5 * aggr) * 1.1
	b.gap = gap_s
	# Squad sense (2026-12-10, Daniel: "I don't think they see each other"): don't copy a mate's
	# contact move, and don't ram or PIT through a mate that sits between you and the target.
	var blocked := false
	for o in brains:
		if o == v or not is_instance_valid(o) or (o as BBVehicle).is_wrecked or (o as BBVehicle).team != v.team:
			continue
		var op: Vector3 = (o as Node3D).global_position
		if op.distance_to(v.global_position) > 70.0:
			continue
		var ot: String = brains[o].tactic
		# Two already on the same move: the newer car (higher id) is the one that yields.
		if ot in CONTACT and sc.has(ot) and (ot != b.tactic or o.get_instance_id() < v.get_instance_id()):
			sc[ot] *= MATE_COPY
		var ab := tp - v.global_position
		var u := (op - v.global_position).dot(ab) / maxf(ab.length_squared(), 1.0)
		if u > 0.0 and u < 1.0 and (v.global_position + ab * u).distance_to(op) < 3.0:
			blocked = true
	if blocked:
		sc.ram *= 0.25
		sc.pit *= 0.25
		sc.chase *= 0.6
		sc.flank *= 1.25
		mate_blocks += 1
	# Tailed (2026-12-10, Daniel: cars ahead "react trying uturns to face me (and end up on the
	# wall)"). With the player behind and coming, a car ahead never turns round or chases
	# backwards. It thinks: hold the lane and let the rear guns work (lead), brake-check and let
	# him by to get on his tail (brake_check), or sit in his lane and slow him so the mates behind
	# catch up (block, or lead with drag in a zone). Squad radio carries the call.
	var lp := v.global_transform.affine_inverse() * tp
	var tailed: bool = lp.z > 6.0 and lp.z < 130.0 and absf(lp.x) < 22.0 and v.speed > 4.0
	b.tailed = tailed
	b.drag = false
	if tailed:
		var behind_n := _mates_behind(v, tgt)
		var rear_armed: bool = a.weapons != null and (a.weapons.rear_sel != "" or v.has_meta("bed_gunner"))
		for k in ["ram", "pit", "chase", "flank", "box_lead", "box_side", "shadow", "search"]:
			sc[k] = 0.0
		sc.lead = 0.6 + (0.6 if rear_armed else 0.0) + 0.3 * (1.0 - aggr)
		sc.brake_check = (0.3 + 0.7 * aggr) * (1.0 if armed else 0.5) * (1.0 if lp.z < 35.0 else 0.25) * (1.0 if turn else 0.6)
		sc.block = 0.0 if zone or not turn else (0.4 + 0.6 * aggr) * (1.0 if heavy else 0.7) * (1.7 if behind_n > 0 else 0.5) * (1.0 if lp.z < 50.0 else 0.3)
		if zone and behind_n > 0 and turn:
			sc.lead *= 1.3
			b.drag = true                 # in the grid: lead him, slowly, into the mates behind
		b.behind_n = behind_n
	elif str(b.tactic) in ["lead", "brake_check"] and lp.z < -3.0:
		# He went by (or we let him): back on his tail.
		sc.chase = maxf(float(sc.get("chase", 0.0)), 1.0)
	for k in like:
		if sc.has(k):
			sc[k] *= float(like[k])
	if not turn:
		# Waiting for an attack turn: hold a role instead of piling in.
		for k in ["ram", "pit", "block", "box_lead", "box_side"]:
			sc[k] = 0.0
		sc.flank *= 0.5 if d < 45.0 else 1.0
		sc.shadow = 1.1 if not armed else 0.7
		sc.chase *= 0.5
	if zone and not b.known:
		sc = {"search": 3.0}
	# Pick, with hysteresis and commit.
	var cur: String = b.tactic
	var best := cur
	var bs := -1.0
	for k in sc:
		var val: float = sc[k] * (HYSTERESIS if k == cur else 1.0)
		if val > bs:
			bs = val
			best = k
	if best != cur and _t < float(b.commit) and sc.get(cur, 0.0) > 0.0 and best != "retreat" and best != "search":
		best = cur
	if best != cur:
		b.tactic = best
		b.commit = _t + _rng.randf_range(COMMIT.x, COMMIT.y)
		picks += 1
		if b.get("tailed", false):
			_radio_call(v, b, best)
		match best:
			"pit": pits += 1
			"box_lead": boxes += 1
			"search": searches += 1
	_apply(v, a, b, best)


## Mates of `v` that sit behind the player and are coming: a block ahead pays off for them.
func _mates_behind(v: BBVehicle, tgt: BBVehicle) -> int:
	var n := 0
	var inv := tgt.global_transform.affine_inverse()
	for o in brains:
		if o == v or not is_instance_valid(o) or (o as BBVehicle).is_wrecked or (o as BBVehicle).team != v.team:
			continue
		var l := inv * (o as Node3D).global_position
		if l.z > 4.0 and l.z < 160.0:
			n += 1
	return n


# --- Squad radio (2026-12-10, Daniel: "most of the enemies will have radios to talk to each
# other"). A car with the player on its tail calls its move; a block calls the mates behind in,
# and they speed up (RUSH_TOP for RUSH_S) and one answers. Juca's scanner picks it up when the
# caller is near: one call every RADIO_GAP s at most, so it reads as a band, not a chat.
const RUSH_TOP := 1.1
const RUSH_S := 8.0
const RADIO_GAP := 9.0
const RADIO_NEAR := 150.0
const CALLS := {
	"block": ["Tô na frente dele. Vou segurar, encosta aí atrás!", "Seguro ele aqui! Cola, cola!", "Fecho a pista, vocês pegam!"],
	"brake_check": ["Tá na minha cola. Vou deixar passar e pego por trás.", "Deixa ele passar, eu fecho atrás!"],
	"lead": ["Ele tá atrás de mim. Mantém a linha.", "Tô na frente dele, de olho no retrovisor."],
	"drag": ["Tô puxando ele pra vocês, devagar. Fecha a esquina!", "Vem comigo, ele tá atrás. Armem a esquina!"],
	"rush": ["Tô chegando!", "Copiado, acelerando!", "Segura mais um pouco!"],
}
const CALLS_POLICE := {
	"block": ["Central, viatura à frente do suspeito. Vou fechar.", "Fecha ele aí, as outras estão chegando!"],
	"brake_check": ["Suspeito na minha traseira. Vou deixar passar e acompanhar."],
	"lead": ["Suspeito atrás de mim. Mantendo posição."],
	"drag": ["Conduzindo o suspeito. Fechem o cruzamento."],
	"rush": ["Viatura a caminho!", "QSL, chegando!"],
}
var _radio_at := -99.0
var radio_calls := 0

func _radio_call(v: BBVehicle, b: Dictionary, tac: String) -> void:
	var kind := "drag" if tac == "lead" and b.get("drag", false) else tac
	if not CALLS.has(kind):
		return
	var rushing := kind in ["block", "drag"] and int(b.get("behind_n", 0)) > 0
	if rushing:
		# Squad effect is real even when nobody hears it: the mates behind put the foot down.
		var tgt: BBVehicle = run.player
		var inv := tgt.global_transform.affine_inverse()
		for o in brains:
			if o != v and is_instance_valid(o) and (o as BBVehicle).team == v.team and (inv * (o as Node3D).global_position).z > 4.0:
				brains[o].rush_t = _t + RUSH_S
	if _t - _radio_at < RADIO_GAP or v.global_position.distance_to(run.player.global_position) > RADIO_NEAR:
		return
	var hud: Node = run.get("hud")
	if hud == null or not hud.has_method("radio"):
		return
	_radio_at = _t
	radio_calls += 1
	var police := str(b.faction) == "patrulha"
	var lines: Array = (CALLS_POLICE if police else CALLS)[kind]
	var who: String = FACTIONS[b.faction].bark
	hud.radio(who, lines[_rng.randi() % lines.size()])
	var tr: Node = run.get("ai_trace")
	if tr and tr.has_method("note"):
		tr.note({"k": "radio", "what": kind, "id": tr._id(v)})
	if rushing:
		var ans: Array = (CALLS_POLICE if police else CALLS).rush
		var line: String = ans[_rng.randi() % ans.size()]
		get_tree().create_timer(1.6, false).timeout.connect(func():
			if is_instance_valid(hud):
				hud.radio(who, line))


## The side of the target no teammate is already working (pit, box_side, flank); 0 = either.
func _free_side(v: BBVehicle, a: AIDriver) -> float:
	var taken := 0.0
	for o in brains:
		if o == v or not is_instance_valid(o) or (o as BBVehicle).team != v.team:
			continue
		var oa: AIDriver = run.ai.get(o)
		if oa and oa.target == a.target and oa.tactic in ["pit", "box_side", "flank"] and oa.tac_side != 0.0:
			taken = oa.tac_side
	return -taken


func _box_mate(v: BBVehicle, b: Dictionary) -> BBVehicle:
	for o: BBVehicle in brains:
		if o != v and brains[o].turn and is_instance_valid(o) and o.global_position.distance_to(v.global_position) < 60.0:
			var ot: String = brains[o].tactic
			if ot in ["", "box_lead", "box_side", "chase", "flank"]:
				return o
	return null


func _apply(v: BBVehicle, a: AIDriver, b: Dictionary, tac: String) -> void:
	a.goal_override = Vector3.INF
	match tac:
		"ram":
			a.mode = "pursue"
			a.ram = true
			a.tactic = "ram"
		"search":
			a.mode = "pursue"
			a.ram = false
			a.tactic = "search"
			var last: Vector3 = b.last
			if last == Vector3.INF:
				last = run.player.global_position
			if v.global_position.distance_to(last) < 25.0:
				# Reached the last known spot and still nothing: sweep a nearby block.
				last += Vector3(_rng.randf_range(-70, 70), 0, _rng.randf_range(-70, 70))
				b.last = last
			a.goal_override = last
		"lead", "brake_check":
			a.mode = "escort"
			a.protect = null
			a.ram = false
			if a.tactic != tac:
				a._tac_phase = ""
				a._tac_t = 0.0
			a.tactic = tac
			a.drag = bool(b.get("drag", false))
			if run.get("zone") != null:
				# Keep driving the way we face; the planner must never route back through him.
				a.goal_override = v.global_position - v.global_transform.basis.z * 90.0
		_:
			a.mode = "escort"
			a.protect = null
			a.drag = false
			if a.tactic != tac:
				a._tac_phase = ""
				a._tac_t = 0.0
				a.tac_side = _free_side(v, a)
			a.tactic = tac


## For the overlay and the trace.
func describe(v: BBVehicle) -> String:
	if not brains.has(v):
		return ""
	var b: Dictionary = brains[v]
	return "%s %s%s" % [str(b.faction).left(3), b.tactic, " *" if b.turn else ""]
