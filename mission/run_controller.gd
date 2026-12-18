class_name RunController
extends Node3D
## One job, start to finish: builds the district, spawns the player's car (with the garage's
## upgrades, damage and fitted weapons) and the enemies, runs the per-type objective, then
## hands the result to the debrief. Types:
##   intercept — destroy the target cars before they reach the tunnel
##   getaway   — reach the hideout with the heat at zero (police chase, ram, shoot at heat 2+)
##   pega      — race the rival to the tunnel, weapons off; winner takes the loser's car
##   ambush    — the cold open: outrun the Major's men to the tunnel in Chico's built car,
##               where an unmarked car shuts the road and the car is lost (scripted)

signal ended(result: Dictionary)

const _ITEMS := preload("res://art/item_props.gd")
const _JOB_MODS := preload("res://mission/job_mods.gd")
const _LOD := preload("res://render/lod.gd")
const _OPALA := preload("res://art/opala_art.gd")       ## hero Opala (2026-12-18)
const _CIV := preload("res://mission/civilians.gd")
const _BG := preload("res://core/bg_build.gd")
const _STIM := preload("res://mission/stimuli.gd")
const _AI_TRACE := preload("res://mission/ai_trace.gd")
const _AI_OVERLAY := preload("res://ui/ai_overlay.gd")
const _CREW := preload("res://mission/crew_wing.gd")
const _MAYHEM := preload("res://combat/mayhem.gd")
const _BRAIN := preload("res://mission/enemy_brain.gd")
const _IMPREVISTO := preload("res://mission/imprevisto.gd")
const _PROLOGUE_CRASH := preload("res://mission/prologue_crash.gd")
const TIME_OF_DAY := {"aterro_intercept": "noon", "lapa_getaway": "night", "aterro_pega": "dusk",
	"lapa_comboio": "night", "aterro_fuga": "dusk", "lapa_pega": "noon"}
const CLEAR_DIST := 120.0        ## getaway: no police this close ...
const CLEAR_TIME := 6.0          ## ... for this long drops the heat one level
const HERO_COLOUR := Color(0.86, 0.40, 0.07)
const ENEMY := {
	"wagon": {"model": "wagon", "team": 1, "colour": Color(0.82, 0.75, 0.55), "armour": 65.0, "chassis": 170.0,
		"torque": 0.82, "mass": 260.0, "weapon": ""},
	"sedan": {"model": "sedan", "team": 1, "colour": Color(0.58, 0.12, 0.10), "armour": 42.0, "chassis": 112.0,
		"torque": 0.98, "mass": 0.0, "weapon": "smg"},
	"police": {"model": "beetle", "team": 2, "colour": Color(0.16, 0.32, 0.68), "armour": 35.0, "chassis": 100.0,
		"torque": 0.85, "mass": -120.0, "weapon": "smg"},
	# Furgão blindado: slow armoured cargo van, soaks a lot.
	"van": {"model": "van", "team": 1, "colour": Color(0.30, 0.36, 0.26), "armour": 140.0, "chassis": 230.0,
		"torque": 1.5, "mass": 0.0, "weapon": "", "body": "van"},
	# Caçamba: pickup with a gunner in the bed, the heavy escort.
	"pickup": {"model": "pickup", "team": 1, "colour": Color(0.12, 0.12, 0.12), "armour": 54.0, "chassis": 110.0,
		"torque": 1.7, "mass": 0.0, "weapon": "bed_gun", "body": "pickup"},
	# Rádio-patrulha: the heavier, faster police sedan that turns up once the heat is on.
	"patrol": {"model": "police_sedan", "team": 2, "colour": Color(0.06, 0.06, 0.07), "armour": 60.0, "chassis": 130.0,
		"torque": 1.08, "mass": 120.0, "weapon": "smg"},
	# Blindado: armoured truck, the tier mini-boss. Rams, and fires a broadside when you pull alongside.
	"blindado": {"model": "truck", "team": 1, "colour": Color(0.26, 0.29, 0.25), "armour": 260.0, "chassis": 420.0,
		"torque": 2.4, "mass": 0.0, "weapon": ["cannon"], "body": "truck", "boss": "Blindado do Major"},
	"rival": {"model": "rival", "team": 3, "colour": Color(0.85, 0.82, 0.10), "armour": 70.0, "chassis": 140.0,
		"torque": 1.0, "mass": 0.0, "weapon": ""},
	# The Major's black fastback: the final duel, armed and armoured.
	"coronel": {"model": "rival", "team": 3, "colour": Color(0.07, 0.07, 0.08), "armour": 150.0, "chassis": 230.0,
		"torque": 1.10, "mass": 60.0, "weapon": ["smg", "oil"], "boss": "O Major"},
}

var def: MissionDef
var district: District
var born_ms := Time.get_ticks_msec()     ## when this run started building (FeelLog load_s)
var zone: Zone = null                ## mission zone (def.layout): `district` is this zone
var zone_job: ZoneJob = null         ## runs the zone job's objectives
var _stop_path: District = null      ## end-of-job stop: a straight path ahead in a zone
var player: BBVehicle
var driver: Node
var cams: CarCameras
var gunner: PlayerGunner
var hud: RunHUD
var enemies: Array[BBVehicle] = []
var ai := {}                    ## BBVehicle -> AIDriver
var roles := {}                 ## BBVehicle -> role
var crates: Array[Node3D] = []

var state := "live"             ## countdown, live, ending, done
var t := 0.0
var countdown := 0.0
var end_timer := 0.0
var heat := 0
var heat_clear := 0.0
var police_timer := 0.0
var cop_spawns := 0              ## reinforcements called in by wrecked police (tests read it)
var goal := 0.0
var objective := ""
var objective_sub := ""
var kills := 0
var civilians: Node                     ## mission/civilians.gd
var mayhem: Node3D                      ## combat/mayhem.gd
var brain: Node                         ## mission/enemy_brain.gd: personas, tactics, squad turns
var imprevisto: Node                    ## mission/imprevisto.gd: rogue moments (O Imprevisto)
var escort_kills := 0
var salvage: Array = []
var scrap_cash := 0
var result := {}
var autoplay := false           ## headless test: AI drives the player's car and shoots
var autoplay_guns := true       ## tests can take the triggers themselves
var autoplay_steer := true      ## false: the test sets the autoplay driver's mode itself (zone_test rabo)
var _ram_victim: BBVehicle = null
var autoplay_ram := false       ## test driver plays for takedowns: rams a hostile alongside (loop_test --ram)
var _horn_next := -1.0         ## Porto: seconds to the next ship horn across the quays (-1 = none)
var embedded := false           ## test harness: don't change scenes at the end
static var force_autoplay := false
static var force_embedded := false
## Seamless start (Daniel 2026-12-09: "load first level under the cutscene so we go seamlessly to
## the cockpit"): a run built while `hold` is set stops after the build, hidden and switched off,
## until release() starts it (radio, music, beds, mouse). ui/loading_card.gd drives it.
static var hold := false
var held := false
var _radio_done := {}
var traffic: Traffic
var roadblocks := []               ## [s, [parked police], released]
var _next_block := 1500.0          ## first roadblock no earlier than this far down the route
## Civilians per job. Lapa's narrow twisty streets carry less.
const TRAFFIC := {"prologo_entrega": 10, "porto_pancadaria": 3, "santa_escolta": 5, "aterro_intercept": 12, "lapa_getaway": 7, "aterro_pega": 8, "lapa_comboio": 7, "aterro_fuga": 16, "lapa_pega": 5,
	"aterro_noturno": 10, "lapa_cerco": 6, "aterro_pega_marcao": 10, "lapa_blindados": 6, "aterro_ultima_fuga": 14, "final_coronel": 8,
	"porto_maua": 5, "lapa_arcos": 6, "lapa_comprador": 7, "santa_corcovado": 6, "aterro_bondinho": 12, "porto_maracana": 9, "ponte_comboio": 10, "copa_reveillon": 8}
var _rng := RandomNumberGenerator.new()
var recorder: ReplayLog
var salvage_weapons: Array = []     ## weapons stripped whole from wrecks (yours after the job)
var ally: BBVehicle = null          ## escort: the car you protect
var crew: Node = null               ## crew wingmen (mission/crew_wing.gd), when the job has def.crew
var time_left := 0.0                ## timed run
var director: CombatDirector        ## takedowns, criticals, crash cam
var feel_log: FeelLog               ## Phase 0 telemetry: one CSV row per run
var ai_trace: Node                   ## mission/ai_trace.gd: player + NPC trace per run (AI plan phase 0)
var weather_kind := "clear"          ## Weather.KINDS key for this run
var weather: Weather
var env: Environment
var sun: DirectionalLight3D
var mirror_sun: DirectionalLight3D
## Tyres per enemy kind: civilians and basic enemies run street radials; armoured cargo and
## the bosses run solid tyres, the patrol cars and the Major's fastback run-flats.
const ENEMY_TYRES := {"van": "runflat", "patrol": "runflat", "blindado": "blindado", "coronel": "runflat"}


const _TELEGRAPH := preload("res://mission/telegraph.gd")
var telegraph: Node = null              ## threat telegraph: every mid-run hostile is heard, mapped and told first


