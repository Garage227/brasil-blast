extends Node
## Autoload "Story": the campaign's narrative director. Every scene, phone call, newspaper,
## freeze-frame card, in-mission radio line and DJ story line lives in data/story/*.story
## (the roteiro format, docs/STORY_FORMAT.md), read at start-up and fired by triggers:
##
##   new_career · hub · chapter:<tier> · job_accept:<job> · job_start:<job> · job_event:<job>:<event>
##   job_won:<job> · job_lost:<job> · tier:<n> · debt_missed:<n> · debt_paid · career_end · manual
##
## A trigger plays every beat that matches it, passes its `if:` conditions and hasn't been seen
## (beats are once-only unless `once: no`), highest priority first. Presentational kinds (scene,
## phone, news, card) go to the CutscenePlayer; radio beats go to the run's HUD; dj beats go
## on air on the car radio. Flags, choices and seen beats are saved with the career (Game.story).
##
## Cast (names, colours, portrait and model slots) is data/story/cast.json; music cues, including
## real-song slots for Daniel's dev build, are data/story/music.json.

signal flags_changed

const DIR := "res://data/story/"
const CAST_PATH := "res://data/story/cast.json"
const MUSIC_PATH := "res://data/story/music.json"
const VO_DIR := "res://audio/vo/"
## Real songs for the dev build live OUTSIDE the project so an export can never ship them:
## %APPDATA%\Godot\app_userdata\Brasil Blast\story_songs\<cue>.ogg|.mp3 (or res://audio/story_songs/).
const SONG_USER_DIR := "user://story_songs/"
const SONG_RES_DIR := "res://audio/story_songs/"
const _DevMusic := preload("res://core/dev_music.gd")

var beats := {}                  ## id -> beat
var by_trigger := {}             ## trigger -> [beat ids]
var cast := {}                   ## speaker id -> {name, aka[], colour, portrait, model, voice, style}
var _cast_by_name := {}          ## lower-case display name or alias -> id
var music_cues := {}             ## cue id -> {title, artist, year, real, file, fallback, ...}
var errors: Array = []
var warnings: Array = []
var files: Array = []
var _song_cache := {}
## Beats waiting for the hub (fired while no screen could show them): trigger strings.
var queue: Array = []
## DJ beats waiting to go on air in the next run: beat ids.
var on_air: Array = []
## Preview tool: play beats even if already seen.
var repeat_seen := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	reload()


## (Re)read every .story file, the cast and the music sheet. The preview tool calls this on F5.
func reload() -> void:
	beats = {}
	by_trigger = {}
	errors = []
	warnings = []
	files = []
	cast = {}
	_cast_by_name = {}
	music_cues = {}
	var c: Variant = _json(CAST_PATH)
	if typeof(c) == TYPE_DICTIONARY:
		cast = c.get("cast", {})
	for id in cast:
		var e: Dictionary = cast[id]
		_cast_by_name[str(e.get("name", id)).to_lower()] = id
		_cast_by_name[str(id).to_lower()] = id
		for a in e.get("aka", []):
			_cast_by_name[str(a).to_lower()] = id
	var m: Variant = _json(MUSIC_PATH)
	if typeof(m) == TYPE_DICTIONARY:
		music_cues = m.get("cues", {})
	for path in _story_files(DIR):
		files.append(path)
		var res := StoryParser.parse(FileAccess.get_file_as_string(path), path.trim_prefix(DIR))
		errors.append_array(res.errors)
		warnings.append_array(res.warnings)
		for b in res.beats:
			if beats.has(b.id):
				errors.append("%s:%d: beat '%s' já existe em %s" % [b.file, b.line, b.id, beats[b.id].file])
				continue
			beats[b.id] = b
			if not by_trigger.has(b.on):
				by_trigger[b.on] = []
			by_trigger[b.on].append(b.id)
	# "replaces: other_beat" retires a beat (the arc's rewrites over the converted campaign).
	for id in beats.keys():
		var r := str(beats[id].meta.get("replaces", ""))
		if r == "":
			continue
		if not beats.has(r):
			errors.append("%s:%d: replaces '%s', que não existe" % [beats[id].file, beats[id].line, r])
			continue
		var old: Dictionary = beats[r]
		old["replaced_by"] = id
		if by_trigger.has(old.on):
			by_trigger[old.on].erase(r)
	for t in by_trigger:
		by_trigger[t].sort_custom(func(x, y): return beats[x].priority > beats[y].priority)
	if not errors.is_empty():
		push_warning("Story: %d erro(s) no roteiro; rode tools/story_check" % errors.size())


static func _json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))


static func _story_files(dir: String) -> Array:
	var out: Array = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".story"):
			out.append(dir.path_join(f))
	for sub in d.get_directories():
		out.append_array(_story_files(dir.path_join(sub)))
	out.sort()
	return out


