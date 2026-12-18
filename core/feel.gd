extends Node
## Autoload Feel: the "weight and steel" layer that every system can poke.
## Camera trauma (shake that decays), pad rumble and brief hit-stop on big moments.
## Only events that involve the player's car (Feel.player) shake or stop the game.
## Options: shake 0 / 0.5 / 1, rumble on/off, hit-stop on/off (Game.settings).

var player: Node = null
var trauma := 0.0            ## 0..1, shake = trauma²
var _t := 0.0
var _stop_left := 0.0
var _ramp_t := -1.0
var _ramp_from := 1.0
var _ramp_hold := 0.0
var _ramp_len := 0.0
var _noise := FastNoiseLite.new()

signal big_moment(kind: String)
## Combat beats any system can raise: kind is "pneu", "capotou", "motor", "tanque", "explodiu",
## "motorista", "municao", "pneu_murcho" or "takedown_<how>". The run's CombatDirector turns
## them into callouts, rewards and cinematic beats.
signal combat_event(kind: String, victim: Node, attacker: Node)

## The run's CarCameras, for crash-cam cuts.
var cams: Node = null
var _cine_next := 0.0
## Feel pass (2026-12-04) crash-cam rule: never cut away while a hostile is close to the player
## (the run sets this; it gets the focus car and answers true to block the cut), and at most one
## cut every CUT_GAP real seconds. A blocked cut keeps the slow-mo and turns the driver's head.
var cut_blocker: Callable
const CUT_GAP := 60.0
const CUT_HOSTILE_M := 60.0
## Full crash cams (takedowns, rolls, blow-ups; Daniel 2026-12-05) play through to the end of the
## crash. They ignore the hostile rule because the run holds the player's car (autopilot, shield)
## and the threats hold fire while one plays; one every `full_gap` real seconds.
## Daniel 2026-12-18 (story/camera review, call C1): at most one full cam per 45 s, so the feel
## target (about one cut a minute) holds; Pancadaria jobs, which are built on takedowns, keep 12 s.
## The run sets full_gap per job (RunController).
const FULL_GAP := 45.0
const FULL_GAP_PANCADARIA := 12.0
var full_gap := FULL_GAP
var _full_next := 0.0
## Spectacle (Daniel 2026-12-09): a big multi-car pile-up or a wild single crash may pass `force`
## to skip the gap, but only where full_gap is the short Pancadaria one, and never closer than FORCE_MIN_GAP to the last full cam's start.
const FORCE_MIN_GAP := 5.0
var _full_last := -100.0
## True while a full crash cam holds the player's car (RunController sets it each frame).
var holding := false
## Head movement for the cockpit: a knock (local direction the head is thrown, strength 0..1)
## and attention (turn the head toward a node for a while). CarCameras consumes both.
signal knocked(local_dir: Vector3, strength: float)
signal attention(target: Node3D, seconds: float)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_noise.frequency = 2.2


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	_t += real
	trauma = maxf(0.0, trauma - real * 1.8)       # 1.4 -> 1.8 (2026-12-10): shorter shakes
	if _stop_left > 0.0:
		_stop_left -= real
		if _stop_left <= 0.0:
			Engine.time_scale = 1.0
			AudioServer.playback_speed_scale = 1.0
	elif _ramp_t >= 0.0:
		# Time ramp: hold at _ramp_from, then ease back up to full speed.
		_ramp_t += real
		var k := clampf((_ramp_t - _ramp_hold) / maxf(_ramp_len, 0.01), 0.0, 1.0)
		var sc := lerpf(_ramp_from, 1.0, k * k * (3.0 - 2.0 * k))
		Engine.time_scale = sc
		AudioServer.playback_speed_scale = clampf(0.35 + sc, 0.5, 1.0)
		if k >= 1.0:
			_ramp_t = -1.0
			Engine.time_scale = 1.0
			AudioServer.playback_speed_scale = 1.0


## A full crash cam owns the clock while it plays.
func _full_cam() -> bool:
	return cams != null and is_instance_valid(cams) and cams.has_method("holding_player") and bool(cams.get("_cine_full")) and float(cams.get("_cine_left")) > 0.0


func is_player(n: Node) -> bool:
	return n != null and player != null and is_instance_valid(player) and n == player


func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount * float(Game.settings.get("shake", 1.0)), 0.0, 1.0)


## Camera offset (metres) and roll (radians) for the current trauma; cameras add it.
func shake_offset() -> Vector3:
	var s := trauma * trauma
	return Vector3(_noise.get_noise_2d(_t * 40.0, 0.0), _noise.get_noise_2d(0.0, _t * 40.0), 0.0) * s * 0.22     # 0.35 -> 0.22 m at full trauma (Daniel 2026-12-10: "car shakes too much")


func shake_roll() -> float:
	return _noise.get_noise_2d(_t * 30.0, 50.0) * trauma * trauma * 0.035


func rumble(weak: float, strong: float, seconds: float) -> void:
	var k := float(Game.settings.get("rumble_strength", 1.0)) if Game.settings.get("rumble", true) else 0.0
	if k <= 0.0:
		return
	for id in Input.get_connected_joypads():
		Input.start_joy_vibration(id, clampf(weak * k, 0.0, 1.0), clampf(strong * k, 0.0, 1.0), seconds)


