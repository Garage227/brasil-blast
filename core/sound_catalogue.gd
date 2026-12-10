extends RefCounted
## The sound catalogue (audio rebuild, 2026-12-10). Every sound the game plays is declared here
## once: which bus it plays on, its level trim, how many copies may sound at once, how important
## it is when voices run out, how far it carries and whether it loops. Code asks Sfx for a sound
## by name; the catalogue decides how it plays. docs/AUDIO_MIX.md has the levels and the reasons.
##
## Keys
##   bus     where it plays. Groups (one Opções slider each): Music <- Score, Radio;
##           Cars <- PlayerCar, Traffic; SFX <- Weapons, Impacts, World; Voice; UI.
##   gain    dB added to what the call site asks for. Files are level-matched by the importers
##           (tools/sfx_ref_levels.json, make_tyre_audio.py), so this stays small.
##   voices  copies of this sound that may play at once (a 6th crash steals the oldest).
##   prio    0-100. When a pool is full, a sound only takes the voice of a lower-priority one.
##   near    metres at full level (AudioStreamPlayer3D.unit_size).
##   far     metres where it is gone (max_distance).
##   loop    the file loops. A looped sound only plays through an emitter a node owns
##           (Sfx.emitter), so it dies with that node; Sfx.at() plays a one-shot copy instead.
## Preloaded with const _Cat := preload(...) (no class_name: the .exe has no editor scan, see the
## grey-screen rule in docs).

const BUS_DEFAULTS := {
	"Weapons": {"voices": 6, "prio": 70, "near": 14.0, "far": 420.0},
	"Impacts": {"voices": 5, "prio": 75, "near": 10.0, "far": 320.0},
	"World": {"voices": 3, "prio": 30, "near": 8.0, "far": 220.0},
	"PlayerCar": {"voices": 2, "prio": 90, "near": 30.0, "far": 400.0},
	"Traffic": {"voices": 3, "prio": 50, "near": 9.0, "far": 180.0},
	"UI": {"voices": 3, "prio": 50, "near": 1.0, "far": 1.0},
	"Voice": {"voices": 1, "prio": 99, "near": 1.0, "far": 1.0},
	"Score": {"voices": 2, "prio": 100, "near": 1.0, "far": 1.0},
	"Radio": {"voices": 2, "prio": 100, "near": 1.0, "far": 1.0},
}

