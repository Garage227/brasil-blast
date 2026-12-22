class_name StoryParser
extends RefCounted
## Reads the roteiro format (data/story/*.story) into beats. Plain text, PT-BR, one file per
## chapter or subject, written by a person in any text editor. Spec: docs/STORY_FORMAT.md.
##
##   === beat_id                       a new beat
##   on: job_won aterro_intercept      when it plays (trigger)
##   if: tier>=2 !flag_x done:job      every condition must hold
##   kind: scene                       scene | phone | news | card | radio | dj
##   Seu Dito (bravo): Fala, garoto.   a line: speaker, optional mood, text
##   > Meia-noite no Aterro.           a narrator line
##   [music: br3]                      a directive
##   ? Pagar a conta -> pagou          a choice option (consecutive ? lines are one choice)
##
## parse() never throws: every problem comes back in errors as "file:line: message".

const KINDS := ["scene", "phone", "news", "card", "radio", "dj"]
const HEADER_KEYS := ["on", "if", "kind", "title", "once", "priority", "station", "note", "speaker", "number", "chapter", "replaces"]
const DIRECTIVES := ["shot", "music", "sfx", "wait", "set", "clear", "cash", "news", "card", "label", "goto", "if", "end",
	"letterbox", "fade", "tape", "radio", "ring", "hangup", "camera", "freeze", "cine", "logo", "credit",
	"panels", "panel", "move", "close", "hold", "name"]     # split screen (ui/panel_board.gd)
const TRIGGERS := ["prologue", "new_career", "hub", "chapter", "job_accept", "job_start", "job_event", "job_won", "job_lost",
	"tier", "debt_missed", "debt_paid", "career_end", "manual"]
const DEFAULT_ONCE := {"scene": true, "phone": true, "news": true, "card": true, "radio": false, "dj": true}


## Parse one file. Returns {beats: Array[Dictionary], errors: Array[String], warnings: Array[String]}.
static func parse(text: String, file := "?") -> Dictionary:
	var beats: Array = []
	var errors: Array = []
	var warnings: Array = []
	var beat := {}
	var in_header := false
	var block := ""            # "news" while inside [news] ... [/news]
	var block_step := {}
	var lines := text.replace("\r\n", "\n").split("\n")
	for n in lines.size():
		var ln := n + 1
		var raw: String = lines[n]
		var s := raw.strip_edges()
		if block != "":
			if s.to_lower() == "[/" + block + "]":
				block = ""
				continue
			if s == "" or s.begins_with("#"):
				continue
			var c := s.find(":")
			if c <= 0:
				errors.append("%s:%d: dentro de [%s] use 'campo: valor'" % [file, ln, block])
				continue
			block_step[s.substr(0, c).strip_edges().to_lower()] = s.substr(c + 1).strip_edges()
			continue
		if s == "" or s.begins_with("#") or s.begins_with("//"):
			continue
		if s.begins_with("==="):
			if not beat.is_empty():
				_close(beat, beats, errors, warnings)
			var bid := s.trim_prefix("===").strip_edges()
			beat = {"id": bid, "file": file, "line": ln, "on": "", "if": [], "kind": "scene", "title": "",
				"once": null, "priority": 0, "station": "", "note": "", "steps": [], "labels": {}, "meta": {}}
			in_header = true
			if not _valid_id(bid):
				errors.append("%s:%d: id de beat inválido '%s' (use letras minúsculas, números e _)" % [file, ln, bid])
			continue
		if beat.is_empty():
			errors.append("%s:%d: texto fora de um beat (comece com '=== id')" % [file, ln])
			continue
		# Header: "key: value" lines right after "=== id", before the first line or directive.
		if in_header:
			var hc := s.find(":")
			if hc > 0 and not s.begins_with("[") and not s.begins_with(">") and not s.begins_with("?"):
				var key := s.substr(0, hc).strip_edges().to_lower()
				if key in HEADER_KEYS:
					_header(beat, key, s.substr(hc + 1).strip_edges(), file, ln, errors)
					continue
			in_header = false
		var steps: Array = beat.steps
		if s.begins_with("["):
			if not s.ends_with("]"):
				errors.append("%s:%d: diretiva sem ']'" % [file, ln])
				continue
			var inner := s.substr(1, s.length() - 2).strip_edges()
			var name := inner
			var rest := ""
			var dc := inner.find(":")
			if dc >= 0:
				name = inner.substr(0, dc).strip_edges()
				rest = inner.substr(dc + 1).strip_edges()
			name = name.to_lower()
			if not name in DIRECTIVES:
				errors.append("%s:%d: diretiva desconhecida [%s]" % [file, ln, name])
				continue
			var st := _directive(name, rest, file, ln, errors)
			if st.is_empty():
				continue
			if name == "news" and rest == "":
				block = "news"
				block_step = st.fields
			if name == "label":
				if beat.labels.has(st.label):
					errors.append("%s:%d: label '%s' repetido" % [file, ln, st.label])
				beat.labels[st.label] = steps.size()
			steps.append(st)
			continue
		if s.begins_with("?"):
			# A choice option: "? Texto -> label" (label optional: the option just sets a flag).
			var body := s.substr(1).strip_edges()
			var target := ""
			var arrow := body.rfind("->")
			if arrow >= 0:
				target = body.substr(arrow + 2).strip_edges()
				body = body.substr(0, arrow).strip_edges()
			var cond := ""
			if body.begins_with("{"):
				var close := body.find("}")
				if close > 0:
					cond = body.substr(1, close - 1).strip_edges()
					body = body.substr(close + 1).strip_edges()
			if body == "":
				errors.append("%s:%d: opção vazia" % [file, ln])
				continue
			var opt := {"text": body, "label": target, "if": Array(cond.split(" ", false)) if cond != "" else [], "key": target if target != "" else "op%d" % 0}
			if not steps.is_empty() and steps[-1].op == "choice" and not steps[-1].get("closed", false):
				opt.key = target if target != "" else "op%d" % (steps[-1].options.size() + 1)
				steps[-1].options.append(opt)
			else:
				opt.key = target if target != "" else "op1"
				steps.append({"op": "choice", "options": [opt], "line": ln})
			continue
		# Dialogue.
		var line := _dialogue(s, file, ln, errors)
		if not line.is_empty():
			line["n"] = beat.steps.filter(func(x): return x.op == "line").size() + 1
			line["id"] = line.get("vo", "") if line.get("vo", "") != "" else "%s_%02d" % [beat.id, line.n]
			steps.append(line)
		# A choice ends at the first non-option step.
		if steps.size() >= 2 and steps[-2].op == "choice":
			steps[-2]["closed"] = true
	if block != "":
		errors.append("%s:%d: [%s] sem [/%s]" % [file, lines.size(), block, block])
	if not beat.is_empty():
		_close(beat, beats, errors, warnings)
	return {"beats": beats, "errors": errors, "warnings": warnings}


