class_name UIDossie
extends RefCounted
## DOSSIÊ: the story layer's look (approved with Faixa, 2026-12-06). Newsprint, typed files,
## receipts and rubber stamps; used by cutscene news pages and title cards, the debrief's front
## page for landmark jobs, pegas and the finale, and the Extras dossiers.

const PAPER := Color(0.92, 0.89, 0.80)
const MANILA := Color(0.84, 0.74, 0.52)
const RECEIPT := Color(0.96, 0.94, 0.88)
const INK := Color(0.10, 0.09, 0.08)
const INK_SOFT := Color(0.25, 0.22, 0.20)
const STAMP := Color(0.72, 0.12, 0.10)
const DESK := Color(0.17, 0.14, 0.11)

static var _halftone: ShaderMaterial


static func halftone() -> ShaderMaterial:
	if _halftone == null:
		_halftone = ShaderMaterial.new()
		_halftone.shader = load("res://render/halftone.gdshader")
	return _halftone


## A photo printed in the paper: the picture through the halftone screen.
static func photo(tex: Texture2D) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.material = halftone()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Word-wrapped text drawn onto a canvas item; returns the y after the last line.
static func para(ci: CanvasItem, f: Font, text: String, at: Vector2, width: float, fs: int, col: Color, lh: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	var y := at.y
	for p in text.split("\\n"):
		var line := ""
		for word in p.split(" ", false):
			var test := word if line == "" else line + " " + word
			if f.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width and line != "":
				ci.draw_string(f, Vector2(at.x, y), line, align, width, fs, col)
				y += lh
				line = word
			else:
				line = test
		if line != "":
			ci.draw_string(f, Vector2(at.x, y), line, align, width, fs, col)
			y += lh
	return y


## A rubber stamp: double-ruled box, caps, at an angle, a bit worn.
static func stamp(ci: CanvasItem, centre: Vector2, text: String, fs: int, angle_deg := -8.0, col := STAMP) -> void:
	var f := UIStyle.font("stamp")
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var r := Rect2(Vector2(-tw * 0.5 - fs * 0.4, -fs * 0.75), Vector2(tw + fs * 0.8, fs * 1.25))
	ci.draw_set_transform(centre, deg_to_rad(angle_deg))
	var c := Color(col, 0.85)
	ci.draw_rect(r, c, false, maxf(2.0, fs * 0.07))
	ci.draw_rect(r.grow(-fs * 0.12), c, false, maxf(1.0, fs * 0.035))
	ci.draw_string(f, Vector2(-tw * 0.5, fs * 0.32), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
	ci.draw_set_transform(Vector2.ZERO)
