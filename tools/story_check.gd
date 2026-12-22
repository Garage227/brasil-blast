extends Node
## Validates the roteiro (data/story) and writes the authoring reports.
##   godot --headless res://tools/story_check.tscn
##   godot --headless res://tools/story_check.tscn -- --vo-script=res://docs/VO_SCRIPT.csv --map=res://docs/STORY_MAP.md
## Errors (exit code 1): parse errors, unknown jobs/stations/labels/music cues, bad shots.
## Warnings: unknown speakers, flags read but never set, long subtitles, real-song slots without
## a file. Also prints VO coverage. The preview scene shows the same list (tools/story_preview.tscn).

const EVENTS := ["wait", "wait_half", "alarm_early", "escape", "crew_hit", "stage_2", "stage_3", "stage_4", "stage_5", "cf_stopped", "cf_half", "isca_half", "isca_done", "noticed", "tape_half", "tape_last", "half", "hurry", "win", "lose", "backup", "heat_down", "block", "target_down", "ally_hurt", "ambush",
	"go", "heli_hover", "heli_rockets", "heli_phase2", "heli_phase3", "heli_down",
	"boss_hidden", "boss_strike", "boss_weak", "boss_phase2", "boss_phase3", "boss_escape",
	"wave_2", "wave_3", "boss_drums", "boss_volley", "boss_call", "boss_glare", "boss_harpoon", "boss_free", "boss_slab", "boss_pinch", "boss_twin_down",
	"pickup", "loaded", "alarm", "crane", "reveal", "surprise"]   # zone jobs (mission/zone_job.gd)
const SHOT_KEYS := ["district", "tod", "weather", "at", "cam", "move", "cars", "burn", "people", "landmark", "fov", "time", "img", "left", "right", "wear",
	"chase", "speed", "gap", "on", "driver", "park", "bars", "mus", "shake", "pass", "seat_y", "seat_z",
	"lens", "zoom", "campos", "camlook", "cover", "who", "single", "block", "spot", "hold", "car", "from", "to", "face", "gun_h", "prop", "focus",
	"t", "r", "open", "with", "main", "dist", "deg", "eye", "look", "acts", "poses", "lamps", "tail", "tail_in", "tail_gap", "walk", "lat", "faixa", "muro", "cabin", "weave", "aim", "key", "in"]   # 2026-12-08 coverage/lens kit
const TODS := ["noon", "dusk", "night", "dawn", "sunrise", "day"]
const WEATHERS := ["clear", "overcast", "rain", "storm"]
const CAMS := ["wide", "low", "side", "front", "sky", "skyline", "cockpit", "close",
	"heli", "bumper", "track", "chase", "hood", "passby", "across", "ground",
	"single", "insert", "phone", "behind", "portrait", "walk", "passenger", "orelhao", "orelhao_wide"]   # the last row: chase= rigs (ui/cine_rig.gd)
const MOVES := ["none", "push", "pull", "pan", "orbit", "rise", "zoom", "zoomout"]
const ENEMY_KINDS := ["sedan", "pickup", "van", "blindado", "patrol", "wagon", "rival", "coupe", "besouro", "police", "police_sedan"]
const LINE_MAX := 220

var errors: Array = []
var warnings: Array = []
var info: Array = []


func _ready() -> void:
	if get_parent() != get_tree().root:
		return          # used as a helper by the preview scene
	var r := check()
	for e in r.errors:
		print("ERRO  ", e)
	for w in r.warnings:
		print("aviso ", w)
	for i in r.info:
		print("info  ", i)
	print("STORY CHECK: %d beats em %d arquivos, %d erro(s), %d aviso(s)" % [Story.beats.size(), Story.files.size(), r.errors.size(), r.warnings.size()])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vo-script="):
			write_vo_script(a.substr(12))
		if a.begins_with("--map="):
			write_map(a.substr(6))
	get_tree().quit(1 if not r.errors.is_empty() else 0)


