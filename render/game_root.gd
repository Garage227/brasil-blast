class_name GameRoot
extends Control
## Render pipeline: the 3D world draws into a SubViewport at the screen's own resolution, under
## the Kodachrome grade, with MSAA 4x + FXAA and smooth texture filtering: the art bibles' look at
## native size (Daniel 2026-12-07 locked it: no pixel scale, no Clássico, no dither, no grade switch).
## The one picture option is Escala 3D (settings.render_scale): below 100% the world renders smaller
## and FSR 1 upscales it, for slower PCs. HUD/telemetry always draw at window resolution.
## Resolução dinâmica (settings.auto_res, render/res_governor.gd) trims below that only while the
## GPU is over the 60 fps budget.

const LOOK := 1                          ## Kodachrome 74 (Daniel's pick 2026-11-30), locked
const RENDER_SCALES := [1.0, 0.85, 0.7, 0.5]

@export var content: PackedScene = preload("res://track/test_track.tscn")
@export var ps1_dial := false       ## vertex snapping, art tests only (tools/screenshot.gd)

var container: SubViewportContainer
var viewport: SubViewport
var world: Node
var governor: Node        ## render/res_governor.gd: Resolução dinâmica (60 fps target)
const _GOV := preload("res://render/res_governor.gd")


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	container = SubViewportContainer.new()
	container.name = "LowRes"
	container.stretch = true
	container.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(container)
	viewport = SubViewport.new()
	viewport.name = "World"
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.audio_listener_enable_3d = true
	container.add_child(viewport)
	Sfx.listener_vp = viewport
	# Picture grade over the world: Kodachrome, locked.
	var gm := ShaderMaterial.new()
	gm.shader = load("res://render/grade.gdshader")
	gm.set_shader_parameter("look", LOOK)
	container.material = gm
	world = content.instantiate()
	viewport.add_child(world)
	# HUD layers render at full resolution: lift them out of the low-res viewport.
	for cl in world.find_children("*", "CanvasLayer", true, false):
		cl.reparent(self, false)
	governor = _GOV.attach(viewport)
	apply_picture()
	Game.display_changed.connect(apply_picture)
	get_viewport().size_changed.connect(_apply_scale)
	_apply_scale()
	_apply_dial()


var _k := 1.0     ## screen pixels per canvas unit (canvas_items stretch: 2.0 on a 1440p screen)


## A SubViewportContainer in a canvas_items-stretched UI gets its SubViewport sized in canvas
## units (1720x720 on a 3440x1440 screen), so "Nativo" was really half resolution. This sizes the
## container in screen pixels and scales it back down, so its viewport renders 1:1 with the
## screen. Returns the pixels-per-unit factor. Used by GameRoot and StoryStage.
static func native_fit(c: Control) -> float:
	var root := c.get_tree().root
	var vis := root.get_visible_rect().size.y
	var k := 1.0 if vis <= 0.0 else maxf(0.25, float(root.size.y) / vis)
	c.anchor_left = 0.0
	c.anchor_top = 0.0
	c.anchor_right = k
	c.anchor_bottom = k
	c.offset_left = 0.0
	c.offset_top = 0.0
	c.offset_right = 0.0
	c.offset_bottom = 0.0
	c.pivot_offset = Vector2.ZERO
	c.scale = Vector2.ONE / k
	return k


## Integer shrink of the 3D picture container: always 1 since the pixel look was locked out
## (Escala 3D scales inside the viewport, so HUD projection stays 1:1).
func current_scale() -> int:
	return 1


## Escala 3D from the settings, clamped to the offered steps' range.
static func render_scale() -> float:
	return clampf(float(Game.settings.get("render_scale", 1.0)), 0.5, 1.0)


## World-to-HUD factor: one 3D viewport pixel in HUD canvas units.
func hud_scale() -> float:
	return float(current_scale()) / _k


## Locked picture (smooth texels, MSAA 4x + FXAA) plus Escala 3D and the Pontilhado on/off setting.
func apply_picture() -> void:
	RenderingServer.global_shader_parameter_set("bb_smooth", 1.0)
	if viewport:
		viewport.msaa_3d = Viewport.MSAA_4X
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		var rs := render_scale()
		if governor:
			governor.scale = rs if not _GOV.enabled() else minf(governor.scale, rs)
			governor._apply()
		else:
			viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if rs >= 0.999 else Viewport.SCALING_3D_MODE_FSR
			viewport.scaling_3d_scale = rs
	if container:
		(container.material as ShaderMaterial).set_shader_parameter("classic", false)
		(container.material as ShaderMaterial).set_shader_parameter("dither", 1 if Game.settings.get("dither_on", false) else 0)
		_apply_scale()


func _apply_scale() -> void:
	_k = GameRoot.native_fit(container)
	var s := current_scale()
	container.stretch_shrink = s
	var win := get_viewport().get_visible_rect().size * _k
	RenderingServer.global_shader_parameter_set("bb_res", win / float(s))


func _apply_dial() -> void:
	RenderingServer.global_shader_parameter_set("bb_snap", 1.0 if ps1_dial else 0.0)


func internal_resolution() -> Vector2:
	return get_viewport().get_visible_rect().size * _k * render_scale()



## Grade sample for art tools only (tools/art_samples, lookdev): 0 flat, 1 Kodachrome, 2 Gibi pulp.
func set_look(n: int) -> void:
	(container.material as ShaderMaterial).set_shader_parameter("look", n)
