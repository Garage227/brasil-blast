extends Control
## xvfb-run -a -s "-screen 0 WxHx24" godot --rendering-driver opengl3 --rendering-method gl_compatibility
##   --resolution WxH res://tools/ui_shots.tscn -- --out=DIR [--only=a,b] [--pad=xbox|playstation|nintendo]
## Screenshots of every menu screen for the UI pass. Uses its own save slot.

var out_dir := "user://ui_shots"
var only := ""


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7)
		elif a.begins_with("--pad="):
			GameInput.using_pad = true
			GameInput.pad_style = a.substr(6)
			Game.settings["pad_glyphs"] = a.substr(6)
		elif a.begins_with("--style="):
			UIStyle.apply_style(a.substr(8))
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.settings["auto_res"] = false       # full native frames (the res governor would drop them in a slow cloud render)
	Game.settings["render_scale"] = 1.0
	Game.save_path = "user://save_ui_shots.json"
	Game.reset_new_game()
	Game.cash = 9800
	Game.debt = 2400
	Game.stash.append({"id": "trovao_quatro_bocas", "cond": 72.0, "r": false})
	Game.condition["armour_front"] = 64.0
	await _frames(2)
	var shots := [
		["menu", "u01_title"], ["menu_page", "u01b_menu_campaign", "_campaign_page"], ["menu_page", "u01c_menu_options", "_options_page", "video"], ["menu_page", "u01d_options_audio", "_options_page", "audio"], ["menu_page", "u01e_options_jogo", "_options_page", "jogo"], ["menu_page", "u01f_options_interface", "_options_page", "interface"], ["menu_page", "u01g_options_controles", "_options_page", "controles"], ["hub", "u02_hub_phone", 0], ["hub", "u03_hub_map", 1], ["hub", "u04_hub_garage", 2, "engine"],
		["hub", "u04b_garage_suspension", 2, "suspension"], ["hub", "u04c_garage_gun", 2, "hp:hood"], ["hub", "u04d_garage_repair", 2, "conserto"], ["hub", "u04e_hub_visual", 3],
		["hub", "u05_hub_ferro", 4], ["hub", "u06_hub_radio", 5], ["hub", "u07_hub_extras", 6], ["hub", "u08_hub_options", 7],
		["debrief", "u09_debrief"], ["pause", "u10_pause"], ["pause_menu", "u11_pause_confirm"], ["run", "u12_hud_cockpit", "cockpit"],
		["run", "u13_hud_chase", "chase"], ["news", "u14_debrief_news"], ["filecard", "u15_story_filecard"],
		["dossier", "u16_extras_dossier"],
	]
	for s in shots:
		if only != "" and not Array(only.split(",")).any(func(o): return s[1].begins_with(o)):
			continue
		match s[0]:
			"menu":
				var m: Control = load("res://ui/main_menu.tscn").instantiate()
				add_child(m)
				await _frames(8)
				await _shot(s[1])
				m.queue_free()
			"menu_page":
				var mp: Control = load("res://ui/main_menu.tscn").instantiate()
				add_child(mp)
				await _frames(4)
				if s.size() > 3:
					OptionsPanel.reopen_tab = s[3]      # Options tabs (2026-12-09)
				if s[2] == "_campaign_page":
					mp.call(s[2], 1)
				else:
					mp.call(s[2])
				await _frames(8)
				await _shot(s[1])
				mp.queue_free()
			"hub":
				if s.size() > 3:
					preload("res://ui/loadout_panel.gd").sel = s[3]      # garage slot (named parts, 2026-12-10)
				var h: Control = load("res://ui/hub.tscn").instantiate()
				add_child(h)
				await _frames(3)
				await _skip_story()
				h.tabs.current_tab = s[2]
				await _frames(8)
				await _shot(s[1])
				h.queue_free()
			"debrief":
				Game.last_result = {"job": "aterro_intercept", "success": true, "reason": "As duas peruas viraram sucata.",
					"totalled": false, "bonus": 900, "scrap_cash": 400, "salvage": [{"slot": "gearbox", "tier": 2}],
					"kills": 3, "time": 52.0, "accuracy": 0.38}
				var d: Control = load("res://ui/debrief.tscn").instantiate()
				add_child(d)
				await _frames(6)
				await _skip_story()
				for n in _all(get_tree().root):
					if n is Newspaper:
						n.closed.emit()
				await _frames(6)
				await _shot(s[1])
				d.queue_free()
			"news":
				var d := MissionDef.load_id("lapa_arcos")
				var lines := [["Pagamento", Game.money(d.pay), true], ["Dançaram ×2", Game.money(300), true], ["Guincho", "- " + Game.money(325), false]]
				var bgc := ColorRect.new()
				bgc.color = Color.BLACK
				bgc.set_anchors_preset(Control.PRESET_FULL_RECT)
				add_child(bgc)
				if not UIStyle.story_dossie():
					# Faixa style: no newspaper after the job; the story news beat is a Faixa plate.
					var np := CutscenePlayer.NewsPlate.new()
					np.fields = {"jornal": "A Notícia", "data": "Rio de Janeiro, 1974", "manchete": "Os Arcos ficaram de pé", "sub": "Comboio atacado na Lapa; a escolta não chegou ao fim da Mem de Sá."}
					np.anchor_left = 0.20
					np.anchor_right = 0.80
					np.anchor_top = 0.30
					np.anchor_bottom = 0.55
					bgc.add_child(np)
				else:
					Newspaper.show_over(bgc, d, {"reason": "Os Arcos ficaram de pé; a escolta, não.", "salvage": [{"slot": "gearbox", "tier": 2}]}, lines, 1885, Callable())
				await _frames(8)
				await _shot(s[1])
				bgc.queue_free()
			"filecard":
				var bgc2 := ColorRect.new()
				bgc2.color = Color(0.05, 0.045, 0.04)
				bgc2.set_anchors_preset(Control.PRESET_FULL_RECT)
				add_child(bgc2)
				var fc := CutscenePlayer.FileCard.new()
				fc.title = "Capítulo 1 · O Aterro"
				fc.anchor_left = 0.5
				fc.anchor_right = 0.5
				fc.anchor_top = 0.5
				fc.anchor_bottom = 0.5
				fc.offset_left = -330
				fc.offset_right = 330
				fc.offset_top = -200
				fc.offset_bottom = 200
				fc.faixa = not UIStyle.story_dossie()
				fc.rotation = 0.0 if fc.faixa else deg_to_rad(-1.5)
				fc.pivot_offset = Vector2(330, 200)
				bgc2.add_child(fc)
				await _frames(4)
				await _shot(s[1])
				bgc2.queue_free()
			"dossier":
				var h2: Control = load("res://ui/hub.tscn").instantiate()
				add_child(h2)
				await _frames(3)
				await _skip_story()
				h2.tabs.current_tab = 5
				await _frames(3)
				var ep: Node = null
				for n in _all(h2):
					if n is ExtrasPanel:
						ep = n
				if ep:
					var its: Array = Extras.items()
					for it in its:
						if Extras.unlocked(it, Extras.progress()):
							ep._show(it)
							break
				await _frames(6)
				await _shot(s[1])
				h2.queue_free()
			"pause", "pause_menu", "run":
				Game.current_job = "aterro_intercept"
				RunController.force_autoplay = true
				RunController.force_embedded = true
				var gp: GameRoot = load("res://mission/run.tscn").instantiate()
				add_child(gp)
				var rp: RunController = gp.world
				rp.cams.set_mode(CarCameras.Mode.COCKPIT if s.size() < 3 or s[2] == "cockpit" else CarCameras.Mode.CHASE)
				for i in 45:
					await get_tree().process_frame
				if s[0] != "run":
					rp.hud.open_pause()
					if s[0] == "pause_menu":
						rp.hud._pause_confirm_menu(true)
					await _frames(4)
				await _shot(s[1])
				get_tree().paused = false
				gp.queue_free()
				await _frames(2)
	print("UI_SHOTS done")
	get_tree().quit()


## Story beats (phone calls on the hub, the job's outro on the debrief) play over the screens;
## close them so the shot shows the menu itself.
func _skip_story() -> void:
	for i in 3:
		for n in _all(get_tree().root):
			if n is CutscenePlayer or n is StoryScene:
				n._finish()
		await _frames(3)


func _all(n: Node) -> Array:
	var out := [n]
	for c in n.get_children():
		out += _all(c)
	return out


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)