## Run every check. Also used by the preview scene. Returns {errors, warnings, info}.
func check() -> Dictionary:
	Story.reload()
	errors = Story.errors.duplicate()
	warnings = Story.warnings.duplicate()
	info = []
	var jobs := {}
	for id in MissionDef.IDS + MissionDef.LANDMARK_IDS + MissionDef.EXTRA_IDS + [MissionDef.PROLOGUE]:
		jobs[id] = true
	var flags_set := {}
	var flags_read := {}
	var vo_have := 0
	var vo_total := 0
	for id in Story.beats:
		var b: Dictionary = Story.beats[id]
		var at := "%s:%d (%s)" % [b.file, b.line, id]
		var p: PackedStringArray = str(b.on).split(":")
		match p[0]:
			"job_accept", "job_start", "job_won", "job_lost":
				if p.size() < 2 or (p[1] != "*" and not jobs.has(p[1])):
					errors.append("%s: trampo desconhecido em 'on: %s'" % [at, b.on])
			"job_event":
				if p.size() < 3 or (p[1] != "*" and not jobs.has(p[1])):
					errors.append("%s: trampo desconhecido em 'on: %s'" % [at, b.on])
				elif not p[2] in EVENTS and not p[2].begins_with("crew_"):
					warnings.append("%s: evento '%s' não é disparado pelo jogo (eventos: %s)" % [at, p[2], ", ".join(EVENTS)])
			"tier", "chapter":
				if p.size() < 2 or not int(p[1]) in [1, 2, 3, 4]:
					errors.append("%s: '%s' precisa de 1 a 4" % [at, b.on])
			"debt_missed":
				if p.size() < 2 or not int(p[1]) in [1, 2, 3]:
					errors.append("%s: debt_missed precisa de 1 a 3 (3 = da terceira em diante)" % at)
		for t in b["if"]:
			_read_term(str(t), flags_read)
		if b.kind == "dj":
			if b.station != "" and not CarRadio.stations.has(b.station):
				errors.append("%s: estação '%s' não existe (use: %s)" % [at, b.station, ", ".join(CarRadio.stations.keys())])
		var pan_bars := -1.0
		for st in b.steps:
			var sat := "%s:%d (%s)" % [b.file, st.get("line", b.line), id]
			if b.kind in ["radio", "dj"] and not st.op in ["line", "wait", "set", "clear", "music", "tape"]:
				warnings.append("%s: [%s] não faz nada num beat %s" % [sat, st.op, b.kind])
			match st.op:
				"line":
					vo_total += 1
					if Story.vo_path(st) != "":
						vo_have += 1
					if Story.speaker_id(st.who) == "":
						warnings.append("%s: falante '%s' fora do elenco (data/story/cast.json)" % [sat, st.who])
					if str(st.text).length() > LINE_MAX:
						warnings.append("%s: fala com %d caracteres, legenda longa (máx. %d)" % [sat, str(st.text).length(), LINE_MAX])
				"set", "clear":
					for f in st.flags:
						flags_set[f] = true
				"goto":
					if not b.labels.has(st.label):
						errors.append("%s: [goto: %s] sem [label: %s]" % [sat, st.label, st.label])
				"if":
					if not b.labels.has(st.label):
						errors.append("%s: [if ... -> %s] sem label" % [sat, st.label])
					for t in st.cond:
						_read_term(str(t), flags_read)
				"choice":
					for o in st.options:
						flags_set[id + "." + o.key] = true
						if o.label != "" and not b.labels.has(o.label):
							errors.append("%s: opção '%s' vai para label inexistente '%s'" % [sat, o.text, o.label])
						for t in o.if:
							_read_term(str(t), flags_read)
				"music", "tape":
					if st.cue != "stop" and not Story.music_cues.has(st.cue):
						errors.append("%s: música '%s' não está em data/story/music.json" % [sat, st.cue])
				"shot":
					_check_shot(st, sat)
				"panels":
					pan_bars = float(st.kv.get("bars", 2.0))
				"panel", "move", "close", "hold", "name":
					_check_panel(st, sat, b, pan_bars)
				"sfx":
					if Sfx.stream(st.name) == null:
						errors.append("%s: som '%s' não existe em audio/" % [sat, st.name])
	for f in flags_read:
		if f.begins_with("preso_") or f.begins_with("morto_") or f.begins_with("salvou_"):
			continue                 # crew flags are set by the game (mission/crew_wing.gd)
		if not flags_set.has(f):
			warnings.append("flag '%s' é lida (if:) mas nenhum beat a liga ([set: %s] ou escolha)" % [f, f])
	for f in flags_set:
		if not flags_read.has(f) and not "." in f:
			info.append("flag '%s' é ligada mas ninguém a lê ainda" % f)
	for cue in Story.music_cues:
		var c: Dictionary = Story.music_cues[cue]
		if c.get("real", false):
			info.append("faixa real '%s' (%s — %s): toca a trilha %s" % [cue, c.title, c.get("artist", ""), c.get("fallback", "?")])
		elif c.has("file") and not ResourceLoader.exists(str(c.file)):
			errors.append("music.json: '%s' aponta para %s, que não existe" % [cue, c.file])
	info.append("VO: %d de %d falas gravadas (audio/vo/<id da fala>.ogg)" % [vo_have, vo_total])
	return {"errors": errors, "warnings": warnings, "info": info}


