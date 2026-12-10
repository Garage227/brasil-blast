extends Control
## The garage's eight driving words as bars (named-part garage, 2026-12-10): what the car is now,
## and, while a part is hovered, a ghost of what it would be (green gains, red losses; more weight
## is a loss). Values come from Game.loadout_stats() -> Parts.stats().

const Parts := preload("res://core/parts.gd")
const COLS := 2
const ROW_H := 30.0

var base := {}
var ghost := {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(560, ROW_H * ceili(Parts.STAT_KEYS.size() / float(COLS)) + 6.0)


func set_values(now: Dictionary, preview := {}) -> void:
	base = now
	ghost = preview
	queue_redraw()


func _draw() -> void:
	if base.is_empty():
		return
	var font := UIStyle.font("body")
	var fs := UIStyle.px(13)
	var col_w := size.x / COLS
	var rows := ceili(Parts.STAT_KEYS.size() / float(COLS))
	for i in Parts.STAT_KEYS.size():
		var k: String = Parts.STAT_KEYS[i]
		var cx := (i / rows) * col_w
		var y := (i % rows) * ROW_H
		var label_w := col_w * 0.30
		var bar_w := col_w * 0.42
		var x0 := cx + label_w
		draw_string(font, Vector2(cx, y + 18), str(Parts.STAT_NAMES[k]), HORIZONTAL_ALIGNMENT_LEFT, label_w - 6, fs, UIStyle.TEXT)
		draw_rect(Rect2(x0, y + 9, bar_w, 9), UIStyle.PANEL_HI)
		var v := float(base.get(k, 0.0))
		var g := float(ghost.get(k, v)) if not ghost.is_empty() else v
		var lo := minf(v, g)
		draw_rect(Rect2(x0, y + 9, bar_w * lo, 9), UIStyle.DIM)
		if absf(g - v) > 0.004:
			var better := (g > v) != (k == "weight")
			var c := UIStyle.GOOD if better else UIStyle.BAD
			draw_rect(Rect2(x0 + bar_w * lo, y + 9, bar_w * absf(g - v), 9), c)
		var raw: Dictionary = (ghost if not ghost.is_empty() else base).get("raw", {})
		if raw.has(k):
			var txt := Parts.stat_text(k, float(raw[k]))
			var tc := UIStyle.DIM
			if not ghost.is_empty() and absf(g - v) > 0.004:
				tc = UIStyle.GOOD if ((g > v) != (k == "weight")) else UIStyle.BAD
			draw_string(font, Vector2(x0 + bar_w + 8, y + 18), txt, HORIZONTAL_ALIGNMENT_LEFT, col_w - label_w - bar_w - 10, UIStyle.px(12), tc)
