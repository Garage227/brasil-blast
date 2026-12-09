extends Node
## Autoload "CarRadio" (2026-12-05): the car's radio and cassette deck.
##
## The dial: Trilha (the game's own score, with its fight swells) → Suingue 94,1 FM (Black Rio
## soul) → Maré Mansa 101,3 FM (MPB and bossa) → Rádio Cuíca 1180 AM (samba and gafieira) →
## Tagarela 860 AM (news, the time, ads) → Fita (the toca-fitas) → desligado.
## Everything on it is original (tools/make_radio.py, tools/radio_content.py); no real songs,
## stations or brands. The DJ and news voices are temporary TTS until real locutores record them.
##
## Stations run on a clock while you are away: tune back in and the song has moved on, like a
## real radio. Each one is a fixed programme built from its pattern (jingle and ID, songs, DJ
## lines, ads, news) that loops. AM stations go through a band-pass and a little grit; the tape
## gets a softer top end, a bit of hiss and wow. The deck plays the tapes you own (Game.tapes):
## Chico's mix from day one, the rest from the record stall in the hub or found in wrecks.
## Keys: N next on the dial, K next song on the tape; pad: tap Back (hold Back rights the car).

signal changed(info: Dictionary)          ## the source or the song changed: {line1, line2, band}
signal talk(text: String)                 ## a DJ / news line starts (subtitles)
signal story_line(who: String, text: String)   ## a story DJ line on air (core/story.gd dj beats)

const MANIFEST := "res://data/radio/manifest.json"
const DIR := "res://audio/radio/"
## "colecao" (Daniel's own music, dev build only, core/dev_music.gd) is on the dial only when his
## Music_mp3 folder has tracks; a release build never has it.
var DIAL := ["trilha", "suingue", "mare", "cuica", "tagarela", "fita", "off"]
const SOURCE_NAMES := {"trilha": "Trilha", "fita": "Toca-fitas", "off": "Rádio desligado", "colecao": "Sua coleção"}
const _DevMusic := preload("res://core/dev_music.gd")

var man := {}
var stations := {}                        ## id -> station dict (from the manifest)
var tapes := {}                           ## id -> tape dict
var source := "trilha"
var suspended := false                    ## main menu and story cards keep the score
var _programmes := {}                     ## station id -> {items: [...], total}
var _epoch := 0.0
var _player: AudioStreamPlayer
var _hiss: AudioStreamPlayer
var _fx: AudioStreamPlayer
var _item := -1
var _tape_pos := {}                       ## tape id -> [track, seconds]
var _wow_t := 0.0
var _gap := 0.0                           ## seconds of static before the next thing plays
var _pending := Callable()
var now := {}                             ## what's on: {line1, line2, band}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_buses()
	_epoch = randf() * 3600.0
	_load()
	_col_tracks = _DevMusic.tracks()
	if not _col_tracks.is_empty():
		DIAL.insert(1, "colecao")          # right after Trilha: one press of N
		_col_order = range(_col_tracks.size())
		_col_order.shuffle()
	_player = AudioStreamPlayer.new()
	_player.bus = "Radio"
	_player.finished.connect(_on_finished)
	add_child(_player)
	_hiss = AudioStreamPlayer.new()
	_hiss.bus = "Radio"
	add_child(_hiss)
	_fx = AudioStreamPlayer.new()
	_fx.bus = "SFX"
	add_child(_fx)
	source = str(Game.settings.get("radio_source", "trilha"))
	if not source in DIAL:
		source = "trilha"
	# Daniel's collection is on: the first time it's found, tune the car to it (2026-12-09).
	if "colecao" in DIAL and not Game.settings.get("colecao_tuned", false):
		Game.settings["colecao_tuned"] = true
		source = "colecao"
		Game.settings["radio_source"] = source
		Game.save_settings()
	print("CarRadio: Sua coleção, %d faixas em %s" % [_col_tracks.size(), ProjectSettings.globalize_path(_DevMusic.FOLDER)])


