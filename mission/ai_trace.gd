extends Node
## AI plan phase 0 (2026-12-10): AITrace records how a run played, the player and every NPC, so AI
## tuning rests on data from Daniel's own play. One gzip'd JSON-lines file per run:
##   user://telemetry/ai_runs/<yyyymmdd_hhmmss>_<job>.jsonl.gz
## (Windows: %APPDATA%\Godot\app_userdata\Brasil Blast\telemetry\ai_runs\). FeelLog's row names it
## in run_id, so a feel_runs.csv line and its trace always match. Nothing leaves the PC.
##
## Lines (all carry "t" = run seconds, game clock; "k" = kind):
##   meta      job, type, tier, car, district/zone, difficulty, camera, time of day, version
##   p         the player at SAMPLE_HZ: pos, yaw, kmh, inputs (thr brk str hb fire), camera, nitro,
##             condition (chassis, engine, armour by facing), slip angle
##   n         every NPC car within NPC_RANGE at SAMPLE_HZ: id, role, team, kind, mode, tactic, phase,
##             target id, pos, yaw, kmh, chassis %, distance and bearing to the player, in the
##             player's gun cone, AI flags (spooked, hold, squeeze, reverse)
##   tr        civilian traffic within TRAFFIC_RANGE at 1 Hz: id, pos, kmh, wrecked, mood
##   rogue     O Imprevisto: phase telegraph/go, kind, id
##   cmood     a traffic car's mood changed (alert, panic, abandon, furious, "" = calm)
##   dec       an NPC's behaviour changed (mode, tactic or tactic phase): from -> to
##   hit       damage landed: by, on, amount, facing (player and NPCs, civilians included)
##   wreck     a car wrecked: id, by
##   cev       Feel.combat_event (takedowns, crits, tyres, explosions...): kind, victim, attacker
##   wave      the pacing director sent a wave (count so far)
##   spawn     an NPC joined the run: id, role, kind, team
##   stim      stimulus bus post: kind, at, r, by (gun posts are throttled per shooter)
##   civ       pedestrians and traffic at 1 Hz: counts by ped state, dives, knocks, civ incidents
##   perf      1 Hz: fps, frame ms (max over the second), AI ms (AIDriver total, max per frame), draws
##   end       result: success, reason, time
## AI ms counts every AIDriver, traffic included. Ids are short per-run numbers (the player is 0), so files stay small and readable.
## Added by RunController through a preload (no class_name: the .bat launch has no class scan).

const DIR := "user://telemetry/ai_runs"
const SAMPLE_HZ := 5.0
const NPC_RANGE := 250.0
const TRAFFIC_RANGE := 160.0
const GUN_CONE_DEG := 12.0           ## half-angle of the player's guns, for "in the cone"
const KEEP_FILES := 200              ## oldest traces beyond this are deleted (disk rule)
const VERSION := 3                  ## 2: civ peds as {state: n}, stim lines; 3: traffic moods
const _STIM := preload("res://mission/stimuli.gd")

var run: Node                        ## RunController
var file_name := ""                  ## run_id for FeelLog
var _f: FileAccess = null
var _buf := PackedStringArray()
var _buf_len := 0
var _flush_t := 0.0
const FLUSH_LINES := 2000
const FLUSH_S := 5.0
var _ids := {}                       ## Node -> short id
var _next_id := 1
var _last := {}                      ## NPC id -> "mode|tactic|phase" (decision diffs)
var _acc := 0.0
var _acc1 := 0.0
var _waves := -1
var _done := false
var _frame_max := 0.0
var _frames := 0
var _frame_sum := 0.0
var _ai_ms_max := 0.0
var _ai_ms_run := 0.0              ## worst AI frame of the whole run
var _hooked := {}
var _civ_hooked := false
var _moods_seen := {}                  ## traffic car -> last mood written (cmood lines on change)

