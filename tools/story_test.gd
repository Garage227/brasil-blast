extends Node
## Headless tests for the narrative framework: godot --headless res://tools/story_test.tscn
## Parser, conditions, triggers fired by career state, once-only beats, radio lines, DJ on air,
## choices and save/load of the story state, plus the converted campaign and the arc samples.

var fails := 0
var passes := 0


func _ok(cond: bool, what: String) -> void:
	if cond:
		passes += 1
	else:
		fails += 1
		print("FAIL ", what)


func _ready() -> void:
	Game.save_path = "user://save_story_test.json"
	Game.quick_mode = false
	Game.playtest = false
	Game.reset_new_game()
	_parser()
	_conditions()
	_triggers()
	_radio()
	await _player()
	_save()
	print("STORY TEST: %d ok, %d falha(s)" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _parser() -> void:
	var src := """
# comment
=== a_beat
on: job_won aterro_intercept
if: tier>=2 !x
kind: phone
title: Oi
Seu Dito (bravo) {vo=dito_x}: Fala: garoto.
> Narra.
[set: f1 f2]
? Sim -> s
? {tier>=3} Não
[label: s]
[news]
jornal: J
manchete: M
[/news]
[if: f1 -> s]
=== bad
on: nope
[what: x]
"""
	var r := StoryParser.parse(src, "t")
	_ok(r.beats.size() == 2, "parser: two beats")
	var b: Dictionary = r.beats[0]
	_ok(b.on == "job_won:aterro_intercept", "parser: trigger normalised (%s)" % b.on)
	_ok(b["if"] == ["tier>=2", "!x"], "parser: conditions")
	_ok(b.kind == "phone" and b.title == "Oi" and b.once, "parser: header")
	var line: Dictionary = b.steps[0]
	_ok(line.who == "Seu Dito" and line.mood == "bravo" and line.text == "Fala: garoto." and line.id == "dito_x", "parser: line with mood, vo id, colon in text")
	_ok(b.steps[1].who == "Narrador" and b.steps[1].id == "a_beat_02", "parser: narrator and auto line id")
	var ch: Dictionary = b.steps[3]
	_ok(ch.op == "choice" and ch.options.size() == 2 and ch.options[0].label == "s" and ch.options[1]["if"] == ["tier>=3"], "parser: choice options")
	_ok(b.labels.get("s", -1) == 4, "parser: label index")
	var news: Dictionary = b.steps[5]
	_ok(news.op == "news" and news.fields.get("manchete", "") == "M", "parser: news block")
	_ok(r.errors.size() == 3, "parser: bad trigger and unknown directive reported (%s)" % [r.errors])


func _conditions() -> void:
	Game.reset_new_game()
	Game.tier = 2
	Game.completed_jobs = ["aterro_intercept"]
	Story.set_flag("teste")
	_ok(Story.cond_ok(["tier>=2", "done:aterro_intercept", "teste", "!nada"]), "cond: tier, done, flag, not flag")
	_ok(not Story.cond_ok(["tier>2"]), "cond: tier>2 false")
	Story.choose("bigode_engano", "pegou")
	_ok(Story.cond_ok(["chose:bigode_engano.pegou", "bigode_engano.pegou"]), "cond: choice and its flag")


func _triggers() -> void:
	Story.reload()
	_ok(Story.errors.is_empty(), "roteiro loads without errors (%s)" % [Story.errors.slice(0, 3)])
	_ok(Story.beats.size() > 150, "converted campaign + arc samples loaded (%d)" % Story.beats.size())
	# Replaced beats are out of their trigger.
	_ok(Story.pick("job_won:final_coronel").map(func(b): return b.id) == ["final_major_outro_receita"], "replaces: final outro is the arc's")
	# Chapter cards and rival freeze-frames come before the job intro.
	Game.reset_new_game()
	var ids: Array = Story.pick("job_accept:aterro_pega").map(func(b): return b.id)
	_ok(ids.size() == 2 and ids[0] == "rival_tiao", "priority: freeze-frame first (%s)" % [ids])
	# Once-only.
	Story.mark_seen("rival_tiao")
	_ok(not Story.pick("job_accept:aterro_pega").any(func(b): return b.id == "rival_tiao"), "once: seen beat skipped")
	# Career events queue triggers for the hub.
	Game.reset_new_game()
	Story.queue.clear()
	Game.settle_run({"job": "aterro_pega", "success": true})
	_ok("tier:2" in Story.queue, "tier-up queues tier:2 (%s)" % [Story.queue])
	Game.debt = 2400
	Game.debt_due = Game.day - 1
	Game._debt_day()
	_ok("debt_missed:1" in Story.queue and Game.pending_story.is_empty(), "missed instalment queues the roteiro's call, legacy scene dropped")
	# Hub: the Bigode mix-up call needs tier 2.
	Game.reset_new_game()
	_ok(not Story.has("hub"), "hub: nothing at tier 1")
	Game.tier = 2
	_ok(Story.pick("hub").any(func(b): return b.id == "bigode_engano"), "hub: Bigode call at tier 2")


func _radio() -> void:
	Game.reset_new_game()
	var l := Story.radio_lines("aterro_intercept", "start")
	_ok(l.is_empty() or l[0].has("text"), "radio: start lines shape")
	l = Story.radio_lines("prologo_entrega", "pickup")   # ch1 coleta beats (was "half" on the old timed job)
	_ok(l.size() == 1 and l[0].who == "Seu Dito", "radio: converted line (%s)" % [l])
	# The arc's twin joke only once Bigode thinks Juca is Chico.
	Game.tier = 2
	l = Story.radio_lines("lapa_getaway", "start")
	_ok(not l.any(func(x): return x.id.begins_with("radio_bigode")), "radio: Bigode line hidden without the flag")
	Story.set_flag("bigode_acha_chico")
	l = Story.radio_lines("lapa_getaway", "start")
	_ok(l.any(func(x): return x.id.begins_with("radio_bigode")), "radio: Bigode line with the flag (%s)" % [l.map(func(x): return x.id)])
	l = Story.radio_lines("santa_escolta", "start")
	_ok(not l.any(func(x): return x.id.begins_with("radio_bigode")), "radio: once-only line not repeated")
	# DJ on air: chapter 3 queues Zé Agulha with BR-3.
	Story.on_air.clear()
	Game.tier = 3
	Story.play_many(["chapter:3"], self, func(): pass)
	_ok(Story.on_air.has("dj_nome_no_ar"), "dj: chapter 3 puts the name on air")
	var air := Story.take_on_air()
	_ok(air.station == "suingue" and air.song == "br3" and air.lines.size() == 3, "dj: break content")
	CarRadio.resume()
	CarRadio.story_break(air)
	_ok(CarRadio.on_air(), "dj: radio breaks in")
	CarRadio.suspend()
	_ok(not CarRadio.on_air(), "dj: suspend ends the break")
	for c in get_children():
		if c is CanvasLayer:
			c.queue_free()


func _player() -> void:
	# Play the Bigode call to the end, picking the first option; flags and cash apply.
	Game.reset_new_game()
	Game.tier = 2
	var cash := Game.cash
	var done := [false]
	var p := Story.play_beat("bigode_engano", self, func(): done[0] = true)
	_ok(p != null, "player: created")
	for i in 60:
		await get_tree().process_frame
		if done[0]:
			break
		if p._waiting == "choice":
			p._chose(p.beat.steps[p._pc - 1].options[0])
		elif p._waiting in ["line", "card", "news", "title"]:
			p._advance()
			p._advance()
		elif p._waiting in ["ring", "wait"]:
			p._wait_t = 0.0
	_ok(done[0], "player: finished")
	_ok(Story.flag("bigode_acha_chico") and Game.cash == cash + 800 and Story.choice("bigode_engano") == "pegou", "player: choice, flag and cash applied")
	# Esc skips to the end but still applies flags.
	Game.reset_new_game()
	done[0] = false
	p = Story.play_beat("ponte_gaviao_outro_ferida", self, func(): done[0] = true)
	await get_tree().process_frame
	p._skip()
	await get_tree().process_frame
	_ok(done[0] and Story.flag("chico_ferido"), "player: skip still sets flags")


func _save() -> void:
	Game.reset_new_game()
	Story.set_flag("salvo")
	Story.choose("bigode_engano", "corrigiu")
	Game.save_game()
	Game.reset_new_game()
	_ok(not Story.flag("salvo"), "save: reset clears story")
	Game.load_game()
	_ok(Story.flag("salvo") and Story.choice("bigode_engano") == "corrigiu", "save: story state round-trips")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.save_path))