func _read_term(t: String, into: Dictionary) -> void:
	t = t.trim_prefix("!")
	for pre in ["done:", "seen:", "chose:", "car:", "owns:"]:
		if t.begins_with(pre):
			if pre == "seen:" and not Story.beats.has(t.substr(5)):
				warnings.append("condição seen:%s: beat inexistente" % t.substr(5))
			return
	for op in [">=", "<=", "!=", ">", "<", "="]:
		if t.contains(op):
			return
	if t in ["playtest", "quick"]:
		return
	into[t] = true


## Split screen: every panel command names a panel that exists, on a beat its segment has, on screen.
func _check_panel(st: Dictionary, at: String, b: Dictionary, bars: float) -> void:
	if bars < 0.0:
		errors.append("%s: [%s] antes do primeiro [panels: bars=N]" % [at, st.op])
	var t := float(st.kv.get("t", 0.0))
	if t < 0.0 or t > bars * 4.0:
		errors.append("%s: [%s] t=%s fora do trecho (0 a %d tempos)" % [at, st.op, t, int(bars * 4.0)])
	var ids: Array = b.steps.filter(func(x): return x.op == "panel").map(func(x): return x.args[0])
	var id: String = str(st.kv.get("in", "")) if st.op == "name" else str(st.args[0])
	if not id in ids and not (st.op == "close" and id == "all"):
		errors.append("%s: [%s] painel '%s' não existe neste beat" % [at, st.op, id])
	if st.op == "panel" and ids.count(id) > 1:
		errors.append("%s: painel '%s' repetido" % [at, id])
	if st.op == "panel" and st.kv.has("with") and not st.kv.with in ids:
		errors.append("%s: with=%s não existe" % [at, st.kv.with])
	if st.op in ["panel", "move"]:
		var r := str(st.kv.get("r", "")).split_floats(",")
		if r.size() != 4 or r[0] < 0 or r[1] < 0 or r[2] <= 0 or r[3] <= 0 or r[0] + r[2] > 100.1 or r[1] + r[3] > 100.1:
			errors.append("%s: [%s] r=x,y,largura,altura em %% do quadro" % [at, st.op])
	if st.op == "panel":
		_check_shot({"mode": "stage", "kv": st.kv}, at)