## Summary for FeelLog (filled as the run goes).
var decisions := 0
var rogues := 0                       ## O Imprevisto moments fired
var tactic_time := {}                ## "mode/tactic" -> seconds summed over hostiles
var attackers_sum := 0.0             ## hostiles within ATTACK_M of the player, summed per sample while hot
var attackers_n := 0
const ATTACK_M := 40.0


func _ready() -> void:
	name = "AITrace"
	_STIM.listen(_on_stim)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_open()
	Feel.combat_event.connect(_on_cev)
	AIDriver.take_frame_us()             # the counter is static: drop what earlier runs and the build left


## A line from another system (O Imprevisto's rogue moments), stamped with the run time.
func note(line: Dictionary) -> void:
	if _done:
		return
	line["t"] = _t()
	_w(line)
	if str(line.get("k", "")) == "rogue" and str(line.get("phase", "")) == "go":
		rogues += 1


func _exit_tree() -> void:
	_STIM.unlisten(_on_stim)
	if Feel.combat_event.is_connected(_on_cev):
		Feel.combat_event.disconnect(_on_cev)
	if _f:
		_w({"k": "end", "t": _t(), "success": false, "reason": "left"})
		_close()


func _t() -> float:
	return snappedf(float(run.get("t")) if run else 0.0, 0.01)


func _open() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	_prune()
	var def = run.get("def") if run else null
	var job: String = def.id if def else "test"
	var dt := Time.get_datetime_dict_from_system()
	file_name = "%04d%02d%02d_%02d%02d%02d_%s.jsonl.gz" % [dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second, job]
	# Plain file of concatenated gzip members (one per flush): any gzip tool reads it, unlike
	# FileAccess.open_compressed's own block format, and a crash loses at most FLUSH_S seconds.
	_f = FileAccess.open(DIR + "/" + file_name, FileAccess.WRITE)
	if _f == null:
		file_name = ""
		return
	var cams = run.get("cams")
	var zone = run.get("zone")
	var district = run.get("district")
	_w({"k": "meta", "t": 0.0, "v": VERSION, "job": job, "type": def.type if def else "",
		"tier": def.tier if def else 0, "car": Game.current_car,
		"place": str(zone.zone_id) if zone else (str(district.district_id) if district else ""),
		"difficulty": Game.settings.get("difficulty", "normal"), "assists": Game.settings.get("assists", "standard"),
		"camera": "cockpit" if cams and cams.mode == CarCameras.Mode.COCKPIT else "chase",
		"tod": run.call("_tod") if run.has_method("_tod") else "", "date": Time.get_datetime_string_from_system(),
		"playtest": Game.playtest, "build": "debug" if OS.is_debug_build() else "release"})
	_ids[run.get("player")] = 0


## Keep the folder from growing for ever: drop the oldest traces past KEEP_FILES.
func _prune() -> void:
	var d := DirAccess.open(DIR)
	if d == null:
		return
	var names: Array = []
	for n in d.get_files():
		if n.ends_with(".jsonl.gz"):
			names.append(n)
	if names.size() < KEEP_FILES:
		return
	names.sort()                       # names start with the date, so this is oldest first
	for i in names.size() - KEEP_FILES + 1:
		d.remove(names[i])


func _w(d: Dictionary) -> void:
	if _f:
		_buf.append(JSON.stringify(d, "", false))
		_buf_len += 1
		if _buf_len >= FLUSH_LINES:
			_flush()


func _flush() -> void:
	if _f == null or _buf.is_empty():
		return
	var raw := ("\n".join(_buf) + "\n").to_utf8_buffer()
	_f.store_buffer(raw.compress(FileAccess.COMPRESSION_GZIP))
	_f.flush()
	_buf.clear()
	_buf_len = 0
	_flush_t = 0.0


func _close() -> void:
	if _f:
		_flush()
		_f.close()
		_f = null


func _id(n: Node) -> int:
	if n == null or not is_instance_valid(n):
		return -1
	if not _ids.has(n):
		_ids[n] = _next_id
		_next_id += 1
	return _ids[n]


