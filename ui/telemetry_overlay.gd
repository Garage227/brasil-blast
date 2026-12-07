class_name TelemetryOverlay
extends CanvasLayer
## F3 overlay: per-wheel load, compression, slip angle, slip ratio, grip share;
## speed, rpm, gear; lateral and longitudinal g; a 10 s graph strip; zone results.
## A small speedo / tach line stays on screen when the overlay is off.

@export var vehicle: BBVehicle
var track: TestTrack
var show_full := true

var _hud: Label
var _panel: Label
var _graph: Control
var _hist_speed := PackedFloat32Array()
var _hist_lat := PackedFloat32Array()
var _hist_long := PackedFloat32Array()
const HIST := 600  # 10 s at 60 samples/s
var _sample_acc := 0.0


func _ready() -> void:
	layer = 10
	var font_mono := SystemFont.new()
	font_mono.font_names = PackedStringArray(["DejaVu Sans Mono", "Consolas", "Courier New", "monospace"])
	_hud = Label.new()
	_hud.position = Vector2(16, 650)
	_hud.add_theme_font_override("font", font_mono)
	_hud.add_theme_font_size_override("font_size", 22)
	_hud.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	_hud.add_theme_color_override("font_outline_color", Color.BLACK)
	_hud.add_theme_constant_override("outline_size", 6)
	_hud.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	add_child(_hud)
	_panel = Label.new()
	_panel.position = Vector2(12, 10)
	_panel.add_theme_font_override("font", font_mono)
	_panel.add_theme_font_size_override("font_size", 14)
	_panel.add_theme_color_override("font_color", Color(0.9, 1.0, 0.9))
	_panel.add_theme_color_override("font_outline_color", Color.BLACK)
	_panel.add_theme_constant_override("outline_size", 4)
	add_child(_panel)
	_graph = Control.new()
	_graph.position = Vector2(820, 10)
	_graph.size = Vector2(448, 150)
	_graph.draw.connect(_draw_graph)
	add_child(_graph)
	_hist_speed.resize(HIST)
	_hist_lat.resize(HIST)
	_hist_long.resize(HIST)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("telemetry_toggle"):
		show_full = not show_full


func _process(delta: float) -> void:
	if vehicle == null:
		return
	var v := vehicle
	var gear_s := "R" if v.gear == -1 else ("N" if v.gear == 0 else str(v.gear))
	_hud.text = "%3d km/h   %4d rpm   %s%s" % [absi(roundi(v.kmh())), roundi(v.engine_rpm), gear_s, "  M" if v.manual_gearbox else ""]
	_panel.visible = show_full
	_graph.visible = show_full
	_sample_acc += delta
	while _sample_acc >= 1.0 / 60.0:
		_sample_acc -= 1.0 / 60.0
		_push(_hist_speed, v.kmh())
		_push(_hist_lat, v.g_lateral)
		_push(_hist_long, v.g_longitudinal)
	if not show_full:
		return
	var lines := PackedStringArray()
	lines.append("BRASIL BLAST test track  F3 F4 tune F6 state F7 wet F8 px F9 time F10 PS1")
	var zone_name: String = TestTrack.ZONE_NAMES[track.current_zone] if track else ""
	var root := get_parent() as GameRoot
	var px := "%dx%d" % [root.internal_resolution().x, root.internal_resolution().y] if root else "native"
	lines.append("zone %d %-13s car %-8s %s %s  render %s%s  fps %d" % [track.current_zone if track else 0, zone_name, track.car_state_name() if track else "", "WET" if (track and track.wet) else "dry", track.time_of_day if track else "", px, " PS1" if (root and root.ps1_dial) else "", Engine.get_frames_per_second()])
	lines.append("speed %6.1f km/h  rpm %5d  gear %s  thr %.2f brk %.2f str %+.2f hb %s" % [v.kmh(), v.engine_rpm, gear_s, v.throttle_input, v.brake_input, v.steer_input, "ON" if v.handbrake_input else "--"])
	lines.append("g lat %+.2f  long %+.2f   body slip %+5.1f°  steer %+5.1f°  mass %d kg" % [v.g_lateral, v.g_longitudinal, v.body_slip_deg, rad_to_deg(v.steer_angle), roundi(v.mass)])
	lines.append("")
	lines.append("wheel  load N  comp m  slip°   ratio   grip  surf     cond")
	for w in v.wheels:
		lines.append("%-4s %7d  %5.3f  %+6.1f  %+6.2f  %4.2f  %-7s %3d%%" % [w.id.to_upper(), roundi(w.load), w.compression, w.slip_angle, w.slip_ratio, w.grip_share, w.surface_name if w.grounded else "AIR", roundi(v.condition["tyre_" + w.id])])
	if track and track.logger:
		var lg := track.logger
		lines.append("")
		lines.append("0-100 %s s (best %s)   100-0 %s m (best %s)   top %.0f km/h   sust lat %.2f g" % [
			_f(lg.zero_100, "%.2f"), _f(lg.best_zero_100, "%.2f"), _f(lg.brake_dist, "%.1f"), _f(lg.best_brake, "%.1f"), lg.top_kmh, lg.sustained_lat_g])
		lines.append("targets: 0-100 9.0±0.5 s | top 180±5 | 100-0 42±3 m | skidpad 0.85±0.05 g")
		if lg.active_zone > 0:
			lines.append("timing zone %d ..." % lg.active_zone)
		if lg.last_result != "":
			lines.append("last: " + lg.last_result)
	_panel.text = "\n".join(lines)
	_graph.queue_redraw()


func _f(v: float, fmt: String) -> String:
	return "--" if v < 0.0 else fmt % v


func _push(arr: PackedFloat32Array, value: float) -> void:
	for i in range(0, HIST - 1):
		arr[i] = arr[i + 1]
	arr[HIST - 1] = value


func _draw_graph() -> void:
	var s := _graph.size
	_graph.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.55))
	_graph.draw_line(Vector2(0, s.y * 0.5), Vector2(s.x, s.y * 0.5), Color(1, 1, 1, 0.2))
	_plot(_hist_speed, 200.0, Color(1.0, 0.85, 0.3), false)
	_plot(_hist_lat, 1.2, Color(0.4, 0.9, 1.0), true)
	_plot(_hist_long, 1.2, Color(1.0, 0.4, 0.4), true)
	var font := ThemeDB.fallback_font
	_graph.draw_string(font, Vector2(6, 14), "10 s   speed (0-200)   lat g   long g (±1.2)", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.8))


func _plot(arr: PackedFloat32Array, scale_v: float, col: Color, centred: bool) -> void:
	var s := _graph.size
	var pts := PackedVector2Array()
	var step := 4
	for i in range(0, HIST, step):
		var x := s.x * i / float(HIST - 1)
		var n := arr[i] / scale_v
		var y := s.y * (0.5 - n * 0.5) if centred else s.y * (1.0 - clampf(n, 0.0, 1.0))
		pts.append(Vector2(x, clampf(y, 0.0, s.y)))
	_graph.draw_polyline(pts, col, 1.5)
