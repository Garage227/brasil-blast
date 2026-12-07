class_name RouteMap
extends Control
## The job card's little map: the district path, start (yellow) and finish (green), Faixa style.

var district_id := "aterro"
var start_frac := 0.03


func _draw() -> void:
	var pts := District.path_preview(district_id)
	draw_rect(Rect2(Vector2.ZERO, size), Color("121214"))
	if district_id == "aterro":
		draw_rect(Rect2(Vector2(size.x * 0.62, 0), Vector2(size.x * 0.38, size.y)), Color("0d1a22"))
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	r = r.grow(60.0)
	var sc := minf(size.x / r.size.x, size.y / r.size.y)
	var off := (size - r.size * sc) * 0.5
	var pl := PackedVector2Array()
	for p in pts:
		pl.append(off + (p - r.position) * sc)
	draw_polyline(pl, Color(0, 0, 0, 0.6), 8.0)
	draw_polyline(pl, UIStyle.ORANGE, 4.0)
	var f := UIStyle.font("head")
	draw_circle(pl[0], 6.0, UIStyle.YELLOW)
	draw_circle(pl[pl.size() - 1], 6.0, UIStyle.GOOD)
	draw_string(f, pl[0] + Vector2(10, 5), "SAÍDA", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIStyle.YELLOW)
	draw_string(f, pl[pl.size() - 1] + Vector2(10, 5), "TÚNEL" if district_id == "aterro" else "GALPÃO", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIStyle.GOOD)
	draw_rect(Rect2(Vector2.ZERO, size), UIStyle.LINE, false, 1.0)