## "Score" carries the game's music (Sfx), "Radio" the radio and tapes; both feed Music, so the
## music volume, the chatter ducking and the master chain cover them.
func _buses() -> void:
	for bus in ["Score", "Radio"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master")
	var r := AudioServer.get_bus_index("Radio")
	if AudioServer.get_bus_effect_count(r) == 0:
		var bp := AudioEffectBandPassFilter.new()      # 0: AM band
		bp.cutoff_hz = 1500.0
		bp.resonance = 0.35
		AudioServer.add_bus_effect(r, bp)
		var di := AudioEffectDistortion.new()          # 1: AM grit
		di.mode = AudioEffectDistortion.MODE_OVERDRIVE
		di.drive = 0.22
		di.pre_gain = 2.0
		di.post_gain = -3.0
		AudioServer.add_bus_effect(r, di)
		var lp := AudioEffectLowPassFilter.new()       # 2: tape / small speaker roll-off
		lp.cutoff_hz = 9000.0
		AudioServer.add_bus_effect(r, lp)
		var hp := AudioEffectHighPassFilter.new()      # 3: dash speaker, no deep bass
		hp.cutoff_hz = 90.0
		AudioServer.add_bus_effect(r, hp)
		var amp := AudioEffectAmplify.new()            # 4: level match against the score
		amp.volume_db = -11.5
		AudioServer.add_bus_effect(r, amp)
	_band_fx("fm")


func _band_fx(band: String) -> void:
	var r := AudioServer.get_bus_index("Radio")
	AudioServer.set_bus_effect_enabled(r, 0, band == "am")
	AudioServer.set_bus_effect_enabled(r, 1, band == "am")
	AudioServer.set_bus_effect_enabled(r, 2, band != "am")
	var lp := AudioServer.get_bus_effect(r, 2) as AudioEffectLowPassFilter
	lp.cutoff_hz = 8500.0 if band == "tape" else 13000.0
	var amp := AudioServer.get_bus_effect(r, 4) as AudioEffectAmplify
	# Mix review 2026-12-09: the Music bus now carries +4 dB (Sfx.TRIM); the radio sits at ~-22 dBFS
	# RMS in a run, a little over the score and under the engine.
	amp.volume_db = -5.5 if band == "am" else -11.5


func _load() -> void:
	if not FileAccess.file_exists(MANIFEST):
		push_warning("radio: no manifest, run tools/make_radio.py")
		return
	man = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	for s in man.get("stations", []):
		stations[s.id] = s
		_programmes[s.id] = _build_programme(s)
	for t in man.get("tapes", []):
		tapes[t.id] = t


func _dur(id: String, voice := false) -> float:
	return float(man.get("voices" if voice else "songs", {}).get(id, 0.0))


## A station's loop: its pattern repeated until every song has had two plays.
func _build_programme(s: Dictionary) -> Dictionary:
	var songs: Array = s.get("songs", [])
	if songs.is_empty():
		for id in man.get("meta", {}):
			if man.meta[id].style == s.style:
				songs.append(id)
	songs.sort()
	var r := RandomNumberGenerator.new()
	r.seed = hash(s.id)
	var order := songs.duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var tmp = order[i]
		order[i] = order[j]
		order[j] = tmp
	order = order + order
	var items := []
	var n := {"S": 0, "I": 0, "D": 0, "A": 0, "N": 0}
	var guard := 0
	while n.S < order.size() and guard < 400:
		for tok in str(s.pattern):
			guard += 1
			match tok:
				"S":
					if n.S < order.size():
						items.append({"song": order[n.S]})
						n.S += 1
				"I":
					items.append({"jingle": s.jingle})
					var ids: Array = s.get("ids", [])
					if not ids.is_empty():
						items.append({"voice": ids[n.I % ids.size()]})
						n.I += 1
				"D":
					var djs: Array = s.get("djs", [])
					if not djs.is_empty():
						items.append({"voice": djs[n.D % djs.size()]})
						n.D += 1
				"A":
					var ads: Array = s.get("ads", [])
					if not ads.is_empty():
						items.append({"jingle": s.ad_bed})
						items.append({"voice": ads[n.A % ads.size()]})
						n.A += 1
				"N":
					var news: Array = s.get("news", [])
					if not news.is_empty():
						items.append({"jingle": "j_plantao"})
						items.append({"voice": news[n.N % news.size()]})
						n.N += 1
				"H":
					items.append({"voice": "t_hora"})
	var total := 0.0
	for it in items:
		it["dur"] = _dur(it.get("song", it.get("jingle", "")), false) if not it.has("voice") else _dur(it.voice, true)
		it["at"] = total
		total += maxf(float(it.dur), 0.5)
	return {"items": items, "total": total}


# ---------------------------------------------------------------- control

func info() -> Dictionary:
	return now


func set_source(src: String, quiet := false) -> void:
	if not src in DIAL:
		return
	var was := source
	_save_tape()
	source = src
	Game.settings["radio_source"] = src
	if suspended:
		return
	if not quiet:
		if was == "fita" and src != "fita":
			_fx_play("tape_eject", -6.0)
		elif src == "fita":
			_fx_play("tape_in", -4.0)
		elif src == "off":
			_fx_play("radio_power", -6.0)
		else:
			_fx_play("radio_dial", -8.0)
	_start(not quiet)


func next() -> void:
	var i := DIAL.find(source)
	var nxt: String = DIAL[(i + 1) % DIAL.size()]
	if nxt == "fita" and Game.tapes.is_empty():
		nxt = "off"
	set_source(nxt)


func prev() -> void:
	var i := DIAL.find(source)
	set_source(DIAL[(i - 1 + DIAL.size()) % DIAL.size()])


## The tape: next song, or the next tape you own after its last one.
func skip() -> void:
	if source == "colecao":
		_skip_colecao()
		return
	if source != "fita":
		return
	var tid := current_tape()
	var t: Dictionary = tapes.get(tid, {})
	var pos: Array = [_item if _item >= 0 else 0, 0.0]
	pos = [int(pos[0]) + 1, 0.0]
	if pos[0] >= t.get("songs", []).size():
		pos = [0, 0.0]
		var owned: Array = Game.tapes
		if owned.size() > 1:
			tid = owned[(owned.find(tid) + 1) % owned.size()]
			Game.settings["tape"] = tid
			_fx_play("tape_eject", -8.0)
	_tape_pos[tid] = pos
	_fx_play("tape_in", -10.0)
	_start(false)


func current_tape() -> String:
	var tid := str(Game.settings.get("tape", "fita_do_chico"))
	if not tid in Game.tapes and not Game.tapes.is_empty():
		tid = Game.tapes[0]
	return tid


func put_tape(tid: String) -> void:
	if tid in Game.tapes:
		Game.settings["tape"] = tid
		_tape_pos[tid] = [0, 0.0]
		if source == "fita":
			_start(true)


## The collection: next track.
func _skip_colecao() -> void:
	_col_pos = (_col_pos + 1) % maxi(_col_order.size(), 1)
	_fx_play("radio_dial", -10.0)
	_start(false)


## Menus and story cards: the score plays, the radio waits. Hub and runs resume it.
func suspend() -> void:
	_break = {}
	_save_tape()
	suspended = true
	_stop_all()
	_score(true)


func resume() -> void:
	# A job that opens on a chosen song: start it even if the radio is already playing.
	if source == "colecao" and not suspended and Game.current_job != "" and Game.current_job != _col_job \
			and _DevMusic.job_pick(Game.current_job) != "":
		_start(false)
		return
	if not suspended and (_player.playing or source in ["trilha", "off"]):
		_score(source == "trilha")
		return
	suspended = false
	_start(false)


func _score(on: bool) -> void:
	var i := AudioServer.get_bus_index("Score")
	if i >= 0:
		AudioServer.set_bus_mute(i, not on)


func _stop_all() -> void:
	_col_ticket += 1
	_player.stop()
	_hiss.stop()
	_item = -1
	_gap = 0.0
	_pending = Callable()


func _save_tape() -> void:
	if source == "fita" and _player.playing and _item >= 0:
		_tape_pos[current_tape()] = [_item, _player.get_playback_position()]


func _start(with_static: bool) -> void:
	_stop_all()
	_score(source == "trilha")
	match source:
		"trilha":
			_announce("Trilha", "a música do jogo", "fm")
		"off":
			_announce("Rádio desligado", "", "fm")
		"colecao":
			_band_fx("fm")
			_gap = 0.25 if with_static else 0.01
			_pending = func(): _play_colecao()
		"fita":
			_band_fx("tape")
			_hiss.stream = Sfx.stream("radio_static")
			_hiss.volume_db = -34.0
			_hiss.pitch_scale = 2.0
			_hiss.play()
			_gap = 0.45
			_pending = func(): _play_tape()
		_:
			var st: Dictionary = stations.get(source, {})
			_band_fx(st.get("band", "fm"))
			if with_static:
				_hiss.stream = Sfx.stream("radio_static")
				_hiss.volume_db = -10.0
				_hiss.pitch_scale = 1.0
				_hiss.play()
				_gap = 0.35
			_pending = func(): _tune(source)
			if not with_static:
				_gap = 0.01


func _process(delta: float) -> void:
	if _gap > 0.0:
		_gap -= delta
		if _gap <= 0.0 and _pending.is_valid():
			if source != "fita":
				_hiss.stop()
			var p := _pending
			_pending = Callable()
			p.call()
	if source == "fita" and _player.playing:
		# Wow and flutter: the capstan isn't perfect.
		_wow_t += delta
		_player.pitch_scale = 1.0 + 0.0035 * sin(_wow_t * TAU * 0.55) + 0.0012 * sin(_wow_t * TAU * 6.1)


# ---------------------------------------------------------------- stations

func _clock() -> float:
	return Time.get_ticks_msec() / 1000.0 + _epoch


## Tune in where the station is right now on its loop.
func _tune(sid: String) -> void:
	var pr: Dictionary = _programmes.get(sid, {})
	if pr.is_empty() or pr.total <= 0.0:
		return
	var p := fmod(_clock() + float(hash(sid) % 997), pr.total)
	var items: Array = pr.items
	var idx := 0
	for i in items.size():
		if float(items[i].at) <= p:
			idx = i
	_play_item(sid, idx, p - float(items[idx].at))


func _play_item(sid: String, idx: int, offset: float) -> void:
	var pr: Dictionary = _programmes[sid]
	var it: Dictionary = pr.items[idx % pr.items.size()]
	_item = idx % pr.items.size()
	var st: Dictionary = stations[sid]
	var path := ""
	if it.has("song"):
		path = DIR + it.song + ".ogg"
		var m: Dictionary = man.meta.get(it.song, {})
		_announce("%s  %s" % [st.name, st.freq], "“%s” — %s" % [m.get("title", "?"), m.get("artist", "")], st.band)
	elif it.has("jingle"):
		path = DIR + it.jingle + ".ogg"
		_announce("%s  %s" % [st.name, st.freq], "", st.band)
	else:
		path = DIR + "vo_" + it.voice + ".ogg"
		var line: String = man.get("text", {}).get(it.voice, "")
		_announce("%s  %s" % [st.name, st.freq], line, st.band)
		if offset < 1.0:
			talk.emit(line)
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	if s == null:
		_gap = 0.5
		_pending = func(): _play_item(sid, idx + 1, 0.0)
		return
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = false
	_player.stream = s
	_player.pitch_scale = 1.0
	_player.volume_db = 0.0 if it.has("song") else (-2.0 if it.has("jingle") else 1.0)
	_player.play(clampf(offset, 0.0, maxf(s.get_length() - 0.2, 0.0)))


func _on_finished() -> void:
	if suspended:
		return
	if not _break.is_empty():
		return          # a story break runs on its own clock (_break_next)
	if source == "colecao":
		_col_pos = (_col_pos + 1) % maxi(_col_order.size(), 1)
		_gap = 1.2
		_pending = func(): _play_colecao()
		return
	if source == "fita":
		var tid := current_tape()
		var n: int = tapes.get(tid, {}).get("songs", []).size()
		_tape_pos[tid] = [(_item + 1) % maxi(n, 1), 0.0]
		_gap = 1.6        # the leader between songs
		_pending = func(): _play_tape()
	elif stations.has(source):
		var sid := source
		var idx := _item + 1
		_gap = 0.15
		_pending = func(): _play_item(sid, idx, 0.0)


# ---------------------------------------------------------------- the collection (dev only)

var _col_tracks: Array = []
var _col_order: Array = []
var _col_pos := 0
var _col_job := ""                        ## the job whose opening song already played
var _col_ticket := 0                      ## bumps on every stop, so a late load is dropped


## Shuffled, one after another. The mp3 loads on a worker thread (a 12 MB file read must not
## cost a frame at 60 fps), then plays here on the main thread.
func _play_colecao() -> void:
	if _col_order.is_empty():
		_announce("Sua coleção", "pasta Music_mp3 vazia", "fm")
		return
	var t: Dictionary = _col_tracks[_col_order[_col_pos % _col_order.size()]]
	# A job can open on a chosen song (dev_music JOB_PICKS / _escolhas.json "missoes"), once per run.
	if Game.current_job != "" and Game.current_job != _col_job:
		_col_job = Game.current_job
		var pick := _DevMusic.job_pick(Game.current_job)
		var pt: Dictionary = _DevMusic.find(pick) if pick != "" else {}
		if not pt.is_empty():
			t = pt
	elif Game.current_job == "":
		_col_job = ""
	_item = _col_pos
	_announce("Sua coleção", "“%s”%s" % [t.title, (" — " + t.artist) if t.artist != "" else ""], "fm")
	var ticket := _col_ticket
	var path: String = t.path
	WorkerThreadPool.add_task(func():
		var s := _DevMusic.load_stream(path)
		_col_loaded.call_deferred(s, ticket), false, "colecao load")


func _col_loaded(s: AudioStream, ticket: int) -> void:
	if ticket != _col_ticket or source != "colecao" or suspended or not _break.is_empty():
		return
	if s == null:
		_col_pos += 1
		_gap = 0.5
		_pending = func(): _play_colecao()
		return
	_player.stream = s
	_player.pitch_scale = 1.0
	_player.volume_db = -5.0          # commercial masters run ~5 dB hotter than our stations
	_player.play()


# ---------------------------------------------------------------- the deck

func _play_tape() -> void:
	var tid := current_tape()
	var t: Dictionary = tapes.get(tid, {})
	var songs: Array = t.get("songs", [])
	if songs.is_empty():
		_announce("Toca-fitas", "sem fita", "tape")
		return
	var pos: Array = _tape_pos.get(tid, [0, 0.0])
	var k := int(pos[0]) % songs.size()
	_item = k
	var path: String = DIR + songs[k] + ".ogg"
	var s: AudioStream = load(path) if ResourceLoader.exists(path) else null
	if s == null:
		return
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = false
	var m: Dictionary = man.meta.get(songs[k], {})
	_announce("Fita: %s" % t.get("title", tid), "lado A, %d. “%s” — %s" % [k + 1, m.get("title", "?"), m.get("artist", t.get("artist", ""))], "tape")
	_player.stream = s
	_player.volume_db = -1.0
	_player.play(float(pos[1]))


func _announce(l1: String, l2: String, band: String) -> void:
	now = {"line1": l1, "line2": l2, "band": band, "source": source}
	changed.emit(now)


func _fx_play(name: String, db: float) -> void:
	_fx.stream = Sfx.stream(name)
	_fx.volume_db = db
	_fx.play()


# ---------------------------------------------------------------- the tape box

func tape_title(tid: String) -> String:
	var t: Dictionary = tapes.get(tid, {})
	return "%s — %s" % [t.get("title", tid), t.get("artist", "")]


## Tapes the record stall has today: shop tapes up to your tier that you don't own yet.
func shop_stock() -> Array:
	var out := []
	for tid in tapes:
		var t: Dictionary = tapes[tid]
		if t.get("how", "") == "shop" and int(t.get("tier", 1)) <= Game.tier and not tid in Game.tapes:
			out.append(tid)
	return out


func buy(tid: String) -> bool:
	var price := int(tapes.get(tid, {}).get("price", 0))
	if tid in Game.tapes or Game.cash < price:
		return false
	Game.cash -= price
	Game.tapes.append(tid)
	Game.save_game()
	return true


## A tape in the glovebox of a wreck: one you don't have yet, the wreck-only ones first.
func find_tape(r: RandomNumberGenerator) -> String:
	var found := []
	var other := []
	for tid in tapes:
		if tid in Game.tapes:
			continue
		if tapes[tid].get("how", "") == "found":
			found.append(tid)
		elif tapes[tid].get("how", "") == "shop":
			other.append(tid)
	var pool := found if not found.is_empty() else other
	if pool.is_empty():
		return ""
	var tid: String = pool[r.randi() % pool.size()]
	Game.tapes.append(tid)
	return tid


# ---------------------------------------------------------------- story on air

## A story DJ beat breaking in (Story.take_on_air()): {id, station, lines: [{who, text, vo, wait}], song}.
## Whatever was playing (score, another station, a tape) stops; the station's jingle, the DJ's
## lines (recorded VO when there is one, else the subtitle alone for a beat), then the song the
## beat names (a real-song slot in the dev build), then the dial goes back where it was.
var _break := {}


func on_air() -> bool:
	return not _break.is_empty()


func story_break(d: Dictionary) -> void:
	if d.is_empty() or suspended:
		return
	_save_tape()
	_stop_all()
	_score(false)
	_break = d.duplicate()
	_break["i"] = -1
	_break["back"] = source
	var st: Dictionary = stations.get(str(d.get("station", "suingue")), stations.get("suingue", {}))
	_break["st"] = st
	_band_fx(st.get("band", "fm"))
	_announce("%s  %s" % [st.get("name", d.station), st.get("freq", "")], "plantão: a rua fala", st.get("band", "fm"))
	_fx_play("radio_tune", -12.0)
	var j: String = DIR + str(st.get("jingle", "j_plantao")) + ".ogg"
	if ResourceLoader.exists(j):
		var s: AudioStream = load(j)
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = false
		_player.stream = s
		_player.volume_db = -2.0
		_player.pitch_scale = 1.0
		_player.play()
		_gap = s.get_length() + 0.25
	else:
		_gap = 0.6
	_pending = func(): _break_next()


func _break_next() -> void:
	if _break.is_empty():
		return
	_break.i += 1
	var lines: Array = _break.lines
	var st: Dictionary = _break.st
	if _break.i < lines.size():
		var l: Dictionary = lines[_break.i]
		_announce("%s  %s" % [st.get("name", ""), st.get("freq", "")], str(l.text), st.get("band", "fm"))
		story_line.emit(str(l.who), str(l.text))
		talk.emit(str(l.text))
		var vo := str(l.get("vo", ""))
		if vo != "" and ResourceLoader.exists(vo):
			var vs: AudioStream = load(vo)
			_player.stream = vs
			_player.volume_db = 1.0
			_player.play()
			_gap = vs.get_length() + 0.3
		else:
			_player.stop()
			_gap = clampf(str(l.text).length() * 0.065, 2.6, 8.0)
		_pending = func(): _break_next()
		return
	if _break.i == lines.size() and str(_break.get("song", "")) != "":
		var m: Dictionary = Story.music_stream(str(_break.song))
		if m.stream != null:
			_announce("%s  %s" % [st.get("name", ""), st.get("freq", "")], str(m.label).trim_prefix("♪ "), st.get("band", "fm"))
			var s: AudioStream = m.stream
			if s is AudioStreamOggVorbis:
				(s as AudioStreamOggVorbis).loop = false
			elif s is AudioStreamMP3:
				(s as AudioStreamMP3).loop = false
			_player.stream = s
			_player.volume_db = 0.0
			_player.play()
			_gap = s.get_length() + 0.5      # then the dial goes back
			_pending = func(): _break_next()
			return
	var back: String = _break.back
	_break = {}
	source = back
	_start(true)