static func _valid_id(s: String) -> bool:
	if s == "":
		return false
	for ch in s:
		if not (ch >= "a" and ch <= "z") and not (ch >= "0" and ch <= "9") and ch != "_":
			return false
	return true


static func _header(beat: Dictionary, key: String, v: String, file: String, ln: int, errors: Array) -> void:
	match key:
		"on":
			# "job_won aterro_intercept" or "job_won:aterro_intercept" -> "job_won:aterro_intercept"
			var parts := v.replace(":", " ").split(" ", false)
			if parts.is_empty() or not parts[0] in TRIGGERS:
				errors.append("%s:%d: gatilho desconhecido '%s' (use: %s)" % [file, ln, v, ", ".join(TRIGGERS)])
				return
			beat.on = ":".join(parts)
		"if":
			beat["if"] = Array(v.split(" ", false))
		"kind":
			if not v in KINDS:
				errors.append("%s:%d: kind '%s' inválido (use: %s)" % [file, ln, v, ", ".join(KINDS)])
				return
			beat.kind = v
		"once":
			beat.once = v.to_lower() in ["yes", "sim", "true", "1"]
		"priority":
			beat.priority = int(v)
		_:
			if key in ["title", "station", "note"]:
				beat[key] = v
			else:
				beat.meta[key] = v


static func _close(beat: Dictionary, beats: Array, errors: Array, warnings: Array) -> void:
	if beat.once == null:
		beat.once = DEFAULT_ONCE.get(beat.kind, true)
	if beat.on == "":
		beat.on = "manual"
		warnings.append("%s:%d: beat '%s' sem 'on:', só toca pelo preview" % [beat.file, beat.line, beat.id])
	if beat.steps.is_empty():
		errors.append("%s:%d: beat '%s' vazio" % [beat.file, beat.line, beat.id])
	for st in beat.steps:
		if st.op == "choice":
			st["closed"] = true
	beats.append(beat)


