class_name ZoneJob
extends Node
## Runs a zone job from MissionDef.objectives (Mission Types and Level Layouts v1, 2026-12-07).
## Grey-box logic for the new types: coleta (pick up, then deliver), caça (find and wreck the
## targets), rabo (tail a car to its hideout unseen), cerco (escape a cordon through an open
## exit), postos (checkpoints in any order) and sobrevivência (last the clock, wrecks add time).
## Defesa and demolição need destructible structures; they come with the chapters that use them.
## Sets `goal_point` (HUD map dot, test driver) and the run's objective lines.

const _JOB_MODS := preload("res://mission/job_mods.gd")
## Preloaded, not by class_name: a .bat launch with a stale class cache knows neither (grey-screen rule).
const _BOSS_RUNNER := preload("res://mission/boss_runner.gd")
const _BOSS_DEF := preload("res://mission/boss_def.gd")
const _CARGO_RUN := preload("res://mission/cargo_run.gd")
const _ITEMS := preload("res://art/item_props.gd")
const _JOB_SETS := preload("res://world/job_sets.gd")
var cargo: Node = null                ## the staged coleta (mission/cargo_run.gd), pickup "stop": true
var _dt := 0.0

var run: Node                       ## RunController
var zone: Zone
var def: MissionDef
var goal_point := Vector3.INF
var clock := 0.0                    ## seconds left (0 limit = no clock)
var _obj: Dictionary = {}
var _beacons := {}                  ## marker -> Node3D
var _left: Array[String] = []       ## pickups / checkpoints still to get
var _stage := ""
var _drop := ""
var suspicion := 0.0                ## rabo: 0..1, seen at 1
var _lost := 0.0
var _lead: BBVehicle = null
var _exits_open: Array[String] = []
var _spawn_t := 0.0
var _patrols: Array[BBVehicle] = []    ## coleta: rádio-patrulhas cruising, harmless until you hit one
var _alarm := false
var _drop_done := false
var _keep := PackedInt32Array()        ## nodes the job's cars keep to (a yard), empty = anywhere
var kind := ""                          ## the rules running now (def.type, until a chained stage takes over)
var _wps: Array[Vector3] = []           ## escort: the ally's waypoints, laps unrolled
var _wp := 0
var _men_sent := 0
var _men_t := 4.0
var _reveal_t := -1.0                   ## rabo -> cerco: the reveal beat's countdown
var _rng := RandomNumberGenerator.new()
const PICK_R := 7.0
const DROP_R := 10.0


func setup() -> void:
	_rng.randomize()
	clock = def.time_limit
	for o in def.objectives:
		_obj[o.get("kind", "")] = o
	if _obj.has("area"):
		_keep = zone.nodes_in(_obj.area.get("rect", Rect2()))
	kind = def.type
	if kind == "lista":
		kind = "coleta"           # Lista = Coleta of parked cars, usually with the discreet mod
	if _obj.has("chain"):
		_stages = _obj.chain.get("stages", [])
		_enter_stage(0)
	else:
		_setup_kind()
	if not def.mods.is_empty():
		mods = _JOB_MODS.new()
		mods.name = "JobMods"
		add_child(mods)
		mods.setup(run, def.mods)


func _setup_kind() -> void:
	match kind:
		"coleta":
			var pk: Dictionary = _obj.get("pickup", {})
			if pk.get("stop", false) and cargo == null:
				cargo = _CARGO_RUN.new()
				cargo.name = "CargoRun"
				cargo.job = self
				cargo.run = run
				add_child(cargo)
				cargo.setup(pk)
			for m in pk.get("markers", zone.zdef.markers_with("p")):
				_left.append(String(m))
				if not zone.set_live.has(String(m)):
					_beacon(String(m), Color(0.95, 0.75, 0.15), "parked" if def.type == "lista" else "")
			_drop = _obj.get("deliver", {}).get("marker", "drop")
			_stage = "pickup"
			for i in int(_obj.get("patrol", {}).get("count", 0)):
				_patrol()
				if cargo:
					cargo.quiet_patrol(_patrols[-1])
		"caca":
			for e in run._alive("target"):
				var a: AIDriver = run.ai[e]
				a.cruise_kmh = 42.0       # wandering the blocks until they see you
				# Phase 2 (review: "targets are found by arrow; no spotting beat"): off the map until
				# you see one; the arrow points at the area the radio last put it in.
				e.set_meta("unseen", true)
				e.set_meta("tip", _tip_for(e.global_position))
			for e in run.enemies:
				run.ai[e].nav_nodes = _keep
		"pancadaria":
			for e in run.enemies:
				_brawler(e)
		"rabo":
			for e in run.enemies:
				if run.roles.get(e, "") == "lead":
					_lead = e
			if _lead:
				var a: AIDriver = run.ai[_lead]
				a.mode = "cruise"
				a.nav_dest = zone.zdef.marker(_obj.tail.get("marker", "hideout"))
				a.cruise_kmh = 58.0
				a.can_shoot = false
				a.avoid_traffic = true
		"escort":
			var o: Dictionary = _obj.get("escort", {})
			var laps: float = float(o.get("laps", 1.0))
			var loop: Array = o.get("loop", [])
			var n := int(round(laps * loop.size()))
			for i in n:
				_wps.append(zone.zdef.marker(String(loop[i % loop.size()])))
			if o.has("finish"):
				_wps.append(zone.zdef.marker(String(o.finish)))
			if run.ally:
				var a: AIDriver = run.ai[run.ally]
				a.mode = "cruise"
				a.nav_dest = _wps[0] if not _wps.is_empty() else Vector3.INF
				a.avoid_traffic = true
		"cerco":
			var ex: Dictionary = _obj.get("exit", {})
			var all: Array = ex.get("markers", zone.zdef.markers_with("x"))
			all = all.duplicate()
			all.shuffle()
			for i in all.size():
				var m := String(all[i])
				if i < int(ex.get("open", 1)):
					_exits_open.append(m)
					_beacon(m, Color(0.3, 0.95, 0.35))
				else:
					_beacon(m, Color(0.95, 0.2, 0.15))
			run.heat = maxi(run.heat, 1)
			for i in run.heat * 2:
				_police()
		"chefe":
			# Boss fight (Mission Builder Manual 2026-12-08): {kind: chefe, boss: <BossDef id>, spawn: marker}.
			var o: Dictionary = _obj.get("chefe", {})
			_boss = _BOSS_RUNNER.new()
			_boss.setup(run, self, zone, _BOSS_DEF.load_id(String(o.get("boss", ""))), String(o.get("spawn", "h1")))
		"piloto":
			_setup_piloto()
		"teste":
			_setup_teste()
		"carroforte":
			_setup_cf()
		"isca":
			_setup_isca()
		"subida":
			_setup_subida()
		"engavetamento":
			_setup_pile()
		"postos":
			for m in _obj.get("checkpoints", {}).get("markers", zone.zdef.markers_with("c")):
				_left.append(String(m))
				_beacon(String(m), Color(0.35, 0.7, 1.0))


# ---------------------------------------------------------------- chains

## Generic chains (Mission Builder Manual, "Code needed" 1): objectives {kind: chain, stages: [
## {type, objectives: [...], time, clear, beat: {radio, toast, cam: marker, seconds}}]}. A stage's
## win hands over to the next one after its beat; only the last stage's win ends the job.
var mods: Node = null              ## JobMods (mission/job_mods.gd)
var _stages: Array = []
var stage_i := -1
var _beat_t := -1.0
var _beat_msg := ""


func _enter_stage(i: int) -> void:
	stage_i = i
	var st: Dictionary = _stages[i]
	_obj = {"chain": _obj.get("chain", {})}
	for o in st.get("objectives", []):
		_obj[o.get("kind", "")] = o
	if _obj.has("area"):
		_keep = zone.nodes_in(_obj.area.get("rect", Rect2()))
	else:
		_keep = PackedInt32Array()
	for b in _beacons.keys():
		_unbeacon(b)
	_left.clear()
	_exits_open.clear()
	_wps.clear()
	_wp = 0
	_stage = ""
	_seen_dead.clear()
	if st.has("time"):
		clock = float(st.time)
	kind = String(st.get("type", def.type))
	if i > 0 and st.get("clear", false):
		for e in run.enemies.duplicate():
			if is_instance_valid(e) and not e.is_wrecked and e != run.ally and e.global_position.distance_to(run.player.global_position) > 60.0:
				run._remove_enemy(e)
	if st.has("heat"):
		run.heat = int(st.heat)
	_setup_kind()
	run.radio("stage_%d" % (i + 1))


func _win(msg: String) -> void:
	if stage_i >= 0 and stage_i < _stages.size() - 1:
		if _beat_t >= 0.0:
			return
		var beat: Dictionary = _stages[stage_i + 1].get("beat", {})
		_beat_t = float(beat.get("seconds", 2.5))
		_beat_msg = msg
		goal_point = Vector3.INF
		run.objective = String(beat.get("title", msg))
		run.objective_sub = ""
		if run.hud:
			run.hud.toast(String(beat.get("toast", msg)))
		if beat.has("radio"):
			run.radio(String(beat.radio))
		if beat.has("cam") and run.cams:
			var f := Marker3D.new()
			run.add_child(f)
			f.global_position = zone.zdef.marker(String(beat.cam)) + Vector3.UP * 2.0
			run.cams.cinematic(f, minf(_beat_t, 3.0))
			get_tree().create_timer(_beat_t + 1.0).timeout.connect(f.queue_free)
		return
	run._end(true, msg)