func _v3(p: Vector3) -> Array:
	return [snappedf(p.x, 0.1), snappedf(p.y, 0.1), snappedf(p.z, 0.1)]


func _yaw(n: Node3D) -> float:
	var f := -n.global_transform.basis.z
	return snappedf(rad_to_deg(atan2(f.x, -f.z)), 1.0)


func _on_cev(kind: String, victim: Node, attacker: Node) -> void:
	if _done:
		return
	var e := {"k": "cev", "t": _t(), "kind": kind, "on": _id(victim), "by": _id(attacker)}
	if victim is Node3D and is_instance_valid(victim):
		e["at"] = _v3((victim as Node3D).global_position)
	_w(e)


func _hook(v: BBVehicle, role: String) -> void:
	_hooked[v] = true
	var id := _id(v)
	if v != run.get("player"):
		var spawn := {"k": "spawn", "t": _t(), "id": id, "role": role, "kind": v.model_kind, "team": v.team}
		if v.has_meta("boss"):
			spawn["boss"] = str(v.get_meta("boss"))
		if v.has_meta("traffic_kind"):
			spawn["civ"] = str(v.get_meta("traffic_kind"))
		_w(spawn)
	v.hit_taken.connect(func(amount: float, facing: String, attacker: Node):
		if not _done:
			_w({"k": "hit", "t": _t(), "on": id, "by": _id(attacker), "dmg": snappedf(amount, 0.1), "f": facing}))
	v.destroyed.connect(func(by: Node):
		if not _done:
			_w({"k": "wreck", "t": _t(), "id": id, "by": _id(by), "at": _v3(v.global_position)}))


func _physics_process(delta: float) -> void:
	if _done or run == null or _f == null:
		return
	var st: String = run.get("state")
	if st != "live" and st != "countdown":
		return
	var p: BBVehicle = run.get("player")
	if p == null or not is_instance_valid(p):
		return
	if not _hooked.has(p):
		_hook(p, "player")
	var roles: Dictionary = run.get("roles")
	for e in run.get("enemies"):
		if is_instance_valid(e) and not _hooked.has(e):
			_hook(e, str(roles.get(e, "")))
	var crew = run.get("crew")
	if crew:
		for m in crew.members:
			var cv: BBVehicle = m.get("car")
			if cv and is_instance_valid(cv) and not _hooked.has(cv):
				_hook(cv, "crew_" + str(m.get("id", "")))
	var tr = run.get("traffic")
	if tr:
		for c in tr.cars:
			if is_instance_valid(c) and not _hooked.has(c):
				_hook(c, "traffic")
	if not _civ_hooked and run.get("civilians"):
		_civ_hooked = true
		var cv2: Node = run.get("civilians")
		if cv2.has_signal("dive_started"):
			cv2.dive_started.connect(func(_id2: int, at: Vector3, _dir: Vector3):
				if not _done:
					_w({"k": "dive", "t": _t(), "at": _v3(at)}))
	var waves: int = int(run.get("_pace_waves"))
	if waves != _waves:
		if _waves >= 0:
			_w({"k": "wave", "t": _t(), "n": waves})
		_waves = waves
	_decisions(delta)
	_flush_t += delta
	if _flush_t >= FLUSH_S:
		_flush()
	_acc += delta
	if _acc >= 1.0 / SAMPLE_HZ:
		_acc = 0.0
		_sample(p)
	_acc1 += delta
	if _acc1 >= 1.0:
		_acc1 = 0.0
		_slow_sample(p)


## Every physics frame (cheap): behaviour changes as they happen, and time spent in each.
func _decisions(delta: float) -> void:
	var ai: Dictionary = run.get("ai")
	for v in ai:
		if not is_instance_valid(v) or v.is_wrecked:
			continue
		var a: AIDriver = ai[v]
		if not is_instance_valid(a):
			continue
		var key := "%s|%s|%s" % [a.mode, a.tactic, a._tac_phase]
		var id := _id(v)
		var old: String = _last.get(id, "")
		if old != key:
			_last[id] = key
			if old != "":
				decisions += 1
				_w({"k": "dec", "t": _t(), "id": id, "from": old, "to": key})
		if v.team != 4:
			var tk := "%s/%s" % [a.mode, a.tactic]
			tactic_time[tk] = float(tactic_time.get(tk, 0.0)) + delta