## "Seu Dito (bravo) {vo=dito_01}: texto"  /  "> texto" (narrator)
static func _dialogue(s: String, file: String, ln: int, errors: Array) -> Dictionary:
	if s.begins_with(">"):
		return {"op": "line", "who": "Narrador", "mood": "", "text": s.substr(1).strip_edges(), "line": ln}
	var c := s.find(":")
	if c <= 0:
		errors.append("%s:%d: linha sem falante (use 'Nome: texto' ou '> narração')" % [file, ln])
		return {}
	var head := s.substr(0, c).strip_edges()
	var text := s.substr(c + 1).strip_edges()
	var vo := ""
	var mood := ""
	var b := head.find("{")
	if b >= 0:
		var e := head.find("}", b)
		var inner := head.substr(b + 1, e - b - 1) if e > b else ""
		for kv in inner.split(" ", false):
			if kv.begins_with("vo="):
				vo = kv.substr(3)
		head = (head.substr(0, b) + (head.substr(e + 1) if e > b else "")).strip_edges()
	var p := head.find("(")
	if p >= 0:
		var q := head.find(")", p)
		mood = head.substr(p + 1, q - p - 1).strip_edges() if q > p else ""
		head = head.substr(0, p).strip_edges()
	if text == "":
		errors.append("%s:%d: fala vazia de %s" % [file, ln, head])
		return {}
	if head.length() > 40:
		errors.append("%s:%d: falante muito longo, faltou ':'? ('%s')" % [file, ln, head.left(40)])
		return {}
	return {"op": "line", "who": head, "mood": mood, "text": text, "vo": vo, "line": ln}


## "a b key=v key2="x y"" -> {args: [a, b], kv: {key: v}}
static func split_args(rest: String) -> Dictionary:
	var args: Array = []
	var kv := {}
	var tok := ""
	var quote := false
	var toks: Array = []
	for ch in rest + " ":
		if ch == "\"":
			quote = not quote
		elif ch == " " and not quote:
			if tok != "":
				toks.append(tok)
			tok = ""
		else:
			tok += ch
	for t in toks:
		var e: int = t.find("=")
		if e > 0:
			kv[t.substr(0, e).to_lower()] = t.substr(e + 1)
		else:
			args.append(t)
	return {"args": args, "kv": kv}


static func _directive(name: String, rest: String, file: String, ln: int, errors: Array) -> Dictionary:
	var a := split_args(rest)
	var st := {"op": name, "line": ln, "args": a.args, "kv": a.kv}
	match name:
		"wait":
			st["t"] = float(rest) if rest.is_valid_float() else 1.0
		"set", "clear":
			if a.args.is_empty():
				errors.append("%s:%d: [%s] sem flag" % [file, ln, name])
				return {}
			st["flags"] = a.args
		"cash":
			if not rest.replace("+", "").is_valid_int():
				errors.append("%s:%d: [cash: +500] ou [cash: -300]" % [file, ln])
				return {}
			st["n"] = int(rest.replace("+", ""))
		"label", "goto":
			if a.args.size() != 1:
				errors.append("%s:%d: [%s: nome]" % [file, ln, name])
				return {}
			st["label"] = a.args[0]
		"if":
			# [if: cond cond -> label]
			var arrow := rest.find("->")
			if arrow < 0:
				errors.append("%s:%d: [if: condição -> label]" % [file, ln])
				return {}
			st["cond"] = Array(rest.substr(0, arrow).strip_edges().split(" ", false))
			st["label"] = rest.substr(arrow + 2).strip_edges()
		"music", "tape":
			st["cue"] = a.args[0] if not a.args.is_empty() else "stop"
		"sfx":
			if a.args.is_empty():
				errors.append("%s:%d: [sfx: nome]" % [file, ln])
				return {}
			st["name"] = a.args[0]
		"panel", "move", "close", "hold":
			if a.args.is_empty():
				errors.append("%s:%d: [%s: id do painel ...]" % [file, ln, name])
				return {}
		"card", "logo", "credit", "name":
			# [card: Este é o Tião Cromado. | Cometa GT 1971. Chora quando perde. | who=tiao]
			var parts := rest.split("|")
			st["title"] = parts[0].strip_edges() if parts.size() > 0 else ""
			st["sub"] = ""
			st.kv = {}
			for i in range(1, parts.size()):
				var part := parts[i].strip_edges()
				# A part made only of key=value pairs is settings (who=, bars=), not the dry line.
				var kv2 := split_args(part)
				if i >= 2 or (kv2.args.is_empty() and not kv2.kv.is_empty()):
					st.kv.merge(kv2.kv, true)
				else:
					st.sub = part
		"news":
			st["fields"] = {}
			if rest != "":
				var parts := rest.split("|")
				var keys := ["jornal", "manchete", "sub", "texto"]
				for i in mini(parts.size(), keys.size()):
					st.fields[keys[i]] = parts[i].strip_edges()
		"shot":
			st["mode"] = a.args[0] if not a.args.is_empty() else "black"
			if not st.mode in ["black", "heads", "stage", "keep", "still"]:
				errors.append("%s:%d: [shot] modo '%s' (use black, heads, stage, still)" % [file, ln, st.mode])
				return {}
	return st