## Freeze-frame: the game runs at `scale` for `seconds` of real time.
func hit_stop(seconds: float, scale := 0.08) -> void:
	if not Game.settings.get("hitstop", true) or DisplayServer.get_name() == "headless" or _full_cam():
		return
	Engine.time_scale = minf(Engine.time_scale, scale)
	_stop_left = maxf(_stop_left, seconds)


## The player's car hit something (dmg is the damage points the crash did).
func crash(dmg: float) -> void:
	add_trauma(clampf(dmg / 45.0, 0.12, 0.8))
	rumble(clampf(dmg / 30.0, 0.2, 1.0), clampf(dmg / 40.0, 0.0, 1.0), 0.18 + dmg / 200.0)
	if dmg > 22.0:
		# Impact time: the world drops to a crawl for a beat and eases back up to speed.
		if Game.settings.get("hitstop", true):
			time_ramp(clampf(0.45 - dmg / 200.0, 0.15, 0.35), 0.04 + dmg / 1500.0, 0.25)
	big_moment.emit("crash")


## The player's car took a bullet, shell or blast.
func hurt(amount: float, blast := false) -> void:
	add_trauma(clampf(amount / (30.0 if blast else 90.0), 0.03, 0.7))
	rumble(0.3, clampf(amount / 40.0, 0.0, 0.9) if blast else 0.0, 0.08 if not blast else 0.35)


## The player wrecked an enemy: a short punch-in.
func kill(big := false) -> void:
	add_trauma(0.35 if big else 0.22)
	rumble(0.6, 0.8 if big else 0.5, 0.3)
	hit_stop(0.09 if big else 0.06, 0.12)
	big_moment.emit("kill")


## The player's own guns firing (per shot).
func recoil(heavy: bool) -> void:
	add_trauma(0.12 if heavy else 0.012)
	rumble(0.15 if not heavy else 0.5, 0.0 if not heavy else 0.6, 0.05 if not heavy else 0.15)


## Hard landing after air time.
func landing(v_down: float) -> void:
	add_trauma(clampf((v_down - 2.0) / 8.0, 0.05, 0.5))
	rumble(0.4, clampf((v_down - 2.0) / 6.0, 0.0, 1.0), 0.15)


## Slow time to `from`, hold it for `hold` real seconds, then ease back to full speed over
## `ramp` seconds (sound drops in pitch with it). A deeper ramp already running wins.
func time_ramp(from: float, hold: float, ramp: float) -> void:
	if not Game.settings.get("cinema", true) or DisplayServer.get_name() == "headless" or _full_cam():
		return
	if _ramp_t >= 0.0 and Engine.time_scale < from:
		return
	_ramp_from = from
	_ramp_hold = hold
	_ramp_len = ramp
	_ramp_t = 0.0
	Engine.time_scale = from
	AudioServer.playback_speed_scale = clampf(0.35 + from, 0.5, 1.0)


## Slow motion for about `seconds` of real time, easing out in its second half.
func slowmo(seconds: float, scale := 0.3) -> void:
	time_ramp(scale, seconds * 0.4, seconds * 0.6)


## A cinematic beat: slow-mo that eases back to full speed by about two thirds of the way, and
## (cut) a crash cam on `focus` that blends back into the player's own camera for the last third.
## At most one cut every few seconds so they stay special. Returns whether the cut played.
func cinema(focus: Node3D, seconds := 1.0, scale := 0.3, cut := true, full := false, force := false) -> bool:
	if not Game.settings.get("cinema", true) or focus == null:
		return false
	if full and cut and not holding and (_t >= _full_next or (force and full_gap < FULL_GAP and _t >= _full_last + FORCE_MIN_GAP)):
		_full_next = _t + full_gap
		_full_last = _t
		_ramp_t = -1.0
		_stop_left = 0.0
		_cine_next = maxf(_cine_next, _t + 8.0)
		# Time is driven by the camera's crash curve (CarCameras.full_time_scale): slow on the
		# impact, ramping through full speed to a little faster for the violent end.
		if cams and is_instance_valid(cams) and cams.has_method("cinematic"):
			cams.cinematic(focus, seconds, true)
		big_moment.emit("cinema")
		return true
	if cut and cut_blocker.is_valid() and bool(cut_blocker.call(focus)):
		cut = false
	if _t < _cine_next or not cut or holding:
		# No cut: a short slow-mo only. The view and the aim stay the player's (no head turn).
		slowmo(seconds * 0.5, minf(scale + 0.15, 0.6))
		return false
	_cine_next = _t + seconds + CUT_GAP
	time_ramp(scale, seconds * 0.3, seconds * 0.35)
	if cams and is_instance_valid(cams) and cams.has_method("cinematic"):
		cams.cinematic(focus, seconds)
	big_moment.emit("cinema")
	return true


## The player's head is thrown toward `local_dir` (car frame) by a hit; strength 0..1.
func knock(local_dir: Vector3, strength: float) -> void:
	knocked.emit(local_dir, clampf(strength, 0.0, 1.0))


## The driver looks toward `target` for about `seconds` (cockpit head turn).
func look_at_node(target: Node, seconds := 1.0) -> void:
	if target is Node3D and is_instance_valid(target):
		attention.emit(target, seconds)
