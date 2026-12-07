class_name GameRoot
extends Control
## Render pipeline: the 3D world draws into a low-resolution SubViewport and is upscaled
## by an integer factor with nearest filtering (chunky late-90s pixels). HUD/telemetry stay
## crisp at window resolution. F8 cycles pixel scale (auto/1-4), F10 toggles the PS1 dial
## (vertex snapping), F9 cycles time of day. The picture setting (Options, or F12 to flip to
## Clássico and back) picks the internal height: Clássico 360 lines with dither and crisp texels,
## Médio 540, Alto 720 (default since playtest 2) or Nativo, with smooth texture filtering.

const PICTURE_LINES := [360, 540, 720, 0]   # 0 = native (no downscale)

@export var content: PackedScene = preload("res://track/test_track.tscn")
@export var target_lines := 360     ## auto scale aims for about this many vertical pixels
@export var pixel_scale := 0        ## 0 = auto
@export var ps1_dial := false

var container: SubViewportContainer
var viewport: SubViewport
var world: Node


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	container = SubViewportContainer.new()
	container.name = "LowRes"
	container.stretch = true
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(container)
	viewport = SubViewport.new()
	viewport.name = "World"
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.audio_listener_enable_3d = true
	container.add_child(viewport)
	# Picture grade over the low-res world (art direction samples; look 0 = untouched).
	var gm := ShaderMaterial.new()
	gm.shader = load("res://render/grade.gdshader")
	gm.set_shader_parameter("look", int(Game.settings.get("look", 0)))
	container.material = gm
	world = content.instantiate()
	viewport.add_child(world)
	# HUD layers render at full resolution: lift them out of the low-res viewport.
	for cl in world.find_children("*", "CanvasLayer", true, false):
		cl.reparent(self, false)
	pixel_scale = int(Game.settings.get("pixel_scale", 0))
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
	var k := 1.0 if vis <= 0.0 else maxf(1.0, float(root.size.y) / vis)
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


## Integer shrink of the 3D picture, in screen pixels (1 = native).
func current_scale() -> int:
	if pixel_scale > 0:
		return pixel_scale
	if target_lines <= 0:
		return 1
	var h := get_viewport().get_visible_rect().size.y * _k
	return maxi(1, roundi(h / float(target_lines)))


## World-to-HUD factor: one 3D viewport pixel in HUD canvas units.
func hud_scale() -> float:
	return float(current_scale()) / _k


## Reads the picture setting: internal height, texture filtering and grade dither.
func apply_picture() -> void:
	var p := clampi(int(Game.settings.get("picture", 3)), 0, PICTURE_LINES.size() - 1)
	target_lines = PICTURE_LINES[p]
	var classic := p == 0
	RenderingServer.global_shader_parameter_set("bb_smooth", 0.0 if classic else 1.0)
	# Edges at native res (Daniel 2026-12-07: stair-stepped window seals and arch edges):
	# MSAA 4x on every picture but Clássico, plus FXAA for alpha-tested and shader-drawn edges.
	if viewport:
		viewport.msaa_3d = Viewport.MSAA_DISABLED if classic else Viewport.MSAA_4X
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if classic else Viewport.SCREEN_SPACE_AA_FXAA
	if container:
		(container.material as ShaderMaterial).set_shader_parameter("classic", classic)
		(container.material as ShaderMaterial).set_shader_parameter("dither", clampi(int(Game.settings.get("dither", 0)), 0, 2))
		_apply_scale()


func _apply_scale() -> void:
	_k = GameRoot.native_fit(container)
	var s := current_scale()
	container.stretch_shrink = s
	var win := get_viewport().get_visible_rect().size * _k
	RenderingServer.global_shader_parameter_set("bb_res", win / float(s))


func _apply_dial() -> void:
	RenderingServer.global_shader_parameter_set("bb_snap", 1.0 if ps1_dial else 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pixel_scale_cycle"):
		pixel_scale = (pixel_scale + 1) % 5
		Game.settings.pixel_scale = pixel_scale
		_apply_scale()
	elif event.is_action_pressed("ps1_dial"):
		ps1_dial = not ps1_dial
		_apply_dial()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F5:
		# Art direction preview: cycle today's picture / Kodachrome 74 / Gibi pulp, remembered.
		var n := (int(Game.settings.get("look", 0)) + 1) % 3
		Game.settings["look"] = n
		Game.save_settings()
		set_look(n)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F12:
		# Clássico and back: the 360-line dithered picture of the first builds, one key away.
		var cur := int(Game.settings.get("picture", 3))
		if cur == 0:
			Game.settings["picture"] = int(Game.settings.get("picture_last", 3))
		else:
			Game.settings["picture_last"] = cur
			Game.settings["picture"] = 0
		Game.settings["pixel_scale"] = 0
		pixel_scale = 0
		Game.save_settings()
		apply_picture()


func internal_resolution() -> Vector2:
	return get_viewport().get_visible_rect().size * _k / float(current_scale())


## Art direction sample: 0 today's picture, 1 Kodachrome 74, 2 Gibi pulp.
func set_look(n: int) -> void:
	(container.material as ShaderMaterial).set_shader_parameter("look", n)
