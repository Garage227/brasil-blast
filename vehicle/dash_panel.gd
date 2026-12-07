class_name DashPanel
extends Node3D
## The bolted-on armament panel on top of the dash, right of centre (the I'76 idea of reading the
## car's state off the dashboard rather than a floating HUD): the armour diagram by facing and a
## compass with the heading. The weapon list is on the HUD only. Drawn into a small SubViewport and shown on a
## tilted plate angled toward the driver's eye. Cockpit layer only.

const SIZE := Vector2i(384, 144)
const AMBER := Color(1.0, 0.72, 0.25)
const DIM := Color(0.55, 0.42, 0.22)
const FACE := Color(0.035, 0.03, 0.025)

var vehicle: BBVehicle
var layer_mask := 4
var _vp: SubViewport
var _draw: Control
var _ws: WeaponSystem
var _t := 0.0


func _ready() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.disable_3d = true
	add_child(_vp)
	_draw = Control.new()
	_draw.size = Vector2(SIZE)
	_draw.draw.connect(_paint)
	_vp.add_child(_draw)
	var q := QuadMesh.new()
	q.size = Vector2(0.30, 0.1125)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_texture = _vp.get_texture()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.emission_enabled = true
	m.emission_texture = _vp.get_texture()
	m.emission_energy_multiplier = 0.55
	m.roughness = 0.6
	mi.material_override = m
	mi.layers = layer_mask
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _process(delta: float) -> void:
	_t += delta
	if _t >= 0.1:   # ten redraws a second is plenty for a gauge panel
		_t = 0.0
		_draw.queue_redraw()


func _weapons() -> WeaponSystem:
	if _ws and is_instance_valid(_ws):
		return _ws
	if vehicle:
		for c in vehicle.get_children():
			if c is WeaponSystem:
				_ws = c
				return _ws
	return null


static func _col(f: float) -> Color:
	if f <= 0.0:
		return Color(0.2, 0.2, 0.2)
	return Color(0.9, 0.18, 0.1).lerp(Color(0.35, 0.85, 0.3), clampf(f / 100.0, 0.0, 1.0))


func _paint() -> void:
	var font := ThemeDB.fallback_font
	_draw.draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE)), FACE)
	_draw.draw_rect(Rect2(Vector2(3, 3), Vector2(SIZE) - Vector2(6, 6)), Color(0.45, 0.42, 0.38), false, 2.0)
	if vehicle == null:
		return
	# Armour diagram: the car from above, one bar per facing, roof in the middle.
	var c: Dictionary = vehicle.condition
	var o := Vector2(14, 16)
	var w := 46.0
	var h := 84.0
	var t := 7.0
	_draw.draw_rect(Rect2(o, Vector2(w, t)), _col(c.get("armour_front", 100.0)))
	_draw.draw_rect(Rect2(o + Vector2(0, h - t), Vector2(w, t)), _col(c.get("armour_rear", 100.0)))
	_draw.draw_rect(Rect2(o + Vector2(0, t), Vector2(t, h - 2 * t)), _col(c.get("armour_left", 100.0)))
	_draw.draw_rect(Rect2(o + Vector2(w - t, t), Vector2(t, h - 2 * t)), _col(c.get("armour_right", 100.0)))
	_draw.draw_rect(Rect2(o + Vector2(w * 0.3, h * 0.32), Vector2(w * 0.4, h * 0.3)), _col(c.get("armour_top", 100.0)))
	_draw.draw_string(font, o + Vector2(-2, h + 22), "CHASSI %d" % int(c.get("chassis", 100.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, _col(c.get("chassis", 100.0)))
	# The weapon list lives on the HUD only (one list, with its buttons): the plate keeps the
	# armour and a big compass, the heading in figures over the strip.
	var fh := -vehicle.global_transform.basis.z
	var hd := int(round(fposmod(rad_to_deg(atan2(fh.x, -fh.z)), 360.0))) % 360
	_draw.draw_string(font, Vector2(86, 72), "RUMO", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, DIM)
	_draw.draw_string(font, Vector2(150, 78), "%03d°" % hd, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, AMBER)
	# Compass strip along the bottom: heading under the centre tick.
	var f := -vehicle.global_transform.basis.z
	var hdg := fposmod(rad_to_deg(atan2(f.x, -f.z)), 360.0)
	var strip := Rect2(Vector2(86, SIZE.y - 30), Vector2(280, 22))
	_draw.draw_rect(strip, Color(0.12, 0.10, 0.08))
	var names := {0: "N", 45: "NE", 90: "L", 135: "SE", 180: "S", 225: "SO", 270: "O", 315: "NO"}
	for a in range(0, 360, 15):
		var d := wrapf(float(a) - hdg, -180.0, 180.0)
		if absf(d) > 60.0:
			continue
		var x := strip.position.x + strip.size.x * 0.5 + d / 60.0 * strip.size.x * 0.5
		if names.has(a):
			_draw.draw_string(font, Vector2(x - 12, strip.end.y - 5), names[a], HORIZONTAL_ALIGNMENT_CENTER, 24, 14, AMBER)
		else:
			_draw.draw_line(Vector2(x, strip.position.y + 4), Vector2(x, strip.position.y + 9), DIM, 1.0)
	var cx := strip.position.x + strip.size.x * 0.5
	_draw.draw_line(Vector2(cx, strip.position.y - 3), Vector2(cx, strip.end.y + 1), Color(0.95, 0.25, 0.15), 2.0)