func _sample(p: BBVehicle) -> void:
	var pp := p.global_position
	var pf := -p.global_transform.basis.z
	var cams = run.get("cams")
	var gunner = run.get("gunner")
	var ws = gunner.weapons if gunner else null
	var c := p.condition
	var dir = run.get("director")
	_w({"k": "p", "t": _t(), "pos": _v3(pp), "yaw": _yaw(p), "kmh": snappedf(p.speed * 3.6, 0.1),
		"in": [snappedf(p.throttle_input, 0.01), snappedf(p.brake_input, 0.01), snappedf(p.steer_input, 0.01),
			1 if p.handbrake_input else 0, 1 if ws and ws.fire_primary else 0,
			1 if ws and ws.fire_secondary else 0, 1 if ws and ws.fire_heavy else 0],
		"cam": "c" if cams and cams.mode == CarCameras.Mode.COCKPIT else "x",
		"nitro": snappedf(float(dir.get("nitro")) if dir and dir.get("nitro") != null else 0.0, 0.01),
		"boost": 1 if p.boosting else 0, "slip": snappedf(p.body_slip_deg, 0.1),
		"hp": [int(c.get("chassis", 0)), int(c.get("engine", 0)), int(c.get("armour_front", 0)), int(c.get("armour_rear", 0)),
			int(c.get("armour_left", 0)), int(c.get("armour_right", 0))]})
	var ai: Dictionary = run.get("ai")
	var roles: Dictionary = run.get("roles")
	var near := 0
	var hot := false
	for v in run.get("enemies"):
		if not is_instance_valid(v):
			continue
		var d: float = v.global_position.distance_to(pp)
		if d > NPC_RANGE:
			continue
		if not v.is_wrecked and v.team != p.team and v.team != 4 and d < ATTACK_M:
			near += 1
		if not v.is_wrecked and v.team != p.team and v.team != 4 and d < 60.0:
			hot = true
		_w(_npc(v, ai.get(v), str(roles.get(v, "")), pp, pf, d))
	var crew = run.get("crew")
	if crew:
		for m in crew.members:
			var cv: BBVehicle = m.get("car")
			if cv and is_instance_valid(cv):
				var row := _npc(cv, m.get("ai"), "crew_" + str(m.get("id", "")), pp, pf, cv.global_position.distance_to(pp))
				row["cs"] = str(m.get("state", ""))
				_w(row)
	if hot:
		attackers_sum += near
		attackers_n += 1


func _npc(v: BBVehicle, a, role: String, pp: Vector3, pf: Vector3, d: float) -> Dictionary:
	var rel := v.global_position - pp
	rel.y = 0.0
	var bearing := snappedf(rad_to_deg(Vector2(pf.x, pf.z).angle_to(Vector2(rel.x, rel.z))), 1.0) if rel.length() > 0.5 else 0.0
	var row := {"k": "n", "t": _t(), "id": _id(v), "r": role, "tm": v.team, "pos": _v3(v.global_position),
		"yaw": _yaw(v), "kmh": snappedf(v.speed * 3.6, 0.1), "hp": int(v.condition.get("chassis", 0)),
		"d": snappedf(d, 0.1), "brg": bearing, "cone": 1 if absf(bearing) < GUN_CONE_DEG and d < 120.0 else 0,
		"wr": 1 if v.is_wrecked else 0}
	if a is AIDriver and is_instance_valid(a):
		var ad: AIDriver = a
		row["m"] = ad.mode
		row["tac"] = ad.tactic
		if ad._tac_phase != "":
			row["ph"] = ad._tac_phase
		row["tgt"] = _id(ad.target) if ad.target and is_instance_valid(ad.target) else -1
		var fl := ""
		if ad.spooked: fl += "s"
		if ad.hold: fl += "h"
		if ad._squeeze_t > 0.0: fl += "q"
		if ad._reverse > 0.0: fl += "r"
		if ad.weapons and ad.weapons.fire_primary: fl += "f"
		if fl != "":
			row["fl"] = fl
	return row


