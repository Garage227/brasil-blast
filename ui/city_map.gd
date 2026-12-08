class_name CityMap
extends Control
## Hub map tab: a stylised Rio with the corridor districts. Open jobs light a route yellow
## and carry a count tag; the selected job's district is drawn thicker.

var counts := {}
var selected := ""

const COAST := [Vector2(0.0, 0.62), Vector2(0.18, 0.66), Vector2(0.30, 0.70), Vector2(0.42, 0.74), Vector2(0.50, 0.80), Vector2(0.58, 0.83),
	Vector2(0.64, 0.80), Vector2(0.70, 0.86), Vector2(0.76, 0.84), Vector2(0.80, 0.74), Vector2(0.78, 0.66), Vector2(0.74, 0.62),
	Vector2(0.70, 0.56), Vector2(0.67, 0.48), Vector2(0.64, 0.40), Vector2(0.62, 0.32), Vector2(0.58, 0.24), Vector2(0.56, 0.12), Vector2(0.60, 0.0)]
const ROUTES := {
	"porto": [Vector2(0.05, 0.22), Vector2(0.25, 0.25), Vector2(0.45, 0.24), Vector2(0.56, 0.27)],
	"aterro": [Vector2(0.58, 0.40), Vector2(0.63, 0.52), Vector2(0.68, 0.62), Vector2(0.70, 0.72)],
	"lapa": [Vector2(0.52, 0.34), Vector2(0.56, 0.38), Vector2(0.58, 0.42)],
	"copacabana": [Vector2(0.62, 0.80), Vector2(0.68, 0.84), Vector2(0.74, 0.82)],
	"santa_teresa": [Vector2(0.50, 0.40), Vector2(0.46, 0.46), Vector2(0.48, 0.52)],
	"ponte": [Vector2(0.58, 0.20), Vector2(0.72, 0.22), Vector2(0.86, 0.28)],
	"niemeyer": [Vector2(0.48, 0.90), Vector2(0.40, 0.93), Vector2(0.31, 0.91)],
	"niteroi": [Vector2(0.90, 0.36), Vector2(0.92, 0.46), Vector2(0.90, 0.56)],
}
const OFICINA := Vector2(0.36, 0.36)


func _ready() -> void:
	resized.connect(queue_redraw)
	custom_minimum_size = Vector2(480, 320)


func _draw() -> void:
	var m := Rect2(Vector2.ZERO, size)
	var land := Color("232327")
	var water := Color("121214")
	draw_rect(m, water)
	var poly := PackedVector2Array()
	for p in COAST:
		poly.append(m.position + p * m.size)
	poly.append(m.position)
	draw_colored_polygon(poly, land)
	draw_colored_polygon(PackedVector2Array([_p(Vector2(0.86, 0.0)), _p(Vector2(1.0, 0.0)), _p(Vector2(1.0, 0.9)),
		_p(Vector2(0.92, 0.72)), _p(Vector2(0.88, 0.5)), _p(Vector2(0.84, 0.3))]), land)
	# faint grid
	var step := size.y / 18.0
	var x := 0.0
	while x < size.x:
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(1, 1, 1, 0.03), 1)
		x += step
	var y := 0.0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(1, 1, 1, 0.03), 1)
		y += step
	var hs := size.y / 24.0
	for h in [Vector2(0.50, 0.58), Vector2(0.44, 0.50), Vector2(0.73, 0.74), Vector2(0.30, 0.48)]:
		var hc := _p(h)
		draw_colored_polygon(PackedVector2Array([hc + Vector2(-hs * 1.4, hs * 0.8), hc + Vector2(0, -hs), hc + Vector2(hs * 1.4, hs * 0.8)]), land.darkened(0.3))
	var f := UIStyle.font("head")
	var fs := clampi(int(size.y / 30.0), 13, 26)
	var lw := maxf(3.0, size.y / 110.0)
	# quiet routes first, live ones on top
	for pass_live in [false, true]:
		for id in ROUTES:
			var n := int(counts.get(id, 0))
			if (n > 0) != pass_live:
				continue
			var pts := PackedVector2Array()
			for p in ROUTES[id]:
				pts.append(_p(p))
			var sel: bool = id == selected
			var col := UIStyle.YELLOW if n > 0 else UIStyle.DIM.darkened(0.35)
			var w := lw * (1.6 if sel else (1.0 if n > 0 else 0.7))
			draw_polyline(pts, Color(0, 0, 0, 0.5), w + 4)
			draw_polyline(pts, col, w)
			if sel:
				draw_polyline(pts, UIStyle.ORANGE, maxf(1.0, w * 0.3))
			var lp: Vector2 = pts[pts.size() / 2] + Vector2(lw * 2, -lw * 2)
			var name := String(District.DISPLAY_NAMES.get(id, id)).to_upper()
			draw_string(f, lp + Vector2(1, 1), name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.7))
			draw_string(f, lp, name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIStyle.TEXT if n > 0 else UIStyle.DIM)
			if n > 0:
				var tw := f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var tag := Rect2(lp + Vector2(tw + 8, -fs * 0.9), Vector2(fs * 1.3, fs * 1.1))
				draw_rect(tag, UIStyle.YELLOW)
				draw_string(f, tag.position + Vector2(0, fs * 0.88), str(n), HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, fs, UIStyle.INK)
	# the oficina pin
	var o := _p(OFICINA)
	var r := lw * 2.2
	draw_colored_polygon(PackedVector2Array([o + Vector2(-r, -r * 2.4), o + Vector2(r, -r * 2.4), o]), UIStyle.RED)
	draw_circle(o + Vector2(0, -r * 2.4), r, UIStyle.RED)
	draw_circle(o + Vector2(0, -r * 2.4), r * 0.45, UIStyle.TEXT)
	draw_string(f, o + Vector2(r * 1.6, -r * 2.0), "OFICINA", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIStyle.TEXT)
	draw_string(UIStyle.font("type"), Vector2(14, size.y - 14), "BAÍA DE GUANABARA", HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(12, fs - 4), Color(1, 1, 1, 0.25))
	# frame with a stripe on top
	draw_rect(m, UIStyle.LINE, false, 2.0)
	var sh := maxf(3.0, size.y / 140.0)
	for i in 3:
		draw_rect(Rect2(0, i * sh, size.x, sh), UIStyle.STRIPE[i])


func _p(v: Vector2) -> Vector2:
	return v * size
