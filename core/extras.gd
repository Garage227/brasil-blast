class_name Extras
extends RefCounted
## Unlockables: the gallery (archive photos, fact cards, in-world front pages, radio bulletins,
## adverts, the odd public-domain film) in data/extras.json, and
## joy rides (passeios). Unlocks come from every career on this PC: a district's joy ride opens
## once any job there is cleared in any career. A playtest save opens everything.

const DATA := "res://data/extras.json"
const KIND_NAMES := {"photo": "Fotos", "fact": "Fatos", "news": "Jornal", "radio": "Rádio", "ad": "Anúncios", "video": "Filmes"}
## Joy-ride districts in menu order.
const RIDES := ["porto", "aterro", "lapa", "santa_teresa", "copacabana", "ponte", "niemeyer", "niteroi"]

static var _items: Array = []


static func items() -> Array:
	if _items.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		if typeof(d) == TYPE_DICTIONARY:
			_items = d.get("items", [])
	return _items


## What every career on this PC has done: {jobs: [...], tier: best, done: bool}. Includes the
## career in memory (its latest run may not be on disk yet) unless it's a quick job.
static func progress() -> Dictionary:
	var jobs := {}
	var best := 1
	var done := false
	for n in range(1, Game.SLOT_COUNT + 1):
		var d: Variant = Game.read_json_safe(Game.slot_path(n))
		if typeof(d) == TYPE_DICTIONARY:
			for j in d.get("completed_jobs", []):
				jobs[str(j)] = true
			best = maxi(best, int(d.get("tier", 1)))
			done = done or bool(d.get("career_done", false))
	if not Game.quick_mode and not Game.playtest:
		for j in Game.completed_jobs:
			jobs[j] = true
		best = maxi(best, Game.tier)
		done = done or Game.career_done
	return {"jobs": jobs.keys(), "tier": best, "done": done}


static func everything_open() -> bool:
	return Game.playtest or Game.playtest_exists()


static func _district_cleared(dist: String, jobs: Array) -> bool:
	for j in jobs:
		var path := MissionDef.DIR + str(j) + ".tres"
		if ResourceLoader.exists(path) and (load(path) as MissionDef).district == dist:
			return true
	return false


static func unlocked(item: Dictionary, prog := {}) -> bool:
	if everything_open():
		return true
	if prog.is_empty():
		prog = progress()
	var u: Dictionary = item.get("unlock", {})
	if u.has("job") and not str(u.job) in prog.jobs:
		return false
	if u.has("district") and not _district_cleared(str(u.district), prog.jobs):
		return false
	if u.has("tier") and int(prog.tier) < int(u.tier):
		return false
	if u.has("career_done") and not prog.done:
		return false
	return true


static func unlocked_ids(prog := {}) -> Array:
	if prog.is_empty():
		prog = progress()
	return items().filter(func(i): return unlocked(i, prog)).map(func(i): return i.id)


static func ride_open(dist: String, prog := {}) -> bool:
	if everything_open():
		return true
	if prog.is_empty():
		prog = progress()
	return _district_cleared(dist, prog.jobs)


static func item(id: String) -> Dictionary:
	for i in items():
		if i.id == id:
			return i
	return {}
