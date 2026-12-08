class_name Newspaper
extends Control
## Debrief, Dossiê layer: after a landmark job, a pega or the finale the job makes the evening
## paper. Front page left, the oficina's receipt clipped over its right edge, on the desk.
## Accept / click / cancel puts it away and shows the Faixa debrief under it.
## Headlines are placeholders until Daniel writes the story (roteiro "news" beats override them).

signal closed

const HEAD := {
	"timed": "Fastback laranja corta o trânsito %s",
	"intercept": "Carga destruída %s",
	"escort": "Comboio chega inteiro %s",
	"getaway": "Fuga espetacular %s",
	"ambush": "Emboscada termina em sucata %s",
	"pega": "Pega de madrugada %s: o documento mudou de dono",
	"pancadaria": "Pancadaria de lata %s",
	"helicoptero": "Helicóptero abatido %s",
}
const WHERE := {"aterro": "no Aterro", "lapa": "na Lapa", "copacabana": "em Copacabana", "porto": "no Porto",
	"santa_teresa": "em Santa Teresa", "ponte": "na Ponte", "niemeyer": "na Niemeyer", "niteroi": "em Niterói"}
const PHOTO := {"lapa": "res://art/extras/postal_arcos.jpg", "aterro": "res://art/extras/postal_mam.jpg",
	"porto": "res://art/extras/postal_maua.jpg"}
const DAYS := ["Segunda-feira", "Terça-feira", "Quarta-feira", "Quinta-feira", "Sexta-feira", "Sábado", "Domingo"]

var def: MissionDef
var result := {}
var lines: Array = []
var delta := 0


static func show_over(parent: Node, d: MissionDef, r: Dictionary, money_lines: Array, cash_delta: int, on_done: Callable) -> Newspaper:
	var layer := CanvasLayer.new()
	layer.layer = 30
	parent.add_child(layer)
	var n := Newspaper.new()
	n.def = d
	n.result = r
	n.lines = money_lines
	n.delta = cash_delta
	n.closed.connect(func():
		layer.queue_free()
		if on_done.is_valid():
			on_done.call())
	layer.add_child(n)
	return n


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UIStyle.theme()
	var desk := ColorRect.new()
	desk.color = UIDossie.DESK
	desk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(desk)
	var where: String = WHERE.get(def.district, "no Rio")
	var head: String = ("O Major caiu" if def.final else HEAD.get(def.type, "Confusão %s") % where)
	var page := DossieNews.new()
	page.fields = {
		"jornal": "A Notícia",
		"data": "Rio de Janeiro · %s · edição da tarde" % DAYS[(Game.day + 1) % 7],
		"manchete": head,
		"sub": def.title,
		"texto": str(result.get("reason", "")) + "\\nTestemunhas falam de um fastback laranja. A polícia não comenta.",
		"rodape": "Continua na página 7.",
		"foto": PHOTO.get(def.district, "censura"),
	}
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.anchor_left = 0.06
	page.anchor_right = 0.62
	page.anchor_top = 0.05
	page.anchor_bottom = 0.92
	page.rotation = deg_to_rad(-1.2)
	add_child(page)
	var rc := DossieReceipt.new()
	for l in lines:
		rc.lines.append([l[0], str(l[1]).replace("Cr$ ", ""), l[2]])
	rc.total = ("- " if delta < 0 else "") + Game.money(absi(delta))
	for s in result.get("salvage", []):
		rc.extra.append("Peça: %s T%d" % [Game.SLOT_NAMES[s.slot], s.tier])
	rc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rc.anchor_left = 0.645
	rc.anchor_right = 0.90
	rc.anchor_top = 0.18
	rc.anchor_bottom = 0.88
	rc.rotation = deg_to_rad(1.8)
	add_child(rc)
	var foot := UIStyle.prompts([["ui_accept", "Continuar"]], 14)
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	foot.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	foot.offset_right = -32
	foot.offset_bottom = -18
	add_child(foot)
	Sfx.ui("tape_eject", -14.0)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.3)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.pressed):
		get_viewport().set_input_as_handled()
		set_process_input(false)
		closed.emit()
