class_name DossieReceipt
extends Control
## The oficina's receipt clipped to the front page: lines in typewriter, costs in red, a total
## and a PAGO stamp. lines: [[label, value text, positive]]

var lines: Array = []
var total := ""
var extra: Array[String] = []


func _draw() -> void:
	var k := size.y / 560.0
	draw_rect(Rect2(Vector2(6, 8) * k, size), Color(0, 0, 0, 0.4))
	draw_rect(Rect2(Vector2.ZERO, size), UIDossie.RECEIPT)
	var f := UIStyle.font("type")
	var fb := UIStyle.font("type_bold")
	var w := size.x
	var x0 := 22.0 * k
	var y := 54.0 * k
	draw_string(UIStyle.font("stamp"), Vector2(0, y), "RECIBO", HORIZONTAL_ALIGNMENT_CENTER, w, int(30 * k), UIDossie.INK)
	y += 46 * k
	for l in lines:
		draw_string(f, Vector2(x0, y), str(l[0]), HORIZONTAL_ALIGNMENT_LEFT, w * 0.6, int(15 * k), UIDossie.INK)
		draw_string(fb, Vector2(0, y), str(l[1]), HORIZONTAL_ALIGNMENT_RIGHT, w - x0, int(15 * k), UIDossie.INK if l[2] else UIDossie.STAMP)
		y += 30 * k
	y += 4 * k
	var dx := x0
	while dx < w - x0:
		draw_line(Vector2(dx, y), Vector2(dx + 6 * k, y), UIDossie.INK, 1.0)
		dx += 11 * k
	y += 36 * k
	draw_string(UIStyle.font("stamp"), Vector2(x0, y), "TOTAL", HORIZONTAL_ALIGNMENT_LEFT, -1, int(22 * k), UIDossie.INK)
	draw_string(fb, Vector2(0, y), total, HORIZONTAL_ALIGNMENT_RIGHT, w - x0, int(22 * k), UIDossie.INK)
	y += 40 * k
	for e in extra:
		draw_string(f, Vector2(x0, y), e, HORIZONTAL_ALIGNMENT_LEFT, w - x0 * 2, int(14 * k), UIDossie.INK)
		y += 24 * k
	UIDossie.stamp(self, Vector2(w * 0.42, size.y - 70 * k), "PAGO", int(48 * k), -9.0)
