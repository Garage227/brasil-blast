extends RefCounted
## Daniel's own music collection, DEV BUILD ONLY (2026-12-09).
##
## Daniel keeps his personal tracks in <project>/Music_mp3/ (mp3, ogg or wav; Godot can't play
## .aac, so those get an .ogg copy beside them). The folder has a .gdignore, so the editor never
## imports it and an export can't pack it; .gitignore keeps it out of the repo, and the export
## preset excludes it too. This reads the files straight from disk at run time, and never in a
## build exported with the custom "public" feature tag (the public Steam build; not "release",
## which Godot sets on every release template). Daniel's own .exe (2026-12-09) reads the
## folder from disk too (see folder()); nothing from it is ever packed into the .pck.
##
## Used by CarRadio (the "Sua coleção" spot on the dial) and Story.music_stream() (a real-song
## cue in data/story/music.json plays the matching file from the folder). Listed in
## docs/COMPLIANCE.md as dev-only. Referenced by preload(), never by class_name.

const FOLDER := "res://Music_mp3"
const EXTS := ["mp3", "ogg", "wav"]

static var _tracks: Array = []
static var _scanned := false


## Every playable track: [{path, title, artist, cue}], sorted by file name.
static func tracks() -> Array:
	if _scanned:
		return _tracks
	_scanned = true
	_tracks = []
	if OS.has_feature("public"):
		return _tracks
	var dir := folder()
	if dir == "":
		return _tracks
	var files := Array(DirAccess.get_files_at(dir))
	files.sort()
	var cues := _real_cues()
	var fora: Array = escolhas().get("fora", FORA)
	var have := {}
	for f in files:
		have[str(f).to_lower()] = true
	for f in files:
		var ext := str(f).get_extension().to_lower()
		if not ext in EXTS:
			continue
		# An .ogg made from an .aac sits beside it; an mp3 and an ogg of the same song: keep one.
		if ext != "mp3" and have.has(str(f).get_basename().to_lower() + ".mp3"):
			continue
		if fora.any(func(x): return str(f).to_lower().contains(str(x).to_lower())):
			continue
		var t := _parse(str(f).get_basename())
		t["path"] = dir.path_join(f)
		var cue := match_cue(str(f).get_basename(), cues)
		t["cue"] = cue
		if cue != "":
			t.title = str(cues[cue].title)
			t.artist = str(cues[cue].get("artist", t.artist))
		_tracks.append(t)
	return _tracks


## Where the songs are: the project's Music_mp3 (editor and .bat runs); for Daniel's .exe,
## a Music_mp3 next to the .exe, or the project's one at ../../BrasilBlast/Music_mp3 from
## E:\Godot\build\windows\; or user://Music_mp3. "" when there is none.
static func folder() -> String:
	var exe := OS.get_executable_path().get_base_dir()
	var tries := [ProjectSettings.globalize_path(FOLDER), exe.path_join("Music_mp3"),
		exe.path_join("../../BrasilBlast/Music_mp3").simplify_path(), ProjectSettings.globalize_path("user://Music_mp3")]
	for d in tries:
		if str(d) != "" and not str(d).begins_with("res://") and DirAccess.dir_exists_absolute(d):
			return d
	return ""


## Daniel's own picks, read from <folder>/_escolhas.json at run time so a swap needs no new
## .exe: {"menu": "mandamentos_black", "abertura": "Carango"}. A value is a real cue id or any
## part of a file name in the folder (find()).
## Wins over music.json's dev_song. "" when the file doesn't name this cue.
static func pick_for(cue: String) -> String:
	return str(escolhas().get(cue, ""))


## The first song of a job on "Sua coleção" (Daniel 2026-12-09: the first missions open on an
## action track, not a random shuffle). _escolhas.json "missoes" wins over these defaults.
const JOB_PICKS := {"prologo_chico": "Aqui_o_Pais_do_Futebol", "prologo_entrega": "Mandamentos_Black"}
## Songs kept off the radio (Daniel cut BR-3). _escolhas.json "fora" wins.
const FORA := ["BR-3"]


