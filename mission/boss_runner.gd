class_name BossRunner
extends RefCounted
## Runs one boss fight inside a ZoneJob (Mission Builder Manual, approved 2026-12-08).
## Phases by health; the stalk gimmick: lights off, the boss hides in the blocks, shows on the
## radar only when close or after a strike, rams from a side street, then slips away. At the last
## phase he runs for an exit: if he gets out, the job is lost.
## Radio events: boss_hidden, boss_strike, boss_phase2, boss_phase3, boss_escape, boss_weak.

var run: Node                      ## RunController
var job: Node                      ## ZoneJob
var zone: Zone
var bdef: BossDef
var boss: BBVehicle
var ai: AIDriver
var phase := 0
var last_seen := Vector3.INF
var visible := false
var _strike_t := 0.0
var _cool_t := 4.0
var _hide_t := 0.0
var _flee_to := ""
var _weak_said := false
var _rng := RandomNumberGenerator.new()


func setup(p_run: Node, p_job: Node, p_zone: Zone, p_def: BossDef, spawn_marker: String) -> void:
	run = p_run
	job = p_job
	zone = p_zone
	bdef = p_def
	_rng.randomize()
	var xf := zone.marker_frame(spawn_marker)
	boss = run._spawn_enemy(bdef.kind, 0.0, 1.75, "boss", bdef.model, bdef.colour, xf)
	boss.armour_hp = bdef.armour
	boss.chassis_hp = bdef.chassis
	boss.set_meta("boss", bdef.name)
	boss.set_lights(false)
	boss.hit_taken.connect(_on_hit)
	ai = run.ai[boss]
	ai.top_kmh = bdef.top_kmh
	ai.can_shoot = true
	ai.ram = true
	ai.tactic = "ram"
	ai.aggression = 1.2
	last_seen = boss.global_position
	_hide()


func health() -> float:
	return clampf(boss.health_fraction(), 0.0, 1.0) if boss and is_instance_valid(boss) else 0.0


func tick(delta: float, pp: Vector3) -> void:
	if boss == null or not is_instance_valid(boss) or boss.is_wrecked:
		return
	_phases()
	var d := pp.distance_to(boss.global_position)
	visible = d < bdef.see_m or _strike_t > 0.0 or _flee_to != ""
	if visible:
		last_seen = boss.global_position
	if _flee_to != "":
		_tick_flee()
	elif _strike_t > 0.0:
		_strike_t -= delta
		if _strike_t <= 0.0:
			_hide()
	else:
		_cool_t -= delta
		_hide_t -= delta
		if _hide_t <= 0.0:
			_hide()
		if _cool_t <= 0.0 and d < bdef.strike_m:
			_strike()
	job.goal_point = last_seen
	run.objective = "Cace o %s" % bdef.name if _flee_to == "" else "Não deixa o %s fugir!" % bdef.name
	var where := ("%d m" % int(d)) if visible else "sumiu: último sinal a %d m" % int(pp.distance_to(last_seen))
	run.objective_sub = "%s  ·  %d%%  ·  %s" % [where, int(health() * 100.0), job._clock_text()]


## Lights off, wander the blocks away from you.
func _hide() -> void:
	_strike_t = 0.0
	_cool_t = _rng.randf_range(3.0, 6.0)
	_hide_t = _rng.randf_range(8.0, 12.0)
	boss.set_lights(false)
	ai.mode = "cruise"
	ai.cruise_kmh = 70.0
	ai.nav_dest = Vector3.INF            # wander the zone
	run.radio("boss_hidden")


## Lights on full, straight at you.
func _strike() -> void:
	_strike_t = bdef.strike_s
	boss.set_lights(true)
	ai.mode = "pursue"
	ai.target = run.player
	Sfx.at("tyre_squeal", boss.global_position, -2.0, 0.1)
	run.radio("boss_strike")


func _phases() -> void:
	var h := health()
	while phase + 1 < bdef.phases.size() and h <= float(bdef.phases[phase + 1].get("at", 0.0)):
		phase += 1
		var p: Dictionary = bdef.phases[phase]
		run.radio("boss_phase%d" % (phase + 1))
		for k in int(p.get("crew", 0)):
			_crew(String(p.get("crew_kind", "sedan")), k)
		if p.get("flee", false):
			var exits: Array = zone.zdef.markers_with("x")
			var bp := boss.global_position
			exits.sort_custom(func(a, b): return bp.distance_to(zone.zdef.marker(a)) < bp.distance_to(zone.zdef.marker(b)))
			_flee_to = String(exits[0]) if not exits.is_empty() else ""
			if _flee_to != "":
				boss.set_lights(true)
				ai.mode = "cruise"
				ai.cruise_kmh = 95.0
				ai.nav_dest = zone.zdef.marker(_flee_to)
				job._beacon(_flee_to, Color(0.95, 0.2, 0.15))


func _tick_flee() -> void:
	var e := zone.zdef.marker(_flee_to)
	if Vector2(boss.global_position.x - e.x, boss.global_position.z - e.z).length() < 14.0:
		run.radio("boss_escape")
		run._end(false, "O %s escapou pela barreira." % bdef.name)


## His crew: dark cars out of the side streets, away from you.
func _crew(kind: String, k: int) -> void:
	var spots: Array = zone.zdef.markers_with("m")
	if spots.is_empty():
		spots = zone.zdef.markers_with("h")
	if spots.is_empty():
		return
	var pp: Vector3 = run.player.global_position
	spots.sort_custom(func(a, b): return pp.distance_to(zone.zdef.marker(a)) > pp.distance_to(zone.zdef.marker(b)))
	var xf := zone.marker_frame(String(spots[k % spots.size()]))
	var e: BBVehicle = run._spawn_enemy(kind, 0.0, 1.75, "brawler", "", bdef.crew_colour, xf)
	run.ai[e].can_shoot = true
	e.set_lights(true)


## The weak point takes extra chassis damage.
func _on_hit(amount: float, facing: String, _attacker: Node) -> void:
	if facing != bdef.weak_facing or boss.is_wrecked or not Feel.is_player(_attacker):
		return
	var extra := amount * (bdef.weak_mult - 1.0)
	boss.condition["chassis"] = maxf(0.0, boss.condition["chassis"] - extra / boss.chassis_hp * 100.0)
	if not _weak_said:
		_weak_said = true
		run.radio("boss_weak")
	if boss.condition["chassis"] <= 0.0:
		boss.wreck()


## Called once the boss is down: the signature salvage.
func reward() -> void:
	if not bdef.reward.is_empty():
		run.salvage.append(bdef.reward.duplicate())