const SOUNDS := {
	# --- Weapons ------------------------------------------------------------------------------
	"mg_shot": {"bus": "Weapons", "voices": 8, "prio": 80},
	"smg_shot": {"bus": "Weapons", "voices": 8, "prio": 80},
	"turret_shot": {"bus": "Weapons", "voices": 6, "prio": 80},
	"ponto50_shot": {"bus": "Weapons", "voices": 6, "prio": 82, "near": 18.0},
	"bedgun_shot": {"bus": "Weapons", "voices": 6, "prio": 80},
	"cannon_shot": {"bus": "Weapons", "voices": 3, "prio": 85, "near": 20.0, "far": 600.0},
	"rocket_launch": {"bus": "Weapons", "voices": 3, "prio": 85, "near": 16.0},
	"bullet_hit": {"bus": "Weapons", "voices": 6, "prio": 55, "near": 6.0, "far": 160.0},
	"bullet_world": {"bus": "Weapons", "voices": 4, "prio": 40, "near": 5.0, "far": 120.0},
	"ricochet": {"bus": "Weapons", "voices": 3, "prio": 45, "near": 6.0, "far": 160.0},
	"mine_drop": {"bus": "Weapons", "voices": 2, "prio": 70},
	# --- Impacts --------------------------------------------------------------------------------
	"explosion": {"bus": "Impacts", "voices": 4, "prio": 95, "near": 25.0, "far": 900.0},
	"crash_heavy": {"bus": "Impacts", "voices": 4, "prio": 88, "near": 14.0, "far": 450.0},
	"crash_heavy_2": {"bus": "Impacts", "voices": 3, "prio": 88, "near": 14.0, "far": 450.0},
	"impact": {"bus": "Impacts", "voices": 5, "prio": 70},
	"crumple": {"bus": "Impacts", "voices": 3, "prio": 72},
	"glass": {"bus": "Impacts", "voices": 4, "prio": 60, "near": 8.0, "far": 200.0},
	"scrape": {"bus": "Impacts", "voices": 3, "prio": 55, "near": 8.0, "far": 160.0},
	"clank": {"bus": "Impacts", "voices": 4, "prio": 50, "near": 8.0, "far": 200.0},
	"debris": {"bus": "Impacts", "voices": 4, "prio": 40, "near": 8.0, "far": 200.0},
	# --- World ----------------------------------------------------------------------------------
	"splash": {"bus": "World", "voices": 3, "prio": 45},
	"thunder": {"bus": "World", "voices": 2, "prio": 60},
	"ship_horn": {"bus": "World", "voices": 1, "prio": 40, "near": 60.0, "far": 2000.0},
	"truck_pass": {"bus": "Traffic", "voices": 2, "prio": 35, "near": 8.0, "far": 200.0},
	"tram_pass": {"bus": "Traffic", "voices": 1, "prio": 35, "near": 8.0, "far": 200.0},
	# Horns (AI plan phase 2, tools/make_horns.py): traffic moods honk; takes car_horn_2/_3 random.
	"car_horn": {"bus": "Traffic", "voices": 3, "prio": 45, "near": 10.0, "far": 260.0},
	"car_horn_long": {"bus": "Traffic", "voices": 2, "prio": 45, "near": 10.0, "far": 260.0},
	"bus_horn": {"bus": "Traffic", "voices": 1, "prio": 50, "near": 14.0, "far": 380.0},
	"firework": {"bus": "World", "voices": 4, "prio": 30, "near": 40.0, "far": 1500.0},
	"car_door": {"bus": "PlayerCar", "voices": 1, "prio": 60},
	# --- Beds (loops; flat stereo, played by Sfx.ambience or an emitter) ------------------------
	"city_day": {"bus": "World", "loop": true},
	"traffic_bed": {"bus": "World", "loop": true},
	"crowd": {"bus": "World", "loop": true, "near": 20.0, "far": 400.0},
	"fireworks_far": {"bus": "World", "loop": true},
	"rain_ext": {"bus": "World", "loop": true},
	"rain_window": {"bus": "World", "loop": true},
	"storm_bed": {"bus": "World", "loop": true},
	"sea_bed": {"bus": "World", "loop": true},
	"samba_bar": {"bus": "World", "loop": true, "near": 8.0, "far": 120.0},
	"fire_crackle": {"bus": "World", "loop": true, "near": 4.0, "far": 90.0},
	"radio_static": {"bus": "Radio", "loop": true},
	# --- Cars: one-shots from a car's own drivetrain and tyres ----------------------------------
	"shift": {"bus": "Traffic", "voices": 3, "prio": 55, "near": 5.0, "far": 80.0},
	"backfire": {"bus": "Traffic", "voices": 3, "prio": 65, "near": 8.0, "far": 220.0},
	"tyre_chirp": {"bus": "Traffic", "voices": 3, "prio": 60, "near": 6.0, "far": 160.0},
	"kerb_thump": {"bus": "Traffic", "voices": 3, "prio": 50, "near": 5.0, "far": 60.0},
	"nitro_kick": {"bus": "Traffic", "voices": 3, "prio": 70, "near": 8.0, "far": 200.0},
	"nitro_cut": {"bus": "Traffic", "voices": 3, "prio": 55, "near": 6.0, "far": 120.0},
	"nitro_boil": {"bus": "Traffic", "voices": 2, "prio": 60, "near": 6.0, "far": 120.0},
	# --- Cars: loops, played by CarAudio's emitters ---------------------------------------------
	"tyre_skid": {"bus": "Traffic", "loop": true, "near": 7.0, "far": 220.0},
	"nitro_burn": {"bus": "Traffic", "loop": true, "near": 7.0, "far": 200.0},
	"tyre_scrub": {"bus": "Traffic", "loop": true, "near": 5.0, "far": 90.0},
	"road_roll": {"bus": "PlayerCar", "loop": true},
	"road_roll_ext": {"bus": "Traffic", "loop": true, "near": 5.0, "far": 90.0},
	"road_wet": {"bus": "Traffic", "loop": true, "near": 5.0, "far": 90.0},
	"road_cobble": {"bus": "Traffic", "loop": true, "near": 5.0, "far": 90.0},
	"skid_gravel": {"bus": "Traffic", "loop": true, "near": 6.0, "far": 120.0},
	"wind": {"bus": "PlayerCar", "loop": true},
	"siren": {"bus": "Traffic", "loop": true, "near": 20.0, "far": 600.0, "prio": 65},
	"heli_rotor": {"bus": "Traffic", "loop": true, "near": 25.0, "far": 900.0},
	"engine_on": {"bus": "Traffic", "loop": true}, "engine_off": {"bus": "Traffic", "loop": true},
	"v8_on": {"bus": "Traffic", "loop": true}, "v8_off": {"bus": "Traffic", "loop": true},
	"flat4_on": {"bus": "Traffic", "loop": true}, "flat4_off": {"bus": "Traffic", "loop": true},
	"four_on": {"bus": "Traffic", "loop": true}, "four_off": {"bus": "Traffic", "loop": true},
	"diesel_on": {"bus": "Traffic", "loop": true}, "diesel_off": {"bus": "Traffic", "loop": true},
	"v8rec_on_1000": {"bus": "Traffic", "loop": true}, "v8rec_on_2200": {"bus": "Traffic", "loop": true},
	"v8rec_on_3800": {"bus": "Traffic", "loop": true}, "v8rec_on_5600": {"bus": "Traffic", "loop": true},
	"v8rec_off_900": {"bus": "Traffic", "loop": true}, "v8rec_off_2500": {"bus": "Traffic", "loop": true},
	"v8rec_off_4800": {"bus": "Traffic", "loop": true},
	"sixrec_on_1000": {"bus": "Traffic", "loop": true}, "sixrec_on_2200": {"bus": "Traffic", "loop": true},
	"sixrec_on_3800": {"bus": "Traffic", "loop": true}, "sixrec_on_5600": {"bus": "Traffic", "loop": true},
	"sixrec_off_900": {"bus": "Traffic", "loop": true}, "sixrec_off_2500": {"bus": "Traffic", "loop": true},
	"sixrec_off_4800": {"bus": "Traffic", "loop": true},
	# --- Music ----------------------------------------------------------------------------------
	"music_menu": {"bus": "Score", "loop": true}, "music_oficina": {"bus": "Score", "loop": true},
	"music_perseguicao": {"bus": "Score", "loop": true}, "music_perseguicao_calm": {"bus": "Score", "loop": true},
	"music_noturno": {"bus": "Score", "loop": true}, "music_noturno_calm": {"bus": "Score", "loop": true},
	"music_pega": {"bus": "Score", "loop": true}, "music_pega_calm": {"bus": "Score", "loop": true},
	"music_chefe": {"bus": "Score", "loop": true}, "music_chefe_calm": {"bus": "Score", "loop": true},
	"music_abertura": {"bus": "Score"},
	# --- UI and radio cues (flat) ---------------------------------------------------------------
	"ui_click": {"bus": "UI"}, "beep": {"bus": "UI", "gain": -6.0}, "beep_go": {"bus": "UI", "gain": -8.0}, "pickup": {"bus": "UI"},
	"phone_ring": {"bus": "UI", "voices": 1}, "tape_in": {"bus": "UI"}, "tape_eject": {"bus": "UI"},
	"radio_squelch": {"bus": "Voice", "voices": 2, "prio": 90}, "radio_tune": {"bus": "UI"},
	"radio_dial": {"bus": "UI"}, "radio_on": {"bus": "UI"}, "radio_power": {"bus": "UI"},
}


## The entry for `name` with its bus's defaults filled in. Unknown names play on Impacts at the
## default level (and print once in debug builds), so a new file never goes silent.
static func entry(name: String) -> Dictionary:
	var e: Dictionary = SOUNDS.get(name, SOUNDS.get(_base(name), {"bus": "Impacts"}))
	var d: Dictionary = BUS_DEFAULTS.get(e.get("bus", "Impacts"), BUS_DEFAULTS["Impacts"])
	var out := {"bus": "Impacts", "gain": 0.0, "loop": false}
	out.merge(d, true)
	out.merge(e, true)
	return out


## "crash_heavy_3" -> "crash_heavy": numbered takes share their family's entry.
static func _base(name: String) -> String:
	var i := name.rfind("_")
	if i > 0 and name.substr(i + 1).is_valid_int():
		return name.substr(0, i)
	return name


static func is_loop(name: String) -> bool:
	return bool(entry(name).get("loop", false))