static func job_pick(job: String) -> String:
	var m = escolhas().get("missoes", JOB_PICKS)
	return str(m.get(job, "")) if m is Dictionary else ""


## <folder>/_escolhas.json as a Dictionary ({} if absent or broken). Read fresh each call.
static func escolhas() -> Dictionary:
	var dir := folder()
	if dir == "":
		return {}
	var p := dir.path_join("_escolhas.json")
	if not FileAccess.file_exists(p):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	return d if d is Dictionary else {}


## A track by real cue id, or by a piece of its file name (case-insensitive). {} if none.
static func find(name: String) -> Dictionary:
	var low := name.to_lower()
	for t in tracks():
		if t.cue == name:
			return t
	for t in tracks():
		if str(t.path).get_file().to_lower().contains(low):
			return t
	return {}


## The file for a story cue (e.g. "maria_fumaca"), or "".
static func path_for_cue(cue: String) -> String:
	for t in tracks():
		if t.cue == cue:
			return t.path
	return ""


## Load a track from disk. Runs on any thread (the radio loads on a worker so a 12 MB mp3
## never hitches a frame).
static func load_stream(path: String) -> AudioStream:
	if not FileAccess.file_exists(path):
		return null
	var s: AudioStream = null
	match path.get_extension().to_lower():
		"mp3":
			s = AudioStreamMP3.load_from_file(path)
			if s:
				(s as AudioStreamMP3).loop = false
		"ogg":
			s = AudioStreamOggVorbis.load_from_file(path)
			if s:
				(s as AudioStreamOggVorbis).loop = false
		"wav":
			s = AudioStreamWAV.load_from_file(path)
	return s


static func _real_cues() -> Dictionary:
	var out := {}
	var p := "res://data/story/music.json"
	if not FileAccess.file_exists(p):
		return out
	var m = JSON.parse_string(FileAccess.get_file_as_string(p))
	if m is Dictionary:
		var c: Dictionary = m.get("cues", {})
		for id in c:
			if bool(c[id].get("real", false)) and c[id].has("title"):
				out[id] = c[id]
	return out


## "Artist_-_Title_(mp3.pm)" / "01 - Title" -> {title, artist}.
static func _parse(base: String) -> Dictionary:
	var s := base.replace("(mp3.pm)", "").replace("_", " ").strip_edges()
	var re := RegEx.create_from_string("^\\d+\\s*[-.]\\s*")
	s = re.sub(s, "").strip_edges()
	var parts := s.split(" - ", false, 1)
	if parts.size() == 2:
		return {"artist": parts[0].strip_edges(), "title": parts[1].strip_edges()}
	return {"artist": "", "title": s}


## Which real cue a file name holds, by its title. Downloaded names lose accents ("Est_o",
## "cole_o", "Ra_a"), so an accented letter in the title may be the plain letter, an
## underscore, or gone.
static func match_cue(base: String, cues: Dictionary) -> String:
	var name := _fold(base.to_lower())
	var best := ""
	var best_len := 0
	for id in cues:
		var re := RegEx.create_from_string(_title_pattern(str(cues[id].title)))
		if re and re.search(name) and str(cues[id].title).length() > best_len:
			best = id
			best_len = str(cues[id].title).length()
	return best


const _ACCENTS := {"á": "a", "à": "a", "â": "a", "ã": "a", "ä": "a", "é": "e", "ê": "e", "è": "e",
	"í": "i", "ì": "i", "î": "i", "ó": "o", "ô": "o", "õ": "o", "ò": "o", "ö": "o", "ú": "u",
	"ü": "u", "ù": "u", "ç": "c", "ñ": "n"}


static func _fold(s: String) -> String:
	var out := ""
	for ch in s:
		out += _ACCENTS.get(ch, ch)
	return out


static func _title_pattern(title: String) -> String:
	var p := ""
	var sep := false
	for ch in title.to_lower():
		if _ACCENTS.has(ch):
			p += "(?:%s|_)?" % _ACCENTS[ch]
			sep = false
		elif (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			p += ch
			sep = false
		elif not sep:
			p += "[^a-z0-9]*"
			sep = true
	return p