func _check_shot(st: Dictionary, at: String) -> void:
	var kv: Dictionary = st.kv
	for k in kv:
		if not k in SHOT_KEYS:
			warnings.append("%s: [shot] parâmetro desconhecido '%s'" % [at, k])
	if st.mode == "stage":
		var d := str(kv.get("district", "aterro"))
		if not District.DISPLAY_NAMES.has(d) and d != "oficina":
			errors.append("%s: distrito '%s' (use: %s)" % [at, d, ", ".join(District.DISPLAY_NAMES.keys()) + ", oficina"])
		if kv.has("tod") and not kv.tod in TODS:
			errors.append("%s: tod '%s' (use: %s)" % [at, kv.tod, ", ".join(TODS)])
		if kv.has("weather") and not kv.weather in WEATHERS:
			errors.append("%s: weather '%s'" % [at, kv.weather])
		if kv.has("cam") and not kv.cam in CAMS:
			errors.append("%s: cam '%s' (use: %s)" % [at, kv.cam, ", ".join(CAMS)])
		if kv.has("move") and not kv.move in MOVES:
			errors.append("%s: move '%s' (use: %s)" % [at, kv.move, ", ".join(MOVES)])
		for c0 in str(kv.get("cars", "")).split(",", false):
			var c := c0.get_slice(":", 0)   # a car can carry a colour: sedan:#101012
			if not Game.CARS.has(c) and not c in ENEMY_KINDS:
				errors.append("%s: carro '%s' (Game.CARS ou %s)" % [at, c, ", ".join(ENEMY_KINDS)])
		for c in str(kv.get("people", "")).split(",", false):
			if not Story.cast.has(c):
				errors.append("%s: pessoa '%s' fora do elenco (use o id do cast.json)" % [at, c])
	elif st.mode == "heads":
		for side in ["left", "right"]:
			var w := str(kv.get(side, ""))
			if w != "" and Story.speaker_id(w) == "":
				warnings.append("%s: retrato '%s' fora do elenco" % [at, w])
	elif st.mode == "still":
		if not ResourceLoader.exists(str(kv.get("img", ""))):
			warnings.append("%s: imagem '%s' não existe (fica preto)" % [at, kv.get("img", "")])


## The recording script: one row per line, with its VO file name. Opens in any spreadsheet.
func write_vo_script(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_csv_line(PackedStringArray(["arquivo", "beat", "tipo", "gatilho", "falante", "intenção", "texto", "gravado"]))
	var ids := Story.beats.keys()
	ids.sort_custom(func(a, b): return Story.beats[a].file + "%06d" % Story.beats[a].line < Story.beats[b].file + "%06d" % Story.beats[b].line)
	var n := 0
	for id in ids:
		var b: Dictionary = Story.beats[id]
		if b.has("replaced_by"):
			continue
		for st in b.steps:
			if st.op != "line":
				continue
			n += 1
			f.store_csv_line(PackedStringArray(["audio/vo/%s.ogg" % st.id, id, b.kind, b.on, Story.display_name(st.who), st.mood, st.text, "sim" if Story.vo_path(st) != "" else ""]))
	f.close()
	print("VO script: %d falas -> %s" % [n, path])


## A map of every beat by trigger: what plays when, for reading the campaign at a glance.
func write_map(path: String) -> void:
	var t := "# Brasil Blast: mapa do roteiro\n\nGerado por tools/story_check.tscn. Um beat por linha: gatilho, tipo, condições, primeira fala.\n\n"
	var trig := Story.by_trigger.keys()
	trig.sort()
	t += "| gatilho | beat | tipo | se | arquivo | começa com |\n|---|---|---|---|---|---|\n"
	for k in trig:
		for id in Story.by_trigger[k]:
			var b: Dictionary = Story.beats[id]
			var first := ""
			for st in b.steps:
				if st.op == "line":
					first = "%s: %s" % [Story.display_name(st.who), str(st.text).left(70)]
					break
			t += "| %s | %s | %s | %s | %s:%d | %s |\n" % [k, id, b.kind, " ".join(b["if"]), b.file, b.line, first.replace("|", "/")]
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(t)
	f.close()
	print("mapa -> ", path)
