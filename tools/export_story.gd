extends SceneTree
## One-time converter (kept for reference): writes every scene and radio line the campaign
## already has (MissionDef .tres files and the constants in mission/mission_def.gd) into the
## roteiro format under res://data/story/campanha/. From then on the .story files are the
## source of truth for story text; MissionDef's intro/outro/radio stay only as a fallback.
## Run: godot --headless -s res://tools/export_story.gd   (add -- --force to overwrite)

const OUT := "res://data/story/campanha/"
const EVENT_NOTES := {
	"start": "início", "half": "metade do caminho", "hurry": "tempo acabando", "win": "venceu", "lose": "perdeu",
	"backup": "reforço chegou", "heat_down": "calor baixou", "block": "barreira", "target_down": "alvo destruído",
	"ally_hurt": "aliado atingido", "ambush": "emboscada", "go": "largada", "heli_hover": "helicóptero parou",
	"heli_rockets": "helicóptero vai mergulhar", "heli_phase2": "helicóptero fase 2", "heli_phase3": "helicóptero fase 3",
	"heli_down": "helicóptero caiu",
}


func _init() -> void:
	var force := "--force" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	# Opening, debt calls.
	var t := _head("Abertura da carreira, o tunel e a conta do Seu Dito",
		"Convertido de mission_def.gd (COLD_OPEN, AFTER_PROLOGUE, DEBT_CALLS, DEBT_CLEARED).")
	t += _beat("abertura_aterro", "prologue", "scene", "Aterro do Flamengo, 1974", MissionDef.COLD_OPEN, [])
	t += _beat("abertura_tres_semanas", "new_career", "scene", "Três semanas depois", MissionDef.AFTER_PROLOGUE, [])
	for i in MissionDef.DEBT_CALLS.size():
		t += _beat("conta_atrasada_%d" % (i + 1), "debt_missed:%d" % (i + 1), "phone", "", MissionDef.DEBT_CALLS[i],
			["once: no"])
	t += _beat("conta_zerada", "debt_paid", "phone", "", MissionDef.DEBT_CLEARED, [])
	_write("00_abertura.story", t, force)
	# The cold open job's radio.
	var chapters := {0: [MissionDef.PROLOGUE], 1: [], 2: [], 3: [], 4: []}
	for id in MissionDef.IDS:
		var d := MissionDef.load_id(id)
		chapters[d.tier].append(id)
	var names := {0: "00b_noite_do_ventania", 1: "01_capitulo_1", 2: "02_capitulo_2", 3: "03_capitulo_3", 4: "04_capitulo_4"}
	for tier in chapters:
		var ids: Array = chapters[tier]
		if ids.is_empty():
			continue
		var first := MissionDef.load_id(ids[0])
		var txt := _head(first.chapter if first.chapter != "" else "A noite do Ventania (cold open)",
			"Convertido de data/missions/*.tres: intro (job_accept), outro (job_won) e rádio de cada trampo.")
		for id in ids:
			txt += _job(MissionDef.load_id(id))
		_write(names[tier] + ".story", txt, force)
	var lm := _head("Trampos de cartão-postal (landmarks) e extras", "Convertido de data/missions/*.tres.")
	for id in MissionDef.LANDMARK_IDS + MissionDef.EXTRA_IDS:
		if ResourceLoader.exists(MissionDef.DIR + id + ".tres"):
			lm += _job(MissionDef.load_id(id))
	_write("05_extras.story", lm, force)
	quit()


func _head(title: String, note: String) -> String:
	return "# %s\n# %s\n# Formato: docs/STORY_FORMAT.md. Valide com: godot --headless res://tools/story_check.tscn\n\n" % [title, note]


func _job(d: MissionDef) -> String:
	var t := "# ---------------------------------------------------------------- %s (%s)\n\n" % [d.title, d.id]
	if not d.intro_scene.is_empty():
		t += _beat(d.id + "_intro", "job_accept:" + d.id, "scene", d.title, d.intro_scene, [])
	if not d.outro_scene.is_empty():
		t += _beat(d.id + "_outro", "job_won:" + d.id, "scene", "", d.outro_scene, [])
	var events: Array = []
	for r in d.radio:
		if not r.event in events:
			events.append(r.event)
	for ev in events:
		var lines: Array = d.radio_for(ev)
		var trig := ("job_start:" + d.id) if ev == "start" else "job_event:%s:%s" % [d.id, ev]
		t += _beat("%s_r_%s" % [d.id, ev], trig, "radio", "", lines, ["note: %s" % EVENT_NOTES.get(ev, ev)])
	return t


func _beat(id: String, on: String, kind: String, title: String, lines: Array, extra: Array) -> String:
	var t := "=== %s\non: %s\nkind: %s\n" % [id, on.replace(":", " "), kind]
	if title != "":
		t += "title: %s\n" % title
	for e in extra:
		t += e + "\n"
	for l in lines:
		var who := str(l.get("who", ""))
		var text := str(l.get("text", "")).replace("\n", " ")
		if who == "Narrador" or who == "":
			t += "> %s\n" % text
		else:
			t += "%s: %s\n" % [who, text]
	return t + "\n"


func _write(name: String, text: String, force: bool) -> void:
	var path := OUT + name
	if FileAccess.file_exists(path) and not force:
		print("skip (exists) ", path)
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	print("wrote ", path)