func _ready() -> void:
	held = hold
	process_mode = Node.PROCESS_MODE_DISABLED if held else Node.PROCESS_MODE_PAUSABLE
	_rng.randomize()
	add_child(_LOD.new())                 # distance culling for AI car detail and road props
	_STIM.reset()                         # stimulus bus: no listeners or posts from the last run
	civilians = _CIV.new()                # people dive clear; civilian tally for the feel log
	civilians.run = self
	add_child(civilians)
	mayhem = _MAYHEM.new()                # pooled flying parts, thrown drivers (full destruction)
	mayhem.name = "Mayhem"
	add_child(mayhem)
	telegraph = _TELEGRAPH.new()          # launch plan Phase 2: threats announced before they arrive
	telegraph.name = "Telegraph"
	telegraph.run = self
	add_child(telegraph)
	brain = _BRAIN.new()                  # enemy personas, utility tactics and attack turns (AI plan 3-4)
	brain.run = self
	add_child(brain)
	imprevisto = _IMPREVISTO.new()        # one NPC goes off script every 90-120 s (AI plan 5)
	imprevisto.run = self
	add_child(imprevisto)
	var args := OS.get_cmdline_user_args()
	autoplay = autoplay or force_autoplay or "--autoplay" in args
	embedded = embedded or force_embedded
	var jid := Game.current_job
	for a in args:
		if a.begins_with("--job="):
			jid = a.substr(6)
	if jid == "":
		jid = "aterro_intercept"
	if jid.begins_with("passeio_"):
		def = MissionDef.joyride(jid.substr(8), str(Game.joyride.get("tod", "dusk")), str(Game.joyride.get("weather", "clear")))
	else:
		def = MissionDef.load_id(jid)
	Game.current_job = jid
	CrashGuard.busy("run:" + jid)
	CrashGuard.context("job", jid)
	CrashGuard.context("camera", Game.settings.get("camera", "cockpit"))
	# Brawls and the cold open take a lighter shove into the wall (playtest 2026-12-09: one
	# takedown in the whole cold open, "too easy").
	BBVehicle.takedown_kmh = 28.0 if (def.type == "pancadaria" and def.layout != "") or def.type == "ambush" else BBVehicle.TAKEDOWN_KMH
	# The test driver plays a brawl the only way it can be won: no guns, so it hunts takedowns.
	if autoplay and def.type == "pancadaria":
		autoplay_ram = true
	weather_kind = Weather.for_job(def)
	for a in args:
		if a.begins_with("--weather="):
			weather_kind = a.substr(10)
	if OS.has_environment("BB_WEATHER"):
		weather_kind = OS.get_environment("BB_WEATHER")
	_environment(_tod())
	if def.layout != "":
		zone = Zone.new()
		zone.zone_id = def.layout
		for o in def.objectives:
			if String(o.get("kind", "")) == "sets":
				zone.job_sets = o.get("sets", [])
		district = zone
	else:
		# Built on a worker while the opening played (core/bg_build.gd), when there is one.
		var pre: District = _BG.take("run:" + def.district)
		district = pre if pre else District.new()
	district.name = "District"
	district.district_id = def.district
	add_child(district)
	goal = def.goal_offset if def.goal_offset > 0.0 else district.goal_s()
	if def.type == "ambush" and def.goal_offset <= 0.0:
		goal = district.length - District.TUNNEL_DEPTH     # the cold open ends at the tunnel mouth itself
	_spawn_player()
	_prewarm()
	if def.landmark != "":
		var lm := Landmarks.new()
		lm.district = district
		lm.id = def.landmark
		if zone and zone.zdef.markers.has(def.landmark):
			# In a zone the set piece stands at its own marker, facing along marker_dir.
			var at: Vector3 = zone.zdef.marker(def.landmark)
			lm.anchor = Transform3D(Basis.looking_at(zone.zdef.marker_dir.get(def.landmark, Vector3.FORWARD), Vector3.UP), at)
		lm.night = _tod() == "night"
		lm.player = player
		add_child(lm)
	if def.type == "escort":
		_spawn_ally()
		if autoplay and driver is AIDriver:
			driver.protect = ally
	time_left = def.time_limit
	if def.type == "helicoptero":
		_spawn_heli()
	for e in def.enemies:
		var xf: Variant = zone.marker_frame(e.marker) if zone and e.has("marker") else null
		var v := _spawn_enemy(e.kind, float(e.get("offset", 0.0)), float(e.get("lane", 1.75)), e.get("role", "target"), e.get("model", ""), e.get("colour", null), xf)
	# Seu Dito's collector after a missed instalment: one dark sedan (two after the second miss)
	# coming up from behind. Never in the cold open or a quick job.
	if Game.debt_collector and not Game.prologue and not Game.quick_mode and zone == null:
		Game.debt_collector = false
		for i in mini(Game.debt_missed, 2):
			_spawn_enemy("sedan", maxf(5.0, def.start_offset - 140.0 - i * 40.0), [-5.25, 5.25][i % 2], "chaser", "sedan", Color(0.22, 0.18, 0.14))
	heat = def.start_heat
	if zone:
		zone_job = ZoneJob.new()
		zone_job.name = "ZoneJob"
		zone_job.run = self
		zone_job.zone = zone
		zone_job.def = def
		add_child(zone_job)
	director = CombatDirector.new()
	director.name = "CombatDirector"
	director.run = self
	add_child(director)
	hud = RunHUD.new()
	hud.run = self
	add_child(hud)
	recorder = ReplayLog.new()
	recorder.name = "ReplayLog"
	add_child(recorder)
	Feel.cut_blocker = func(focus: Node) -> bool: return hostile_near(Feel.CUT_HOSTILE_M, focus)
	Feel.full_gap = Feel.FULL_GAP_PANCADARIA if def and def.type == "pancadaria" else Feel.FULL_GAP
	feel_log = FeelLog.new()
	feel_log.name = "FeelLog"
	feel_log.run = self
	add_child(feel_log)
	if Game.settings.get("ai_trace", true):
		ai_trace = _AI_TRACE.new()
		ai_trace.run = self
		add_child(ai_trace)
	if Game.dev_keys():
		var ov: Node = _AI_OVERLAY.new()
		ov.run = self
		add_child(ov)
	gunner.swapped.connect(func(id): if id != "" and WeaponSystem.SPECS.has(id): hud.toast(str(WeaponSystem.SPECS[id].name), 1.5))
	if gunner.weapons:
		gunner.weapons.mine_hit.connect(func(c): hud.toast("Mina pegou %s!" % {"target": "a carga", "escort": "a escolta", "police": "a viatura", "rival": "o rival"}.get(roles.get(c, ""), "um carro")))
		for id in gunner.weapons.weapons:
			hud.hint("%s: %s" % [WeaponSystem.SPECS[id].name, GameInput.weapon_key(id, false)], "arma_" + id)
	if def.type != "ambush":
		hud.hint("Nitro: %s / %s" % [GameInput.key_name("boost"), GameInput.pad_text(GameInput.button_name(GameInput.pad_button("boost")))], "nitro")
	if zone_job:
		hud.hint("Seta verde: o caminho pelas ruas até o próximo objetivo. O mapa mostra a mesma rota.", "seta_verde")
	var night: bool = _tod() == "night"
	district.set_night(night or weather_kind == "storm")
	for v in [player] + enemies:
		v.set_lights(lights_on())
	weather = Weather.new()
	weather.name = "Weather"
	weather.kind = weather_kind
	weather.run = self
	weather.env = env
	weather.sun = sun
	add_child(weather)
	var dens: int = TRAFFIC.get(jid, 8 if zone else 12)
	for a in args:
		if a.begins_with("--traffic="):
			dens = int(a.substr(10))
	if dens > 0:
		traffic = ZoneTraffic.new() if zone else Traffic.new()
		traffic.name = "Traffic"
		traffic.run = self
		traffic.district = district
		traffic.target_count = dens
		add_child(traffic)
	if zone_job:
		zone_job.setup()
	elif not def.mods.is_empty():
		# Job modifiers on a corridor job (Mission Builder Manual 2026-12-08); zone jobs add their own.
		var jm: Node = _JOB_MODS.new()
		jm.name = "JobMods"
		add_child(jm)
		jm.setup(self, def.mods)
	if not def.crew.is_empty():
		crew = _CREW.new()
		add_child(crew)
		crew.setup(self)
	if def.type in ["pega", "timed", "pancadaria", "escort", "coleta", "postos"]:   # escort: the protected car waits on the line with you
		state = "countdown"
		countdown = 4.0
		_hold_all(true)
	if held:
		return
	_begin()


## The held run goes live: same frame as the cut from the opening's last shot.
func release() -> void:
	if not held:
		return
	held = false
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_begin()


## Rolling start (Daniel 2026-12-10): the cold open picks up where the opening's last shot leaves
## off (cam=chase at 135 km/h, data/story/roteiro/01_abertura.story), so Chico's car comes in at
## chase speed with the Major's men already on its tail, not parked on the line.
const ROLLING_KMH := {"ambush": 130.0}

func _rolling_start() -> void:
	var kmh := float(ROLLING_KMH.get(def.type, 0.0))
	if kmh <= 0.0 or state != "live" or zone_job != null:
		return
	player.rolling_start(kmh)
	for e in _alive("chaser"):
		if not ai[e].hold:
			e.rolling_start(kmh - 4.0)
	if cams:
		cams.snap()


## The start of play: radio call, score, the radio dial, street beds, the mouse.
func _begin() -> void:
	var night: bool = _tod() == "night"
	var dens: int = traffic.target_count if traffic else 0
	_rolling_start()
	radio("start")
	# Phase 2: on the first try of a zone job, the countdown flies over the objective sites.
	if state == "countdown" and zone_job and not Game.quick_mode and not embedded:
		zone_job.flyover(countdown)
	if def.type == "pega" and not Game.quick_mode:
		# Engines only off the line (ch1 review v2): the pega cue comes in 6 s after the go.
		Sfx.music("", -11.0)
		get_tree().create_timer(countdown + 6.0).timeout.connect(func():
			if is_inside_tree() and state == "live":
				Sfx.music(_music_cue(), -11.0))
	else:
		Sfx.music(_music_cue(), -11.0)
	CarRadio.resume()
	CarRadio.changed.connect(_on_radio_changed)
	CarRadio.talk.connect(_on_radio_talk)
	CarRadio.story_line.connect(_on_story_line)
	if CarRadio.source != "trilha":
		_on_radio_changed.call_deferred(CarRadio.info())
	Sfx.ui("car_door", -10.0)
	# Street bed: city life always, passing traffic when the job has it. Night is quieter.
	var amb := ["city_day"]
	var vol := [-20.0 if night else -14.0]
	if dens > 0:
		amb.append("traffic_bed")
		vol.append(-20.0)
	# District beds (chapter 1 slice): the bay on the Aterro and the quays, a botequim in Lapa at night.
	match def.district:
		"aterro":
			amb.append("sea_bed")
			vol.append(-21.0)
		"porto":
			amb.append("sea_bed")
			vol.append(-24.0)
			_horn_next = 6.0
		"lapa":
			if night:
				amb.append("samba_bar")
				vol.append(-29.0)
	for w in weather.ambience():
		amb.append(w[0])
		vol.append(w[1])
	Sfx.ambience(amb, vol)
	Sfx.set_run_mix(true)
	if not autoplay:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Where the cargo is heading at the end of the district.
func _end_place() -> String:
	return {"aterro": "túnel", "ponte": "pedágio de Niterói"}.get(def.district, "galpão")


func lights_on() -> bool:
	return _tod() in ["night", "dusk"] or weather_kind in ["rain", "storm"]


var _heat_clock := 0.0
var _heat_hold := 0.0


## Feeds the music layers: a hostile within 70 m (or shots fired) brings the full band in; it
## holds a few seconds after the fight moves off. Races sit in the middle all the way.
func _music_heat(delta: float) -> void:
	_heat_clock -= delta
	if _heat_clock > 0.0 or player == null or not is_instance_valid(player):
		return
	_heat_clock = 0.25
	if OS.has_environment("BB_TRACE") and fmod(t, 2.0) < 0.26:
		var ps := district.offset_of(player.global_position)
		print("TRACE t=%.0f s=%.0f kmh=%.0f lat=%.1f special=%s" % [t, ps, player.kmh(), district.lateral_of(player.global_position, ps), district.special_at(ps, 0.0)])
	var h := 0.45 if def.type in ["pega", "timed"] else 0.0
	if state == "live" and (hostile_near(70.0) or (gunner and Input.is_action_pressed("fire_primary"))):
		_heat_hold = t + 4.0
	elif state == "live" and hostile_near(140.0):
		h = maxf(h, 0.5)
	if t < _heat_hold:
		h = 1.0
	if state == "done":
		h = 0.0
	Sfx.set_music_heat(h)


## Which cue scores this job: the boss for finales and the cold open, pega for races,
## the night groove after dark, the chase theme otherwise.
func _music_cue() -> String:
	if def.final or Game.prologue:
		return "music_chefe"
	if def.type == "pega":
		return "music_pega"
	# Per job type (Ch1 polish phase 5): tailing someone is the slow, low night cue whatever the
	# hour; a landmark set piece (Mauá, the Arcos) gets the big one. Heat still mixes calm/full.
	if def.type == "rabo":
		return "music_noturno"
	# The big cue is kept for the cold open, the chapter's set piece and finals (ch1 review v2:
	# it was used up in Mauá, the Arcos and Pedra do Sal before the pega).
	if def.dev_slot == "set_piece":
		return "music_chefe"
	if _tod() == "night":
		return "music_noturno"
	return "music_perseguicao"


func _environment(tod: String) -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = Atmosphere.sky_material()
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	# The mirrors see a shadowless twin of the sun instead of the sun itself: each mirror render
	# otherwise redraws the sun's shadow map (mirror draw calls fell ~55%, 2026-12-09 perf pass).
	sun.layers = CarCameras.SUN_LAYER
	add_child(sun)
	Atmosphere.apply(env, sun, tod, weather_kind)
	mirror_sun = DirectionalLight3D.new()
	mirror_sun.name = "MirrorSun"
	mirror_sun.shadow_enabled = false
	mirror_sun.layers = CarCameras.MIRROR_SUN_LAYER
	sun.add_child(mirror_sun)
	_sync_mirror_sun()


# ---------------------------------------------------------------- spawning

func _spawn_player() -> void:
	player = BBVehicle.new()
	Feel.player = player
	player.name = "PlayerCar"
	player.tuning = Game.build_tuning()
	player.set_meta("brand_tints", Game.brand_tints())   # CarUnder paints the brands you fitted
	var car: Dictionary = Game.CARS.get(Game.current_car, Game.CARS.hero_coupe)
	player.body_color = car.colour
	player.model_kind = car.model
	_OPALA.mark(player, Game.current_car)  # the hero is the Blender Opala, in the garage's paint (2026-12-18)
	player.engine_sound = car.get("engine", "")
	player.engine_pitch = float(car.get("pitch", 1.0))
	player.team = 0
	add_child(player)
	Game.apply_to_vehicle(player)
	VanityArt.dress(player)               # plates, decals, mascot, aero, charm (Gun Art Bible v1)
	player.teleport(zone.marker_frame(_zone_start()) if zone else district.frame_at(def.start_offset, -1.75, 0.9))
	player.destroyed.connect(_on_player_destroyed)
	cams = CarCameras.new()
	cams.vehicle = player
	add_child(cams)
	cams.set_mode(CarCameras.Mode.COCKPIT if Game.settings.get("camera", "cockpit") == "cockpit" else CarCameras.Mode.CHASE)
	cams.snap()
	Feel.cams = cams
	var ws: WeaponSystem = null
	if def.weapons_allowed:
		ws = WeaponSystem.new()
		ws.name = "Weapons"
		player.add_child(ws)
		ws.setup(player, Game.weapons_fitted)
	if autoplay:
		var a := AIDriver.new()
		a.vehicle = player
		a.district = district
		a.nav = zone
		a.mode = "race"
		a.lane = -1.75
		a.top_kmh = 185.0
		a.corner_grip = 0.78
		if def.type == "escort":
			a.mode = "escort"
			a.tactic = "ram"
			a.top_kmh = 150.0
		add_child(a)
		driver = a
	else:
		var d := PlayerDriver.new()
		d.vehicle = player
		add_child(d)
		driver = d
	gunner = PlayerGunner.new()
	gunner.vehicle = player
	gunner.weapons = ws
	gunner.cams = cams
	gunner.enabled = not autoplay
	add_child(gunner)