# ---------------------------------------------------------------- state (saved in Game.story)

func flag(f: String) -> bool:
	return bool(Game.story.get("flags", {}).get(f, false))


func set_flag(f: String, on := true) -> void:
	var fl: Dictionary = Game.story.get_or_add("flags", {})
	if on:
		fl[f] = true
	else:
		fl.erase(f)
	flags_changed.emit()


func seen(id: String) -> bool:
	return Game.story.get("seen", {}).has(id)


func mark_seen(id: String) -> void:
	Game.story.get_or_add("seen", {})[id] = Game.day


func choice(beat_id: String) -> String:
	return str(Game.story.get("choices", {}).get(beat_id, ""))


func choose(beat_id: String, key: String) -> void:
	Game.story.get_or_add("choices", {})[beat_id] = key
	set_flag(beat_id + "." + key)


## Every term must hold. Terms: flag, !flag, done:job, !done:job, seen:beat, chose:beat.key,
## car:id, owns:car, tier>=n (also day, cash, debt, rep, with = != > < >= <=), playtest, quick.
func cond_ok(terms: Array) -> bool:
	for t in terms:
		if not _term(str(t)):
			return false
	return true


func _term(t: String) -> bool:
	if t.begins_with("!"):
		return not _term(t.substr(1))
	if t.begins_with("done:"):
		return t.substr(5) in Game.completed_jobs
	if t.begins_with("seen:"):
		return seen(t.substr(5))
	if t.begins_with("chose:"):
		var p := t.substr(6).split(".")
		return p.size() == 2 and choice(p[0]) == p[1]
	if t.begins_with("car:"):
		return Game.current_car == t.substr(4)
	if t.begins_with("owns:"):
		return t.substr(5) in Game.cars_owned
	if t == "playtest":
		return Game.playtest
	if t == "quick":
		return Game.quick_mode
	for op in [">=", "<=", "!=", ">", "<", "="]:
		var i := t.find(op)
		if i > 0:
			var k := t.substr(0, i)
			var v := float(t.substr(i + op.length()))
			var have := float({"tier": Game.tier, "day": Game.day, "cash": Game.cash, "debt": Game.debt,
				"rep": Game.reputation, "debt_missed": Game.debt_missed}.get(k, 0))
			match op:
				">=": return have >= v
				"<=": return have <= v
				"!=": return have != v
				">": return have > v
				"<": return have < v
				"=": return have == v
	return flag(t)


# ---------------------------------------------------------------- picking

## Beats that would play for this trigger now (conditions pass, not yet seen when once-only).
func pick(trigger: String, kinds: Array = []) -> Array:
	var out: Array = []
	for key in [trigger, _wild(trigger)]:
		if key == "":
			continue
		for id in by_trigger.get(key, []):
			var b: Dictionary = beats[id]
			if not kinds.is_empty() and not b.kind in kinds:
				continue
			if b.once and seen(id) and not repeat_seen:
				continue
			if not cond_ok(b["if"]):
				continue
			if not b in out:
				out.append(b)
	out.sort_custom(func(x, y): return x.priority > y.priority)
	return out


## job_event:x:half also matches job_event:*:half (a line for every job).
func _wild(trigger: String) -> String:
	var p := trigger.split(":")
	if p.size() >= 3 and p[0] == "job_event":
		return "job_event:*:" + p[2]
	if p.size() == 2 and p[0] in ["job_start", "job_won", "job_lost", "job_accept"]:
		return p[0] + ":*"
	return ""


func has(trigger: String, kinds: Array = []) -> bool:
	return not pick(trigger, kinds).is_empty()


const SCREEN_KINDS := ["scene", "phone", "news", "card"]


## Play everything for a trigger on top of `parent`, one beat after another, then on_done.
## DJ beats found on the way are put on air for the next run. Returns true when anything played.
func play(trigger: String, parent: Node, on_done: Callable = Callable()) -> bool:
	for b in pick(trigger, ["dj"]):
		queue_dj(b.id)
	var list := pick(trigger, SCREEN_KINDS)
	if list.is_empty():
		if on_done.is_valid():
			on_done.call()
		return false
	_play_list(list, 0, parent, on_done)
	return true


func _play_list(list: Array, i: int, parent: Node, on_done: Callable) -> void:
	if i >= list.size() or not is_instance_valid(parent):
		Game.save_game()
		if on_done.is_valid():
			on_done.call()
		return
	play_beat(list[i].id, parent, func(): _play_list(list, i + 1, parent, on_done))


