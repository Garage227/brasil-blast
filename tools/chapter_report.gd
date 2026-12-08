extends SceneTree
## DEV ONLY (Mission Builder Manual, 2026-12-08): totals each chapter from the MissionDef
## "Dev planning" fields and checks it against the chapter recipe (6 story jobs, 3 landmarks,
## 2 bicos, ~60 min). With telemetry it puts the playtest median next to each estimate.
## Nothing here is player-facing.
##
## Run: godot --headless -s res://tools/chapter_report.gd [-- --csv=PATH] [--out=PATH]
##   --csv  FeelLog runs (default user://telemetry/feel_runs.csv, if it exists)
##   --out  also write the report as Markdown (e.g. res://docs/CHAPTER_REPORT.md)

const RECIPE := {"story": 6, "landmark": 3, "bico": 2, "minutes": 60.0}
## Session model from the manual: job time x retries, scenes per story weight, hub/garage per job.
const RETRY := 1.5
const SCENE_MIN := [0.0, 0.2, 1.0, 1.5, 4.0]       ## minutes of scenes by story weight S0-S4
const HUB_MIN := 1.0
const BICO_PLAYS := 1.5

var _lines: PackedStringArray = []


func _init() -> void:
	var csv := "user://telemetry/feel_runs.csv"
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--csv="):
			csv = a.substr(6)
		elif a.begins_with("--out="):
			out = a.substr(6)
	var tele := _telemetry(csv)
	_p("# Chapter report (dev only)")
	_p("")
	_p("Generated %s from MissionDef dev fields. Telemetry: %s." % [Time.get_date_string_from_system(),
		("%d runs from %s" % [tele.get("_rows", 0), csv]) if tele.get("_rows", 0) > 0 else "none yet"])
	var missing: Array[String] = []
	var grand := [0.0, 0.0]
	for tier in range(1, 5):
		var story: Array[MissionDef] = []
		var marks: Array[MissionDef] = []
		var bicos: Array[MissionDef] = []
		for d in MissionDef.all():
			if d.tier == tier:
				story.append(d)
		for d in MissionDef.landmarks():
			if d.tier == tier:
				marks.append(d)
		for d in MissionDef.sides():
			if d.tier == tier:
				bicos.append(d)
		_p("")
		_p("## Chapter %d" % tier)
		_p("")
		_p("| Job | Group | Archetype | Map | Size | Est. job min | Playtest median min (wins/tries) | Diff. | S | Session min |")
		_p("| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |")
		var tot := [0.0, 0.0]
		for group in [["story", story], ["landmark", marks], ["bico", bicos]]:
			for d: MissionDef in group[1]:
				if d.dev_minutes_max <= 0.0:
					missing.append(d.id)
				var s := _session(d, group[0])
				tot[0] += s[0]
				tot[1] += s[1]
				var size := ("%.1f km" % d.dev_route_km) if d.dev_route_km > 0.0 else ("%.2f km²" % d.dev_area_km2 if d.dev_area_km2 > 0.0 else "?")
				var t: Dictionary = tele.get(d.id, {})
				var med := "%.1f (%d/%d)" % [t.median / 60.0, t.wins, t.tries] if t.has("median") else "-"
				_p("| %s | %s | %s | %s | %s | %.1f-%.1f | %s | %d | S%d | %.0f-%.0f |" % [d.id, group[0], d.dev_archetype, d.dev_map_type, size,
					d.dev_minutes_min, d.dev_minutes_max, med, d.dev_difficulty, d.dev_story_weight, s[0], s[1]])
		grand[0] += tot[0]
		grand[1] += tot[1]
		var ok := story.size() >= RECIPE.story and marks.size() >= RECIPE.landmark and bicos.size() >= RECIPE.bico
		_p("")
		_p("Recipe: story %d/%d, landmarks %d/%d, bicos %d/%d (%s). Estimated session %.0f-%.0f min against %.0f." % [
			story.size(), RECIPE.story, marks.size(), RECIPE.landmark, bicos.size(), RECIPE.bico,
			"meets the recipe" if ok else "short of the recipe", tot[0], tot[1], RECIPE.minutes])
	_p("")
	_p("## Whole game")
	_p("")
	_p("Estimated %.1f-%.1f h against the 4 h base game." % [grand[0] / 60.0, grand[1] / 60.0])
	if not missing.is_empty():
		_p("")
		_p("Jobs with no dev estimate: %s" % ", ".join(missing))
	var text := "\n".join(_lines)
	print(text)
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f:
			f.store_string(text + "\n")
	quit()


func _p(s: String) -> void:
	_lines.append(s)


## [low, high] session minutes for one job, from the manual's model.
func _session(d: MissionDef, group: String) -> Array:
	var plays := BICO_PLAYS if group == "bico" else 1.0
	var scene: float = SCENE_MIN[clampi(d.dev_story_weight, 0, 4)]
	var lo := (d.dev_minutes_min * RETRY + scene + HUB_MIN) * plays
	var hi := (d.dev_minutes_max * RETRY + scene + HUB_MIN) * plays
	return [lo, hi]


## job -> {median (s, wins only), wins, tries}; "_rows" = rows read.
func _telemetry(path: String) -> Dictionary:
	var out := {"_rows": 0}
	if not FileAccess.file_exists(path):
		return out
	var f := FileAccess.open(path, FileAccess.READ)
	var head := f.get_csv_line()
	var ji := head.find("job")
	var si := head.find("success")
	var ti := head.find("time")
	if ji < 0 or si < 0 or ti < 0:
		return out
	var times := {}
	var tries := {}
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() <= maxi(ji, maxi(si, ti)):
			continue
		out._rows += 1
		var job := row[ji]
		tries[job] = int(tries.get(job, 0)) + 1
		if row[si].to_lower() == "true":
			if not times.has(job):
				times[job] = []
			times[job].append(float(row[ti]))
	for job in tries:
		var ts: Array = times.get(job, [])
		var e := {"wins": ts.size(), "tries": tries[job]}
		if not ts.is_empty():
			ts.sort()
			e.median = ts[ts.size() / 2]
		out[job] = e
	return out