## Freeze-frame fix (perf 2026-12-09): the first car of each kind built its body, underbody and
## driver mid-drive (40-180 ms). While the job loads, build one of every traffic and enemy kind
## (with the tuning they spawn with) out of sight, plus the traffic driver pool, then drop them:
## the caches (CarArt, CarUnder, Occupants) keep the parts for the session.
static var _warmed := {}

func _prewarm() -> void:
	Occupants.warm()
	_MAYHEM.warm()
	if def.type == "ambush":
		_PROLOGUE_CRASH.warm()
	var holder := Node3D.new()
	holder.name = "Prewarm"
	holder.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(holder)
	var jobs := paint_jobs(def)
	for j in jobs:
		var key := "%s|%.3f|%.3f|%s" % [j[0], (j[1] as VehicleTuning).size.x, (j[1] as VehicleTuning).wheel_radius, (j[2] as Color).to_html()]
		if _warmed.has(key):
			continue
		_warmed[key] = true
		var v := BBVehicle.new()
		v.tuning = j[1]
		v.model_kind = j[0]
		v.body_color = j[2]
		v.team = j[3]
		v.freeze = true
		v.position = Vector3(0.0, -4000.0 - 20.0 * holder.get_child_count(), 0.0)
		holder.add_child(v)
	# Effects: their textures/meshes are built on first use, and adding them to the tree here
	# lets the renderer compile their pipelines during the load instead of at the first blast.
	if not _warmed.has("fx"):
		_warmed["fx"] = true
		var at := Vector3(0.0, -3000.0, 0.0)
		Effects.soft_smoke_mat()
		Effects.fireball(holder, at)
		Effects.embers(holder, at)
		Effects.billow(holder, at)
		Effects.billow(holder, at, 1.0, false)
		Effects.sparks(holder, at)
		Effects.sparks(holder, at, false)
		Effects.tyre_puff(holder, at)
		Effects.crash_debris(holder, at, 30.0)
		Effects.glass_burst(holder, at)
		holder.add_child(Effects.smoke_column())
		holder.add_child(Effects.engine_fire())
	holder.queue_free()


## Every car paint the job can put on the road (traffic colours, bosses and crews, enemies,
## the crew): [model, tuning, colour, team]. The opening bakes their paint templates in its
## still frames (BgBuild jobs) so the held cold open's _prewarm finds them done.
static func paint_jobs(def: MissionDef) -> Array:
	var jobs := []
	# Every traffic colour: CarArt bakes a template per model and paint (~100-180 ms cloud each), so
	# the first car of each new colour was a mid-drive stall (perf pass 2026-12-09).
	for k in Traffic.KINDS:
		for col in Traffic.KINDS[k].colours:
			jobs.append([Traffic.KINDS[k].model, Traffic.scaled_tuning(Traffic.KINDS[k]), col, 4])
	# Bosses (and their crews) named by the job's objectives: Turíbio's car came in at 180 ms.
	for o in def.objectives:
		var bid := str((o.get("chefe", {}) as Dictionary).get("boss", "")) if o.get("chefe", null) is Dictionary else str(o.get("boss", ""))
		if bid == "":
			continue
		var bd = load("res://mission/boss_def.gd").load_id(bid)
		if bd == null:
			continue
		var bspec: Dictionary = ENEMY.get(bd.kind, {})
		var btune: VehicleTuning = Traffic.scaled_tuning(Traffic.KINDS[bspec.body]) if bspec.has("body") else load("res://data/tuning/hero_coupe.tres")
		jobs.append([bd.model if bd.model != "" else str(bspec.get("model", "sedan")), btune, bd.colour, 1])
		# His crew comes in any enemy kind, all in his crew colour.
		for ek in ENEMY:
			var es: Dictionary = ENEMY[ek]
			var etune: VehicleTuning = Traffic.scaled_tuning(Traffic.KINDS[es.body]) if es.has("body") else load("res://data/tuning/hero_coupe.tres")
			jobs.append([str(es.model), etune, bd.crew_colour, 1])
	for k in ENEMY:
		var spec: Dictionary = ENEMY[k]
		var tune: VehicleTuning
		if spec.has("body"):
			tune = Traffic.scaled_tuning(Traffic.KINDS[spec.body])
		else:
			tune = load("res://data/tuning/hero_coupe.tres")
		jobs.append([spec.model, tune, spec.get("colour", Color.GRAY), int(spec.get("team", 1))])
	# The crew's own cars and drivers (Lia in the Cais arrives a few seconds in).
	for c in def.crew:
		var id := str(c.get("id", ""))
		if PeopleCast.IDS.has(id):
			Occupants.warm_spec(PeopleCast.by_id(id))
		var rs: Dictionary = _CREW.roster().get(id, {})
		if not rs.is_empty():
			var ctune: VehicleTuning = Traffic.scaled_tuning(Traffic.KINDS[rs.body]) if str(rs.get("body", "")) != "" else load("res://data/tuning/hero_coupe.tres")
			var cc: Array = rs.get("colour", [0.8, 0.8, 0.8])
			jobs.append([str(rs.get("model", "sedan")), ctune, Color(cc[0], cc[1], cc[2]), 4])
	return jobs


## A corridor car that comes for you mid-run, announced first (mission/telegraph.gd): heard, on the
## map and on the radio `lead` s before it appears at offset `s`; `setup` gets the car.
func _warned(tel: String, kind: String, s: float, lane: float, role: String, setup: Callable, lead := 3.0) -> void:
	lane = district.steer_clear(s, lane)
	var back := -1.0 if s < district.offset_of(player.global_position) else 1.0
	var route: Array = []
	for k in [40.0, 80.0, 120.0]:
		route.append(district.frame_at(maxf(5.0, s + back * k), district.steer_clear(s + back * k, lane), 0.9))
	telegraph.incoming(tel, district.frame_at(s, lane, 0.9), func(xf: Transform3D) -> BBVehicle:
		var e := _spawn_enemy(kind, 0.0, lane, role, "", null, xf)
		setup.call(e)
		return e, lead, route)


func _spawn_enemy(kind: String, offset: float, lane: float, role: String, model := "", colour: Variant = null, xf: Variant = null) -> BBVehicle:
	var spec: Dictionary = ENEMY[kind].duplicate()
	if model != "":
		spec.model = model
	elif role == "rival" and Game.CARS.has(def.pink_slip):
		# The rival drives the very car you win: Tião's Cometa, Marcão's Furacão, the Major's Viúva.
		spec.model = Game.CARS[def.pink_slip].model
		spec.colour = Game.CARS[def.pink_slip].colour
	if colour is Color:
		spec.colour = colour
	var v := BBVehicle.new()
	var tune: VehicleTuning
	if spec.has("body"):
		tune = Traffic.scaled_tuning(Traffic.KINDS[spec.body], spec.torque * (1.0 + 0.04 * (def.tier - 1)))
	else:
		tune = load("res://data/tuning/hero_coupe.tres").duplicate(true)
		tune.peak_torque *= spec.torque * (1.0 + 0.04 * (def.tier - 1))
		tune.mass_stock += spec.mass
	v.tuning = tune
	v.model_kind = spec.model
	v.body_color = spec.colour
	v.team = spec.team
	if v.team == 3:
		v.set_meta("driver_id", str(Story._cast_by_name.get(def.rival_name.to_lower(), "")))
	v.tyre_kind = ENEMY_TYRES.get(kind, "radial")
	# Wreck pass: enemies toughen 10% per tier (was 18%), so a tier-matched escort takes about
	# 4 to 8 s of held trigger at a realistic hit rate instead of 10+ at tier 4.
	# Tier 1 enemies are 15% softer (Ch1 polish phase 3: trigger time per kill ran 12-15 s against
	# a 4-8 s target with the stock MG); each tier above adds 10%.
	var hp_k := (1.0 + 0.10 * (def.tier - 1)) * (0.85 if def.tier <= 1 else 1.0)
	v.armour_hp = spec.armour * hp_k
	v.chassis_hp = spec.chassis * hp_k
	if kind == "van" and def.tier <= 1:
		# The stock MG against the cargo van ran 12-13 s of trigger (bot and Daniel alike).
		v.armour_hp = 100.0
		v.chassis_hp = 180.0
	elif kind == "van" and role == "target" and def.tier == 2:
		# Tier-2 cargo van in a convoy (lapa_comboio 2026-12-08): 400 HP behind two escorts and the
		# blindado ran 13-56 s of trigger per kill against the 4-8 s target; the bot won 1 in 6.
		v.armour_hp = 115.0
		v.chassis_hp = 200.0
	v.name = "%s_%d" % [kind, enemies.size()]
	add_child(v)
	if xf is Transform3D:
		v.teleport(xf)                               # zone: placed at a marker
	else:
		lane = district.steer_clear(offset, lane)        # never inside a narrow's kerb or a branch island
		v.teleport(district.frame_at(offset, lane, 0.9))
	var a := AIDriver.new()
	a.vehicle = v
	a.district = district
	a.nav = zone
	a.target = player
	a.lane = lane
	match role:
		"target":
			a.mode = "flee"
			a.cruise_kmh = 92.0
		"escort":
			a.mode = "escort"
			a.top_kmh = 165.0
			a.can_shoot = true
			a.tactic = {"sedan": "flank", "pickup": "block"}.get(kind, "ram")
		"police":
			a.mode = "pursue"
			a.top_kmh = 140.0
			a.corner_grip = 0.8
			a.pass_slack = 7.0      # getaways: traffic slows the police more than you (loop_test 2026-12-08)
		"chaser":
			# Cold open: the Major's men. Those placed down the road wait until you're close.
			# Playtest 2026-12-09: at 150 km/h they fell behind Chico's car and the cold open had
			# one takedown; now they close up alongside, where a shove puts them in the wall.
			a.mode = "pursue"
			a.top_kmh = 172.0
			a.corner_grip = 0.82
			a.aggression = 1.15
			a.can_shoot = true
			a.tactic = {"sedan": "flank", "pickup": "block"}.get(kind, "ram")
			a.hold = offset > def.start_offset + 60.0
		"hunter":
			# Escort jobs: they come for the car you protect (every third one for you).
			a.mode = "escort"
			a.top_kmh = 160.0
			a.can_shoot = true
			a.tactic = {"sedan": "flank", "pickup": "block"}.get(kind, "ram")
			if ally and enemies.size() % 3 != 2:
				a.target = ally
			a.hold = true      # parked ambush: wakes when the convoy gets close (_tick_escort)
		"brawler":
			# Pancadaria: comes for you and leans on you; no guns.
			a.mode = "pursue"
			a.tactic = "ram"
			a.top_kmh = 168.0 + 6.0 * def.tier     # fast enough to catch you from behind
			a.corner_grip = 0.82
			a.aggression = 1.2
		"racer":
			# Pancadaria: racing down the road ahead; catch it and put it in the wall.
			a.mode = "flee"
			a.cruise_kmh = 112.0 + 6.0 * def.tier
			a.top_kmh = 150.0
		"lead":
			# Rabo: the car you tail. Drives to its hideout; never fights.
			a.mode = "cruise"
			a.cruise_kmh = 58.0
		"rival":
			a.mode = "race"
			a.top_kmh = {"aterro_pega_marcao": 171.0, "aterro_pega": 165.0}.get(def.id, 178.0)   # Copacabana's long straights favour the V8; Tião is the first pega, on a stock car
			a.corner_grip = {"aterro_pega": 0.79}.get(def.id, 0.84) * Game.rival_grip_mult()    # the long twisty Lapa made 0.9 unbeatable for anyone short of perfect
			# The rival tunes up too (ch1 review v2 2026-12-08: three tier-2 parts bought before
			# Tião's pega won it by 325 m). Each speed part (engine, gearbox, tyres) above the job's
			# tier gives him +1.5% speed and grip, up to +6%, so the shop still helps but doesn't buy
			# the race. Handling parts don't count: they already cost the player handling (D6).
			var over := 0
			for slot in ["engine", "gearbox", "tyres"]:
				over += maxi(0, int(Game.upgrades.get(slot, 1)) - def.tier)
			var tune_k := 1.0 + minf(0.015 * over, 0.06)
			a.top_kmh *= tune_k
			a.corner_grip *= tune_k
			a.can_shoot = def.weapons_allowed
	add_child(a)
	# Loadouts: the base gun, plus tier extras (oil for escorts from tier 2, smoke for cargo).
	var loadout: Array = (spec.weapon as Array).duplicate() if spec.weapon is Array else ([spec.weapon] if spec.weapon != "" else [])
	if role == "escort" and def.tier >= 2 and kind == "sedan":
		loadout.append("oil")
	if role == "target" and def.tier >= 2:
		loadout.append("smoke")
	if not loadout.is_empty():
		var ws := WeaponSystem.new()
		player_safe_add(v, ws)
		ws.setup(v, loadout)
		a.weapons = ws
		a.can_shoot = a.can_shoot or loadout.has("cannon")
	if spec.has("boss"):
		v.set_meta("boss", spec.boss)
		if role != "rival":
			a.top_kmh = 130.0
			a.ram = true
	enemies.append(v)
	ai[v] = a
	roles[v] = role
	v.destroyed.connect(_on_enemy_destroyed.bind(v))
	return v


