extends RefCounted
## The stimulus bus (AI plan phase 1, 2026-12-10). Anything loud or dangerous is posted once with a
## position and a radius; whoever cares listens. Pedestrians (civilians.gd hear()) flee, cower and
## gawk on it today; traffic moods (phase 2) and enemy hearing (phase 3) read the same posts.
##
##   kind      radius  posted by
##   gun       45 m    WeaponSystem._shoot, at most every GUN_GAP s per shooter
##   blast     80 m    Effects.explosion
##   wreck     35 m    civilians.gd, when any car is destroyed
##   crash     25 m    civilians.gd, on a hard car-to-car hit (8+ damage)
##   horn      15 m    reserved (phase 2)
##   siren     40 m    reserved (phase 2)
##
## Static so any script can post through a preload without a scene lookup; recent posts are kept
## for RECENT_S so later listeners (enemy hearing) can ask what happened near them.
## Loaded with preload (no class_name): runtime code must not depend on the editor's class cache.

const RADIUS := {"gun": 45.0, "blast": 80.0, "wreck": 35.0, "crash": 25.0, "horn": 15.0, "siren": 40.0}
const RECENT_S := 2.0
const GUN_GAP := 0.3
const MAX_RECENT := 48

static var _recent: Array = []          ## [kind, pos, radius, ms, source]
static var _listeners: Array[Callable] = []
static var _last_gun := {}              ## source instance id -> ms of its last gun post
static var posted := 0                  ## total posts (tests, telemetry)


static func listen(c: Callable) -> void:
	if not _listeners.has(c):
		_listeners.append(c)


static func unlisten(c: Callable) -> void:
	_listeners.erase(c)


## Drop everything (a run ending or starting): no stale listeners or posts carry into the next run.
static func reset() -> void:
	_recent.clear()
	_listeners.clear()
	_last_gun.clear()
	posted = 0


static func post(kind: String, pos: Vector3, radius := -1.0, source: Node = null) -> void:
	var now := Time.get_ticks_msec()
	if kind == "gun" and source != null:
		var key := source.get_instance_id()
		if now - int(_last_gun.get(key, -100000)) < int(GUN_GAP * 1000.0):
			return
		_last_gun[key] = now
	var r: float = radius if radius > 0.0 else float(RADIUS.get(kind, 30.0))
	_recent.append([kind, pos, r, now, source])
	while _recent.size() > MAX_RECENT:
		_recent.pop_front()
	posted += 1
	for c in _listeners.duplicate():
		if c.is_valid():
			c.call(kind, pos, r, source)
		else:
			_listeners.erase(c)


## Posts in the last RECENT_S seconds whose radius reaches `pos` (for listeners that poll).
static func near(pos: Vector3, kinds: Array = []) -> Array:
	var now := Time.get_ticks_msec()
	var out := []
	for e in _recent:
		if now - int(e[3]) > RECENT_S * 1000.0:
			continue
		if not kinds.is_empty() and not kinds.has(e[0]):
			continue
		if (e[1] as Vector3).distance_to(pos) <= float(e[2]):
			out.append(e)
	return out