func tick(delta: float) -> void:
	_dt = delta
	var pp: Vector3 = run.player.global_position
	if _beat_t >= 0.0:
		_beat_t -= delta
		if _beat_t < 0.0:
			_enter_stage(stage_i + 1)
		return
	if clock > 0.0 or def.time_limit > 0.0:
		clock -= delta
		if clock < 20.0 and clock > 0.0:
			run.radio("hurry")
	if _reveal_t >= 0.0:
		_reveal_t -= delta
		if _reveal_t < 0.0:
			run.heat = maxi(run.heat, int(_obj.get("cordon", {}).get("heat", 1)))
			kind = "cerco"
			_setup_kind()
			var cord: Dictionary = _obj.get("cordon", {})
			# one_at_a_time: the Major's men come in one by one (ch1), the next when the last is down.
			for k in (mini(1, int(cord.get("men", 0))) if cord.get("one_at_a_time", false) else int(cord.get("men", 0))):
				if k == 0 and _surprise("reveal"):
					_men_sent += 1
					continue
				_major_man(k)
				_men_sent += 1
		return
	match kind:
		"chefe":
			_tick_chefe(pp, delta)
		"piloto":
			_tick_piloto(pp, delta)
		"teste":
			_tick_teste(pp, delta)
		"carroforte":
			_tick_cf(pp, delta)
		"isca":
			_tick_isca(pp, delta)
		"subida":
			_tick_subida(pp)
		"engavetamento":
			_tick_pile(pp, delta)
		"escort":
			_tick_escort(pp)
		"coleta":
			_tick_coleta(pp)
		"caca":
			_tick_caca(pp)
		"rabo":
			_tick_rabo(pp, delta)
		"cerco":
			_tick_cerco(pp, delta)
		"postos":
			_tick_postos(pp)
		"sobrevivencia":
			_tick_survive(pp, delta)
		"pancadaria":
			_tick_brawl(pp, delta)
	_tick_patrols()
	_tick_drop()


func _clock_text() -> String:
	var c := maxf(clock, 0.0)
	return "%d:%02d" % [int(c) / 60, int(c) % 60]


func _near(pp: Vector3, m: String, r: float) -> bool:
	var p := zone.zdef.marker(m)
	return Vector2(pp.x - p.x, pp.z - p.z).length() < r


func _nearest(pp: Vector3, names: Array) -> String:
	var best := ""
	var bd := INF
	for m in names:
		var d := pp.distance_to(zone.zdef.marker(m))
		if d < bd:
			bd = d
			best = m
	return best


func _tick_coleta(pp: Vector3) -> void:
	if cargo:
		_tick_coleta_staged(pp)
		return
	var pk: Dictionary = _obj.get("pickup", {})
	if _stage == "pickup":
		for m in _left.duplicate():
			if _near(pp, m, PICK_R):
				_left.erase(m)
				if _lista.has(m):
					_lista_alarm(m, pp)      # the car stays at the kerb, stripped; the owner points
				else:
					_unbeacon(m)
				clock += float(pk.get("seconds_each", 0.0))
				var kg := float(pk.get("kg_each", 0.0))
				run.player.mass += kg               # the load rides in the boot: heavier, slower to turn
				run.player._mass_now += kg
				Sfx.ui("pickup", -6.0)
				run.hud.toast(("Carro da lista: feito (+%d s)" if _lista.has(m) else "Caixa no porta-malas (+%d s)") % int(pk.get("seconds_each", 0.0)))
				run.radio("pickup")
				_surprise("pickup_%d" % ((pk.get("markers", []) as Array).size() - _left.size()))
		if _left.is_empty():
			_stage = "deliver"
			_beacon(_drop, Color(0.3, 0.95, 0.35))
			run.radio("loaded")
		else:
			goal_point = zone.zdef.marker(_nearest(pp, _left))
		var total: int = (pk.get("markers", []) as Array).size()
		run.objective = String(_obj.get("pickup", {}).get("label", "Pegue as caixas"))
		run.objective_sub = "%d de %d  ·  %s" % [total - _left.size(), total, _clock_text()]
	if _stage == "deliver":
		goal_point = zone.zdef.marker(_drop)
		run.objective = String(_obj.get("deliver", {}).get("label", "Entregue a carga"))
		run.objective_sub = "%d m  ·  %s" % [int(pp.distance_to(goal_point)), _clock_text()]
		if _near(pp, _drop, DROP_R):
			_unbeacon(_drop)
			_win("Carga entregue com %d s de folga." % int(maxf(clock, 0.0)))
			return
	if clock <= 0.0:
		run._end(false, "Tempo! A carga não chegou.")


## The staged coleta: stop in each door's bay to load, carry what you can keep, stop at the
## drop to unload (mission/cargo_run.gd does the stop, the cargo and the patrol's eyes).
func _tick_coleta_staged(pp: Vector3) -> void:
	var pk: Dictionary = _obj.get("pickup", {})
	var total: int = (pk.get("markers", []) as Array).size()
	if _stage == "pickup":
		var nearest := _nearest(pp, _left)
		goal_point = cargo.bay(nearest) if nearest != "" else Vector3.INF
		run.objective = String(pk.get("label", "Pegue os caixotes"))
		run.objective_sub = "%d de %d no carro  ·  %s" % [cargo.cargo, total, _clock_text()]
		var got: String = cargo.tick_stop(pp, _dt, _left, false)
		if got != "":
			_left.erase(got)
			clock += cargo.secs_each
			run.hud.toast("Caixote no carro (+%d s)" % int(cargo.secs_each))
			run.radio("pickup")
			_surprise("pickup_%d" % (total - _left.size()))
		if _left.is_empty():
			_stage = "deliver"
			run.radio("loaded")
	if _stage == "deliver":
		goal_point = cargo.bay(_drop)
		run.objective = String(_obj.get("deliver", {}).get("label", "Entregue a carga"))
		run.objective_sub = "%d caixote%s  ·  %d m  ·  %s" % [cargo.cargo, "" if cargo.cargo == 1 else "s", int(pp.distance_to(goal_point)), _clock_text()]
		cargo.unload = cargo.in_bay(pp, _drop)
		if cargo.tick_stop(pp, _dt, [_drop], true) != "":
			var n: int = cargo.cargo
			if n < total:
				# Part pay: Ademar pays for what arrived (Deliver 3 for full pay, 2 for part pay).
				var cut := int(round(def.pay * (1.0 - float(n) / float(total))))
				run.set_meta("pay_cut", int(run.get_meta("pay_cut", 0)) + cut)
				_win("%d de %d caixotes na porta do Ademar. Ele paga o que chegou." % [n, total])
			else:
				_win("Carga inteira entregue com %d s de folga." % int(maxf(clock, 0.0)))
			return
	if not cargo.still_viable(_left.size()):
		run._end(false, "Perdeu carga demais. O Ademar não paga por %s." % ("um caixote só" if cargo.cargo == 1 else "nada"))
		return
	if clock <= 0.0:
		run._end(false, "Tempo! A carga não chegou.")


## For the HUD map: the quiet patrols' sight cones (empty once the heat is on).
func patrol_cones() -> Array:
	return cargo.cones() if cargo else []


const SPOT_RANGE := 85.0            ## caça: a target within this and in line of sight is spotted
const TIP_EVERY := 14.0             ## seconds between radio tip-offs for unseen targets
const TIP_FUZZ := 45.0              ## a tip-off is this far off, give or take
var _tip_t := 0.0
var spotted := 0                    ## tests read it


func _tip_for(p: Vector3) -> Vector3:
	return p + Vector3(_rng.randf_range(-TIP_FUZZ, TIP_FUZZ), 0, _rng.randf_range(-TIP_FUZZ, TIP_FUZZ))


## Caça spotting: an unseen target turns into a mapped one when you have eyes on it (close and in
## line of sight), with a callout and a ring; until then the arrow follows radio tip-offs.
func _spot_targets(pp: Vector3, targets: Array) -> void:
	_tip_t -= _dt
	var retip := _tip_t <= 0.0
	if retip:
		_tip_t = TIP_EVERY
	for e in targets:
		if not e.get_meta("unseen", false):
			continue
		var p: Vector3 = e.global_position
		if retip:
			e.set_meta("tip", _tip_for(p))
		if pp.distance_to(p) < SPOT_RANGE and _los(pp, p, e):
			e.set_meta("unseen", false)
			spotted += 1
			run.hud.callout("ACHOU!", "Perua na tua frente" if (p - pp).dot(-run.player.global_transform.basis.z) > 0.0 else "Perua por perto", true)
			run.telegraph.announce("hunter", p, true)
			e.set_lights(true)