func _tod() -> String:
	if def and def.time_of_day != "":
		return def.time_of_day
	return TIME_OF_DAY.get(Game.current_job, "noon")


func player_safe_add(v: BBVehicle, n: Node) -> void:
	n.name = "Weapons"
	v.add_child(n)


func _protect_links() -> void:
	var target_list := enemies.filter(func(e): return roles[e] == "target")
	for e in enemies:
		if roles[e] == "escort" and target_list.size() > 0:
			ai[e].protect = target_list[enemies.find(e) % target_list.size()]


func _hold_all(on: bool) -> void:
	for e in enemies:
		ai[e].hold = on
	if ally and ai.has(ally):
		ai[ally].hold = on      # the escorted car waits for the countdown too (it used to leave without you)
	driver.hold = on


# ---------------------------------------------------------------- loop

func _sync_mirror_sun() -> void:
	if mirror_sun and sun:
		mirror_sun.light_energy = sun.light_energy
		mirror_sun.light_color = sun.light_color
		mirror_sun.visible = sun.visible


func _physics_process(delta: float) -> void:
	_sync_mirror_sun()
	t += delta
	if t < 0.05:
		_protect_links()
	if autoplay:
		_autoplay_gunner()
	_crash_hold(delta)
	_update_crates()
	_update_loose_parts()
	_music_heat(delta)
	_pad_back(delta)
	_pad_holds(delta)
	_out_of_bounds(delta)
	if _horn_next > 0.0:
		_horn_next -= delta
		if _horn_next <= 0.0:
			Sfx.ui("ship_horn", -22.0)
			_horn_next = randf_range(28.0, 55.0)
	match state:
		"countdown":
			var before := ceili(countdown - 0.5)
			countdown -= delta
			var after := ceili(countdown - 0.5)
			if after != before and after <= 3:
				Sfx.ui("beep_go" if after <= 0 else "beep", -4.0)
			if countdown <= 0.0:
				_hold_all(false)
				state = "live"
				radio("go")
		"live":
			match def.type if zone_job == null else "zone":       # a zone job runs its own rules
				"intercept":
					_tick_intercept()
					_pace(delta)
				"getaway":
					_tick_getaway(delta)
				"pega":
					_tick_pega()
				"timed":
					_tick_timed(delta)
				"escort":
					_tick_escort()
					_pace(delta)
				"ambush":
					_tick_ambush(delta)
				"pancadaria":
					_tick_pancadaria(delta)
				"helicoptero":
					_tick_heli(delta)
				"passeio":
					_tick_joyride()
			if zone_job:
				zone_job.tick(delta)
			else:
				var ps := district.offset_of(player.global_position)
				if ps > district.route_length * 0.5:
					radio("half")
		"ending":
			end_timer -= delta
			if _autostop:
				_auto_stop(delta)
			# Let the car finish pulling up (and the shot breathe) before the debrief.
			var rolling := _autostop and absf(player.speed) > 1.5 and end_timer > -5.0
			if end_timer <= 0.0 and not rolling:
				_finish()


## Cold open. Chasers wake as you reach them and fresh ones join from behind; near the
## tunnel an unmarked black car blocks every lane, and at the block the car is lost.
var _ambush_wave := 18.0
var _ambush_block := false
var _ambush_sprung := false

func _tick_ambush(delta: float) -> void:
	if prologue_crash:
		return                              # the crash scene drives from here (mission/prologue_crash.gd)
	var ps := district.offset_of(player.global_position)
	# The cold open is a story beat: Chico's car is lost at the tunnel block, never on the way
	# (ch1 review 2026-12-08: Daniel died at 35 s once and the prologue fell apart).
	player.chassis_floor = 8.0 if not _ambush_sprung else 0.0
	for e in _alive("chaser"):
		if ai[e].hold and absf(district.offset_of(e.global_position) - ps) < 150.0:
			ai[e].hold = false
			e.set_lights(true)
			# Phase 2: the chase forms where you can see and hear it (lights, tyres, a ring on the map).
			telegraph.announce("ambush", e.global_position)
	_ambush_wave -= delta
	if _ambush_wave <= 0.0 and _alive("chaser").size() < 5 and ps > 200.0 and goal - ps > 500.0:
		_ambush_wave = 13.0
		_warned("ambush", ["sedan", "pickup"][_rng.randi() % 2], ps - 110.0, [-5.25, 5.25][_rng.randi() % 2], "chaser", func(e: BBVehicle) -> void:
			ai[e].hold = false
			e.set_lights(true)
			radio("backup"), 2.5)
	objective = "Fuja dos homens do Major até o túnel"
	var awake := _alive("chaser").filter(func(e): return not ai[e].hold).size()
	objective_sub = "Túnel a %d m  ·  %d na tua cola" % [int(maxf(0.0, goal - ps)), awake]
	if not _ambush_block and goal - ps < 420.0:
		_ambush_block = true
		var bs := goal - 30.0
		for lane in District.LANES:
			var e := _spawn_enemy("patrol", bs, lane, "block", "sedan", Color(0.05, 0.05, 0.06))   # unmarked: plain black sedans
			var f := district.frame_at(bs + _rng.randf_range(-2.0, 2.0), lane, 0.9)
			f.basis = f.basis * Basis(Vector3.UP, deg_to_rad(_rng.randf_range(70.0, 105.0)))
			e.teleport(f)
			ai[e].hold = true
			e.armour_hp = 2000.0
			e.chassis_hp = 2000.0
			e.set_lights(true)
		if traffic:
			for c in traffic.cars.duplicate():
				if district.offset_of(c.global_position) > bs - 80.0:
					traffic._remove(c)
		radio("block")
		telegraph.announce("block", district.point_at(bs), false)
	if _ambush_block and not _ambush_sprung and ps > goal - 30.0 - _CRASH_LEAD:
		# Daniel 2026-12-09: the cold open ends in a crash scene, not a car blowing up in place.
		_ambush_sprung = true
		player.last_attacker = null
		prologue_crash = _PROLOGUE_CRASH.new()
		prologue_crash.name = "PrologueCrash"
		prologue_crash.run = self
		add_child(prologue_crash)


## Metres before the block where the game takes the wheel for the crash scene (~1.15 s of
## cockpit at 125 km/h, then the cut to the wall).
const _CRASH_LEAD := 110.0
var prologue_crash: Node = null


## The crash scene has played out (black, the radio line): end the night, on to the career.
func prologue_crash_done() -> void:
	if state == "ending" or state == "done":
		return
	_end(false, "Viatura sem placa na boca do túnel.", true)
	end_timer = 0.0


## Feel targets (review 2026-12-04): first contact within 20 s and a wreck every 30-45 s in combat
## jobs. The job's own cars set the scene; when nobody has been in a fight with you for a while
## (no hostile within CONTACT of you for QUIET seconds) a hunter is sent up from behind. After you
## wreck a car the next one is held back PACE_AFTER_KILL seconds so the fights don't run together.
const PACE_FIRST := 7.0
const PACE_QUIET := 11.0
const PACE_AFTER_KILL := 26.0
const PACE_CONTACT := 60.0
const PACE_MAX_WAVES := 5
const PACE_MERCY := 30.0       ## player chassis % below which the director sends nobody new
var _pace_next := PACE_FIRST
var _pace_quiet := 0.0
var _pace_waves := 0

func _pace(delta: float) -> void:
	if player == null or player.is_wrecked:
		return
	_pace_quiet = 0.0 if hostile_near(PACE_CONTACT) else _pace_quiet + delta
	var ps := district.offset_of(player.global_position)
	if t < _pace_next or _pace_waves >= PACE_MAX_WAVES or goal - ps < 450.0:
		return
	if t > PACE_FIRST + 0.1 and _pace_quiet < PACE_QUIET:
		return
	if t <= PACE_FIRST + 0.1 and _pace_quiet < PACE_FIRST - 0.5:
		return
	# Mercy: a car hanging together by its welds gets a breather instead of fresh company.
	if float(player.condition["chassis"]) < PACE_MERCY:
		return
	# Somebody already coming for you (awake, within 160 m, not riding with the convoy) arrives first.
	for e in enemies:
		if is_instance_valid(e) and not e.is_wrecked and e.team != player.team and e.team != 4 and roles[e] != "target":
			var ea: AIDriver = ai[e]
			if not ea.hold and ea.protect == null and ea.target == player and e.global_position.distance_to(player.global_position) < 160.0:
				return
	_pace_next = t + 20.0
	# First the convoy's own escorts drop back to stop you, one at a time, nearest first.
	var best: BBVehicle = null
	var bd := 1.0e6
	for e in _alive("escort"):
		var ea: AIDriver = ai[e]
		if ea.protect != null and not ea.hold:
			var d: float = e.global_position.distance_to(player.global_position)
			if d < bd:
				bd = d
				best = e
	if best:
		ai[best].protect = null
		ai[best].target = player
		return
	_pace_waves += 1
	var kind := "pickup" if def.tier >= 2 and _rng.randf() < 0.35 else "sedan"
	_warned("hunter", kind, maxf(5.0, ps - 120.0), [-5.25, -1.75, 1.75, 5.25][_rng.randi() % 4], "hunter", func(e: BBVehicle) -> void:
		var a: AIDriver = ai[e]
		a.hold = false
		a.target = player
		var s_now := district.offset_of(player.global_position)
		e.linear_velocity = district.forward_at(s_now) * maxf(25.0, player.linear_velocity.length() + 8.0)
		e.set_lights(lights_on())
		radio("backup"))


## A live hostile (not civilian traffic, not `exclude`) within `radius` metres of the player.
func hostile_near(radius: float, exclude: Node = null) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	for e in enemies:
		if is_instance_valid(e) and e != exclude and not e.is_wrecked and e.team != player.team and e.team != 4 \
				and not e.has_meta("surrendered") and not e.has_meta("deserted"):
			if e.global_position.distance_to(player.global_position) < radius:
				return true
	return false


func _alive(role: String) -> Array:
	return enemies.filter(func(e): return roles[e] == role and not e.is_wrecked)


func _tick_intercept() -> void:
	var targets := _alive("target")
	objective = "Destrua a carga antes do %s" % _end_place()
	objective_sub = "%d restante%s" % [targets.size(), "" if targets.size() == 1 else "s"]
	if targets.is_empty():
		_end(true, "A carga virou sucata.")
		return
	var ps := district.offset_of(player.global_position)
	for e in targets:
		if ai[e].s > district.goal_s() - 10.0:
			_end(false, "Uma perua chegou ao %s com a carga." % _end_place())
			return
		# A convoy keeps together: cargo that has run far ahead of a fight eases off for its
		# escort, so being tied up by the escort costs time, not the whole job (loop_test
		# lapa_comboio 2026-12-08: 50 s in the escort brawl, cargo 1,500 m gone, lost 3 of 3).
		var a: AIDriver = ai[e]
		if a.mode == "flee":
			a.cruise_kmh = 92.0 if ai[e].s - ps < 320.0 else 66.0
		# Oh-shit beat (ch1 review v2, item 13): a hurt van sheds its load out of the back doors,
		# crates tumbling at you at speed. Twice: at 65% and 35% health.
		var shed := int(e.get_meta("shed", 0))
		var hf: float = e.health_fraction()
		if (shed == 0 and hf < 0.65) or (shed == 1 and hf < 0.35):
			e.set_meta("shed", shed + 1)
			_shed_crates(e, 3 if shed == 0 else 4)


var crates_shed := 0                     ## tests read it

