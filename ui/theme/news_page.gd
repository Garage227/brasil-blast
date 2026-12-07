class_name DossieNews
extends Control
## A 70s front page (Dossiê layer). Fields: jornal, data, manchete, sub, texto, rodape,
## foto (censura | none | res:// path), preco. Masthead and headline in a fat newspaper face,
## copy in typewriter, the photo through a halftone screen.

var fields := {}
var _photo: TextureRect


func _ready() -> void:
	resized.connect(_layout)
	_layout()


func _photo_rect() -> Rect2:
	var w := size.x
	var top := _head_bottom() + 6.0 * size.y / 560.0
	return Rect2(Vector2(w * 0.04, top), Vector2(w * 0.52, maxf(60.0, size.y * 0.90 - top)))


## Where the headline block ends, measured the way _draw sets it.
func _head_bottom() -> float:
	var k := size.y / 560.0
	var w := size.x
	var mast := UIStyle.font("paper")
	var y := 70.0 * k + 16 * k + 20 * k + 8 * k + 52 * k
	y += _lines(mast, str(fields.get("manchete", "")).to_upper(), w * 0.92, int(44 * k)) * 48 * k + 2 * k
	if fields.has("sub"):
		y += _lines(mast, str(fields.sub).to_upper(), w * 0.92, int(24 * k)) * 28 * k + 6 * k
	return y - 30 * k


func _lines(f: Font, text: String, width: float, fs: int) -> int:
	var n := 0
	for p in text.split("\\n"):
		var line := ""
		for word in p.split(" ", false):
			var test := word if line == "" else line + " " + word
			if f.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width and line != "":
				n += 1
				line = word
			else:
				line = test
		if line != "":
			n += 1
	return n


func _layout() -> void:
	var foto := str(fields.get("foto", "none"))
	if foto != "none" and foto != "censura" and ResourceLoader.exists(foto):
		if _photo == null:
			_photo = UIDossie.photo(load(foto))
			add_child(_photo)
		var r := _photo_rect()
		_photo.position = r.position
		_photo.size = r.size
	queue_redraw()


func _draw() -> void:
	var paper := UIDossie.PAPER
	var ink := UIDossie.INK
	var w := size.x
	var k := size.y / 560.0
	draw_rect(Rect2(Vector2(8, 10) * k, size), Color(0, 0, 0, 0.45))
	draw_rect(Rect2(Vector2.ZERO, size), paper)
	var mast := UIStyle.font("paper")
	var typ := UIStyle.font("type")
	var y := 70.0 * k
	draw_string(mast, Vector2(0, y), str(fields.get("jornal", "A Notícia")), HORIZONTAL_ALIGNMENT_CENTER, w, int(62 * k), ink)
	y += 16 * k
	draw_line(Vector2(w * 0.04, y), Vector2(w * 0.96, y), ink, 3.0 * k)
	y += 20 * k
	draw_string(typ, Vector2(w * 0.04, y), str(fields.get("data", "Rio de Janeiro, 1974")).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, w * 0.7, int(13 * k), ink)
	draw_string(typ, Vector2(0, y), str(fields.get("preco", "Cr$ 1,00")), HORIZONTAL_ALIGNMENT_RIGHT, w * 0.96, int(13 * k), ink)
	y += 8 * k
	draw_line(Vector2(w * 0.04, y), Vector2(w * 0.96, y), ink, 1.0 * k)
	y += 52 * k
	y = UIDossie.para(self, mast, str(fields.get("manchete", "")).to_upper(), Vector2(w * 0.04, y), w * 0.92, int(44 * k), ink, 48 * k, HORIZONTAL_ALIGNMENT_CENTER) + 2 * k
	if fields.has("sub"):
		y = UIDossie.para(self, mast, str(fields.sub).to_upper(), Vector2(w * 0.04, y), w * 0.92, int(24 * k), UIDossie.INK_SOFT, 28 * k, HORIZONTAL_ALIGNMENT_CENTER) + 6 * k
	var foto := str(fields.get("foto", "none"))
	if foto != "none":
		var ph := _photo_rect()
		if foto == "censura":
			draw_rect(ph, paper.darkened(0.06))
			draw_rect(ph, ink, false, 1.0)
			UIDossie.stamp(self, ph.get_center(), "CENSURADO", int(34 * k), -10.0)
		elif _photo == null:
			draw_rect(ph, Color(0.45, 0.43, 0.40))
		draw_rect(ph, ink, false, 1.0)
		UIDossie.para(self, typ, str(fields.get("texto", "")), Vector2(ph.end.x + w * 0.03, ph.position.y + 14 * k), w * 0.96 - ph.end.x - w * 0.03, int(14 * k), ink, 19 * k)
		UIDossie.para(self, typ, str(fields.get("rodape", "")), Vector2(w * 0.04, ph.end.y + 22 * k), w * 0.92, int(13 * k), ink, 17 * k)
	else:
		UIDossie.para(self, typ, str(fields.get("texto", "")), Vector2(w * 0.04, y + 10 * k), w * 0.92, int(15 * k), ink, 21 * k)