func _los(a: Vector3, b: Vector3, target: Node) -> bool:
	var space: PhysicsDirectSpaceState3D = run.player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(a + Vector3.UP * 1.3, b + Vector3.UP * 1.0, 1)
	q.exclude = [run.player.get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	return hit.is_empty() or hit.collider == target


func _tick_caca(pp: Vector3) -> void:
	var targets: Array = run._alive("target")
	_spot_targets(pp, targets)
	var nearest := INF
	goal_point = Vector3.INF
	for e in targets:
		var at: Vector3 = e.global_position if not e.get_meta("unseen", false) else e.get_meta("tip", e.global_position)
		var d := pp.distance_to(at)
		if d < nearest:
			nearest = d
			goal_point = at
	run.objective = "Ache e destrua as peruas"
	var down: int = run.enemies.filter(func(e): return run.roles.get(e, "") == "target" and e.is_wrecked).size()
	if down > 0:
		_surprise("kill_%d" % down)
	if not targets.is_empty():
		run.objective_sub = "%d restante%s  ·  a mais perto: %d m  ·  %s" % [targets.size(), "" if targets.size() == 1 else "s", int(nearest), _clock_text()]
	if targets.is_empty():
		_win("Todas viraram sucata.")
	elif def.time_limit > 0.0 and clock <= 0.0:
		run._end(false, "Tempo! %d escaparam." % targets.size())


## Rabo: stay between `near` and `far`. Too close fills suspicion (closer = faster), out of
## sight drains it; too far for 12 s and you lose him. A shot at him blows the cover at once.
func _tick_rabo(pp: Vector3, delta: float) -> void:
	var o: Dictionary = _obj.get("tail", {})
	if _lead == null or not is_instance_valid(_lead) or _lead.is_wrecked:
		run._end(false, "Era pra seguir, não pra destruir.")
		return
	var lp := _lead.global_position
	goal_point = lp
	var d := pp.distance_to(lp)
	var near := float(o.get("near", 35.0))
	var far := float(o.get("far", 150.0))
	if _lead.last_attacker != null and Feel.is_player(_lead.last_attacker):
		suspicion = 1.0
	if d < near:
		suspicion += delta * (0.12 + 0.5 * (near - d) / near)
	else:
		suspicion = maxf(0.0, suspicion - delta * 0.06)
	if d > far:
		_lost += delta
	else:
		_lost = maxf(0.0, _lost - delta * 2.0)
	var hide := zone.zdef.marker(o.get("marker", "hideout"))
	var arrived := lp.distance_to(hide) < 22.0
	if arrived:
		run.ai[_lead].hold = true
	run.objective = "Siga o carro sem ser visto"
	var state := "perto demais!" if d < near else ("longe demais!" if d > far else "boa distância")
	run.objective_sub = "%d m  ·  %s  ·  suspeita %d%%" % [int(d), state, int(clampf(suspicion, 0.0, 1.0) * 100.0)]
	if suspicion >= 1.0:
		run._end(false, "Ele te viu.")
	elif _lost > 12.0:
		run._end(false, "Perdeu ele de vista.")
	elif arrived and _lead.speed < 2.0 and _obj.has("cordon"):
		_reveal()
	elif arrived and _lead.speed < 2.0:
		_win("Achou o esconderijo.")


func _tick_cerco(pp: Vector3, delta: float) -> void:
	var police: Array = run._alive("police")
	_spawn_t -= delta
	if police.size() < run.heat * 2 and _spawn_t <= 0.0:
		_spawn_t = 9.0
		_police()
	for p in police:
		run.ai[p].can_shoot = run.heat >= 2 and def.tier >= 2     # tier 1: they ram, they don't shoot
	var cord: Dictionary = _obj.get("cordon", {})
	if cord.get("one_at_a_time", false) and _men_sent < int(cord.get("men", 0)):
		var men_alive: int = run.enemies.filter(func(e): return is_instance_valid(e) and not e.is_wrecked and e.has_meta("major_man")).size()
		_men_t = _men_t - delta if men_alive == 0 else 4.0
		if _men_t <= 0.0:
			_major_man(_men_sent)
			_men_sent += 1
			_men_t = 4.0
	var ex := _nearest(pp, _exits_open)
	goal_point = zone.zdef.marker(ex)
	run.objective = "Saia do cerco por uma rua aberta"
	run.objective_sub = "Saída verde a %d m  ·  %d viatura%s" % [int(pp.distance_to(goal_point)), police.size(), "" if police.size() == 1 else "s"]
	for m in _exits_open:
		if _near(pp, m, 16.0):
			_win("Furou o cerco.")
			return


func _police(warned := false, setup := Callable()) -> void:
	var pp: Vector3 = run.player.global_position
	var n := zone.random_node(_rng, pp, 160.0)
	var face: Vector3 = pp - zone.zdef.nodes[n]
	var xf := zone.frame_near(zone.zdef.nodes[n], face)
	var make := func(f: Transform3D) -> BBVehicle:
		var e: BBVehicle = run._spawn_enemy(run._cop_kind(), 0.0, 1.75, "police", "", null, f)
		e.set_lights(true)
		if setup.is_valid():
			setup.call(e)
		return e
	if not warned:
		make.call(xf)
		return
	# Mid-run (launch plan Phase 2): heard, mapped and told first, and never popping in on screen.
	run.telegraph.incoming("police", xf, make, 3.0, _hidden_route(pp, 160.0))


## Job intro flyover (launch plan Phase 2 item 13): during the countdown of the first try, the
## camera visits up to two objective sites (a dressed set's door, else the first markers), then
## hands back for the last second of the count. Seen once per job per save (settings.seen_flyover).
func flyover(count: float) -> void:
	var seen: Array = Game.settings.get("seen_flyover", [])
	if def.id in seen:
		return
	seen.append(def.id)
	Game.settings["seen_flyover"] = seen
	var sites: Array[Vector3] = []
	for k in zone.set_live:
		sites.append(zone.set_live[k].bay)
	if sites.is_empty():
		for m in _left:
			sites.append(zone.zdef.marker(m))
	sites = sites.slice(0, 2)
	if sites.is_empty():
		return
	var each := clampf((count - 1.3) / sites.size(), 1.0, 1.6)
	for i in sites.size():
		get_tree().create_timer(i * each, false).timeout.connect(func() -> void:
			if run == null or run.state != "countdown":
				return
			var f := Marker3D.new()
			run.add_child(f)
			f.global_position = sites[i] + Vector3.UP * 1.0
			f.look_at(run.player.global_position + Vector3.UP, Vector3.UP)
			run.cams.cinematic(f, each, true)
			get_tree().create_timer(each + 1.0, false).timeout.connect(f.queue_free))


## Spare spawn frames for the telegraph: zone nodes at least `dist` away, facing the player.
func _hidden_route(pp: Vector3, dist: float) -> Array:
	var out: Array = []
	for k in 4:
		var n := zone.random_node(_rng, pp, dist + 30.0 * k)
		out.append(zone.frame_near(zone.zdef.nodes[n], pp - zone.zdef.nodes[n]))
	return out


## Coleta: a rádio-patrulha cruises the blocks and minds its own business until you hit it or
## shoot it. Then the heat is on: it comes for you, and a second car joins.
func _patrol() -> void:
	var pp: Vector3 = run.player.global_position
	var n := zone.random_node(_rng, pp, 200.0)
	var xf := zone.frame_near(zone.zdef.nodes[n], Vector3.ZERO)
	var e: BBVehicle = run._spawn_enemy(run._cop_kind(), 0.0, 1.75, "police", "", null, xf)
	var a: AIDriver = run.ai[e]
	a.mode = "cruise"
	a.cruise_kmh = 45.0
	a.can_shoot = false
	a.avoid_traffic = true
	e.hit_taken.connect(func(amount, _f, by):
		if by == run.player and amount > 1.0 and _player_at_fault():
			_raise_alarm())
	_patrols.append(e)


func _tick_patrols() -> void:
	if _alarm:
		return
	for e in _patrols:
		if is_instance_valid(e) and (e.is_wrecked or e.last_attacker == run.player):
			if not e.is_wrecked and not _player_at_fault():
				e.last_attacker = null        # it drove into your parked car: not your doing
				continue
			_raise_alarm()
			return


## A piloto parked at the bank door isn't to blame when the patrol bumps into him.
func _player_at_fault() -> bool:
	return kind != "piloto" or absf(run.player.speed) > 4.0


func _raise_alarm() -> void:
	if _alarm:
		return
	_alarm = true
	run.heat = maxi(run.heat, 1)
	for e in _patrols:
		if is_instance_valid(e) and not e.is_wrecked:
			var a: AIDriver = run.ai[e]
			a.mode = "pursue"
			a.can_shoot = def.tier >= 2       # ch1 police box you in, they don't shoot (brief says so)
			e.set_lights(true)
	_police(true, func(e: BBVehicle) -> void:
		if def.tier < 2 and run.ai.has(e):
			run.ai[e].can_shoot = false)
	run.hud.toast("A patrulha te viu!")
	run.radio("alarm")


## The yard's scripted change (objectives {"kind": "crane", "a": marker, "b": marker, "after":
## "target_down" | "wave_N" | seconds, "hang": s}): the crane drops a stack across an aisle
## mid-fight. With hang it sways overhead first (shadow on the ground, Ademar's warning, Lia
## baits them under it), then lands: any car under it is crushed, yours takes a beating.
func _tick_drop() -> void:
	if _drop_done or not _obj.has("crane"):
		return
	var o: Dictionary = _obj.crane
	var after: Variant = o.get("after", "target_down")
	var go := false
	if after is String and after == "target_down":
		go = run.enemies.any(func(e): return run.roles.get(e, "") == "target" and e.is_wrecked)
	elif after is String and String(after).begins_with("wave_"):
		go = _wave + 1 >= int(String(after).substr(5))
	else:
		go = run.t >= float(after)
	if not go:
		return
	_drop_done = true
	var hang := float(o.get("hang", 0.0))
	zone.drop_stack(zone.zdef.marker(o.get("a", "")), zone.zdef.marker(o.get("b", "")), hang, _crane_landed)
	run.radio("crane")
	if hang > 0.0 and run.hud:
		run.hud.callout("GUINDASTE!", "Sai de baixo!", false)


var crane_crushed := 0                  ## tests read it

func _crane_landed(mid: Vector3, basis: Basis, size: Vector3) -> void:
	var cars: Array = run.enemies.duplicate()
	if run.player:
		cars.append(run.player)
	for c in cars:
		if not is_instance_valid(c) or c.is_wrecked:
			continue
		var rel: Vector3 = basis.inverse() * (c.global_position - mid)
		if absf(rel.x) < size.x * 0.5 + 1.0 and absf(rel.z) < size.z * 0.5 + 1.5:
			if c == run.player:
				run.player.apply_hit(40.0, mid, null, true)
				run.player.linear_velocity += (c.global_position - mid).slide(Vector3.UP).normalized() * 6.0
			else:
				c.wreck()
				crane_crushed += 1
				if run.hud:
					run.hud.callout("ESMAGADO!", "O guindaste fez o serviço", true)
	if run.player and run.player.global_position.distance_to(mid) < 45.0:
		Feel.slowmo(1.0, 0.35)


## Pancadaria in a zone: the gang keeps coming at you round the yard; takedowns against the clock.
func _tick_brawl(pp: Vector3, delta: float) -> void:
	var o: Dictionary = _obj.get("brawl", {})
	var n: int = run.director.takedowns if run.director else 0
	var marks := def.medal_marks()
	var medal := "OURO" if n >= marks[2] else ("PRATA" if n >= marks[1] else ("BRONZE" if n >= marks[0] else ""))
	var next: int = marks[0] if n < marks[0] else (marks[1] if n < marks[1] else marks[2])
	run.objective = "Dançaram: %d / %d%s" % [n, next, ("  ·  " + medal) if medal != "" else ""]
	run.objective_sub = "%s  ·  sem armas: contêiner, guindaste, capotada" % _clock_text()
	var alive: Array = run.enemies.filter(func(e): return not e.is_wrecked)
	_spawn_t -= delta
	if alive.size() + run.telegraph.pending_n() < int(o.get("max_alive", 4)) + def.tier and _spawn_t <= 0.0:
		_spawn_t = 2.0
		var spots: Array = o.get("spawn_markers", [])
		var far := spots.filter(func(m): return pp.distance_to(zone.zdef.marker(m)) > 55.0 and _spot_clear(zone.zdef.marker(m)))
		if not far.is_empty():
			var m := String(far[_rng.randi() % far.size()])
			var route: Array = far.map(func(q): return zone.marker_frame(String(q)))
			run.telegraph.incoming("brawler", zone.marker_frame(m), func(f: Transform3D) -> BBVehicle:
				var e: BBVehicle = run._spawn_enemy(["sedan", "pickup"][_rng.randi() % 2], 0.0, 1.75, "brawler", "", null, f)
				_brawler(e)
				run.pk_brawlers += 1
				return e, 1.5, route)
	# The gang races laps round the aisles; one that finds you close leans on you for a few
	# seconds, then peels off again (four cars pinning you to a stack is no fun).
	for e in alive:
		var a: AIDriver = run.ai[e]
		var d: float = pp.distance_to(e.global_position)
		var lean: float = e.get_meta("lean_t", 0.0)
		# A lapping car that has bogged down (a stack corner, another car) picks a far aisle and goes.
		if a.mode == "cruise" and lean <= 0.0:
			var slow: float = e.get_meta("slow_t", 0.0)
			slow = slow + delta if absf(e.kmh()) < 25.0 else 0.0
			if slow > 3.0:
				slow = 0.0
				a.nav_dest = _far_yard_node(e.global_position)
			elif a.nav_dest != Vector3.INF and e.global_position.distance_to(a.nav_dest) < 15.0:
				a.nav_dest = _far_yard_node(e.global_position)
			e.set_meta("slow_t", slow)
		# Leaning is a swipe at speed through where you are, not a slow clinch: a car that comes at
		# you fast is one you can shove into a stack (a takedown needs it doing 34 km/h or more).
		if lean <= 0.0 and lean > -0.01 and d < 45.0 and d > 12.0 and alive.filter(func(x): return float(x.get_meta("lean_t", 0.0)) > 0.0).size() < 1:
			lean = 4.0
			e.set_meta("lean_t", lean)
			a.mode = "cruise"
			a.cruise_kmh = 72.0
			a.ram = true
			var through: Vector3 = pp + (pp - e.global_position).normalized() * 40.0
			a.nav_dest = zone.zdef.nodes[zone.nearest_node(through)]
		elif lean > 0.0:
			lean -= delta
			e.set_meta("lean_t", lean)
			if lean <= 0.0:
				a.ram = false
				a.cruise_kmh = _rng.randf_range(62.0, 82.0)
				a.nav_dest = _far_yard_node(e.global_position)
				e.set_meta("lean_t", -6.0)       # a while before it comes back
		elif lean < 0.0:
			e.set_meta("lean_t", minf(lean + delta, 0.0))
	goal_point = Vector3.INF
	var bd := INF
	for e in alive:
		var d: float = pp.distance_to(e.global_position)
		if d < bd:
			bd = d
			goal_point = e.global_position
	if clock <= 0.0:
		if n >= marks[0]:
			_win("Tempo! %d dançaram: %s." % [n, medal.to_lower()])
		else:
			run._end(false, "Tempo! %d de %d dançaram." % [n, marks[0]])


## True when no car (enemy, traffic or you) sits within 10 m of p: never spawn one car into another.
func _spot_clear(p: Vector3) -> bool:
	var cars: Array = run.enemies.duplicate()
	cars.append(run.player)
	if run.traffic and "cars" in run.traffic:
		cars.append_array(run.traffic.cars)
	for c in cars:
		if is_instance_valid(c) and Vector2(c.global_position.x - p.x, c.global_position.z - p.z).length() < 10.0:
			return false
	return true


## A yard node well away from p (keeps the lapping gang spread round the aisles).
func _far_yard_node(p: Vector3) -> Vector3:
	var pool: Array = []
	for n in (_keep if not _keep.is_empty() else PackedInt32Array(range(zone.zdef.nodes.size()))):
		if zone.zdef.nodes[n].distance_to(p) > 80.0:
			pool.append(n)
	if pool.is_empty():
		return Vector3.INF
	return zone.zdef.nodes[pool[_rng.randi() % pool.size()]]


func _brawler(e: BBVehicle) -> void:
	var a: AIDriver = run.ai[e]
	a.nav_nodes = _keep
	a.mode = "cruise"
	a.cruise_kmh = _rng.randf_range(62.0, 82.0)
	a.nav_dest = _far_yard_node(e.global_position)
	a.can_shoot = false
	a.avoid_traffic = false


## Escort in a zone: the ally drives its waypoints (laps round a loop, then the finish). The
## ambushers wait in the cross streets and come out as it passes; it waits if you fall behind.
func _tick_escort(pp: Vector3) -> void:
	var al: BBVehicle = run.ally
	if al == null or al.is_wrecked:
		return
	var a: AIDriver = run.ai[al]
	var o: Dictionary = _obj.get("escort", {})
	var base := float(def.ally.get("kmh", 70.0))
	a.cruise_kmh = base if pp.distance_to(al.global_position) < 120.0 else base * 0.4
	if _wp < _wps.size() and Vector2(al.global_position.x - _wps[_wp].x, al.global_position.z - _wps[_wp].z).length() < 16.0:
		_wp += 1
		if _wp < _wps.size():
			a.nav_dest = _wps[_wp]
			if o.has("loop") and _wp == (o.loop as Array).size():
				run.radio("half")
	for e in run.enemies:
		if run.roles.get(e, "") == "hunter" and not e.is_wrecked and run.ai[e].hold:
			var dk: float = e.global_position.distance_to(al.global_position)
			# Phase 2: a lying-in-wait car gives itself away first (lights, engine, a ring on the map,
			# the radio) at twice its wake distance, so the escort can be steered or the car hit first.
			if dk < float(o.get("wake", 75.0)) * 2.0 and not e.get_meta("told", false):
				e.set_meta("told", true)
				e.set_lights(true)
				run.telegraph.announce("hunter", e.global_position, true)
			if dk < float(o.get("wake", 75.0)):
				run.ai[e].hold = false
				Sfx.at("tyre_chirp", e.global_position, -2.0, 0.1)
	goal_point = al.global_position
	var nm: String = def.ally.get("name", "o carro")
	var cap := nm.substr(0, 1).to_upper() + nm.substr(1)
	var left := 0.0
	if _wp < _wps.size():
		left = al.global_position.distance_to(_wps[_wp])
		for i in range(_wp, _wps.size() - 1):
			left += _wps[i].distance_to(_wps[i + 1])
	run.objective = "Proteja %s" % nm
	run.objective_sub = "%s: %d%%  ·  faltam %d m" % [cap, int(al.health_fraction() * 100.0), int(left)]
	if al.health_fraction() < 0.35:
		run.radio("ally_hurt")
	if _wp >= _wps.size():
		_win("%s chegou inteiro." % cap)


## Rabo -> cerco: the lead parks at the garage. A beat on what's inside, then the block closes.
func _reveal() -> void:
	goal_point = Vector3.INF
	run.objective = "O que tem na garagem?"
	run.objective_sub = ""
	run.radio("reveal")
	if zone.reveal_node and run.cams:
		run.cams.cinematic(zone.reveal_node, 3.0)
	for b in _beacons.keys():
		_unbeacon(b)
	_reveal_t = 3.2


## Os homens do Major: dark sedans out of the side streets round the garage.
# ---------------------------------------------------------------- surprises
## One scripted oh-shit beat per job (ch1 review v2, item 13): objectives {"kind": "surprise",
## "on": "pickup_N" | "posto_N" | "kill_N" | "reveal", "do": "headon" | "cutoff"}.
##   headon  a Rádio Patrulha comes round the corner ahead of you, on your route, against the
##           traffic, lights and siren: it rams (tier 1) and the alarm is up.
##   cutoff  the first of the Major's men is waiting on the way to the nearest open exit (or
##           the goal), facing you, so the breakout has one fight in it. Optional title, sub,
##           horn (a sound played big over the yard: Mauá's freighter).
var surprises := 0                       ## tests read it

func _surprise(event: String) -> bool:
	var o: Dictionary = _obj.get("surprise", {})
	if o.is_empty() or String(o.get("on", "")) != event or o.get("_done", false):
		return false
	o["_done"] = true
	var to: Vector3 = goal_point
	var pp: Vector3 = run.player.global_position
	if String(o.get("do", "")) == "cutoff" and not _exits_open.is_empty():
		to = zone.zdef.marker(_nearest(pp, _exits_open))
	elif not to.is_finite() or pp.distance_to(to) < 60.0:
		# Fired as you reach a marker: aim at where you go next (the next crate or posto, else
		# the drop).
		to = zone.zdef.marker(_nearest(pp, _left)) if not _left.is_empty() else (zone.zdef.marker(_drop) if _drop != "" else to)
	var ahead := float(o.get("ahead", 80.0))
	# Launch plan Phase 2: the surprise is announced (siren or horn first, a ring on the map, the
	# radio) and its car appears only out of sight, further along the route if the spot is in view.
	var xf := _ahead_frame(to, ahead + 40.0)
	if xf == Transform3D.IDENTITY:
		xf = _ahead_frame(to, ahead)
	if xf == Transform3D.IDENTITY:
		return false
	var route: Array = []
	for k in [80.0, 130.0]:
		var f := _ahead_frame(to, ahead + k)
		if f != Transform3D.IDENTITY:
			route.append(f)
	surprises += 1
	match String(o.get("do", "")):
		"headon":
			_alarm = true
			run.heat = maxi(run.heat, 1)
			run.radio("surprise")
			run.telegraph.incoming("police", xf, func(f: Transform3D) -> BBVehicle:
				var e: BBVehicle = run._spawn_enemy(run._cop_kind(), 0.0, 1.75, "police", "", null, f)
				e.set_lights(true)
				var a: AIDriver = run.ai[e]
				a.mode = "pursue"
				a.can_shoot = def.tier >= 2
				_patrols.append(e)
				run.hud.callout("SUJOU!", String(o.get("sub", "Rádio Patrulha na contramão")), false)
				return e, 3.0, route)
		"cutoff":
			if o.has("horn"):
				Sfx.at(String(o.horn), run.player.global_position + Vector3(0, 20, -60), 6.0)
			run.radio("surprise")
			run.telegraph.incoming("ambush", xf, func(f: Transform3D) -> BBVehicle:
				var e: BBVehicle = run._spawn_enemy("sedan", 0.0, 1.75, "escort", "", Color(0.16, 0.17, 0.19), f)
				e.set_meta("major_man", true)
				e.set_lights(true)
				run.hud.callout(String(o.get("title", "FECHARAM A SAÍDA!")), String(o.get("sub", "Os homens do Major tavam esperando")), false)
				return e, 2.5, route)
	return true


## A spawn frame on the player's route to `to`, about `ahead` metres along it, facing back at
## the player. IDENTITY when the route is too short to hide a car.
func _ahead_frame(to: Vector3, ahead: float) -> Transform3D:
	var pp: Vector3 = run.player.global_position
	if not to.is_finite():
		return Transform3D.IDENTITY
	var pts: Array[Vector3] = zone.path_points(pp, -run.player.global_transform.basis.z, to)
	var acc := 0.0
	for i in range(1, pts.size()):
		acc += pts[i - 1].distance_to(pts[i])
		if acc >= ahead:
			return zone.frame_near(pts[i], pts[i - 1] - pts[i])
	if acc > 45.0 and pts.size() >= 2:
		return zone.frame_near(pts[-1], pts[-2] - pts[-1])
	return Transform3D.IDENTITY


func _major_man(k: int) -> void:
	var spots: Array = _obj.get("cordon", {}).get("markers", [])
	if spots.is_empty():
		return
	var m := String(spots[k % spots.size()])
	var xf := zone.marker_frame(m)
	var e: BBVehicle = run._spawn_enemy("sedan", 0.0, 1.75, "escort", "", Color(0.16, 0.17, 0.19), xf)
	e.set_meta("major_man", true)
	e.set_lights(true)


func _tick_postos(pp: Vector3) -> void:
	for m in _left.duplicate():
		if _near(pp, m, 9.0):
			_left.erase(m)
			_unbeacon(m)
			Sfx.ui("beep", -6.0)
			run.hud.toast("Posto! Faltam %d" % _left.size())
			_surprise("posto_%d" % ((_obj.get("checkpoints", {}).get("markers", []) as Array).size() - _left.size()))
	var total: int = (_obj.get("checkpoints", {}).get("markers", []) as Array).size()
	run.objective = "Passe pelos postos, na ordem que quiser"
	run.objective_sub = "%d de %d  ·  %s" % [total - _left.size(), total, _clock_text()]
	if _left.is_empty():
		_win("Todos os postos com %d s de folga." % int(maxf(clock, 0.0)))
		return
	goal_point = zone.zdef.marker(_nearest(pp, _left))
	if def.time_limit > 0.0 and clock <= 0.0:
		run._end(false, "Tempo! Faltaram %d postos." % _left.size())


var _boss: _BOSS_RUNNER = null

## Boss fight: the BossRunner drives the boss; the job ends when he's down, you're out of time,
## or (his last phase) he gets out through an exit.
func _tick_chefe(pp: Vector3, delta: float) -> void:
	if _boss == null:
		return
	_boss.tick(delta, pp)
	if _boss.is_down():
		_boss._end_gimmick()
		_boss.reward()
		_win(("%s caíram." if _boss.bdef.gimmick == "twins" else "%s caiu.") % _boss.bdef.name)
		return
	if def.time_limit > 0.0 and clock <= 0.0:
		run._end(false, "Tempo! %s sumiu." % _boss.bdef.name)


var _seen_dead := {}
var _wave := -1
var _wave_left := 0
var _wave_clock := 0.0

func _tick_survive(pp: Vector3, delta: float) -> void:
	var o: Dictionary = _obj.get("survive", {})
	var cut := float(o.get("cut", 0.0))
	for e in run.enemies:
		if e.is_wrecked and not _seen_dead.has(e):
			_seen_dead[e] = true
			clock += float(o.get("bonus", 5.0))
			if cut > 0.0:
				# Fight back and it ends sooner (ch1 fun review): each wreck takes seconds off.
				clock = maxf(clock - cut, 0.0)
				if run.hud:
					run.hud.toast("-%d s" % int(cut))
	var alive: Array = run.enemies.filter(func(e): return not e.is_wrecked)
	# Waves {waves: [3, 4, 5]}: each wave sends that many cars; the next comes when this one is
	# down, or when its share of the clock runs out.
	var waves: Array = o.get("waves", [])
	var cap := int(o.get("max_alive", 4))
	var can_spawn := true
	if not waves.is_empty():
		if _wave < 0:
			_wave = 0
			_wave_left = int(waves[0])
			_wave_clock = clock
		var share := _wave_clock / float(waves.size() - _wave)
		var due := _wave + 1 < waves.size() and ((_wave_left <= 0 and alive.is_empty()) or clock <= _wave_clock - share)
		if due:
			_wave += 1
			_wave_left = int(waves[_wave])
			_wave_clock = clock
			run.radio("wave_%d" % (_wave + 1))
			if run.hud:
				run.hud.toast("Lá vem mais! Onda %d de %d" % [_wave + 1, waves.size()])
		can_spawn = _wave_left > 0
	_spawn_t -= delta
	if can_spawn and alive.size() + run.telegraph.pending_n() < cap and _spawn_t <= 0.0:
		_spawn_t = 2.5
		var spots: Array = o.get("spawn_markers", [])
		var far := spots.filter(func(m): return pp.distance_to(zone.zdef.marker(m)) > 60.0 and _spot_clear(zone.zdef.marker(m)))
		if not far.is_empty():
			var m := String(far[_rng.randi() % far.size()])
			var xf := zone.marker_frame(m)
			var kind: String = ["sedan", "pickup", "sedan"][_rng.randi() % 3]
			var route: Array = far.map(func(q): return zone.marker_frame(String(q)))
			run.telegraph.incoming("hunter", xf, func(f: Transform3D) -> BBVehicle:
				return run._spawn_enemy(kind, 0.0, 1.75, "escort", "", null, f), 2.0, route)
			_wave_left -= 1
	run.objective = "Aguente firme"
	var wave_txt := ("onda %d/%d  ·  " % [_wave + 1, waves.size()]) if not waves.is_empty() else ""
	if cut > 0.0:
		run.objective_sub = "%s%s  ·  cada carro destruído: -%d s" % [wave_txt, _clock_text(), int(cut)]
	elif float(o.get("bonus", 5.0)) > 0.0:
		run.objective_sub = "%s  ·  cada carro destruído dá +%d s" % [_clock_text(), int(o.get("bonus", 5.0))]
	else:
		run.objective_sub = _clock_text()
	goal_point = Vector3.INF
	if clock <= 0.0:
		_win("Aguentou. A turma desistiu.")


# ---------------------------------------------------------------- piloto de fuga

## Piloto de fuga (Assalto family, Mission Builder Manual 2026-12-08): you're the hired driver.
## Pull up at the bank and wait with the engine running while the crew is inside; a rádio-patrulha
## cruises past. The alarm goes, the crew piles in, and the street turns hot: lose the police
## and reach the car swap clean. Hard hits hurt the crew riding with you; lose them all and it's over.
## Objective {kind: piloto, bank, wait, board, crew, heat, swap, patrols}.
var p_stage := ""                    ## approach, wait, board, escape
var p_wait := 0.0
var crew_hp := 100.0
var crew_alive := 0
var _p_clear := 0.0
const P_CLEAR_DIST := 70.0
const P_CLEAR_TIME := 6.0


func _setup_piloto() -> void:
	var o: Dictionary = _obj.get("piloto", {})
	p_stage = "approach"
	p_wait = float(o.get("wait", 25.0))
	crew_alive = int(o.get("crew", 3))
	crew_hp = 100.0
	if not run.player.hit_taken.is_connected(_on_crew_hit):
		run.player.hit_taken.connect(_on_crew_hit)
	if o.get("hot", false):
		# A chained stage: the crew is already in the car and the street is already hot.
		p_stage = "escape"
		_alarm = true
		run.heat = maxi(run.heat, int(o.get("heat", 2)))
		_beacon(String(o.get("swap", "troca")), Color(0.3, 0.95, 0.35))
		for i in run.heat:
			_police()
		return
	_beacon(String(o.get("bank", "banco")), Color(0.95, 0.75, 0.15), "cash")
	for i in int(o.get("patrols", 1)):
		_patrol()


func _on_crew_hit(amount: float, _f: String, _by: Node) -> void:
	if p_stage != "escape" or amount < 3.0 or crew_alive <= 0:
		return
	var o: Dictionary = _obj.get("piloto", {})
	var n := int(o.get("crew", 3))
	crew_hp = maxf(0.0, crew_hp - amount * float(o.get("crew_hurt", 0.25)))
	var left := ceili(crew_hp / 100.0 * n)
	if left < crew_alive:
		crew_alive = left
		run.radio("crew_hit")
		run.hud.toast("A turma tá sangrando! Restam %d" % crew_alive if crew_alive > 0 else "Perdeu a turma.")


func _p_alarm(early: bool) -> void:
	var o: Dictionary = _obj.get("piloto", {})
	p_stage = "board"
	p_wait = float(o.get("board", 3.0))
	run.heat = maxi(run.heat, int(o.get("heat", 2)) + (1 if early else 0))
	_alarm = true
	for e in _patrols:
		if is_instance_valid(e) and not e.is_wrecked:
			run.ai[e].mode = "pursue"
			e.set_lights(true)
	run.radio("alarm_early" if early else "alarm")
	run.hud.toast("Deu ruim antes da hora!" if early else "O alarme! A turma tá saindo!")


func _tick_piloto(pp: Vector3, delta: float) -> void:
	var o: Dictionary = _obj.get("piloto", {})
	var bank := String(o.get("bank", "banco"))
	var swap := String(o.get("swap", "troca"))
	var at_bank := _near(pp, bank, 12.0)
	var still: bool = absf(run.player.speed) < 3.0
	match p_stage:
		"approach":
			goal_point = zone.zdef.marker(bank)
			run.objective = "Pare na porta do banco"
			run.objective_sub = "%d m" % int(pp.distance_to(goal_point))
			if at_bank and still:
				p_stage = "wait"
				run.radio("wait")
				run.hud.toast("Motor ligado. Espera a turma.")
		"wait":
			goal_point = zone.zdef.marker(bank)
			if _alarm:
				_p_alarm(true)
				return
			if not _near(pp, bank, 40.0):
				run._end(false, "Largou a turma na porta do banco.")
				return
			if at_bank:
				p_wait -= delta
			run.objective = "Espere com o motor ligado"
			run.objective_sub = ("%d s  ·  não chame atenção" % ceili(p_wait)) if at_bank else "Volte pra porta do banco!"
			if p_wait <= float(o.get("wait", 25.0)) * 0.5:
				run.radio("wait_half")
			if p_wait <= 0.0:
				_p_alarm(false)
		"board":
			goal_point = zone.zdef.marker(bank)
			run.objective = "Segura aí! A turma tá embarcando"
			var close := _near(pp, bank, 25.0)
			run.objective_sub = "%d s" % ceili(maxf(p_wait, 0.0)) if close else "Volte pra porta do banco!"
			if close and absf(run.player.speed) < 6.0:
				p_wait -= delta
			if p_wait <= 0.0:
				p_stage = "escape"
				_unbeacon(bank)
				_beacon(swap, Color(0.3, 0.95, 0.35))
				run.radio("escape")
				for i in run.heat:
					_police()
		"escape":
			_tick_p_escape(pp, delta, swap)


func _tick_p_escape(pp: Vector3, delta: float, swap: String) -> void:
	if crew_alive <= 0:
		run._end(false, "A turma não sobreviveu à fuga.")
		return
	var nearest := _tick_heat(pp, delta, 3)
	goal_point = zone.zdef.marker(swap)
	var n := int(_obj.get("piloto", {}).get("crew", 3))
	run.objective = "Leve a turma até a troca de carro"
	if run.heat > 0:
		run.objective_sub = ("Despistando: %d s" % ceili(P_CLEAR_TIME - _p_clear)) if nearest > P_CLEAR_DIST else "Polícia a %d m  ·  turma %d/%d" % [int(nearest), crew_alive, n]
	else:
		run.objective_sub = "Limpo. Troca a %d m  ·  turma %d/%d" % [int(pp.distance_to(goal_point)), crew_alive, n]
	if _near(pp, swap, 16.0):
		if run.heat == 0:
			_win("Trocou de carro, limpo. %d de %d da turma em casa." % [crew_alive, n])
		else:
			run.objective_sub = "Não leve a polícia pra troca! Despiste primeiro."
	if def.time_limit > 0.0 and clock <= 0.0:
		run._end(false, "Tempo! A cidade inteira tá atrás de vocês.")


# ---------------------------------------------------------------- teste do piloto

## Teste do piloto (Assalto): the crew times you on a set route. Gates in order: "pass" (drive
## through), "stop" (stop on the mark), "turn" (come back the way you came: a handbrake turn).
## Losing more than `damage` % of the car's health fails. Objective {kind: teste, gates: [{marker, do}], damage: 20}.
var _gate := 0
var _gate_dir := Vector3.ZERO
var _gate_t := 0.0
var test_damage := 0.0              ## health points lost since the start (%)
var _test_hp0 := 1.0


func _setup_teste() -> void:
	_gate = 0
	test_damage = 0.0
	_test_hp0 = run.player.health_fraction()
	_beacon_gate()


func _gates() -> Array:
	return _obj.get("teste", {}).get("gates", [])


func _beacon_gate() -> void:
	var g: Array = _gates()
	if _gate < g.size():
		var col := {"pass": Color(0.35, 0.7, 1.0), "stop": Color(0.95, 0.75, 0.15), "turn": Color(0.95, 0.35, 0.8)}
		_beacon(String(g[_gate].marker), col.get(String(g[_gate].get("do", "pass")), Color.WHITE))


func _tick_teste(pp: Vector3, delta: float) -> void:
	var g: Array = _gates()
	var lim := float(_obj.get("teste", {}).get("damage", 20.0))
	test_damage = maxf(0.0, (_test_hp0 - run.player.health_fraction()) * 100.0)
	if test_damage > lim:
		run._end(false, "Amassou o carro no teste. A turma não confia.")
		return
	if _gate >= g.size():
		_win("Passou no teste com %d s de folga." % int(maxf(clock, 0.0)))
		return
	var gd: Dictionary = g[_gate]
	var m := String(gd.marker)
	var what := String(gd.get("do", "pass"))
	goal_point = zone.zdef.marker(m)
	var p: BBVehicle = run.player
	var done := false
	match what:
		"pass":
			done = _near(pp, m, 9.0)
			run.objective = "Passe pela marca"
		"stop":
			run.objective = "Pare em cima da marca"
			done = _near(pp, m, 5.0) and absf(p.speed) < 1.0
		"turn":
			run.objective = "Cavalo de pau: volte por onde veio"
			var fwd := -p.global_transform.basis.z
			fwd.y = 0.0
			if _gate_dir == Vector3.ZERO and _near(pp, m, 12.0):
				_gate_dir = fwd.normalized()
				_gate_t = 8.0
			elif _gate_dir != Vector3.ZERO:
				_gate_t -= delta
				if fwd.normalized().dot(_gate_dir) < -0.6 and p.kmh() > 5.0:
					done = true
				elif _gate_t <= 0.0:
					_gate_dir = Vector3.ZERO
	run.objective_sub = "%d de %d  ·  dano %d%%  ·  %s" % [_gate + 1, g.size(), int(test_damage / lim * 100.0), _clock_text()]
	if done:
		Sfx.ui("beep", -6.0)
		_unbeacon(m)
		_gate += 1
		_gate_dir = Vector3.ZERO
		_beacon_gate()
	if def.time_limit > 0.0 and clock <= 0.0:
		run._end(false, "Lento demais. A turma achou outro piloto.")


# ---------------------------------------------------------------- heat (piloto, isca)

## Police chase in a zone: they spawn up to the heat, shoot from heat `shoot_at`, and the heat drops
## one level each time you stay P_CLEAR_DIST away for P_CLEAR_TIME. Returns the nearest cop's distance.
func _tick_heat(pp: Vector3, delta: float, shoot_at := 3, cap := 99) -> float:
	var police: Array = run._alive("police")
	var nearest := INF
	for p in police:
		nearest = minf(nearest, p.global_position.distance_to(pp))
		run.ai[p].can_shoot = run.heat >= shoot_at
	if run.heat > 0:
		_spawn_t -= delta
		if police.size() < mini(run.heat, cap) and _spawn_t <= 0.0:
			_spawn_t = 14.0
			_police()
			run.radio("backup")
		if nearest > P_CLEAR_DIST:
			_p_clear += delta
			if _p_clear > P_CLEAR_TIME:
				_p_clear = 0.0
				run.heat -= 1
				run.radio("heat_down")
				if run.heat == 0:
					for p in police:
						if p.global_position.distance_to(pp) > 120.0:
							run._remove_enemy(p)
		else:
			_p_clear = 0.0
	return nearest


# ---------------------------------------------------------------- carro-forte

## Carro-forte (Assalto): the armoured van drives its route; stop it without wrecking it (it's the
## money), then hold near it while the crew opens the back. Objective {kind: carroforte, route:
## [markers], laps, kmh, stop_at: 0.45, hold: 25, near: 30, heat: 2}. The van is the job's enemy
## with role "target" (kind van/blindado at a marker); escorts are role "escort".
var _cf: BBVehicle = null
var cf_stage := ""
var _cf_hold := 0.0


func _setup_cf() -> void:
	var o: Dictionary = _obj.get("carroforte", {})
	cf_stage = "stop"
	_cf_hold = float(o.get("hold", 25.0))
	for e in run.enemies:
		if run.roles.get(e, "") == "target":
			_cf = e
	var route: Array = o.get("route", [])
	var n := int(round(float(o.get("laps", 2.0)) * route.size()))
	_wps.clear()
	for i in n:
		_wps.append(zone.zdef.marker(String(route[i % route.size()])))
	_wp = 0
	if _cf:
		_cf.set_meta("boss", "Carro-forte")     # a holed tank scorches it instead of blowing the money up
		var a: AIDriver = run.ai[_cf]
		a.mode = "cruise"
		a.cruise_kmh = float(o.get("kmh", 50.0))
		a.can_shoot = false
		a.avoid_traffic = true
		a.nav_dest = _wps[0] if not _wps.is_empty() else Vector3.INF


func _tick_cf(pp: Vector3, delta: float) -> void:
	var o: Dictionary = _obj.get("carroforte", {})
	if _cf == null or not is_instance_valid(_cf) or _cf.is_wrecked:
		run._end(false, "Explodiu o carro-forte. O dinheiro virou cinza.")
		return
	var cp := _cf.global_position
	goal_point = cp
	var a: AIDriver = run.ai[_cf]
	match cf_stage:
		"stop":
			if not _wps.is_empty() and cp.distance_to(_wps[_wp]) < 18.0:
				_wp += 1
				if _wp >= _wps.size():
					run._end(false, "O carro-forte chegou no quartel.")
					return
				a.nav_dest = _wps[_wp]
			var hp := _cf.health_fraction()
			run.objective = "Pare o carro-forte sem destruir"
			run.objective_sub = "Blindagem %d%%  ·  pare abaixo de %d%%  ·  %d m" % [int(hp * 100.0), int(float(o.get("stop_at", 0.45)) * 100.0), int(pp.distance_to(cp))]
			if hp <= float(o.get("stop_at", 0.45)):
				# Disabled: it rolls to a stop and the crew goes to work on the doors.
				cf_stage = "hold"
				a.hold = true
				_cf.chassis_hp = 1.0e6         # the crew is at the doors: it can't go up now
				_cf.armour_hp = 1.0e6
				_cf.set_lights(true)
				run.heat = maxi(run.heat, int(o.get("heat", 2)))
				for i in run.heat:
					_police()
				run.radio("cf_stopped")
				run.hud.toast("Parou! Segura a área enquanto a turma abre.")
		"hold":
			_cf.condition["chassis"] = maxf(_cf.condition["chassis"], 20.0)
			var near := float(o.get("near", 30.0))
			var close := pp.distance_to(cp) < near
			if close:
				_cf_hold -= delta
			elif pp.distance_to(cp) < near * 1.6:
				_cf_hold -= delta * 0.5         # knocked a little wide: the crew still works, slower
			_tick_heat(pp, delta, 3)            # the guns come out at heat 3, as on every Assalto job
			run.objective = "Segure a área: a turma tá abrindo a porta"
			run.objective_sub = ("%d s" % ceili(maxf(_cf_hold, 0.0))) if close else "Volte pra perto do carro-forte!"
			if _cf_hold <= float(o.get("hold", 25.0)) * 0.5:
				run.radio("cf_half")
			if _cf_hold <= 0.0:
				_win("Porta aberta. O dinheiro do Major tá no porta-malas.")
	if def.time_limit > 0.0 and clock <= 0.0:
		run._end(false, "Tempo! O exército chegou.")


# ---------------------------------------------------------------- isca

## Isca (Fuga family): be the bait. Keep the police on you (heat at least `min_heat`, a car within
## `tail_m`) for `hold` seconds while the crew gets away, then lose them all.
## Objective {kind: isca, heat: 3, min_heat: 2, hold: 60, tail_m: 150, hideout: marker}.
var isca_t := 0.0
var isca_stage := ""


func _setup_isca() -> void:
	var o: Dictionary = _obj.get("isca", {})
	isca_stage = "bait"
	isca_t = float(o.get("hold", 60.0))
	run.heat = maxi(run.heat, int(o.get("heat", 3)))
	# The bait is for the police: any gang cars left from the stage before break off and leave,
	# so the bait run isn't a clinch with the last stage's escorts.
	for e in run.enemies.duplicate():
		if is_instance_valid(e) and not e.is_wrecked and e.team == 1 and e != run.ally and run.roles.get(e, "") != "target":
			var a: AIDriver = run.ai[e]
			a.mode = "cruise"
			a.can_shoot = false
			a.cruise_kmh = 70.0
			var far := ""
			var fd := -1.0
			for m in zone.zdef.markers_with("x"):
				var dd := zone.zdef.marker(m).distance_to(run.player.global_position)
				if dd > fd:
					fd = dd
					far = m
			a.nav_dest = zone.zdef.marker(far) if far != "" else Vector3.INF
			e.set_meta("leaving", true)
	for i in mini(run.heat, 3):
		_police()


func _tick_isca(pp: Vector3, delta: float) -> void:
	var o: Dictionary = _obj.get("isca", {})
	for e in run.enemies.duplicate():
		if is_instance_valid(e) and e.has_meta("leaving") and (e.is_wrecked or e.global_position.distance_to(pp) > 110.0):
			run._remove_enemy(e)
	if isca_stage == "bait":
		# The heat won't drop while you're the bait: they keep coming.
		_p_clear = 0.0
		var police: Array = run._alive("police")
		var nearest := INF
		for p in police:
			nearest = minf(nearest, p.global_position.distance_to(pp))
			run.ai[p].can_shoot = run.heat >= 3
		_spawn_t -= delta
		if police.size() < run.heat and _spawn_t <= 0.0:
			_spawn_t = 8.0
			_police()
		var on_you := nearest < float(o.get("tail_m", 150.0))
		if on_you:
			isca_t -= delta
		goal_point = Vector3.INF
		run.objective = "Seja a isca: segure a polícia na sua cola"
		run.objective_sub = ("%d s  ·  %d viatura%s atrás" % [ceili(maxf(isca_t, 0.0)), police.size(), "" if police.size() == 1 else "s"]) if on_you else "Eles te perderam! Volte pra perto, faça barulho"
		if isca_t <= float(o.get("hold", 60.0)) * 0.5:
			run.radio("isca_half")
		if isca_t <= 0.0:
			isca_stage = "lose"
			run.heat = mini(run.heat, 2)
			run.radio("isca_done")
			run.hud.toast("A turma escapou. Agora some!")
			if o.has("hideout"):
				_beacon(String(o.hideout), Color(0.3, 0.95, 0.35))
	else:
		var nearest := _tick_heat(pp, delta, 3, 3)
		var hide := String(o.get("hideout", ""))
		goal_point = zone.zdef.marker(hide) if hide != "" else Vector3.INF
		run.objective = "Despiste todo mundo" + (" e vá pro esconderijo" if hide != "" else "")
		run.objective_sub = ("Polícia a %d m" % int(nearest)) if run.heat > 0 and nearest < INF else ("Limpo" if run.heat == 0 else "Despistando: %d s" % ceili(P_CLEAR_TIME - _p_clear))
		if run.heat == 0 and (hide == "" or _near(pp, hide, 16.0)):
			_win("A turma escapou e ninguém te seguiu.")
	if def.time_limit > 0.0 and clock <= 0.0:
		run._end(false, "Tempo! O cerco fechou.")


# ---------------------------------------------------------------- subida

## Subida (Combate): fight your way up the morro road, marks in order, gunmen firing from the slabs
## (parked, armed cars on the corners: wreck them or drive through). Usually chained into a
## Sobrevivência at the baile. Objective {kind: subida, route: [markers], shooters: [markers], kind: "pickup"}.
func _setup_subida() -> void:
	var o: Dictionary = _obj.get("subida", {})
	_left.clear()
	for m in o.get("route", []):
		_left.append(String(m))
	if not _left.is_empty():
		_beacon(_left[0], Color(0.35, 0.7, 1.0))
	for m in o.get("shooters", []):
		var xf := zone.marker_frame(String(m))
		var e: BBVehicle = run._spawn_enemy(String(o.get("shooter_kind", "pickup")), 0.0, 1.75, "escort", "", null, xf)
		var a: AIDriver = run.ai[e]
		a.hold = true                 # dug in on the corner: it turns its gun, it doesn't chase
		a.can_shoot = true


func _tick_subida(pp: Vector3) -> void:
	var total: int = (_obj.get("subida", {}).get("route", []) as Array).size()
	if _left.is_empty():
		_win("Chegou no alto do morro.")
		return
	var m := _left[0]
	goal_point = zone.zdef.marker(m)
	if _near(pp, m, 12.0):
		_unbeacon(m)
		_left.remove_at(0)
		Sfx.ui("beep", -6.0)
		if not _left.is_empty():
			_beacon(_left[0], Color(0.35, 0.7, 1.0))
	var guns: int = run.enemies.filter(func(e): return is_instance_valid(e) and not e.is_wrecked and run.ai.has(e) and run.ai[e].hold).size()
	run.objective = "Suba o morro"
	run.objective_sub = "%d de %d  ·  %d atirador%s  ·  %s" % [total - _left.size(), total, guns, "" if guns == 1 else "es", _clock_text()]
	if def.time_limit > 0.0 and clock <= 0.0:
		run._end(false, "Tempo! O morro fechou.")


# ---------------------------------------------------------------- engavetamento

## Engavetamento (bico): pile cars up in the box at a junction before the convoy comes through.
## Wrecked or stopped cars inside the box count; the rest of the street keeps driving through.
## Objective {kind: engavetamento, box: marker, r: 20, goal: 5, feeders: [markers], every: 6}.
var _feed_t := 0.0


func _setup_pile() -> void:
	var o: Dictionary = _obj.get("engavetamento", {})
	_beacon(String(o.get("box", "box")), Color(0.95, 0.35, 0.15))
	_feed_t = 1.0


func _pile_count() -> int:
	var o: Dictionary = _obj.get("engavetamento", {})
	var c := zone.zdef.marker(String(o.get("box", "box")))
	var r := float(o.get("r", 20.0))
	var n := 0
	var cars: Array = run.enemies.duplicate()
	if run.traffic and "cars" in run.traffic:
		cars.append_array(run.traffic.cars)
	for e in cars:
		if not is_instance_valid(e) or e == run.player:
			continue
		var p: Vector3 = e.global_position
		if Vector2(p.x - c.x, p.z - c.z).length() < r and (e.is_wrecked or absf(e.speed) < 1.5):
			n += 1
	return n


func _tick_pile(pp: Vector3, delta: float) -> void:
	var o: Dictionary = _obj.get("engavetamento", {})
	var box := String(o.get("box", "box"))
	goal_point = zone.zdef.marker(box)
	# Feeders: cars that come down the side streets and through the junction.
	_feed_t -= delta
	var feeders: Array = o.get("feeders", [])
	if _feed_t <= 0.0 and not feeders.is_empty() and run._alive("escort").size() < 6:
		_feed_t = float(o.get("every", 6.0))
		var xf := zone.marker_frame(String(feeders[_rng.randi() % feeders.size()]))
		var e: BBVehicle = run._spawn_enemy(["wagon", "sedan", "van"][_rng.randi() % 3], 0.0, 1.75, "escort", "", null, xf)
		var a: AIDriver = run.ai[e]
		a.mode = "cruise"
		a.cruise_kmh = 45.0
		a.can_shoot = false
		a.nav_dest = goal_point
	var n := _pile_count()
	var want := int(o.get("goal", 5))
	run.objective = "Faça um engavetamento no cruzamento"
	run.objective_sub = "%d de %d carros no bolo  ·  comboio em %s" % [n, want, _clock_text()]
	if n >= want:
		_win("Cruzamento fechado: %d carros no bolo." % n)
		return
	if clock <= 0.0:
		run._end(false, "O comboio passou. Só tinha %d no bolo." % n)


# ---------------------------------------------------------------- beacons

## An objective marked in the world, not on it (launch review Phase 1, 2026-12-18): the glow
## cubes and the 30 m light beam are gone. Each colour reads as a period object at the kerb:
##   yellow (things to pick up)   crates on a pallet          orange   a parts box
##   green (go here, open way)    a green road flare + smoke  red      a police sawhorse + red flares
##   blue (postos, checkpoints)   a flare with pale blue smoke
## The flares' smoke stands over the roofs, so a far objective is found by looking, not by a beam.
func _beacon(m: String, col: Color, item := "") -> void:
	var p := zone.zdef.marker(m)
	if p == Vector3.INF:
		return
	var c := Node3D.new()
	c.name = "Beacon_" + m
	# On the kerb nearest the marker, facing the road (never on the lane centre).
	var ne := zone.nearest_edge(p)
	var at := Vector3(p.x, 0.0, p.z)
	var face := Vector3.FORWARD
	if ne[0] >= 0:
		zone._on_edge(ne[0])
		var sa: float = float(ne[1]) * zone.length
		var prof := ZoneDef.profile(zone.zdef.edges[ne[0]].get("profile", "street"))
		var side := 1.0 if zone.lateral_of(p, sa) >= 0.0 else -1.0
		var q := zone.point_at(sa, side * (float(prof.half) + 0.9))
		at = Vector3(q.x, 0.0, q.z)
		face = -side * zone.right_at(sa)
	var kind := "flare"
	if col.r > 0.9 and col.g > 0.6 and col.b < 0.3:
		kind = "crates"
	elif col.r > 0.9 and col.g < 0.3:
		kind = "barrier"
	elif col.r > 0.9 and col.g < 0.45 and col.b < 0.2:
		kind = "parts"
	if item != "":
		kind = item
	match kind:
		"crates":
			c.add_child(_ITEMS.crate_stack(5, hash(m)))
			var fl := _ITEMS.flare(Color(1.0, 0.72, 0.25), 12.0)
			fl.position = Vector3(1.4, 0, 0.6)
			c.add_child(fl)
		"parts":
			c.add_child(_ITEMS.node(_ITEMS.parts_box_mesh(), "PartsBox"))
		"cash":
			for i in 3:
				var bag := _ITEMS.node(_ITEMS.cash_bag_mesh(), "Bag%d" % i)
				bag.position = Vector3(-0.5 + i * 0.5, 0, 0.1 * (i % 2))
				c.add_child(bag)
			var lamp := _ITEMS.flare(Color(0.3, 0.95, 0.35), 10.0)
			lamp.position = Vector3(1.4, 0, 0.5)
			c.add_child(lamp)
		"parked":
			_lista_set(c, m)
		"barrier":
			c.add_child(_ITEMS.node(_ITEMS.sawhorse_mesh(), "Sawhorse"))
			for x in [-1.3, 1.3]:
				var fl := _ITEMS.flare(Color(1.0, 0.15, 0.08), 6.0)
				fl.position = Vector3(x, 0, 0.8)
				c.add_child(fl)
		_:
			var fl := _ITEMS.flare(col, 16.0)
			c.add_child(fl)
	run.add_child(c)
	c.global_transform = Transform3D(Basis.looking_at(-face, Vector3.UP), at)
	_beacons[m] = c


## Lista (Phase 2, review: "parked targets have no owner, alarm or tell"): the car on the list sits
## at the kerb with its owner at a bar table beside it. Taking it sets off the alarm (horn pulses,
## hazards blinking), the owner points, and a patrol within ALARM_R hears it.
const ALARM_R := 140.0
const LISTA_MODELS := ["sedan", "wagon", "beetle", "coupe"]
const LISTA_PAINT := [Color(0.80, 0.74, 0.58), Color(0.32, 0.45, 0.30), Color(0.62, 0.16, 0.12), Color(0.20, 0.30, 0.52)]
var _lista := {}                     ## marker -> {car, lamps, live}


func _lista_set(c: Node3D, m: String) -> void:
	var h := absi(hash(m))
	var car := CarArt.build(LISTA_MODELS[h % LISTA_MODELS.size()], LISTA_PAINT[(h / 7) % LISTA_PAINT.size()], 0.0, Vector3(1.8, 1.4, 4.6), Vector2(-1.3, 1.4))
	car.rotation.y = PI * 0.5        # parked along the kerb
	car.position = Vector3(0, 0, 1.6)
	c.add_child(car)
	var lamps: Array = []
	for x in [-2.2, 2.2]:            # hazard lamps front and back, dark until the alarm
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.6, 0.1)
		l.light_energy = 0.0
		l.omni_range = 4.0
		l.position = Vector3(x, 0.8, 1.6)
		c.add_child(l)
		lamps.append(l)
	# The owner: at a bar table on the pavement behind the car, minding his beer.
	var live := {"crew": []}
	var table := _ITEMS.node(_ITEMS.crate_mesh(false), "Table")
	table.position = Vector3(1.2, 0, -0.9)
	c.add_child(table)
	_JOB_SETS._person(c, live, "Garçom" if h % 2 == 0 else "Operário", Vector3(0.5, 0, -1.0), "idle", float(h % 10) * 0.1)
	_lista[m] = {"car": car, "lamps": lamps, "live": live}


func _lista_alarm(m: String, pp: Vector3) -> void:
	var l: Dictionary = _lista.get(m, {})
	if l.is_empty():
		return
	_JOB_SETS.crew_clip(l.live, "point_at")
	var at: Vector3 = zone.zdef.marker(m)
	for i in 6:
		get_tree().create_timer(i * 0.5, false).timeout.connect(func() -> void:
			Sfx.at("car_horn", at, 2.0, 0.02)
			for lamp in l.lamps:
				if is_instance_valid(lamp):
					lamp.light_energy = 2.5 if i % 2 == 0 else 0.0)
	get_tree().create_timer(3.2, false).timeout.connect(func() -> void:
		for lamp in l.lamps:
			if is_instance_valid(lamp):
				lamp.light_energy = 0.0)
	run.hud.callout("ALARME!", "O dono viu", false)
	for e in _patrols:
		if is_instance_valid(e) and not e.is_wrecked and e.global_position.distance_to(at) < ALARM_R:
			run.telegraph.announce("police", e.global_position, false)
			_raise_alarm()
			break


func _unbeacon(m: String) -> void:
	if _beacons.has(m) and is_instance_valid(_beacons[m]):
		_beacons[m].queue_free()
	_beacons.erase(m)