func _shed_crates(e: BBVehicle, n: int) -> void:
	var back: Vector3 = e.global_transform.basis.z
	var side: Vector3 = e.global_transform.basis.x
	for i in n:
		var rb := RigidBody3D.new()
		rb.mass = 45.0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.84, 0.62, 0.68)
		cs.shape = bs
		rb.add_child(cs)
		var mi := _ITEMS.node(_ITEMS.crate_mesh(true), "Crate")    # item language: a real caixote
		mi.position.y = -bs.size.y * 0.5
		rb.add_child(mi)
		rb.set_meta("surface_name", "wood")
		district.add_child(rb)
		rb.global_position = e.global_position + back * (2.9 + 0.6 * i) + side * randf_range(-0.6, 0.6) + Vector3.UP * (1.0 + 0.3 * i)
		rb.rotation = Vector3(randf() * 0.5, randf() * TAU, randf() * 0.5)
		# Out the back doors: the van's speed minus a shove backwards, so they land in your lane.
		rb.linear_velocity = e.linear_velocity + back * randf_range(5.0, 9.0) + side * randf_range(-2.5, 2.5) + Vector3.UP * randf_range(1.5, 3.0)
		rb.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-3, 3), randf_range(-4, 4))
		get_tree().create_timer(18.0).timeout.connect(rb.queue_free)
		crates_shed += 1
	Sfx.at("crash_heavy_2", e.global_position, -2.0)
	hud.flair("CAIXOTE NA PISTA!")


func _tick_getaway(delta: float) -> void:
	var police := _alive("police")
	var nearest := 1.0e6
	for p in police:
		nearest = minf(nearest, p.global_position.distance_to(player.global_position))
	for p in police:
		ai[p].can_shoot = heat >= 2
	if heat > 0:
		if nearest > CLEAR_DIST:
			heat_clear += delta
			if heat_clear > CLEAR_TIME:
				heat -= 1
				heat_clear = 0.0
				radio("heat_down")
				if heat == 0:
					for p in police:
						if p.global_position.distance_to(player.global_position) > 120.0:
							_remove_enemy(p)
		else:
			heat_clear = 0.0
		police_timer -= delta
		var ps := district.offset_of(player.global_position)
		if heat >= 2 and police.size() < heat and police_timer <= 0.0 and ps > 200.0:
			police_timer = 14.0
			_warned("police", _cop_kind(), ps - 170.0, [-5.25, 5.25][_rng.randi() % 2], "police", func(e: BBVehicle) -> void:
				e.set_lights(true)
				radio("backup"))
	_tick_roadblocks()
	var ps2 := district.offset_of(player.global_position)
	objective = "Chegue ao esconderijo sem polícia na cola"
	if heat > 0:
		objective_sub = "Despistando: %d s" % ceili(CLEAR_TIME - heat_clear) if nearest > CLEAR_DIST else "Polícia a %d m (fique a %d m por %d s)" % [int(nearest), int(CLEAR_DIST), int(CLEAR_TIME)]
	else:
		objective_sub = "Limpo. Esconderijo a %d m" % int(maxf(0.0, goal - ps2))
	if ps2 >= goal:
		if heat == 0:
			_end(true, "Entregou o pacote no esconderijo, limpo.")
		else:
			objective_sub = "Não entre com a polícia atrás! Despiste primeiro."


## At heat 2+ the police block the road ahead: parked cars across three lanes and a spike strip
## over the fourth. Ram a car (it hurts) or take the spikes (tyres). Once you're past or close,
## the parked cars join the chase.
func _tick_roadblocks() -> void:
	var ps := district.offset_of(player.global_position)
	var max_blocks := 1 if def.tier <= 1 else 2
	if heat >= 2 and roadblocks.size() < max_blocks and ps > _next_block - 340.0 and goal - ps > 600.0:
		var bs := ps + 330.0
		_next_block = bs + 1200.0
		_roadblock(bs)
	for rb in roadblocks:
		if rb[2]:
			continue
		# The parked cars only give chase once you're through: they come from behind, not head-on.
		if ps > rb[0] + 6.0:
			rb[2] = true
			for c in rb[1]:
				if is_instance_valid(c) and ai.has(c):
					ai[c].hold = false
					ai[c].mode = "pursue"
					c.set_lights(true)


func _roadblock(bs: float) -> void:
	bs = district.clear_s(bs)            # never inside a narrow or a branch: the open lane must exist
	var open: float = District.LANES[_rng.randi() % District.LANES.size()]
	var parked := []
	for lane in District.LANES:
		if lane == open:
			continue
		if _alive("police").size() >= MAX_POLICE:
			break
		var e := _spawn_enemy(_cop_kind(), bs, lane, "police")
		var f := district.frame_at(bs + _rng.randf_range(-2.0, 2.0), lane, 0.9)
		f.basis = f.basis * Basis(Vector3.UP, deg_to_rad(_rng.randf_range(65.0, 110.0)))
		e.teleport(f)
		ai[e].hold = true
		e.set_lights(true)
		parked.append(e)
	var sp := SpikeStrip.new()
	add_child(sp)
	var sf := district.frame_at(bs - 10.0, open, 0.0)
	sp.global_transform = sf
	district.blocks.append([bs - 90.0, bs + 12.0, open])
	telegraph.announce("block", district.point_at(bs), true)      # Phase 2: told and mapped 330 m out
	if traffic:
		for c in traffic.cars.duplicate():
			var cs := district.offset_of(c.global_position)
			if cs > bs - 60.0 and cs < bs + 20.0:
				traffic._remove(c)
	roadblocks.append([bs, parked, false])
	hud.toast("Barreira policial à frente! Uma faixa livre, com espinhos.", 4.0)
	Sfx.ui("radio_squelch", -4.0)


## Contra o relógio: reach the goal before the clock runs out; seconds left pay a bonus.
## Joy ride: no job, just the road. Ends at the end of the district (or from the pause menu).
func _tick_joyride() -> void:
	var ps := district.offset_of(player.global_position)
	objective = def.title
	objective_sub = "Fim da pista a %.1f km  ·  Esc para sair" % (maxf(0.0, goal - ps) / 1000.0)
	if ps >= goal:
		_end(true, "Fim do passeio.")


func _tick_timed(delta: float) -> void:
	time_left -= delta
	var ps := district.offset_of(player.global_position)
	objective = "Chegue ao destino antes do tempo acabar"
	objective_sub = "%d:%02d  ·  faltam %.1f km" % [int(maxf(time_left, 0.0)) / 60, int(maxf(time_left, 0.0)) % 60, maxf(0.0, goal - ps) / 1000.0]
	if time_left < 20.0:
		radio("hurry")
	if ps >= goal:
		_end(true, "Chegou com %d s de folga." % int(time_left))
	elif time_left <= 0.0:
		_end(false, "O relógio venceu. A entrega chegou tarde.")


## Pancadaria: a takedown attack against the clock. The road keeps a pack of the gang's cars
## around you, racers ahead to run down and brawlers that come at you; no guns, only the car.
var _pk_spawn := 0.0
var pk_brawlers := 0                 ## brawlers sent so far (tests read it)

## Boss: the Major's helicopter hunts you along the route. Shoot it down before the end of the
## road; it comes in low ahead of you to hover (the window), overflies with the door gun and, once
## hurt, dives to lay rockets across the road. Patrols from the job's enemy list join in.
var heli: Helicopter = null
var _heli_down_t := -1.0

func _spawn_heli() -> void:
	heli = Helicopter.new()
	heli.name = "Gaviao"
	heli.district = district
	heli.target = player
	heli.hard = float(Game._diff().dmg)
	add_child(heli)
	heli.place_behind(def.start_offset)
	heli.gun_enabled = false            # holds fire through the countdown
	heli.phase_changed.connect(func(ph: int):
		radio("heli_phase%d" % ph)
		if hud:
			hud.toast("O Gavião %s" % ("pegou foguetes!" if ph == 2 else "tá soltando fumaça!")))
	heli.move_started.connect(func(m: String):
		if m == "hover":
			radio("heli_hover")
		elif m == "rockets":
			radio("heli_rockets"))
	heli.destroyed.connect(func():
		kills += 1
		_heli_down_t = t
		radio("heli_down")
		if cams and not Game.quick_mode:
			cams.cinematic(heli, 2.4))


func _tick_heli(_delta: float) -> void:
	if heli == null or not is_instance_valid(heli):
		return
	heli.gun_enabled = true
	var ps := district.offset_of(player.global_position)
	objective = "Derrube o Gavião do Major"
	if heli.is_wrecked:
		objective_sub = "Ele caiu!"
		if _heli_down_t >= 0.0 and t - _heli_down_t > 3.0:
			_end(true, "O Gavião do Major caiu na pista e queimou.")
		return
	var bar := int(round(heli.hp / Helicopter.MAX_HP * 10.0))
	objective_sub = "Gavião %s %d%%  ·  fim da pista a %d m" % ["■".repeat(bar) + "□".repeat(10 - bar),
		int(heli.hp / Helicopter.MAX_HP * 100.0), int(maxf(0.0, goal - ps))]
	if ps >= goal:
		_end(false, "O Gavião seguiu você até o fim da pista. O Major sabe pra onde você foi.")


func _tick_pancadaria(delta: float) -> void:
	time_left -= delta
	var ps := district.offset_of(player.global_position)
	var n := director.takedowns if director else 0
	var marks := def.medal_marks()
	var medal := "OURO" if n >= marks[2] else ("PRATA" if n >= marks[1] else ("BRONZE" if n >= marks[0] else ""))
	var next: int = marks[0] if n < marks[0] else (marks[1] if n < marks[1] else marks[2])
	objective = "Dançaram: %d / %d%s" % [n, next, ("  ·  " + medal) if medal != "" else ""]
	objective_sub = "%d:%02d  ·  sem armas: muro, trânsito, capotada" % [int(maxf(time_left, 0.0)) / 60, int(maxf(time_left, 0.0)) % 60]
	if time_left < 20.0:
		radio("hurry")
	# Keep the pack topped up; clear wrecks and stragglers far behind.
	for e in enemies.duplicate():
		if district.offset_of(e.global_position) < ps - 220.0:
			_remove_enemy(e)
	var alive := enemies.filter(func(e): return not e.is_wrecked)
	_pk_spawn -= delta
	if alive.size() < 4 + def.tier and _pk_spawn <= 0.0 and goal - ps > 350.0:
		_pk_spawn = 1.6
		var brawlers := alive.filter(func(e): return roles[e] == "brawler").size()
		var lane: float = District.LANES[_rng.randi() % 4]
		var e: BBVehicle
		if brawlers < 2 and _rng.randf() < 0.6:
			# From behind once there's road behind you; at the very start, a little way ahead.
			var bs := ps - 110.0 if ps > 160.0 else ps + 70.0
			e = _spawn_enemy(["sedan", "pickup"][_rng.randi() % 2], bs, lane, "brawler")
			pk_brawlers += 1
		else:
			e = _spawn_enemy(["sedan", "wagon", "sedan"][_rng.randi() % 3], ps + _rng.randf_range(160.0, 260.0), lane, "racer")
		e.set_lights(_tod() != "noon")
	if time_left <= 0.0 or ps >= goal:
		var why := "Tempo!" if time_left <= 0.0 else "Fim da pista!"
		if n >= marks[0]:
			_end(true, "%s %d dançaram: %s." % [why, n, medal.to_lower()])
		else:
			_end(false, "%s %d de %d dançaram." % [why, n, marks[0]])


## A zone job's start marker: objectives {"kind": "start", "marker": ...}, else "start".
func _zone_start() -> String:
	for o in def.objectives:
		if o.get("kind", "") == "start":
			return String(o.get("marker", "start"))
	return "start"


func _spawn_ally() -> void:
	var spec: Dictionary = def.ally
	var kind: String = spec.get("kind", "sedan")
	var e: Dictionary = ENEMY.get(kind, ENEMY.sedan)
	var v := BBVehicle.new()
	var tune: VehicleTuning
	if e.has("body"):
		tune = Traffic.scaled_tuning(Traffic.KINDS[e.body], e.torque)
	else:
		tune = load("res://data/tuning/hero_coupe.tres").duplicate(true)
		tune.peak_torque *= e.torque
	v.tuning = tune
	v.model_kind = spec.get("model", e.model)
	v.body_color = spec.get("colour", Color(0.92, 0.9, 0.84))
	v.team = 0
	v.armour_hp = float(spec.get("armour", 120.0))      # per job in the MissionDef's ally dict
	v.chassis_hp = float(spec.get("chassis", 300.0))
	v.name = "Ally"
	add_child(v)
	if zone and spec.has("marker"):
		v.teleport(zone.marker_frame(String(spec.marker)))
	else:
		v.teleport(district.frame_at(float(spec.get("offset", 70.0)), float(spec.get("lane", 1.75)), 0.9))
	var a := AIDriver.new()
	a.vehicle = v
	a.district = district
	a.nav = zone
	a.mode = "cruise"
	a.lane = float(spec.get("lane", 1.75))
	a.cruise_kmh = float(spec.get("kmh", 85.0))
	add_child(a)
	ai[v] = a
	roles[v] = "ally"
	ally = v
	var nm: String = spec.get("name", "o carro")
	v.destroyed.connect(func(_by): _end(false, "%s não chegou. Mataram o carro." % (nm.substr(0, 1).to_upper() + nm.substr(1))))


