class_name FeelLog
extends Node
## Phase 0 of the feel roadmap: measures how a run actually played, so tuning answers numbers
## instead of "too many / too few". One row per finished run is appended to
## user://telemetry/feel_runs.csv (Windows: %APPDATA%\Godot\app_userdata\Brasil Blast\telemetry\).
## Measures only; it changes nothing in the run.
##
## Columns (seconds are real seconds unless noted):
##   first_contact   game time until the fight starts: a hostile within CONTACT_M, or a hit either way
##   kills / kills_gun / takedowns     wrecks the player caused (gun = not a takedown)
##   wreck_gap       mean game seconds between the player's wrecks (0 with fewer than two)
##   ttk_mean        mean game seconds from the player's first hit on an enemy to its wreck
##   trigger_per_kill  seconds the primary trigger was held per gun kill
##   accuracy        primary hits / shots
##   dmg_taken       damage points landed on the player's car
##   cinema_s / cuts / cuts_hot   seconds on a crash or event cam, cuts, and cuts made while a
##                   hostile was within CONTACT_M of the player
##   slowmo_s        real seconds with the game slowed below 95%
##   slide_s / slide_max   seconds held in a slide over SLIDE_DEG above SLIDE_KMH; widest slip (deg)
##   hot_s           seconds with a hostile within CONTACT_M
##   callouts        big centre-screen callouts shown
##   beat_gap        mean game seconds between fights: wrecks within BEAT_S of each other count once
##   cover_s         seconds a callout or flair line had no free slot and covered the aim or the lane
##   run_id          the AITrace file for this run (user://telemetry/ai_runs/), AI plan phase 0
##   ai_decisions    NPC behaviour changes; turns_mean = hostiles within 40 m at once while a fight is on
##   tactic_mix      hostile seconds per mode/tactic, top 5; ai_ms_max = worst AIDriver frame (ms)

const PATH := "user://telemetry/feel_runs.csv"
const CONTACT_M := 60.0
const SLIDE_DEG := 10.0
const SLIDE_KMH := 80.0
const COLS := ["date", "job", "type", "tier", "car", "camera", "input", "assists", "difficulty", "success", "time",
	"first_contact", "kills", "kills_gun", "takedowns", "wreck_gap", "ttk_mean", "trigger_per_kill", "accuracy",
	"dmg_taken", "cinema_s", "cuts", "cuts_hot", "slowmo_s", "slide_s", "slide_max", "hot_s", "callouts", "crits",
	"nitro_uses", "near_misses", "cover_s", "trigger_s", "beat_gap", "reason", "civ_hits", "peds_dived",
	"fps_avg", "fps_low", "frame_max_ms", "draws_avg", "prims_avg_k", "load_s", "res",
	"run_id", "ai_decisions", "turns_mean", "tactic_mix", "ai_ms_max", "rogue_n"]
const BEAT_S := 8.0           ## wrecks this close together are one fight (a chain), not two

var run: RunController
var first_contact := -1.0
var dmg_taken := 0.0
var cinema_s := 0.0
var cuts := 0
var cuts_hot := 0
var slowmo_s := 0.0
var slide_s := 0.0
var slide_max := 0.0
var hot_s := 0.0
var trigger_s := 0.0
var callouts := 0
var nitro_uses := 0
var used_pad := false
var _first_hit := {}          ## enemy -> game time of the player's first hit on it
var _ttk: Array[float] = []
var _wreck_t: Array[float] = []
var _hooked := {}
var _was_cine := false
var _was_boost := false
var _hot := false
var _done := false
var _last_in_beat := -100.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if run and run.player:
		run.player.hit_taken.connect(func(amount: float, _f: String, attacker: Node):
			if attacker != null and attacker != run.player:
				dmg_taken += amount
				_contact())
	Feel.combat_event.connect(_on_combat)


func _exit_tree() -> void:
	if Feel.combat_event.is_connected(_on_combat):
		Feel.combat_event.disconnect(_on_combat)


func _on_combat(kind: String, _victim: Node, attacker: Node) -> void:
	if Feel.is_player(attacker) or kind.begins_with("takedown"):
		callouts += 1