## Play one beat by id (the preview tool, or code that wants a specific beat).
func play_beat(id: String, parent: Node, on_done: Callable = Callable()) -> CutscenePlayer:
	var b: Dictionary = beats.get(id, {})
	if b.is_empty():
		push_warning("Story: no beat '%s'" % id)
		if on_done.is_valid():
			on_done.call()
		return null
	mark_seen(id)
	if b.kind == "dj":
		queue_dj(id)
		if on_done.is_valid():
			on_done.call()
		return null
	return CutscenePlayer.play(parent, b, on_done)


## Several triggers in a row (a chapter card, then the job's own scene), then on_done.
func play_many(triggers: Array, parent: Node, on_done: Callable = Callable()) -> bool:
	var list: Array = []
	for t in triggers:
		for b in pick(t, ["dj"]):
			queue_dj(b.id)
		for b in pick(t, SCREEN_KINDS):
			if not b in list:
				list.append(b)
	if list.is_empty():
		if on_done.is_valid():
			on_done.call()
		return false
	_play_list(list, 0, parent, on_done)
	return true


## In a run: put the DJ beats for a trigger on air now (the radio breaks in).
func fire_on_air(trigger: String, delay := 0.0) -> void:
	for b in pick(trigger, ["dj"]):
		queue_dj(b.id)
	if on_air.is_empty():
		return
	if delay > 0.0:
		get_tree().create_timer(delay, false).timeout.connect(func():
			if not CarRadio.on_air() and not on_air.is_empty():
				CarRadio.story_break(take_on_air()))
	elif not CarRadio.on_air():
		CarRadio.story_break(take_on_air())


## Fire a trigger from somewhere that can't show a screen right now (a payment, a tier-up):
## the hub plays it next time it opens.
func enqueue(trigger: String) -> void:
	if not trigger in queue:
		queue.append(trigger)


## Hub: play what's queued, then the beats for "hub" itself. Returns true if something plays.
func play_hub(parent: Node, on_done: Callable = Callable()) -> bool:
	var triggers: Array = queue.duplicate()
	queue.clear()
	triggers.append("hub")
	var list: Array = []
	for t in triggers:
		for b in pick(t, ["dj"]):
			queue_dj(b.id)
		for b in pick(t, SCREEN_KINDS):
			if not b in list:
				list.append(b)
	if list.is_empty():
		if on_done.is_valid():
			on_done.call()
		return false
	_play_list(list, 0, parent, on_done)
	return true


# ---------------------------------------------------------------- in-mission radio and DJ

## Radio lines for a run event, from radio beats (job_event:<job>:<event>, or job_start:<job> for
## "start"). Each is {who, text, wait, vo, id}. Empty when the story has none (the MissionDef's
## own radio lines are used then).
func radio_lines(job: String, event: String) -> Array:
	var trig := "job_start:" + job if event == "start" else "job_event:%s:%s" % [job, event]
	var out: Array = []
	for b in pick(trig, ["radio"]):
		if b.once:
			mark_seen(b.id)
		var wait := 0.0
		for st in b.steps:
			match st.op:
				"wait":
					wait += float(st.t)
				"line":
					out.append({"who": display_name(st.who), "text": st.text, "wait": wait, "vo": vo_path(st), "id": st.id, "speaker": speaker_id(st.who)})
					wait = 0.0
				"set":
					for f in st.flags:
						set_flag(f)
				"clear":
					for f in st.flags:
						set_flag(f, false)
	return out


func queue_dj(id: String) -> void:
	if not id in on_air and beats.has(id):
		on_air.append(id)
		mark_seen(id)


## The next DJ beat waiting for air time, as {id, station, lines: [{who, text, vo, wait}], song}.
## CarRadio pulls this when a run starts and breaks into the programme with it.
func take_on_air() -> Dictionary:
	while not on_air.is_empty():
		var id: String = on_air.pop_front()
		var b: Dictionary = beats.get(id, {})
		if b.is_empty():
			continue
		var lines: Array = []
		var song := ""
		var wait := 0.0
		for st in b.steps:
			match st.op:
				"line":
					lines.append({"who": display_name(st.who), "text": st.text, "vo": vo_path(st), "wait": wait, "id": st.id})
					wait = 0.0
				"wait":
					wait += float(st.t)
				"music", "tape":
					song = st.cue
		return {"id": id, "station": b.station if b.station != "" else "suingue", "lines": lines, "song": song}
	return {}


## The latest DJ line, for the workshop radio strip in the hub.
func last_on_air_text() -> String:
	var best := ""
	var best_day := -1
	for id in Game.story.get("seen", {}):
		var b: Dictionary = beats.get(id, {})
		if b.get("kind", "") != "dj":
			continue
		var d := int(Game.story.seen[id])
		if d >= best_day:
			for st in b.steps:
				if st.op == "line":
					best = "%s: \"%s\"" % [display_name(st.who), st.text]
					best_day = d
					break
	return best


# ---------------------------------------------------------------- cast, VO, music