## Escolta: keep the ally alive to the end. It waits for you if you fall far behind.
func _tick_escort() -> void:
	if ally == null or ally.is_wrecked:
		return
	var a: AIDriver = ai[ally]
	var as_ := district.offset_of(ally.global_position)
	var ps := district.offset_of(player.global_position)
	var base := float(def.ally.get("kmh", 85.0))
	a.cruise_kmh = base if as_ - ps < 140.0 else base * 0.5
	var nm: String = def.ally.get("name", "o carro")
	objective = "Proteja %s até o fim do caminho" % nm
	var cap := nm.substr(0, 1).to_upper() + nm.substr(1)
	objective_sub = "%s: %d%%  ·  faltam %d m" % [cap, int(ally.health_fraction() * 100.0), int(maxf(0.0, goal - as_))]
	if ally.health_fraction() < 0.35:
		radio("ally_hurt")
	if as_ >= goal:
		_end(true, "%s chegou inteiro." % cap)


func _tick_pega() -> void:
	var rivals := enemies.filter(func(e): return roles[e] == "rival")
	var ps := district.offset_of(player.global_position)
	var rs: float = ai[rivals[0]].s if rivals.size() > 0 else 0.0
	objective = "Pega até o %s: vale o documento do carro" % ("túnel" if def.district == "aterro" else "fim da Lapa")
	objective_sub = ("1º lugar, %d m à frente" % int(ps - rs)) if ps >= rs else ("2º lugar, %d m atrás" % int(rs - ps))
	# The margin goes in the result line (the debrief and FeelLog's reason column show it), so a
	# lost pega says how close it was and the tuning reads real gaps (polish 2026-12-08).
	if ps >= goal:
		_end(true, "Ganhou a pega por %d m. O carro %s agora é seu." % [int(maxf(0.0, ps - rs)), _of_rival()])
	elif rs >= goal:
		_end(false, "%s chegou primeiro, %d m à frente." % [def.rival_name, int(maxf(0.0, rs - ps))])
	elif rivals.size() > 0 and rivals[0].is_wrecked:
		_end(true, "O carro %s não aguentou. Vitória por W.O." % _of_rival())


## Wrecking a police car never ends a chase: heat goes up a level and the radio sends
## two more cars from behind (fewer if the road is already full of them).
const COP_DOWN_LINES := ["Viatura abatida! Todas as unidades, reforço!", "Derrubaram uma viatura! Fecha esse carro!",
	"Policial ferido! Mandem tudo que tiver!"]
const MAX_POLICE := 4               ## live police at once, roadblock cars included (balance pass: 6 swamped tier 3-4)

## Beetles at first; the rádio-patrulha sedans join once the heat is up.
func _cop_kind() -> String:
	return "patrol" if heat >= 2 and _rng.randf() < 0.5 else "police"


func _cop_down() -> void:
	heat = mini(heat + 1, 3)
	heat_clear = 0.0
	hud.radio("Rádio PX", COP_DOWN_LINES[_rng.randi() % COP_DOWN_LINES.size()])
	var ps := district.offset_of(player.global_position)
	var n := mini(2, MAX_POLICE - _alive("police").size())
	for i in n:
		cop_spawns += 1
		_warned("police", _cop_kind(), maxf(5.0, ps - 150.0 - i * 30.0), [-5.25, 5.25][i % 2], "police", func(e: BBVehicle) -> void:
			e.set_lights(true), 2.5 + i * 1.5)
	police_timer = 10.0


func _remove_enemy(e: BBVehicle) -> void:
	enemies.erase(e)
	if ai.has(e):
		ai[e].queue_free()
		ai.erase(e)
	roles.erase(e)
	e.queue_free()


func _unhandled_input(event: InputEvent) -> void:
	# R puts the car back on its wheels in its lane, nose along the road.
	if event.is_action_pressed("reset_car"):
		reset_player()
	elif event.is_action_pressed("radio_next"):
		CarRadio.next()
	elif event.is_action_pressed("radio_skip"):
		CarRadio.skip()


## The car radio (core/car_radio.gd): what's on goes up on the HUD's deck panel.
func _on_radio_changed(info: Dictionary) -> void:
	if hud and is_instance_valid(hud) and str(info.get("line1", "")) != "":
		hud.radio_panel(info)


func _on_radio_talk(_text: String) -> void:
	if hud and is_instance_valid(hud):
		hud.radio_panel(CarRadio.info(), 6.0)


## Pad Back: a tap turns the radio dial, holding it rights the car.
var _back_t := -1.0
var _back_fired := false

func _pad_back(delta: float) -> void:
	if Input.is_action_pressed("radio_pad"):
		_back_t = maxf(_back_t, 0.0) + delta
		if _back_t >= 0.6 and not _back_fired:
			_back_fired = true
			reset_player()
	elif _back_t >= 0.0:
		if not _back_fired:
			CarRadio.next()
		_back_t = -1.0
		_back_fired = false


## Pad B (Moderno): a tap turns the radio dial, holding it 0.5 s skips the tape's song.
## Pad View (Moderno): holding it 0.6 s rights the car, a tap repeats the objective.
var _hold_t := {}
var _hold_fired := {}

func _pad_holds(delta: float) -> void:
	for a in ["pad_radio", "pad_view"]:
		var hold_s := 0.5 if a == "pad_radio" else 0.6
		if Input.is_action_pressed(a):
			_hold_t[a] = maxf(float(_hold_t.get(a, -1.0)), 0.0) + delta
			if _hold_t[a] >= hold_s and not _hold_fired.get(a, false):
				_hold_fired[a] = true
				if a == "pad_radio":
					CarRadio.skip()
				else:
					reset_player()
		elif float(_hold_t.get(a, -1.0)) >= 0.0:
			if not _hold_fired.get(a, false):
				if a == "pad_radio":
					CarRadio.next()
				elif objective != "" and hud and is_instance_valid(hud):
					hud.toast(objective + ("  ·  " + objective_sub if objective_sub != "" else ""), 4.0)
			_hold_t[a] = -1.0
			_hold_fired[a] = false


func reset_player() -> void:
	if state == "live" and not player.is_wrecked:
		_oob_t = -1.0
		player.teleport(district.reset_frame(player.global_position, -player.global_transform.basis.z))
		player.damage_part("chassis", 3.0)


## Out of bounds (Daniel 2026-12-09: thrown off the road he drove out over the sea; "reposition
## car back when out of bounds"). In the water the car splashes, drags to a stop and is put back
## on the road after a beat; anywhere else off the map it is put back at once. Checked a few
## times a second, live or not (a car can leave the map in the countdown or the end takeover too).
const OOB_SEA_S := 1.2
const OFF_ROAD_S := 6.0        ## off the road this long: back on it, even while moving
const STUCK_S := 2.0           ## off the road and stopped this long: back on it
var _off_t := 0.0
var _stuck_t := 0.0
var _oob_t := -1.0
var _oob_poll := 0.0

func _out_of_bounds(delta: float) -> void:
	if player == null or not is_instance_valid(player) or player.is_wrecked or district == null:
		return
	if _oob_t >= 0.0:
		_oob_t += delta
		player.linear_velocity *= pow(0.08, delta)          # the sea grabs the car
		player.angular_velocity *= pow(0.2, delta)
		if _oob_t >= OOB_SEA_S:
			_oob_back()
		return
	_oob_poll -= delta
	if _oob_poll > 0.0:
		return
	_oob_poll = 0.2
	var why: String = district.out_of_bounds(player.global_position)
	if why == "" and district.off_road(player.global_position):
		# Off the road: put back after OFF_ROAD_S, or sooner if it has stopped (stuck, wedged,
		# under a ledge). Back on the road clears both clocks.
		_off_t += 0.2
		_stuck_t = _stuck_t + 0.2 if player.linear_velocity.length() < 2.5 else 0.0
		if _off_t >= OFF_ROAD_S or _stuck_t >= STUCK_S:
			if hud and is_instance_valid(hud):
				hud.toast("De volta à pista", 2.0)
			_oob_back()
		return
	_off_t = 0.0
	_stuck_t = 0.0
	if why == "sea":
		_oob_t = 0.0
		Sfx.at("splash", player.global_position, 4.0, 0.1)
		if hud and is_instance_valid(hud):
			hud.toast("Caiu no mar!", 2.5)
	elif why != "":
		_oob_back()


func _oob_back() -> void:
	_oob_t = -1.0
	_off_t = 0.0
	_stuck_t = 0.0
	player.teleport(district.reset_frame(player.global_position, -player.global_transform.basis.z))
	if state == "live":
		player.damage_part("chassis", 3.0)


# ---------------------------------------------------------------- events

func _on_enemy_destroyed(_by: Node, e: BBVehicle) -> void:
	kills += 1
	var role: String = roles.get(e, "")
	if role == "escort" or role == "hunter":
		escort_kills += 1
	if role == "target":
		radio("target_down")
	if role == "police" and def.type == "getaway" and state == "live":
		_cop_down()
	if Feel.is_player(_by) or Feel.is_player(e.last_attacker):
		_kill_bark(role)
		_pace_next = maxf(_pace_next, t + PACE_AFTER_KILL)
	hud.toast({"target": "Carga destruída", "escort": "Escolta destruída", "hunter": "Matador abatido", "police": "Viatura destruída", "rival": "Rival destruído"}.get(role, "Carro destruído"))
	_drop_crate(e.global_position, role, String(e.name).rsplit("_", true, 1)[0])


## Wreck pass: a short line on the radio when you put a car down (not every time, never over a
## line the job itself is playing, and police kills keep their own reinforcement call).
const KILL_BARKS := {
	"target": ["Isso! Virou sucata!", "Uma a menos!", "Carga no chão!"],
	"escort": ["Escolta fora!", "Tirou ele do caminho!", "Menos um atirador!"],
	"hunter": ["Pegou o matador!", "Esse não volta!"],
	"chaser": ["Saiu da cola!", "Ficou pra trás, queimando!"],
	"brawler": ["No muque!", "Desmontou!"],
	"racer": ["No muque!", "Pra sucata!"],
}
var _bark_next := 0.0

func _kill_bark(role: String) -> void:
	if role == "police" or role == "rival" or t < _bark_next or not KILL_BARKS.has(role):
		return
	if hud and hud._radio.size() > 0:
		return
	_bark_next = t + 7.0
	var who := "Rádio"
	for r in def.radio:
		if r.get("who", "") != "" and r.who != "Rádio PX" and r.who != def.rival_name:
			who = r.who
			break
	var lines: Array = KILL_BARKS[role]
	hud.radio(who, lines[_rng.randi() % lines.size()])


func _on_player_destroyed(_by: Node) -> void:
	if def.type == "ambush" and (state == "live" or state == "countdown"):
		if _ambush_sprung:
			_end(false, "Viatura sem placa na boca do túnel.", true)
			end_timer = 4.5
		elif embedded:
			_end(false, "O Ventania caiu antes do túnel.", true)
		else:
			# Too soon: Chico's night always ends at the tunnel. Run it again.
			state = "done"
			hud.banner("DE NOVO", "O Chico ainda não chegou no túnel.", false)
			get_tree().create_timer(2.5).timeout.connect(func(): get_tree().reload_current_scene())
		return
	if state == "live" or state == "countdown":
		_end(false, "O %s virou churrasco. Guincho cobrado." % Game.car_name(), true)


func _end(success: bool, reason: String, totalled := false) -> void:
	if state == "ending" or state == "done":
		return
	CrashGuard.context("job", "")
	state = "ending"
	end_timer = 3.5
	var bonus := escort_kills * Game.econ.escort_kill_bonus
	if success and def.type == "intercept" and t < 90.0:
		bonus += 500
	if success and def.type == "timed":
		bonus += int(maxf(time_left, 0.0)) * Game.econ.timed_bonus_per_s
	if success and def.type == "pancadaria" and director:
		var marks := def.medal_marks()
		bonus += def.pay * (2 if director.takedowns >= marks[2] else (1 if director.takedowns >= marks[1] else 0)) / 2
	if success and def.type == "escort" and ally:
		bonus += int(ally.health_fraction() * Game.econ.escort_bonus)
	# Adicional de chuva: working in the wet pays extra.
	bonus = int(round(bonus * Game.money_mult()))
	bonus -= int(get_meta("pay_cut", 0))      # Frágil (JobMods): hits cost pay
	var wbonus := int(Game.job_pay(def) * Weather.pay_bonus(weather_kind)) if success and not Game.prologue else 0
	bonus += wbonus
	var ws: WeaponSystem = gunner.weapons
	result = {
		"weather": weather_kind, "weather_bonus": wbonus,
		"job": def.id, "success": success, "reason": reason, "totalled": totalled,
		"bonus": bonus if success else 0, "scrap_cash": scrap_cash, "salvage": salvage, "salvage_weapons": salvage_weapons,
		"kills": kills, "time": t,
		"takedowns": director.takedowns if director else 0, "takedown_cash": director.takedown_cash if director else 0,
		"crits": director.crits if director else 0,
		"best_chain": director.best_chain if director else 0,
		"near_misses": director.near_misses if director else 0,
		"accuracy": (float(ws.shots_hit) / ws.shots_fired) if ws and ws.shots_fired > 0 else 0.0,
	}
	if feel_log:
		result["feel"] = feel_log.finish(result)
		print("FEEL ", JSON.stringify(result.feel))
	radio("win" if success else "lose")
	_take_over()
	if def.type == "ambush":
		hud.banner("EMBOSCADA", reason, false)
		return
	_end_banner("TRAMPO FEITO" if success else "DEU RUIM", reason, success)