func _hook(e: BBVehicle) -> void:
	_hooked[e] = true
	e.hit_taken.connect(func(_a: float, _f: String, attacker: Node):
		if Feel.is_player(attacker) and not _first_hit.has(e):
			_first_hit[e] = run.t
			_contact())
	e.destroyed.connect(func(by: Node):
		if Feel.is_player(by) or Feel.is_player(e.last_attacker):
			_wreck_t.append(run.t)
			if _first_hit.has(e):
				_ttk.append(run.t - float(_first_hit[e])))


## The fight has started: a hostile close, or either side landing a hit (a long-range gunfight counts).
func _contact() -> void:
	if first_contact < 0.0:
		first_contact = run.t


func _physics_process(delta: float) -> void:
	if run == null or run.player == null or not is_instance_valid(run.player) or _done:
		return
	if run.state != "live" and run.state != "countdown":
		return
	var p := run.player
	for e in run.enemies:
		if is_instance_valid(e) and not _hooked.has(e):
			_hook(e)
	# Hostile nearby?
	_hot = false
	for e in run.enemies:
		if is_instance_valid(e) and not e.is_wrecked and e.team != p.team and e.team != 4:
			if e.global_position.distance_to(p.global_position) < CONTACT_M:
				_hot = true
				break
	if _hot:
		hot_s += delta
		_contact()
	var kmh := absf(p.speed) * 3.6
	var slip := absf(p.body_slip_deg)
	if kmh > SLIDE_KMH and slip > SLIDE_DEG and p.grounded_count >= 2:
		slide_s += delta
		slide_max = maxf(slide_max, slip)
	if run.gunner and run.gunner.weapons and run.gunner.weapons.fire_primary:
		trigger_s += delta
	if run.driver is PlayerDriver and (run.driver as PlayerDriver).using_pad:
		used_pad = true
	if p.boosting and not _was_boost:
		nitro_uses += 1
	_was_boost = p.boosting


## Performance on the player's own machine (Ch1 polish phase 4): frame times and draw load over
## the live run, and how long the run took to build. Cloud numbers are software GL, so these
## rows are the only real ones.
var _frames := 0
var _frame_sum := 0.0
var _frame_max := 0.0
var _slow := PackedFloat32Array()          ## frame times, for the 1% low
var _draws := 0.0
var _prims := 0.0
var _load_s := -1.0


func _perf(delta: float) -> void:
	if get_tree().paused:
		return
	delta = delta / maxf(Engine.time_scale, 0.01)     # wall-clock frame time through slow-mo
	if _load_s < 0.0:
		_load_s = (Time.get_ticks_msec() - run.born_ms) / 1000.0
		return                              # the first frame carries the build hitch
	_frames += 1
	_frame_sum += delta
	_frame_max = maxf(_frame_max, delta)
	if _frames % 4 == 0 and _slow.size() < 20000:
		_slow.append(delta)
	_draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	_prims += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)


func _perf_row() -> Dictionary:
	var n := maxi(_frames, 1)
	var low := 0.0
	if _slow.size() > 10:
		var s := _slow.duplicate()
		s.sort()
		low = 1.0 / maxf(s[int(s.size() * 0.99)], 0.0001)
	var ws := DisplayServer.window_get_size()
	return {"fps_avg": snappedf(n / maxf(_frame_sum, 0.001), 0.1), "fps_low": snappedf(low, 0.1),
		"frame_max_ms": snappedf(_frame_max * 1000.0, 0.1), "draws_avg": int(_draws / n),
		"prims_avg_k": int(_prims / n / 1000.0), "load_s": snappedf(_load_s, 0.1),
		"res": "%dx%d@%.2f" % [ws.x, ws.y, float(Game.settings.get("render_scale", 1.0))]}


func _process(delta: float) -> void:
	if run == null or _done or not (run.state == "live" or run.state == "countdown"):
		return
	_perf(delta)
	var real := delta / maxf(Engine.time_scale, 0.01)
	if Engine.time_scale < 0.95:
		slowmo_s += real
	var cine: bool = run.cams != null and run.cams.in_cinematic()
	if cine:
		cinema_s += real
		if not _was_cine:
			cuts += 1
			# A hostile other than the car the camera cut to (the victim itself doesn't count).
			var focus: Node = run.cams._cine_focus
			if run.hostile_near(CONTACT_M, focus):
				cuts_hot += 1
	_was_cine = cine


