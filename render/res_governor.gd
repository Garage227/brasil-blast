extends Node
## Resolução dinâmica: holds 60 fps at 3440x1440 (Daniel 2026-12-09: "we target 60fps at 3440
## always"). Reads the GPU time of the world viewport and of every SubViewport under it (the
## mirrors), and trims the 3D render scale (FSR 1 upscale) only while the GPU runs over budget,
## then climbs back to the Escala 3D setting once there is headroom. HUD and menus stay native.
## No class_name (the .bat run has no editor scan): GameRoot and StoryStage preload it.
## Setting "auto_res" (Opções > Imagem e desempenho), on by default.

const BUDGET_HI := 14.5      ## ms of GPU per frame: above this the picture gets smaller
const BUDGET_LO := 11.0      ## ms: below this for CLIMB_HOLD seconds it grows back
const CLIMB_HOLD := 2.0
const STEP_DOWN := 0.07
const STEP_UP := 0.03
const MIN_SCALE := 0.6
const EXTRA_SHARE := 0.4     ## a 24 fps panel costs this much of its frame at 60

var vp: SubViewport
var scale := 1.0
var _ema := 0.0
var _cool := 0.0
var _calm := 0.0
var _scan := 0.0
var _vps: Array[SubViewport] = []
var extra: Array = []        ## split screen: the other panels' viewports, drawn every other frame or so


static func attach(target: SubViewport) -> Node:
	var g: Node = load("res://render/res_governor.gd").new()
	g.name = "ResGovernor"
	g.vp = target
	target.add_child(g)
	return g


func _ready() -> void:
	scale = cap()
	_rescan()


## The player's Escala 3D is the ceiling; the governor only ever goes below it.
static func cap() -> float:
	return clampf(float(Game.settings.get("render_scale", 1.0)), 0.5, 1.0)


static func enabled() -> bool:
	return bool(Game.settings.get("auto_res", true)) and DisplayServer.get_name() != "headless"


func _rescan() -> void:
	_vps.clear()
	_vps.append(vp)
	for n in vp.find_children("*", "SubViewport", true, false):
		_vps.append(n)
	for v in _vps:
		RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(), true)


## Frame GPU time of the world plus every live mirror, in ms.
func gpu_ms() -> float:
	var t := 0.0
	for v in _vps:
		if is_instance_valid(v):
			t += RenderingServer.viewport_get_measured_render_time_gpu(v.get_viewport_rid())
	for v in extra:
		if is_instance_valid(v):
			t += EXTRA_SHARE * RenderingServer.viewport_get_measured_render_time_gpu(v.get_viewport_rid())
	return t


func _process(delta: float) -> void:
	if vp == null:
		return
	var top := cap()
	if not enabled():
		if absf(scale - top) > 0.001:
			scale = top
			_apply()
		return
	_scan -= delta
	if _scan <= 0.0:
		_scan = 1.0
		_rescan()
	var t := gpu_ms()
	if t <= 0.0:
		return
	_ema = t if _ema <= 0.0 else lerpf(_ema, t, 0.12)
	_cool -= delta
	if scale > top:
		scale = top
		_apply()
	if _cool > 0.0:
		return
	if _ema > BUDGET_HI and scale > MIN_SCALE + 0.001:
		scale = maxf(MIN_SCALE, scale - STEP_DOWN)
		_cool = 0.5
		_calm = 0.0
		_apply()
	elif _ema < BUDGET_LO and scale < top - 0.001:
		_calm += delta
		if _calm >= CLIMB_HOLD:
			scale = minf(top, scale + STEP_UP)
			_cool = 0.5
			_apply()
	else:
		_calm = 0.0


func _apply() -> void:
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if scale >= 0.999 else Viewport.SCALING_3D_MODE_FSR
	vp.scaling_3d_scale = scale