## The end banner waits while a takedown/wreck cam is still on the last car, so the final crash
## isn't hidden behind it (Daniel 2026-12-07 screenshots). At most ~8 s real time.
func _end_banner(title: String, reason: String, good: bool) -> void:
	var waited := 0.0
	while cams and is_instance_valid(cams) and cams._cine_crash and waited < 8.0:
		await get_tree().process_frame
		waited += get_process_delta_time() / maxf(Engine.time_scale, 0.05)
	if is_instance_valid(hud):
		hud.banner(title, reason, good)


## Job's over: the game takes the wheel and brings the car to a tidy stop in its lane while the
## camera steps out for an end shot, instead of the player coasting into the corridor's end wall.
var _autostop := false
var takeover := true                 ## tests that clear the road and keep driving turn this off
var _stop_lat := 0.0

func _take_over() -> void:
	if not takeover or player == null or not is_instance_valid(player) or player.is_wrecked or def.type == "ambush":
		return
	_autostop = true
	if driver:
		driver.set_physics_process(false)
	if gunner:
		gunner.enabled = false
	if zone:
		# A zone has no corridor ahead: stop along a straight path in the heading of the car.
		var f := player.linear_velocity
		f.y = 0.0
		if f.length() < 1.0:
			f = -player.global_transform.basis.z
		f = f.normalized()
		var c := Curve3D.new()
		c.add_point(player.global_position - f * 10.0)
		c.add_point(player.global_position + f * 110.0)
		var r := ZoneRoute.new()
		add_child(r)
		r.setup(c, PackedFloat32Array([0.0]), PackedFloat32Array([8.0]))
		_stop_path = r
	var district: District = _stop_path if _stop_path else self.district
	var s := district.offset_of(player.global_position)
	var lat := district.lateral_of(player.global_position, s)
	# Settle into the nearest lane in the direction of travel.
	_stop_lat = clampf(snappedf(lat - 1.75, 3.5) + 1.75, -5.25, 5.25)
	if cams:
		var near_end := district.goal_s() - s < 90.0
		var spot: Vector3
		if near_end:
			# Down by the tunnel mouth, off to the far side: the car pulls up right in front of the lens.
			var stop_s := district.length - District.TUNNEL_DEPTH - 12.0
			var v := absf(player.speed)
			var room := maxf(stop_s - s, 10.0)
			var want := clampf(v * v / (2.0 * room) * 1.1, 6.5, 30.0)
			var will_stop := minf(s + v * v / (2.0 * want), stop_s)
			spot = district.point_at(minf(will_stop + 14.0, district.length - 40.0), -signf(_stop_lat) * 6.0) + Vector3.UP * 1.6
		else:
			var lead := clampf(absf(player.speed) * 1.1, 12.0, 34.0)
			spot = district.point_at(minf(s + lead, district.length - 40.0), -signf(_stop_lat) * 6.5) + Vector3.UP * 1.7
		cams.finale(player, spot)


## Metres to the nearest car ahead in the lane at `lat` (INF when clear).
func _lane_gap(s: float, lat: float) -> float:
	var district: District = _stop_path if _stop_path else self.district
	var best := INF
	var cars: Array = enemies.duplicate()
	if traffic:
		cars.append_array(traffic.cars)
	if ally:
		cars.append(ally)
	for c in cars:
		if not is_instance_valid(c) or c == player:
			continue
		var cs := district.offset_of(c.global_position)
		var ahead := cs - s
		if ahead < 2.0 or ahead > 160.0:
			continue
		if absf(district.lateral_of(c.global_position, cs) - lat) < 2.6:
			# A car moving away needs room to stop too: count where it would pull up.
			var cv := maxf(0.0, (c as RigidBody3D).linear_velocity.dot(district.forward_at(cs)))
			best = minf(best, ahead + cv * cv / 13.0)
	return best


func _auto_stop(delta: float) -> void:
	if player == null or not is_instance_valid(player) or player.is_wrecked:
		_autostop = false
		return
	var district: District = _stop_path if _stop_path else self.district
	var s := district.offset_of(player.global_position)
	var v := absf(player.speed)
	# Traffic: if a car sits in our lane ahead, move to the lane with the most room, or pull up behind.
	var gap := _lane_gap(s, _stop_lat)
	if gap < 120.0:
		var best := _stop_lat
		for l in District.LANES:
			var g := _lane_gap(s, l)
			if g > gap + 20.0 and absf(l - _stop_lat) <= 3.6:
				gap = g
				best = l
		_stop_lat = best
	var aim := district.point_at(s + clampf(v * 0.9, 8.0, 30.0), _stop_lat)
	var local := player.global_transform.affine_inverse() * aim
	var ang := atan2(local.x, -local.z)
	player.steer_input = clampf(ang * 2.0, -1.0, 1.0) if v > 0.5 else 0.0
	player.throttle_input = 0.0
	if v < 1.2:
		# Brake at a standstill selects reverse: hold it on the handbrake instead.
		player.brake_input = 0.0
		player.handbrake_input = true
		return
	player.handbrake_input = false
	# Brake to stop with room to spare, at a steady pull that reads as the driver easing it down.
	# The brakes do part of it; the game lends the rest straight to the body so it never ends in the wall.
	# Room: up to just short of the tunnel mouth (the end wall is further in).
	var room := maxf(district.length - District.TUNNEL_DEPTH - 12.0 - s, 3.0)
	if room < 8.0:
		room = maxf(district.length - 30.0 - s, 3.0)
	room = minf(room, maxf(gap - 9.0, 3.0))
	var want := clampf(v * v / (2.0 * room) * 1.1, 6.5, 30.0)
	player.brake_input = 0.3
	var hv := player.linear_velocity
	hv.y = 0.0
	if hv.length() > 0.5:
		var assist := maxf(0.0, want - 4.0) * delta
		player.linear_velocity -= hv.normalized() * minf(assist, hv.length())


## Full crash cam (takedown, roll, blow-up): while the view is on the victim, the player's car
## drives itself in its lane at about its speed (an AIDriver that swings round traffic), takes no
## damage, and the enemies hold fire. Control comes back as the camera glides home, with the
## shield on for a moment longer.
var _hold_ai: AIDriver = null
var _shield_t := 0.0

func _crash_hold(delta: float) -> void:
	if prologue_crash:
		Feel.holding = true                 # nobody shoots and no crash cam cuts in during the scene
		return
	var want := cams != null and cams.holding_player() and is_instance_valid(player) and not player.is_wrecked and state == "live"
	Feel.holding = want
	if want and _hold_ai == null:
		var ps := district.offset_of(player.global_position)
		var lat := district.lateral_of(player.global_position, ps)
		var best := 1.75
		for l in District.LANES:
			if absf(float(l) - lat) < absf(best - lat):
				best = float(l)
		_hold_ai = AIDriver.new()
		_hold_ai.vehicle = player
		_hold_ai.district = district
		_hold_ai.mode = "cruise"
		_hold_ai.lane = best
		_hold_ai.cruise_kmh = clampf(absf(player.kmh()), 50.0, 150.0)
		_hold_ai.top_kmh = _hold_ai.cruise_kmh + 10.0
		add_child(_hold_ai)
		if driver is PlayerDriver:
			(driver as PlayerDriver).suspended = true
		elif driver:
			driver.process_mode = Node.PROCESS_MODE_DISABLED
		player.shielded = true
	elif not want and _hold_ai != null:
		_hold_ai.queue_free()
		_hold_ai = null
		player.ai_controlled = autoplay
		if driver is PlayerDriver:
			(driver as PlayerDriver).suspended = false
		elif driver:
			driver.process_mode = Node.PROCESS_MODE_INHERIT
		_shield_t = 0.6
	if _shield_t > 0.0:
		_shield_t -= delta
		if _shield_t <= 0.0 and is_instance_valid(player):
			player.shielded = false


func abandon() -> void:
	get_tree().paused = false
	_end(false, "Você largou o trampo.")
	end_timer = 0.0


func _exit_tree() -> void:
	Feel.cut_blocker = Callable()
	Feel.full_gap = Feel.FULL_GAP
	Sfx.end_scope()          # every job sound stops here, beds included (audio rebuild 2026-12-10)
	Sfx.set_state("hub")
	_horn_next = -1.0
	if CarRadio.changed.is_connected(_on_radio_changed):
		CarRadio.changed.disconnect(_on_radio_changed)
		CarRadio.talk.disconnect(_on_radio_talk)


func _finish() -> void:
	state = "done"
	if _autostop and is_instance_valid(player):
		player.throttle_input = 0.0
		player.brake_input = 0.0
		player.steer_input = 0.0
		player.handbrake_input = true
	if recorder:
		recorder.publish(def.district, _tod(), player)
		ReplayLog.last["layout"] = def.layout
		ReplayLog.last["weather"] = weather_kind
	Sfx.ambience([])
	_horn_next = -1.0
	if def.type == "passeio":
		ended.emit(result)
		if embedded:
			return
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().paused = false
		get_tree().change_scene_to_file(Game.end_joyride())
		return
	if def.type == "ambush":
		ended.emit(result)
		if embedded:
			return
		Game.end_prologue()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().paused = false
		get_tree().change_scene_to_file("res://ui/hub.tscn")
		return
	Game.take_from_vehicle(player)
	Game.last_result = result
	ended.emit(result)
	if embedded:
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	get_tree().change_scene_to_file("res://ui/debrief.tscn")


func radio(event: String) -> void:
	if _radio_done.has(event):
		return
	_radio_done[event] = true
	# The roteiro's radio beats (data/story) for this job and event replace the MissionDef's lines.
	var story_lines: Array = [] if Game.quick_mode or def.type == "passeio" else Story.radio_lines(def.id, event)
	if not Game.quick_mode and def.type != "passeio":
		# DJ beats: at the start, give the run a few seconds to settle before the radio breaks in.
		Story.fire_on_air(("job_start:" + def.id) if event == "start" else "job_event:%s:%s" % [def.id, event], 6.0 if event == "start" else 0.0)
	if not story_lines.is_empty():
		_say_lines(story_lines)
		return
	for r in def.radio_for(event):
		hud.radio(r.get("who", ""), r.get("text", ""))


var _radio_vo: AudioStreamPlayer


## Story radio lines one after another: each waits for the one before (its voice-over, or a
## couple of seconds of subtitle) plus its own [wait].
func _say_lines(lines: Array) -> void:
	var t := 0.0
	for l in lines:
		t += float(l.get("wait", 0.0))
		if t <= 0.01:
			_say(l)
		else:
			get_tree().create_timer(t, false).timeout.connect(_say.bind(l))
		var vo := str(l.get("vo", ""))
		t += (load(vo) as AudioStream).get_length() + 0.3 if vo != "" else clampf(str(l.text).length() * 0.045, 2.0, 4.5)


func _say(l: Dictionary) -> void:
	if not is_instance_valid(hud) or state == "done":
		return
	hud.radio(str(l.who), str(l.text))
	var vo := str(l.get("vo", ""))
	if vo != "":
		if _radio_vo == null:
			_radio_vo = AudioStreamPlayer.new()
			_radio_vo.bus = "Voice"
			add_child(_radio_vo)
		_radio_vo.stream = load(vo)
		_radio_vo.play()


func _on_story_line(who: String, text: String) -> void:
	if is_instance_valid(hud):
		hud.radio(who, text)


# ---------------------------------------------------------------- salvage

