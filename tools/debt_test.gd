extends Node
## Seu Dito's tab: instalments, a missed one (interest, call, collector), paying it off.

func _ready() -> void:
	Game.save_path = "user://debt_test.json"
	Game.start_prologue()
	Game.end_prologue()
	var ok := Game.debt == Game.DEBT_START and Game.debt_due == Game.day + Game.DEBT_EVERY
	Game.pending_story = {}
	var job: String = MissionDef.all()[0].id
	for i in 4:
		Game.settle_run({"job": job, "success": false})
	print("after 4 days: debt %d missed %d collector %s story %s" % [Game.debt, Game.debt_missed, Game.debt_collector, Game.pending_story.get("title", "")])
	# The call is either the legacy pending scene or, when the roteiro has a beat for it, the queued
	# debt_missed trigger (the roteiro wins since the narrative framework, 2026-12-06).
	var called: bool = Game.pending_story.get("title", "") != "" or str(Story.queue).contains("debt_missed")
	var grown := int(round(Game.DEBT_START * (1.0 + Game.DEBT_INTEREST)))
	ok = ok and Game.debt_missed == 1 and abs(Game.debt - grown) <= 1 and Game.debt_collector and called
	Game.cash = 20000
	var before := Game.debt
	ok = ok and Game.pay_instalment() and Game.debt == before - Game.INSTALMENT
	ok = ok and Game.pay_instalment(true) and Game.debt == 0 and (Game.pending_story.get("title", "") == "Conta zerada" or str(Story.queue).contains("debt_paid"))
	Game.save_game()
	Game.debt = 99
	Game.load_game()
	ok = ok and Game.debt == 0
	print("DEBT " + ("PASS" if ok else "FAIL"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://debt_test.json"))
	get_tree().quit()