func speaker_id(who: String) -> String:
	return str(_cast_by_name.get(who.to_lower(), ""))


func display_name(who: String) -> String:
	var id := speaker_id(who)
	return str(cast[id].get("name", who)) if id != "" else who


func cast_entry(who: String) -> Dictionary:
	var id := speaker_id(who)
	return cast.get(id, {}) if id != "" else {}


func speaker_colour(who: String) -> Color:
	var e := cast_entry(who)
	return Color.from_string(str(e.get("colour", "#e8dcc4")), Color(0.93, 0.86, 0.77))


## The portrait for a speaker and mood: art/portraits/<id>_<mood>.png, then <id>.png, else null
## (the player draws a placeholder card).
func portrait(who: String, mood := "") -> Texture2D:
	var id := speaker_id(who)
	if id == "":
		return null
	var base: String = str(cast[id].get("portrait", "res://art/portraits/%s" % id)).trim_suffix(".png")
	for p in ([base + "_" + mood + ".png"] if mood != "" else []) + [base + ".png"]:
		if ResourceLoader.exists(p):
			return load(p)
	return null


## A line's voice-over file: audio/vo/<line id>.ogg|.wav (ids are <beat>_<nn> or {vo=...}).
func vo_path(st: Dictionary) -> String:
	for ext in [".ogg", ".wav", ".mp3"]:
		var p: String = VO_DIR + str(st.get("id", "")) + ext
		if ResourceLoader.exists(p):
			return p
	return ""


## The stream for a music cue: a real song dropped in story_songs/ (dev build only), else the
## cue's own file, else its fallback score cue. Returns {stream, label, real, fallback}.
func music_stream(cue: String) -> Dictionary:
	var c: Dictionary = music_cues.get(cue, {})
	if _song_cache.has(cue):
		return _song_cache[cue]
	var out := {"stream": null, "label": "", "real": bool(c.get("real", false)), "fallback": str(c.get("fallback", ""))}
	if c.has("title"):
		out.label = "♪ %s — %s" % [c.title, c.get("artist", "")]
	var tries: Array = []
	for ext in ["ogg", "mp3", "wav"]:
		tries.append(SONG_USER_DIR + cue + "." + ext)
		tries.append(SONG_RES_DIR + cue + "." + ext)
	if c.has("file"):
		tries.push_front(str(c.file))
	# Dev build: a score cue can name one of Daniel's songs to play instead (music.json dev_song).
	var ds := _DevMusic.pick_for(cue)
	if ds == "":
		ds = str(c.get("dev_song", ""))
	var dt: Dictionary = _DevMusic.find(ds) if ds != "" else {}
	if not dt.is_empty():
		out.stream = _DevMusic.load_stream(dt.path)
		out.label = "♪ %s%s" % [dt.title, (" — " + dt.artist) if dt.artist != "" else ""]
		if out.stream:
			_song_cache[cue] = out
			return out
	for p in tries:
		var s := _load_audio(p)
		if s:
			out.stream = s
			break
	if out.stream == null and out.real:
		# Daniel's own collection in Music_mp3/ (dev build only, core/dev_music.gd).
		var dp := _DevMusic.path_for_cue(cue)
		if dp != "":
			out.stream = _DevMusic.load_stream(dp)
	if out.stream == null and out.fallback != "":
		out.stream = Sfx.stream(out.fallback)
		if out.real:
			# The named song isn't here, so the screen names nothing (the score plays); log it for the dev.
			print_verbose("Story: faixa real '%s' ausente, tocando %s" % [cue, out.fallback])
			out.label = ""
	_song_cache[cue] = out
	return out


static func _load_audio(p: String) -> AudioStream:
	if p.begins_with("res://"):
		return load(p) if ResourceLoader.exists(p) else null
	if not FileAccess.file_exists(p):
		return null
	match p.get_extension():
		"ogg":
			return AudioStreamOggVorbis.load_from_file(p)
		"mp3":
			return AudioStreamMP3.load_from_file(p)
		"wav":
			return AudioStreamWAV.load_from_file(p)
	return null


## Play a music cue as the score ("stop" fades it out). Returns the cue's label for a subtitle.
func play_music(cue: String, volume_db := -11.0) -> String:   # -11: the Music bus trim is +4 (mix review 2026-12-09)
	if cue == "stop" or cue == "":
		Sfx.music("", volume_db)
		return ""
	var m := music_stream(cue)
	if m.stream == null:
		push_warning("Story: music cue '%s' has nothing to play" % cue)
		return ""
	# A cue scored to picture ("once": the opening) starts dead on and plays through once.
	var once := bool(music_cues.get(cue, {}).get("once", false))
	Sfx.music_custom("story:" + cue, m.stream, volume_db + (3.0 if once else 0.0), not once, 0.0 if once else 1.2)
	return m.label