## What each wreck can be stripped for: the street feeds the garage, and what you kill decides what you get.
## [slot weights], an extra tier on top of yours, and a weapon it may carry off intact.
const SALVAGE := {
	"sedan": {"slots": ["engine", "engine", "gearbox", "tyres"], "plus": 0, "weapon": ""},
	"wagon": {"slots": ["suspension", "tyres", "brakes"], "plus": 0, "weapon": ""},
	"van": {"slots": ["armour", "armour", "diff", "brakes", "ram"], "plus": 1, "weapon": ""},
	"pickup": {"slots": ["diff", "engine", "nitro"], "plus": 0, "weapon": "turret"},
	"blindado": {"slots": ["armour", "tyres", "brakes", "ram"], "plus": 1, "weapon": "cannon"},
	"rival": {"slots": ["engine", "gearbox", "diff", "nitro"], "plus": 1, "weapon": ""},
	"coronel": {"slots": ["engine", "armour", "nitro"], "plus": 1, "weapon": "rockets"},
}


## The named part a wreck gives up: a brand its faction runs, a slot the car favours, a grade
## around your faixa (+0-1, Especial from faixa 3), worn 50-80%, now and then a Remendo.
func _wreck_part(kind: String, police: bool, sv: Dictionary) -> Dictionary:
	var brands: Array = Game.Parts.FACTION_BRANDS.get("police" if police else kind, ["faisca", "trovao", "ferrabras", "gaivota"])
	var b: String = brands[_rng.randi() % brands.size()]
	var made := Game.Parts.brand_slots(b)
	var slots: Array = (sv.get("slots", Game.SLOTS) as Array).filter(func(x): return x in made)
	if slots.is_empty():
		slots = made
	if slots.is_empty():
		return {}
	var grade := clampi(Game.tier + int(sv.get("plus", 0)) + (1 if _rng.randf() < 0.5 else 0), 2, 4)
	var id := Game.Parts.pick(b, str(slots[_rng.randi() % slots.size()]), grade, _rng)
	if id == "":
		return {}
	return {"id": id, "cond": snappedf(_rng.randf_range(50.0, 80.0), 1.0), "r": _rng.randf() < 0.2}


## A gun make the wreck's faction runs, for a gun you own and don't have that make of yet.
func _wreck_make(kind: String, police: bool) -> String:
	if Game.quick_mode or Game.prologue:
		return ""
	var brands: Array = Game.Parts.FACTION_BRANDS.get("police" if police else kind, [])
	var options: Array = []
	for w in Game.weapons_owned:
		for m in Game.Parts.makes_for(str(w)):
			if Game.Parts.def(m).brand in brands and not m in Game.makes_owned:
				options.append(m)
	return str(options[_rng.randi() % options.size()]) if not options.is_empty() else ""


func _drop_crate(pos: Vector3, role: String, kind := "") -> void:
	var c := Node3D.new()
	add_child(c)
	var land: Vector3
	if zone:
		land = pos + Vector3.UP * 0.05          # a zone has no single road to throw it down
	else:
		var s := district.offset_of(pos)
		var lat := clampf(district.lateral_of(pos, s), -6.0, 6.0)
		land = district.point_at(s + 4.0, lat) + Vector3.UP * 0.05
	# Wreck pass: the reward is thrown out of the wreck and lands a few metres on, so it is part
	# of the kill. Item language (launch review Phase 1, 2026-12-18): what it is shows in what it
	# looks like: a gun crate, a maker's parts box, a malote of cash. No glow box, no light beam.
	c.global_position = pos + Vector3.UP * 1.5
	var tw := c.create_tween()
	tw.tween_property(c, "global_position:x", land.x, 0.7)
	tw.parallel().tween_property(c, "global_position:z", land.z, 0.7)
	tw.parallel().tween_method(func(k: float): c.global_position.y = lerpf(pos.y + 1.5, land.y, k) + sin(k * PI) * 4.0, 0.0, 1.0, 0.7)
	tw.parallel().tween_property(c, "rotation:y", randf_range(-2.0, 2.0), 0.7)
	# Criminal and rival cars carry the named parts their faction runs (named-part garage,
	# 2026-12-10); police and army wrecks now and then give up Intendência surplus.
	var sv: Dictionary = SALVAGE.get(kind, {})
	var police := role == "police"
	var make := _wreck_make(kind, police)
	var look: Mesh
	if not police and not sv.is_empty() and sv.weapon != "" and not sv.weapon in Game.weapons_owned and _rng.randf() < 0.5:
		c.set_meta("weapon", sv.weapon)
		look = _ITEMS.crate_mesh(true)
	elif make != "" and _rng.randf() < 0.25:
		c.set_meta("weapon", make)
		look = _ITEMS.parts_box_mesh(Game.Parts.brand_colour(make))
	elif (police and _rng.randf() < 0.33) or (not police and _rng.randf() < (0.85 if not sv.is_empty() else 0.65)):
		var p := _wreck_part(kind, police, sv)
		if p.is_empty():
			c.set_meta("cash", _rng.randi_range(3, 7) * 100)
			look = _ITEMS.cash_bag_mesh()
		else:
			c.set_meta("part", p)
			look = _ITEMS.parts_box_mesh(Game.Parts.brand_colour(str(p.id)))
	else:
		c.set_meta("cash", _rng.randi_range(3, 7) * 100 * (2 if kind == "patrol" else 1))
		look = _ITEMS.cash_bag_mesh()
	c.add_child(_ITEMS.node(look, "Item"))
	crates.append(c)


## Body parts knocked off enemy cars lie on the road for a while: drive over one and it's scrap
## (bumpers, doors, bonnets, wheels; CarDeform sets the value). The street feeds the garage.
func _update_loose_parts() -> void:
	if player == null or not is_instance_valid(player) or player.is_wrecked:
		return
	for n in get_tree().get_nodes_in_group("loose_parts"):
		var rb := n as RigidBody3D
		if rb == null or not is_instance_valid(rb) or rb.is_queued_for_deletion():
			continue
		if rb.global_position.distance_to(player.global_position) < 3.2:
			var cash := Game.scrap_value(int(rb.get_meta("scrap", 0)))
			rb.remove_from_group("loose_parts")
			if cash <= 0:
				continue
			scrap_cash += cash
			Sfx.ui("pickup", -8.0)
			if is_instance_valid(hud):
				hud.flair("Sucata: %s +%s" % [str(rb.get_meta("scrap_name", "peça")), Game.money(cash)])
			Effects.sparks(self, rb.global_position, true)
			if rb.has_meta("pooled"):
				_MAYHEM.release(rb)
			else:
				rb.queue_free()


func _update_crates() -> void:
	for c in crates.duplicate():
		if not is_instance_valid(c):
			crates.erase(c)
			continue
		if c.global_position.distance_to(player.global_position) < 3.6:
			if c.has_meta("weapon"):
				var wid: String = c.get_meta("weapon")
				salvage_weapons.append(wid)
				Sfx.ui("pickup", -2.0)
				if Game.Parts.has(wid):
					hud.toast("Marca de arma no destroço: %s!" % Game.Parts.name_of(wid), 4.0)
				else:
					hud.toast("Arma inteira no destroço: %s!" % WeaponSystem.SPECS[wid].name, 4.0)
			elif c.has_meta("part"):
				var p: Dictionary = c.get_meta("part")
				salvage.append(p)
				Sfx.ui("pickup", -4.0)
				hud.toast("Peça: %s%s · %d%%" % [Game.Parts.name_of(str(p.id)), " (remendo)" if p.get("r", false) else "", int(p.cond)])
			else:
				var cash: int = Game.scrap_value(int(c.get_meta("cash")))
				scrap_cash += cash
				Sfx.ui("pickup", -6.0)
				hud.toast("Sucata: %s" % Game.money(cash))
				# Now and then a cassette in the glovebox (one you don't have yet).
				if not Game.quick_mode and not Game.prologue and _rng.randf() < 0.12:
					var tid := CarRadio.find_tape(_rng)
					if tid != "":
						Sfx.ui("tape_in", -6.0)
						hud.toast("Fita no porta-luvas: %s!" % CarRadio.tape_title(tid), 4.5)
			crates.erase(c)
			c.queue_free()


# ---------------------------------------------------------------- test autoplay

func _clear_shot(e: BBVehicle) -> bool:
	var q := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP, e.global_position + Vector3.UP * 0.8, 1 | 2)
	q.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or WeaponSystem.vehicle_of(hit.collider) == e


func _autoplay_gunner() -> void:
	var ws := gunner.weapons
	var a: AIDriver = driver as AIDriver
	var best: BBVehicle = null
	var bd := 1.0e6
	for e in enemies:
		if e.is_wrecked or e.team == 3:
			continue
		var d := e.global_position.distance_to(player.global_position)
		if d < bd:
			bd = d
			best = e
	if a:
		# Drive at the targets in an intercept (escorts are shot on the way), else drive the line.
		var goal_car: BBVehicle = null
		var gd := 1.0e6
		for e in enemies:
			if not e.is_wrecked and roles[e] == "target":
				var d := e.global_position.distance_to(player.global_position)
				if d < gd:
					gd = d
					goal_car = e
		if def.type == "intercept" and goal_car:
			a.mode = "pursue"
			a.ram = false
			a.target = goal_car
			if gd < 140.0:
				best = goal_car
				bd = gd
		elif autoplay_steer:
			a.mode = "race"
		if autoplay_ram:
			# A player hunting takedowns: shove the nearest attacker that is close and roughly alongside.
			var rb: BBVehicle = null
			var rd := 120.0 if zone == null else 160.0     # go and find one (racers run ahead)
			for e in enemies:
				if e.is_wrecked or e.team == 3 or roles.get(e, "") == "target":
					continue
				var d := e.global_position.distance_to(player.global_position)
				if zone == null and d > 15.0:
					# On a corridor a player goes after what's ahead; pacing a straggler behind
					# held the test driver at 70 km/h for 10 s at a time (aterro_pancadaria).
					var de := district.offset_of(e.global_position) - district.offset_of(player.global_position)
					if de < 0.0:
						continue
				if d < rd:
					rd = d
					rb = e
			_ram_victim = rb if rb and rd < 15.0 else null
			if rb and zone != null:
				# In a zone the gang laps the aisles: run one down and T-bone it into the stacks.
				a.mode = "pursue"
				a.ram = true
				a.top_kmh = 130.0
				a.target = rb
			elif rb:
				# Like a player going for it: pull alongside, then swipe across into its flank.
				a.mode = "escort"
				a.tactic = "flank"
				a.swipe_every = Vector2(1.2, 2.2)
				a.min_v = 20.0
				a.protect = null
				a.target = rb
	if ws == null or not autoplay_guns:
		return
	if heli and is_instance_valid(heli) and not heli.is_wrecked:
		var hp3 := heli.global_position + Vector3.UP * 1.2
		var hd := hp3.distance_to(player.global_position)
		var l: Vector3 = player.global_transform.affine_inverse() * hp3
		var yaw := absf(rad_to_deg(atan2(-l.x, -l.z)))
		if hd < 150.0 and yaw < 18.0:
			ws.aim_point = hp3 + (heli.vel - player.linear_velocity) * (hd / ws.primary_speed())
			ws.lock_target = heli
			ws.fire_primary = true
			ws.fire_heavy = ws.has("rockets")
			ws.fire_secondary = false
			return
		ws.fire_heavy = false
	if best and bd < 140.0 and traffic and not _clear_shot(best):
		# A civilian is in the line (a human gunner would hold fire): take the nearest clear enemy instead.
		best = null
		bd = 140.0
		for e in enemies:
			if e.is_wrecked or e.team == 3:
				continue
			var d := e.global_position.distance_to(player.global_position)
			if d < bd and _clear_shot(e):
				bd = d
				best = e
	# Going for the takedown: no point shooting the car you are about to put in the wall.
	if best and best == _ram_victim:
		best = null
	# A player only holds the trigger when the target is in the guns' arc (hood MG: ahead).
	if best and bd < 140.0 and not _in_arc(best):
		best = null
	if best and bd < 140.0:
		ws.aim_point = best.global_position + (best.linear_velocity - player.linear_velocity) * (bd / ws.primary_speed())
		ws.fire_primary = true
		ws.fire_secondary = def.type == "getaway" and bd < 30.0
	else:
		ws.fire_primary = false
		ws.fire_secondary = false


## The autoplay gunner's trigger discipline: is the car inside the widest primary gun's yaw arc
## (plus a few degrees of lead)?
func _in_arc(e: BBVehicle) -> bool:
	var arc := 0.0
	for id in gunner.weapons.weapons:
		var spec: Dictionary = WeaponSystem.SPECS[id]
		if spec.get("trigger", "") == "primary":
			arc = maxf(arc, float(spec.get("player_yaw", spec.yaw)))
	var l: Vector3 = player.global_transform.affine_inverse() * e.global_position
	return absf(rad_to_deg(atan2(-l.x, -l.z))) < arc + 6.0


## "de Tião", but "do Major".
func _of_rival() -> String:
	return ("do " if def.rival_name.begins_with("Major") else "de ") + def.rival_name