## Called by the run when the job ends: returns the row (also added to the result) and appends it.
func finish(result: Dictionary) -> Dictionary:
	_done = true
	var d := run.director
	var td: int = d.takedowns if d else 0
	var kills := _wreck_t.size()
	var gap := 0.0
	if kills >= 2:
		gap = (_wreck_t[kills - 1] - _wreck_t[0]) / float(kills - 1)
	var beats: Array[float] = []
	for w in _wreck_t:
		if beats.is_empty() or w - _last_in_beat > BEAT_S:
			beats.append(w)
		_last_in_beat = w
	var beat_gap := 0.0
	if beats.size() >= 2:
		beat_gap = (beats[beats.size() - 1] - beats[0]) / float(beats.size() - 1)
	var ttk := 0.0
	for x in _ttk:
		ttk += x
	ttk = ttk / _ttk.size() if _ttk.size() > 0 else 0.0
	var gun_kills := maxi(0, kills - td)
	var row := {
		"date": Time.get_datetime_string_from_system(), "job": run.def.id, "type": run.def.type, "tier": run.def.tier,
		"car": Game.current_car, "camera": "cockpit" if run.cams and run.cams.mode == CarCameras.Mode.COCKPIT else "chase",
		"input": "pad" if used_pad else "kbm", "assists": Game.settings.get("assists", "standard"),
		"difficulty": Game.settings.get("difficulty", "normal"), "success": result.get("success", false),
		"time": snappedf(run.t, 0.1), "first_contact": snappedf(first_contact, 0.1), "kills": kills,
		"kills_gun": gun_kills, "takedowns": td, "wreck_gap": snappedf(gap, 0.1), "ttk_mean": snappedf(ttk, 0.1),
		"trigger_per_kill": snappedf(trigger_s / gun_kills, 0.1) if gun_kills > 0 else 0.0,
		"accuracy": snappedf(float(result.get("accuracy", 0.0)), 0.01), "dmg_taken": snappedf(dmg_taken, 1.0),
		"cinema_s": snappedf(cinema_s, 0.1), "cuts": cuts, "cuts_hot": cuts_hot, "slowmo_s": snappedf(slowmo_s, 0.1),
		"slide_s": snappedf(slide_s, 0.1), "slide_max": snappedf(slide_max, 0.1), "hot_s": snappedf(hot_s, 0.1),
		"callouts": callouts, "crits": d.crits if d else 0, "nitro_uses": nitro_uses,
		"near_misses": d.near_misses if d else 0,
		"cover_s": snappedf(run.hud.cover_s if run.hud else 0.0, 0.01), "trigger_s": snappedf(trigger_s, 0.1),
		"beat_gap": snappedf(beat_gap, 0.1), "reason": str(result.get("reason", "")),   # why it ended (abandon, timeout, wreck...)
		"wrecks": _wreck_t.map(func(x): return snappedf(x, 0.1)),
	}
	var cv: Node = run.get("civilians")
	row["civ_hits"] = cv.incidents() if cv else 0           # civilian cars rammed/shot + people run down
	row["peds_dived"] = cv.dived if cv else 0
	row.merge(_perf_row())
	var tr: Node = run.get("ai_trace")
	if tr:
		row.merge(tr.finish(result))
	_append(row)
	return row


func _append(row: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://telemetry"))
	var fresh := not FileAccess.file_exists(PATH)
	if not fresh:
		# Columns changed since this file was started: keep the old rows aside, start a new file.
		var r := FileAccess.open(PATH, FileAccess.READ)
		if r and r.get_line() != ",".join(COLS):
			r.close()
			DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH),
				ProjectSettings.globalize_path(PATH.replace(".csv", "_%d.csv" % Time.get_unix_time_from_system())))
			fresh = true
		elif r:
			r.close()
	var f := FileAccess.open(PATH, FileAccess.READ_WRITE if not fresh else FileAccess.WRITE)
	if f == null:
		return
	if fresh:
		f.store_line(",".join(COLS))
	else:
		f.seek_end()
	var vals := PackedStringArray()
	for c in COLS:
		vals.append(str(row.get(c, "")).replace(",", ";"))
	f.store_line(",".join(vals))
	f.close()
