extends RefCounted
## One toast on screen at a time (launch review Phase 0, 2026-12-18). RunHud forwards toast()
## and hint() here and draws only current(). Tutorial hints carry a key and show once per
## player (Game.settings.seen_hints), so a returning player starts a job on a clean screen.
## Load by preload, not class_name (grey-screen rule).

const MAX_WAITING := 4
var _q: Array = []          ## [{text, life, kind}]


## kind: "info" (default) or "tutorial". tutorial_key != "" marks a once-per-player hint.
func push(text: String, kind := "info", secs := 2.8, tutorial_key := "") -> void:
	if tutorial_key != "":
		var seen: Array = Game.settings.get("seen_hints", [])
		if tutorial_key in seen and not Game.settings.get("hints_always", false):
			return
		seen.append(tutorial_key)
		Game.settings["seen_hints"] = seen
		Game.save_settings()
	for t in _q:
		if t.text == text:
			return
	# A long queue goes stale: keep the shown one and the newest few.
	while _q.size() >= MAX_WAITING:
		_q.remove_at(1)
	_q.append({"text": text, "life": secs, "kind": kind})


## The toast on screen now, or {} (keys text, life, kind; life counts down to 0).
func current() -> Dictionary:
	return _q[0] if not _q.is_empty() else {}


func size() -> int:
	return _q.size()


## Only the head ages; hold = true (the countdown) freezes it.
func tick(delta: float, hold := false) -> void:
	if _q.is_empty() or hold:
		return
	_q[0].life -= delta
	if _q[0].life <= 0.0:
		_q.pop_front()


## Where the big start word ("3, 2, 1, VAI!") sits: over the dashboard in the cockpit, up in
## the sky in chase view, never on the lane and the aim point at mid-screen.
static func callout_y(vs: Vector2, cockpit: bool) -> float:
	return vs.y * (0.80 if cockpit else 0.20)
