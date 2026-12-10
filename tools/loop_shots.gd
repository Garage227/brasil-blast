extends Control
## xvfb-run godot --rendering-driver opengl3 --rendering-method gl_compatibility res://tools/loop_shots.tscn -- --out=DIR
## Screenshots of the slice loop: hub, the three jobs mid-action, garage, debrief.
## Uses the loop-test save slot, so a real save is untouched.

var out_dir := "user://shots"
var only := ""
var nohud := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
		elif a.begins_with("--only="):
			only = a.substr(7)
		elif a == "--nohud":
			nohud = true
		elif a.begins_with("--dither="):
			Game.settings["dither"] = int(a.substr(9))
	DirAccess.make_dir_recursive_absolute(out_dir)
	Game.save_path = "user://save_shots.json"
	Game.reset_new_game()
	Game.cash = 9800
	Game.stash.append({"id": "trovao_quatro_bocas", "cond": 72.0, "r": false})
	Game.condition["armour_front"] = 64.0
	Game.condition["tyre_fl"] = 71.0
	var shots := [
		["run", "ui_cockpit_day", "aterro_intercept", 14.0, "cockpit"],
		["run", "ui_chase_day", "aterro_intercept", 14.0, "chase"],
		["run", "ui_cockpit_night", "lapa_getaway", 20.0, "cockpit"],
		["run", "ui_title_night", "lapa_getaway", 18.0, "chase"],
		["hub", "11_hub_phone"],
		["run", "ch1_prologo_chico", "prologo_chico", 10.0, "cockpit"],
		["run", "ch1_entrega_chase", "prologo_entrega", 12.0, "chase"],
		["run", "ch1_escort_start", "lapa_arcos", 6.0, "chase"],
		["run", "ch1_escort_cockpit", "lapa_arcos", 9.0, "cockpit"],
		["run", "ch1_intercept_fight", "aterro_intercept", 32.0, "cockpit"],
		["run", "ch1_pega_mid", "aterro_pega", 18.0, "chase"],
		["run", "ch1_pancadaria", "aterro_pancadaria", 14.0, "chase"],
		["run", "ch1_arcos_run", "lapa_arcos", 16.0, "cockpit"],
		["run", "ch1_maua_run", "porto_maua", 16.0, "chase"],
		["run", "12_intercept_cockpit", "aterro_intercept", 14.0, "cockpit"],
		["run", "19_cockpit_turning", "aterro_intercept", 4.0, "cockpit"],
		["run", "13_intercept_chase", "aterro_intercept", 27.0, "chase"],
		["run", "14_getaway_night", "lapa_getaway", 9.0, "chase"],
		["run", "15_getaway_cockpit", "lapa_getaway", 20.0, "cockpit"],
		["run", "16_pega_start", "aterro_pega", 1.5, "cockpit"],
		["garage", "17_garage"],
		["debrief", "18_debrief"],
		["ferro", "20_ferro_velho_cars"],
		["run", "21_comboio_cockpit_night", "lapa_comboio", 12.0, "cockpit"],
		["run", "22_pega_sonia", "lapa_pega", 2.5, "chase"],
		["run", "23_cometa_cockpit_dusk", "aterro_fuga", 8.0, "cockpit"],
		["place", "24_roadworks_overpass", "aterro_fuga", 0.355, "chase"],
		["place", "25_lapa_twisty_cockpit", "lapa_comboio", 0.70, "cockpit"],
		["run", "26_mirrors_cockpit", "lapa_getaway", 6.0, "cockpit"],
		["run", "26b_door_mirror_glance", "lapa_getaway", 6.0, "cockpit", "left"],
		["run", "27_mirror_strip_chase", "aterro_fuga", 6.0, "chase"],
		["lineup", "28_traffic_lineup", "aterro_intercept", 0.0, "chase"],
		["lineup", "32_enemy_lineup", "aterro_intercept", 1.0, "chase"],
		["lineup", "33_damage_states", "aterro_intercept", 2.0, "chase"],
		["place", "34_rio_aterro", "aterro_pega", 0.12, "chase"],
		["place", "35_rio_lapa", "lapa_pega", 0.22, "chase"],
		["place", "36_rio_lapa_cockpit", "lapa_pega", 0.6, "cockpit"],
		["run", "29_traffic_chase", "aterro_intercept", 15.0, "chase"],
		["run", "30_traffic_cockpit", "aterro_intercept", 11.0, "cockpit"],
		["run", "31_traffic_night", "lapa_getaway", 18.0, "chase"],
		["place", "50_copacabana", "aterro_ultima_fuga", 0.30, "chase"],
		["place", "51_porto", "lapa_blindados", 0.25, "chase"],
		["place", "52_porto_crest", "lapa_blindados", 0.32, "chase"],
		["place", "53_santa_teresa", "lapa_cerco", 0.12, "chase"],
		["place", "54_santa_teresa_cockpit", "lapa_cerco", 0.55, "cockpit"],
		["step3", "40_civil_reticle_cockpit", "aterro_intercept", 0.0, "cockpit"],
		["step3", "41_heavy_weapons", "aterro_intercept", 1.0, "chase"],
		["step3", "42_roadblock", "lapa_getaway", 2.0, "chase"],
		["step3", "43_blindado", "lapa_comboio", 3.0, "chase"],
		["story", "60_story_opening", "", 0.0, ""],
		["story", "61_story_escolta", "santa_escolta", 0.0, ""],
		["run", "62_escolta_chase", "santa_escolta", 22.0, "chase"],
		["run", "63_entrega_cockpit", "prologo_entrega", 30.0, "cockpit"],
		["run", "63b_entrega_start", "prologo_entrega", 1.0, "cockpit"],
		["run", "65a_prologo_chase", "prologo_chico", 25.0, "chase"],
		["run", "65b_prologo_cockpit", "prologo_chico", 50.0, "cockpit"],
		["run", "65c_prologo_end", "prologo_chico", 600.0, "chase"],
		["replay", "64_replay", "aterro_intercept", 40.0, ""],
		# Landmark jobs: a framed view of each set piece [eye frac, eye lat, eye h, look frac, look lat, look h, seconds in].
		["vista", "70_maua", "porto_maua", 0.03, 4.0, 3.0, 0.075, -70.0, 50.0, 1.0],
		["vista", "69_aterro_mam", "aterro_intercept", 0.075, 5.0, 1.6, 0.095, 30.0, 10.0, 1.0],
		["vista", "69b_aterro_memorial", "aterro_intercept", 0.15, 5.0, 1.6, 0.165, 22.0, 18.0, 1.0],
		["vista", "70b_perimetral", "porto_maua", 0.20, -6.0, 1.6, 0.26, -27.0, 9.0, 1.0],
		["vista", "71_arcos_bonde", "lapa_arcos", 0.40, 3.0, 2.0, 0.42, -10.0, 19.0, 6.0],
		["vista", "71b_arcos_street", "lapa_arcos", 0.405, -2.0, 1.4, 0.42, 0.0, 9.0, 2.0],
		["vista", "71c_arcos_wide", "lapa_arcos", 0.395, 6.0, 3.0, 0.42, -40.0, 10.0, 2.0],
		["vista", "72_corcovado_trem", "santa_corcovado", 0.455, 2.0, 3.0, 0.47, 20.0, 14.0, 14.0],
		["vista", "73_bondinho", "aterro_bondinho", 0.70, -5.0, 2.0, 0.73, 140.0, 60.0, 10.0],
		["vista", "74_maracana", "porto_maracana", 0.47, 6.0, 4.0, 0.56, -170.0, 22.0, 2.0],
		["vista", "75_ponte", "ponte_comboio", 0.30, -60.0, -15.0, 0.48, 0.0, 50.0, 1.0],
		["vista", "76_reveillon", "copa_reveillon", 0.40, -6.0, 3.0, 0.46, 150.0, 60.0, 6.0],
		["vista", "76b_fireworks", "copa_reveillon", 0.40, 40.0, 2.0, 0.43, 330.0, 140.0, 5.0],
		["run", "77_reveillon_chase", "copa_reveillon", 14.0, "chase"],
		["run", "78_maracana_chase", "porto_maracana", 12.0, "chase"],
		["run", "79_ponte_cockpit", "ponte_comboio", 44.0, "cockpit"],
	]
	for s in shots:
		if only != "" and not Array(only.split(",")).any(func(o): return s[1].begins_with(o)):
			continue
		match s[0]:
			"hub":
				var h: Control = load("res://ui/hub.tscn").instantiate()
				add_child(h)
				await _frames(6)
				await _shot(s[1])
				h.queue_free()
			"garage":
				var h: Control = load("res://ui/hub.tscn").instantiate()
				add_child(h)
				await _frames(3)
				h.tabs.current_tab = h.tabs.get_node("Garagem").get_index() if h.tabs.has_node("Garagem") else 2
				await _frames(4)
				await _shot(s[1])
				h.queue_free()
			"ferro":
				Game.cars_owned = ["hero_coupe", "cometa_gt", "besouro_turbo"]
				Game.switch_car("cometa_gt")
				var h: Control = load("res://ui/hub.tscn").instantiate()
				add_child(h)
				await _frames(3)
				h.tabs.current_tab = 2
				await _frames(4)
				await _shot(s[1])
				h.queue_free()
			"debrief":
				Game.last_result = {"job": "aterro_intercept", "success": true, "reason": "As duas peruas viraram sucata.",
					"totalled": false, "bonus": 900, "scrap_cash": 400, "salvage": [{"slot": "gearbox", "tier": 2}],
					"kills": 3, "time": 52.0, "accuracy": 0.38}
				var d: Control = load("res://ui/debrief.tscn").instantiate()
				add_child(d)
				await _frames(6)
				await _shot(s[1])
				d.queue_free()
			"place":
				# Drop the car at a fraction of the route and let it roll for a moment.
				Game.current_job = s[2]
				RunController.force_autoplay = true
				RunController.force_embedded = true
				var gp: GameRoot = load("res://mission/run.tscn").instantiate()
				add_child(gp)
				var rp: RunController = gp.world
				rp.cams.set_mode(CarCameras.Mode.COCKPIT if s[4] == "cockpit" else CarCameras.Mode.CHASE)
				await _frames(2)
				var sp: float = rp.district.length * s[3]
				rp.player.teleport(rp.district.frame_at(sp, -1.75, 0.9))
				rp.player.linear_velocity = rp.district.forward_at(sp) * 20.0
				rp.cams.snap()
				for i in 90:
					await get_tree().process_frame
				await _shot(s[1])
				gp.queue_free()
				await _frames(2)
			"lineup":
				# Every civilian kind parked in a row by the kerb, seen from across the road.
				Game.current_job = s[2]
				RunController.force_autoplay = true
				RunController.force_embedded = true
				var gl: GameRoot = load("res://mission/run.tscn").instantiate()
				add_child(gl)
				var rl: RunController = gl.world
				await _frames(2)
				var tr: Traffic = rl.traffic
				tr.target_count = 0
				for c in tr.cars.duplicate():
					tr._remove(c)
				rl.player.freeze = true
				var s0: float = rl.district.offset_of(rl.player.global_position) + 60.0
				var at := s0
				# Two rows (lanes 1.75 and 5.25), framed from above the left kerb.
				var rows: Array = [["bus", "truck", "van", "pickup"], ["cab", "sedan", "besouro", "wagon"]] if s[3] == 0.0 \
						else ([["wagon", "van", "sedan"], ["pickup", "police", "patrol"]] if s[3] == 1.0 else [["sedan", "sedan", "sedan"], ["wagon", "wagon", "wagon"]])
				var span := 0.0
				var pre: Array = rl.enemies.duplicate()
				for r in 2:
					var at2 := s0
					for k in rows[r]:
						if s[3] == 0.0:
							var L: float = Traffic.KINDS[k].size.z
							tr.district.traffic_info = []
							tr._spawn(at2 + L * 0.5, false, k, [5.25, 1.75][r])
							at2 += L + 2.5
						else:
							var e := rl._spawn_enemy(k, at2 + 2.5, [5.25, 1.75][r], "escort" if k in ["sedan", "pickup"] else "target")
							rl.ai[e].process_mode = Node.PROCESS_MODE_DISABLED
							at2 += 9.0
					span = maxf(span, at2 - s0)
				if s[3] != 0.0:
					for e in pre:
						rl._remove_enemy(e)
				if s[3] == 2.0:
					# Light, heavy, burning: shoot each pair down to a different state.
					var by_s := rl.enemies.duplicate()
					by_s.sort_custom(func(a, b): return rl.district.offset_of(a.global_position) < rl.district.offset_of(b.global_position))
					for i in by_s.size():
						var e: BBVehicle = by_s[i]
						var stage := int(i / 2.0)
						for n in [5, 6, 7][stage]:
							var side := e.global_transform.basis.x * (-1.0 if n % 2 == 0 else 1.0) * 1.2
							e.apply_hit(10.0, e.global_position + side + Vector3.UP * 0.3, rl.player)
						e.condition["engine"] = [50.0, 20.0, 10.0][stage]
						e.condition["chassis"] = maxf(e.condition["chassis"], [70.0, 35.0, 15.0][stage])
						e.get_node("DamageFX")._update_stage()
				for c in tr.cars:
					tr.drivers[c].cruise_kmh = 0.0
					tr.drivers[c].process_mode = Node.PROCESS_MODE_DISABLED
				rl.cams.process_mode = Node.PROCESS_MODE_DISABLED
				rl.hud.visible = false
				var cam := Camera3D.new()
				gl.world.add_child(cam)
				var mid: float = s0 + span * 0.5
				var eye: Vector3 = rl.district.point_at(mid - span * 0.35 - (0.0 if s[3] == 0.0 else 12.0), -8.0) + Vector3.UP * 7.5
				cam.look_at_from_position(eye, rl.district.point_at(mid + span * 0.05, 3.5) + Vector3.UP * 0.6)
				cam.fov = 58.0
				for i in 60:
					cam.current = true
					await get_tree().process_frame
				await _shot(s[1])
				gl.queue_free()
				await _frames(2)
			"vista":
				Game.current_job = s[2]
				RunController.force_autoplay = true
				RunController.force_embedded = true
				var gv: GameRoot = load("res://mission/run.tscn").instantiate()
				add_child(gv)
				var rv: RunController = gv.world
				await _frames(2)
				rv.hud.visible = false
				rv.cams.process_mode = Node.PROCESS_MODE_DISABLED
				var vc := Camera3D.new()
				vc.far = 6000.0
				vc.fov = 62.0
				rv.add_child(vc)
				var dv: District = rv.district
				var eye_v: Vector3 = dv.point_at(dv.length * s[3], s[4]) + Vector3.UP * s[5]
				var at_v: Vector3 = dv.point_at(dv.length * s[6], s[7]) + Vector3.UP * s[8]
				vc.look_at_from_position(eye_v, at_v)
				for i in int(s[9] * 60.0):
					vc.current = true
					await get_tree().process_frame
				var lmv := rv.get_node_or_null("Landmarks")
				if lmv and OS.get_environment("BB_DEBUG") != "":
					print("DBG shells=", lmv._shells.size(), " t=", lmv._t, " cam=", vc.global_position, " vp=", vc.get_viewport().get_camera_3d() == vc)
					for sh in lmv._shells:
						print("DBG shell ", sh.mi.global_position, " age ", sh.age, " vis ", sh.mi.is_visible_in_tree())
				await _shot(s[1])
				gv.queue_free()
				await _frames(2)
			"step3":
				if s[3] == 1.0:
					Game.weapons_fitted = ["mg", "mines", "cannon", "rockets"]
				Game.current_job = s[2]
				RunController.force_autoplay = true
				RunController.force_embedded = true
				var g3: GameRoot = load("res://mission/run.tscn").instantiate()
				add_child(g3)
				var r3: RunController = g3.world
				r3.cams.set_mode(CarCameras.Mode.COCKPIT if s[4] == "cockpit" else CarCameras.Mode.CHASE)
				while r3.t < 2.0:
					await get_tree().process_frame
				var ps3: float = r3.district.offset_of(r3.player.global_position)
				match int(s[3]):
					0:
						# A civilian sedan just ahead, crosshair on it: blue, not red; its roof stays on in the cockpit.
						r3.traffic.target_count = 0
						for c in r3.traffic.cars.duplicate():
							r3.traffic._remove(c)
						r3.traffic.district.traffic_info = []
						r3.traffic._spawn(ps3 + 16.0, false, "sedan", r3.district.lateral_of(r3.player.global_position, ps3))
						r3.traffic._spawn(ps3 + 30.0, false, "bus", 5.25 if r3.district.lateral_of(r3.player.global_position, ps3) < 3.5 else 1.75)
						r3.player.linear_velocity = Vector3.ZERO
						for c in r3.traffic.cars:
							c.linear_velocity = Vector3.ZERO
							r3.traffic.drivers[c].process_mode = Node.PROCESS_MODE_DISABLED
						r3.gunner.set_process(false)
						r3.gunner.set_physics_process(false)
						await _frames(30)
						var tgt: BBVehicle = r3.traffic.cars[0]
						r3.gunner.aim_point = tgt.global_position + Vector3.UP * 0.4
						r3.gunner.aim_hit = tgt
						await _frames(2)
					1:
						# Rockets and the side cannon in flight at the escorts.
						r3.gunner.set_process(false)
						r3.gunner.set_physics_process(false)
						var ws3 := r3.gunner.weapons
						var tg: BBVehicle = null
						for e in r3.enemies:
							if tg == null or e.global_position.distance_to(r3.player.global_position) < tg.global_position.distance_to(r3.player.global_position):
								tg = e
						for i in 40:
							if tg:
								ws3.aim_point = tg.global_position
								r3.gunner.aim_point = tg.global_position
							ws3.heavy_sel = "rockets" if i < 25 else "cannon"
							ws3.fire_heavy = true
							ws3.fire_primary = true
							await get_tree().physics_frame
						await _frames(2)
					2:
						r3._roadblock(ps3 + 75.0)
						await _frames(50)
					3:
						var bl: BBVehicle = null
						for e in r3.enemies:
							if e.has_meta("boss"):
								bl = e
						if bl:
							var bs3: float = r3.district.offset_of(bl.global_position)
							r3.player.teleport(r3.district.frame_at(bs3 - 22.0, r3.district.lateral_of(bl.global_position, bs3) - 2.0, 0.9))
							r3.player.linear_velocity = bl.linear_velocity
							r3.cams.snap()
						await _frames(60)
				await _shot(s[1])
				Game.weapons_fitted = ["mg"]
				g3.queue_free()
				await _frames(2)
			"story":
				var lines: Array = MissionDef.OPENING if s[2] == "" else MissionDef.load_id(s[2]).intro_scene
				var title := "Rio de Janeiro, 1974" if s[2] == "" else MissionDef.load_id(s[2]).chapter
				var sc := StoryScene.play(self, title, lines, func(): pass)
				for i in 2:
					await _frames(150)
					sc._advance()
					sc._advance()
				await _frames(150)
				await _shot(s[1])
				sc.queue_free()
				await _frames(2)
			"replay":
				Game.current_job = s[2]
				RunController.force_autoplay = true
				RunController.force_embedded = true
				var gr2: GameRoot = load("res://mission/run.tscn").instantiate()
				add_child(gr2)
				var run2: RunController = gr2.world
				while run2.t < s[3] and run2.state != "done":
					await get_tree().process_frame
				run2.recorder.publish(run2.def.district, run2._tod(), run2.player)
				gr2.queue_free()
				await _frames(3)
				var rr: GameRoot = load("res://mission/replay.tscn").instantiate()
				add_child(rr)
				var rw: Node = rr.world
				for k in 4:
					rw.t = rw.t0 + (rw.t1 - rw.t0) * (0.3 + 0.17 * k)
					rw._cut()
					await _frames(20)
					await _shot("%s_%d" % [s[1], k])
				rr.queue_free()
				await _frames(2)
			"run":
				if s[2] == MissionDef.PROLOGUE:
					Game.start_prologue()
				Game.current_job = s[2]
				RunController.force_autoplay = true
				RunController.force_embedded = true
				var gr: GameRoot = load("res://mission/run.tscn").instantiate()
				add_child(gr)
				var run: RunController = gr.world
				run.cams.set_mode(CarCameras.Mode.COCKPIT if s[4] == "cockpit" else CarCameras.Mode.CHASE)
				while run.t < s[3] and run.state != "done":
					await get_tree().process_frame
				if s.size() > 5 and s[5] == "left":
					run.gunner.set_process(false)
					run.cams.head_yaw = deg_to_rad(30.0)   # glance at the door mirror
					run.gunner.set_process(false)
					run.gunner.set_physics_process(false)
					await _frames(3)
				if nohud:
					run.hud.visible = false
					await _frames(2)
				await _shot(s[1])
				gr.queue_free()
				await _frames(2)
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)