func _slow_sample(p: BBVehicle) -> void:
	var pp := p.global_position
	var tr = run.get("traffic")
	if tr:
		var cars := []
		for c in tr.cars:
			if is_instance_valid(c) and c.global_position.distance_to(pp) < TRAFFIC_RANGE:
				var mood: String = tr.moods.mood_of(c) if tr.get("moods") else ""
				cars.append([_id(c), _v3(c.global_position), snappedf(c.speed * 3.6, 1.0), 1 if c.is_wrecked else 0, mood])
				if mood != str(_moods_seen.get(c, "")):
					_w({"k": "cmood", "t": _t(), "id": _id(c), "m": mood})
					_moods_seen[c] = mood
		if not cars.is_empty():
			_w({"k": "tr", "t": _t(), "cars": cars})
	var cv: Node = run.get("civilians")
	if cv:
		_w({"k": "civ", "t": _t(), "peds": cv.state_counts(), "dived": cv.get("dived"), "ped_hits": cv.get("ped_n"),
			"fled": cv.get("fled"), "cowered": cv.get("cowered"), "gawked": cv.get("gawked"), "heard": cv.get("heard"),
			"crash": cv.get("crash_n"), "shot": cv.get("shot_n"),
			"traffic": tr.moods.counts() if tr and tr.get("moods") else {}})
	var n := maxi(_frames, 1)
	_w({"k": "perf", "t": _t(), "fps": snappedf(n / maxf(_frame_sum, 0.001), 0.1), "ms_max": snappedf(_frame_max * 1000.0, 0.1),
		"ai_ms_max": snappedf(_ai_ms_max, 0.01), "ai_n": (run.get("ai") as Dictionary).size(),
		"draws": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)})
	_frames = 0
	_frame_sum = 0.0
	_frame_max = 0.0
	_ai_ms_max = 0.0


func _process(delta: float) -> void:
	if _done:
		return
	var real := delta / maxf(Engine.time_scale, 0.01)
	_frames += 1
	_frame_sum += real
	_frame_max = maxf(_frame_max, real)
	# AIDriver adds its own physics time into a static counter; take this frame's share.
	_ai_ms_max = maxf(_ai_ms_max, AIDriver.take_frame_us() / 1000.0)
	_ai_ms_run = maxf(_ai_ms_run, _ai_ms_max)


## The run ended: write the result and close. Returns the summary FeelLog adds to its row.
func finish(result: Dictionary) -> Dictionary:
	if _done:
		return summary()
	_w({"k": "end", "t": _t(), "success": result.get("success", false), "reason": str(result.get("reason", ""))})
	_done = true
	_close()
	return summary()


func summary() -> Dictionary:
	var mix := []
	var keys := tactic_time.keys()
	keys.sort_custom(func(a, b): return tactic_time[a] > tactic_time[b])
	for k in keys.slice(0, 5):
		mix.append("%s:%d" % [k, int(tactic_time[k])])
	return {"run_id": file_name, "ai_decisions": decisions,
		"turns_mean": snappedf(attackers_sum / attackers_n, 0.01) if attackers_n > 0 else 0.0,
		"tactic_mix": " ".join(mix), "ai_ms_max": snappedf(_ai_ms_run, 0.01), "rogue_n": rogues}


func _on_stim(kind: String, pos: Vector3, r: float, source: Node) -> void:
	if _done:
		return
	var line := {"k": "stim", "t": _t(), "kind": kind, "at": _v3(pos), "r": snappedf(r, 1.0)}
	if source != null and is_instance_valid(source):
		line["by"] = _id(source)
	_w(line)
