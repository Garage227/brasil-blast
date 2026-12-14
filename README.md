# Brasil Blast — Godot project

Vertical slice. The game now opens on the **hub** and plays a complete loop:
phone job → first-person run with mouse-aimed guns → debrief (pay, salvage, tow) → garage (repair,
upgrades, weapons) → next job. Three jobs on tier 1: *Peruas do contrabando* (intercept, Aterro, noon),
*Fuga pela Lapa* (getaway with police heat, night) and *Pega com o Tião Cromado* (race for the rival's
car, dusk, unlocked by the other two; winning moves you to tier 2). The physics test track is still
there (Hub → Opções → Pista de testes). Vehicle handling follows *Vehicle Feel Spec v0.1*.

## Open and run

1. Godot **4.7.2** (standard build, not .NET). Open `project.godot`.
2. First open imports for a few seconds. Press **F5** (or Play). The main scene is `ui/hub.tscn`.
   The save lives in `user://save.json` (Windows: `%APPDATA%\Godot\app_userdata\Brasil Blast\`).
3. Physics is **Jolt** at **120 Hz** (Project Settings > Physics). No plugins needed.

## Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Throttle / brake (hold brake at a stop to reverse) | W / S or arrows | RT / LT |
| Steer | A / D or arrows | Left stick |
| Handbrake | Space | A / Cross |
| Aim guns (relative to the car; view follows) | Mouse | Right stick |
| Fire guns (hood MG, .50, roof turret) | Left click | RB / R1 |
| Heavy weapon: side cannon or rocket pod (aimed) | F or middle click | LB / L1 |
| Rear device: mine, oil, smoke (whichever is armed ▶) | Right click or X | X / Square |
| Cycle heavy weapon / rear device | V / Z | tap Y / hold Y |
| Pause (help, abandon job) | Esc / P | Start |
| Fullscreen on/off (picture stays 16:9) | F11 | |
| Camera: chase ⇄ cockpit | C | D-pad up |
| Look back | B | Right-stick click |
| Glance out of the left / right window (cockpit) | 1 / 3 | D-pad left / right |
| Rear-view mirror on/off (top of the screen, both cameras) | M | D-pad down |
| Nitro | Shift | Left-stick click |
| Right the car (run) / reset to zone (test track) | R | hold Back (0.6 s) |
| Radio: next station or tape / next song on tape | N / K | tap B / hold B |
| Teleport to zone 1–9 | 1 … 9 | |
| Telemetry overlay | F3 | |
| Bug report: screenshot + log + game state to user://relatorios/ | F2 | |
| Tuning panel (live edit, save a copy), dev builds / Playtest career only | F4 | |
| Car state fresh → beaten (60%) → wrecked (30%), dev only | F6 | |
| Wet track (grip × 0.70), dev only | F7 | |
| Time of day: noon → dusk → night (lamps, headlights), dev only | F9 | |

The picture is locked to the art bibles' look (2026-12-07): native resolution, Kodachrome grade,
MSAA 4x + FXAA; dither is an on/off Options toggle (Pontilhado, 34 levels a channel). The old F5 grade, F8 pixel scale, F10 PS1 dial and F12 Clássico keys are gone;
Options > Imagem e desempenho has Escala 3D (FSR 1), VSync and a frame cap. "Dev only" keys work in
the editor and debug builds, or in the Playtest career (`Game.dev_keys()`).

The mouse never steers: it aims. Runs default to first person (cockpit); switch the default in Opções.
On the test track, Esc returns to the hub.

## The loop

- **Telefone**: job cards with the caller's pitch, objective, pay and a route map. *Aceitar e partir*.
- **Run**: the district is a walled corridor (Driver-style). HUD shows objective, minimap, armour by side,
  chassis/engine/brakes/tyres, guns and ammo, radio subtitles, and for getaways the heat lights.
  Wrecked enemies drop yellow crates: drive through them for a part (slot and tier) or scrap cash.
- **Getaway heat**: police chase and ram; at heat 2+ they shoot. No police within 120 m for 6 s drops the
  heat one level. The hideout only counts at heat 0.
- **Wrecking a police car** in a getaway raises the heat one level and the radio sends two more
  cars from behind (at most six on the road).
- **Mines** go off when any car rolls within 3.2 m; the blast comes from below, so armour only
  takes a third of it, and it throws the car and kills about half its speed. The HUD says when one
  catches somebody. Watch them work in the mirror.
- The HUD lists each fitted weapon with its key (mouse/keyboard or pad, whichever you used last);
  the start of a run repeats them for a few seconds, and the garage shows both.
- **Debrief**: pay, bonus (escorts destroyed, fast intercept), salvage, tow fee if totalled. Then the free
  *gambiarra* brings every part back to at least 60%.
- **Garagem** (named parts, 2026-12-10, plan https://claude.ai/artifact/51S73jv2w7iZjUH7ySWfdp): the car is
  equipped like an RPG character. Nine slots (Motor, Câmbio, Diferencial, Suspensão, Pneus, Freios, Chapa,
  Para-choque, Garrafa), each holding one named part from an invented maker (Faísca, Trovão, Ferrabrás,
  Gaivota, Intendência, plus signature parts won from rivals and bosses). Grades De fábrica / Preparada /
  Competição / Especial. Every part has a strength and a cost (D6), capped on the car's own tuning. Fitting
  is free; the part it replaces goes to the pátio (stash). Shop sells new parts up to one grade above your
  faixa, the pátio sells used and Remendo (rebuilt, 40% off, wears 1.5×) parts, wrecks drop their
  faction's brand. Gun makes lean each gun (rate, damage, spread, ammo, weight). Eight stat bars with a
  ghost preview on hover; two saved loadouts per car. Repair per part (Cr$ 8 per point) in "Conserto".
- **Ferro-velho**: sell salvage; owned cars with *Usar este* to swap. Each car keeps its own damage and
  parts; fitted weapons move to whichever car goes out.

### Cars (lookalikes, invented names)

| id | name | how you get it | feel |
|---|---|---|---|
| hero_coupe | Ventania SS (orange fastback) | start | the baseline tuning in data/tuning/hero_coupe.tres |
| cometa_gt | Cometa GT (yellow) | tier 1 pega vs Tião | torque ×1.12, −70 kg, grip ×0.97, redline +300 |
| besouro_turbo | Besouro Envenenado (green bug) | tier 2 pega vs Sônia | torque ×0.86, −330 kg, grip ×1.06, stiffer rear bar |

Mods live in `Game.CARS` (core/game_state.gd) and apply on top of the hero tuning plus upgrades.

### Campaign (prologue, 10 story jobs)

A new career opens with a short scene (1974, Seu Dito's ferro-velho). Each job plays its intro scene
before the run and its outro after a win (Enter advances, Esc skips). Generated by
`tools/make_campaign.gd` (`godot --headless -s res://tools/make_campaign.gd`).

| tier | chapter | job | type |
|---|---|---|---|
| 1 | 1. O Ventania | A entrega do Ademar | timed run, 180 s, porto → Av. Brasil |
| 1 | 1 | Peruas do contrabando | intercept |
| 1 | 1 | Pega com o Tião Cromado | pega → Cometa GT |
| 2 | 2. Lapa e Santa Teresa | Fuga pela Lapa | getaway |
| 2 | 2 | A escolta da Dona Zezé | escort: keep the white Galaxie alive through ambushes |
| 2 | 2 | Pega com a Sônia Faísca | pega → Besouro Envenenado |
| 3 | 3. O Porto | O cofre sobre rodas | intercept with the Major's blindado |
| 3 | 3 | Pega com o Marcão | pega |
| 4 | 4. O Major | Resgate no Posto Seis | getaway across Copacabana |
| 4 | 4 | O Major | final pega, armed |

The older jobs (Comboio da madrugada, Fuga pelo Aterro, Cerco na Lapa, Blindados) stay as
"Trampos extras" for money and salvage, and in quick play. Wrecks drop parts by car kind, and
some drop whole weapons (pickup → turret, blindado → cannon, Major → rockets).

### After a run

The debrief offers **Tentar de novo** (retry the same job) and **Ver replay**: the last 120 s
replayed with director cameras (chase, roadside, bumper, helicopter, orbit, low). Space pauses,
← → seek 5 s, C cuts to the next camera, Esc returns. The pause menu can also restart a job.

### Options added in the polish pass

Difficulty (enemy aim, damage taken, rival pace), driving assists (easy / normal / pro), screen
shake, rumble and hit-stop.

### Tyres, criticals and takedowns (2026-12-02)
- **Tyres are hit zones.** Shots that land on a wheel (or the arch right round it) chew the tyre, not the plates. Inteiro (100–35%) loses a little grip; murcho (below 35%) leaks, pulls toward that corner and twitches the AI; estourado (0%) on a street radial is a bang, a spin toward that corner (harder at speed and at the front), a chance to roll above ~60 km/h, then the car runs on the rim: sparks, scraping, 38% grip, sitting low on that corner. Mines and rockets shred nearby tyres too. Tests: `tools/tyre_test.tscn`.
- **Tyre sets** (Garagem → Jogo de pneus, per car): Radial (stock, blows out), Run-flat (Cr$ 2.800: −30% tyre damage, never blows, still 78% grip flat; +24 kg, −3% grip), Blindado maciço (Cr$ 5.500 from faixa 2: a quarter of the damage, spikes barely hurt, never below 35%; +70 kg, −7% grip, more rolling drag). Civilians and basic enemies run radials; the armoured van and patrol cars run-flats, the Blindado solid tyres, the Major run-flats.
- **Critical hits** roll on every hit that isn't a crash. Bare metal crits often, plates rarely. A miss banks its chance (no long dry streaks: on bare metal with the MG about 16 hits on average, never more than 30). By side: front = motor fundido, rear = tanque furado (goes up a second later), flanks = motorista atingido (the car swerves out of control), top = munição (its guns are done). Tyre crits blow a radial early. Bosses and rivals take half the chance and survive them; the player's car only ever loses engine power to a crit.
- **Takedowns**: shove an enemy with your car (you doing 25+ km/h) and, if it hits a wall or traffic at 40+ km/h or rolls within 3.5 s, it's a takedown; slower bumps don't count. Ordinary cars are finished, rivals and bosses lose 22% and the wheel for a moment. Kinds: muro, trânsito, capotou, voadora (it was in the air), engavetamento (a car you took down slams into another one). Takedowns under 6 s apart chain (x2, x3...). Pay: Cr$ 150 + 50 per tier, up to double for fast crashes, +50% on a car that hurt you in the last 10 s (revanche), times the chain link (max x5); paid even if the job goes wrong.
- **Cinema**: the first takedown of a chain, rolls and a tank going up cut to a low crash cam: it starts at quarter speed, eases back to full speed by two thirds in, and the camera glides back into your own view (letterbox fades with it). Later chain links and your own big crashes get a slow-mo dip that eases back up instead of a cut. **Event cams**: a blowout on a car doing 55+ km/h or a driver hit can also get the crash cam, rationed (the first of a run always, then at most one every 14 s and with some luck); otherwise a blowout gets a slow-mo dip and a driver hit a hit-stop. Big callouts in the middle of the screen. Option: Opções → "Câmera lenta nos takedowns".

### Round 3 (2026-12-03): end of job, nitro, Pancadaria
- **End of a job**: the game takes the wheel, settles the car into its lane and brakes it to a stop while the camera steps out to a spot down the road (at the tunnel: outside the mouth, so you watch the car roll into the dark). Every district's road now runs on 150 m past the old finish (`District.RUN_OUT`): the finish line is where it always was (the run-up to the tunnel, the toll plaza on the Ponte), the tunnel mouth moved 150 m further on, so a car crossing the line flat out pulls up before the tunnel. Fractions of the route (landmarks, ramps, roadworks) use `District.route_length` and did not move. The debrief waits until the car has stopped.
- **Nitro** (Shift / pad L3, rebindable): a meter on the speedometer. Takedown +40%, critical hit +6%, raspão (passing a car at 70+ km/h with roughly 0.2 to 1.5 m between the bodies) +8% (+12% when really close: "NO FIO DA NAVALHA!"), derrapada (a held slide over 60 km/h) +6%/s, voo (0.6 s+ in the air) +10%. A full bar burns for 4 s: about +4 m/s² along the nose, fading toward 260 km/h, exhaust flames, FOV kick. Small stunt lines show under the big callout. The debrief counts raspões.
- **Pancadaria** (new job type, `tools/make_pancadaria.gd`): takedown attack against the clock, no guns. A pack of the gang's cars keeps spawning: racers down the road to run down, brawlers from behind that come at you. Meta = bronze; prata (x1.6) pays +50%, ouro (x2.2) +100%; takedown cash on top. *Pancadaria no Aterro* (T1, 120 s, meta 5) and *Pancadaria na Lapa* (T2, 100 s, meta 6), repeatable "bicos" on the hub phone from their tier on, and in Trampo avulso.
- Tests: `tools/tyre_test.tscn -- --only=stop,nitro,panca`; screenshots `tools/tyre_shots.tscn -- --round3`.

### Feel pass (2026-12-04): Phase 0 and Phase 1 of the feel review
Review and decisions: https://claude.ai/artifact/T9B9rd2UFZGq9E4RZbihhy. Cockpit is the default view (D1); feature freeze until Phase 3 (D7).
- **Telemetry** (`mission/feel_log.gd`): every finished run appends a row to `user://telemetry/feel_runs.csv` (Windows: `%APPDATA%\Godot\app_userdata\Brasil Blast\telemetry\`): time to first contact, wrecks you caused (gun vs takedown), mean gap between them, time to kill, trigger seconds per gun kill, accuracy, damage taken, seconds on a crash cam, cuts (and cuts with a hostile near), slow-mo seconds, slide seconds and widest slip, callouts, nitro uses.
- **AI trace** (`mission/ai_trace.gd`, AI plan phase 0, 2026-12-10): every run also writes `user://telemetry/ai_runs/<date>_<time>_<job>.jsonl.gz` (concatenated gzip members of JSON lines, `zcat` reads it): the player at 5 Hz (position, speed, inputs, camera, nitro, condition), every NPC within 250 m at 5 Hz (role, team, mode/tactic/phase, target, distance, bearing, in your gun cone, flags), behaviour changes, hits, wrecks, combat events, waves, traffic and pedestrian counts at 1 Hz, and perf with AI ms (`AIDriver.take_frame_us`). FeelLog's row names the file in `run_id` and adds `ai_decisions`, `turns_mean`, `tactic_mix`, `ai_ms_max`. Settings key `ai_trace` (default on); oldest files past 200 are deleted. Report: `python3 tools/ai_trace_report.py <files or folder> --out <dir>` (map + pressure timeline PNG per run, summary.csv). **F7** in a run (dev keys) toggles the AI overlay (`ui/ai_overlay.gd`): role, mode/tactic, chassis, distance and target line over each NPC, traffic tags, pedestrian state dots.
- **Slides**: counter-steer is no longer capped by the speed-sensitive lock (it may reach the body slip + 6°), and the tyre keeps more grip past its peak, so a slide at 100+ km/h can be held. Driving assists only on Easy. See TUNING_LOG.
- **Cockpit head**: the eye sits on a spring: it leans back under power, forward under braking and out of corners, gets thrown by hits and rams, looks a little into bends, glances on 1 / 3, and turns toward the car you rammed, the car that rammed you or shot you hard, and a takedown the crash cam didn't cut to.
- **Awareness**: hostiles out of view (in the cockpit, anything past ~30° off your view) get a chevron on the screen edge at their bearing, brighter and bigger as they close, pulsing when they're coming at you; in the cockpit the door mirror on that side pops up on the HUD when one is alongside or behind; a hit paints a red edge on the side it came from.
- **Crash-cam rule**: no cut away while a hostile (other than the victim) is within 60 m, and at most one cut a minute; otherwise slow-mo and the head turns to the victim. Callouts sit over the dashboard in the cockpit and above the horizon in chase view, smaller.
- Tests: `tools/feel_test.tscn` (headless), `tools/autotest.tscn -- --only=drift`; screenshots `tools/feel_shots.tscn` (xvfb).

### Feel pass, Phases 2 to 5 (2026-12-04)
- **The wreck** (Phase 2): a wreck goes in two beats: the engine catches and the car is punched up and along the hit, then 0.65–1 s later the tank goes (big blast, smoke column, four loose panels in the paint colour). The salvage crate is thrown out of the wreck and lands with a light beam; the dispatcher or client barks a line on your kill (rate-limited). Enemy toughness grows 10% per tier (was 18%).
- **Systems diet** (Phase 3): nitro fills from takedowns and raspões only (slides and jumps no longer pay or pop text). Big centre callouts only for takedowns, capotou, BUUUM and pneu estourado; motor/tanque/munição/motorista hits are small flair lines. The run music has a calm stem and the full band (`audio/music_<cue>_calm.ogg`, `tools/make_music.py` with `BB_STEM=calm`) playing in sync: the band swells in a fight (hostile within 70 m or you firing) and settles a few seconds after. Pad aim assist (pad only, off on Pro): the stick slows near a hostile and the aim is pulled gently toward it inside 9°.
- **Car identity** (Phase 4, D4): each car has its own layout in `Game.CARS` (weight split, wheelbase, centre of mass, yaw inertia, gear ratios, final drive) and voice (`engine` / `pitch`): the Ventania SS and the Perua Brava now have a recorded straight six (`tools/make_engine_six.py`, built from our V8 layers), the GT cars the recorded V8 at their own pitch, the Besouro its boxer, the Lebre a four. The garage shows each car's layout line. `tools/autotest.tscn -- --car=<id>` tests a car.
- **Upgrade costs** (D6, now per named part in data/parts/catalogue.tres; tools/parts_test checks every part costs something): engine loosens the tail and adds nose weight; gearbox shortens the gearing (less top speed); diff locks harder but turns in less; suspension sharpens the slide's onset and is skittish on cobbles; tyres add drag; brakes and armour add weight. The garage lists each cost.
- **Road identity** (Phase 5, D5): Santa Teresa (two stretches) and Lapa (one) squeeze to two lanes between kerb extensions, bollards and planters; every district has one island (a block with a tram shelter and trees) that splits the road so you pick a side. AI, traffic, spawns and roadblocks keep out of both; civilians go single file in the right lane through a narrow so the left one stays open to overtake. Screenshots: `tools/road_shots.tscn` (xvfb).

### Weather, radio and tape deck (2026-12-05)
- Weather (`world/weather.gd`): clear, overcast, rain, storm. Picked per job from the district climate and the day (deterministic), or fixed in the mission (`MissionDef.weather`: lapa_getaway rain, aterro_ultima_fuga storm, final_coronel rain, santa_escolta overcast). Rain lowers every car's grip (0.85, storm 0.79; puddles x0.62 more), adds wet reflections (global `bb_wet`), spray, wipers, lightning and pays +10%/+20%. Options has a weather toggle. Test scenes under res://tools/ force clear unless `BB_WEATHER=rain|storm` or `--weather=`.
- Car radio (`core/car_radio.gd`, autoload CarRadio): Trilha (game score), Suingue 94,1 FM (soul), Maré Mansa 101,3 FM (bossa/MPB), Rádio Cuíca 1180 AM (samba), Tagarela 860 AM (talk and news), the tape deck, off. Stations run on a clock, so they move on while you listen elsewhere. Hub tab "Toca-fitas" picks a source, loads tapes and sells tapes at the Discos do Largo stall; some tapes only turn up in wreck crates.
- All songs, jingles and stations are original (tools/make_radio.py + tools/radio_content.py, GeneralUser GS SoundFont). Voices are TEMPORARY TTS (Piper pt-BR edresson, CC BY 4.0); the script for real announcers is tools/radio_vo_script.md. Drop a take at tools/vo_takes/<id>.wav and re-run make_radio.py to replace a line.
- Audio buses: Music → Score (game score) and Radio (band filters per AM/FM/tape).

### Who's on the road

| look | who | what it does |
|---|---|---|
| cream estate (perua) | cargo, team 1 | runs for the end of the district |
| olive van with cream band (furgão blindado) | cargo, team 1 | slow, 140 armour / 230 chassis: soaks a lot |
| dark red sedan | escort, team 1 | passenger with an SMG |
| black pickup with a man in the bed (caçamba) | escort, team 1 | all-round bed machine gun, heavy |
| blue-and-white bug | police, team 2 | rams; shoots from heat 2 |
| black-and-white sedan with a long light bar (rádio-patrulha) | police, team 2 | faster and heavier; half the cops once heat ≥ 2 |
| buses, stake-bed trucks, vans, pickups, cabs, family cars | civilians, team 4 | traffic (mission/traffic.gd) |

**Traffic** (mission/traffic.gd): 8 to 12 civilians per job live in a window that moves with the
player (spawned 300–700 m ahead, now and then from behind, recycled 200 m back). They follow the car
in front and change lane when there's room and nobody is closing fast. Bullets, mines and rams hurt
them, the HUD doesn't mark them. Every AI swings round slow traffic (`District.avoid_traffic`: picks
a free lane or brakes on a 6 m/s² curve behind it) and moves sideways at a speed-limited rate so a
lane swap at 170 km/h doesn't overshoot. `--traffic=N` on the command line overrides the density.

**Damage you can see** (vehicle/damage_fx.gd): bullet holes and scrapes where hits land, armour plates
that fly off when a side is shot through (bare grey metal underneath), and an engine that steams
below 60%, smokes black below 30% (or chassis 45%), and burns below 22% chassis. Damage carried over
from the last job shows at the start.

### Routes

Aterro is about 4.7 km (seafront expressway: long sweepers, three overpasses, two stretches of low
kerbed median you can drive over, two roadworks lane closures). Lapa is about 3.7 km (old town,
footbridges, the white arches, a twisty last third with ~60 m bends, two closures). Closures are
cones and barrels, knockable rigid bodies on physics layer 3: cars scatter them, wheels and mines
ignore them. The AI steers out of closed lanes and off the median (`District.steer_clear`).
Street life (decoration on its own random stream, so layout doesn't move): shop awnings, balconies
and roof water tanks on the Aterro blocks; white trim, coloured shutters and iron balconies on the
Lapa houses; newsstands and bus shelters (solid), orange phone hoods, benches, bins and trees on the
pavements; kiosks with striped umbrellas and football pitches in the Aterro park.

## Sound

Most audio is original and synthesised by `tools/make_audio.py` (Python + numpy) into `audio/*.wav`
(22,050 Hz mono). Rerun it to regenerate; Godot reimports on open.

Recorded sounds come from Daniel's Sonniss #GameAudioGDC bundle (E:\Dev, royalty-free, commercial use
without attribution; no AI training, never ship the raw files on their own). `tools/import_dev_audio.py
<bundle>` (needs ffmpeg) cuts, fades and loudness-matches them: three explosion takes, a metal crash and
scrape take (mixed at random with the synth ones), plate debris, car door at the start of a run,
gravel skid on dirt and cobbles, bus/truck pass-bys, a city-day and passing-traffic bed under every run,
and an AM radio tune and power click for the radio scenes. A sound with numbered takes
(`explosion`, `explosion_2`, ...) plays a random one each time.

- Engine on/off-throttle loops recorded at 2,000 rpm, pitched by rpm/2000 (vehicle/car_audio.gd), plus
  tyre squeal from slip, wind, impacts, guns, bullet hits, mines, explosions, police siren with flashing lights.
- One engine per body (`tools/make_audio_cars.py`, `CarAudio.ENGINE`): inline six (hero, perua, sedã),
  cross-plane V8 (rival, rádio-patrulha), air-cooled flat four (bugs, van), diesel with injector
  clatter (bus, truck, pickup), small four (cab). Gear changes clunk; lifting off from high revs or an
  upshift near the redline backfires with a flash at the exhaust, and an engine under 25% coughs.
  Heavy cars squeal lower. Sliding along a wall scrapes; big crashes add a crunch and glass.
  Civilian traffic runs "lite" (one engine loop and tyres, heard within ~90 m).
- UI: clicks, phone ring, radio squelch on subtitles, countdown beeps.
- Music, Black Rio-style funk/soul, original: `music_oficina` (hub, 96 bpm) and `music_perseguicao` (runs, 116 bpm).
- core/sfx.gd (autoload Sfx): Music and SFX buses, pooled 3D/2D players, volumes in Opções.

## Render pipeline (build step 2)

The main scene is `render/game_root.tscn`. It draws the 3D world into a low-resolution SubViewport and
upscales it by a whole number with nearest filtering, so pixels stay chunky and square. The HUD and
telemetry are lifted out and stay sharp. Every surface uses `render/retro.gdshader`: true flat shading
(face normals from screen derivatives), vertex colour, and the optional PS1 dial (vertex snapping to the
internal pixel grid, off by default). `render/atmosphere.gd` holds the time-of-day presets: hazy tropical
noon, dusk, and sodium-orange night with street lamps and the car's headlights.

To run the bare test track at native resolution, open `track/test_track.tscn` and press F6.

## Zones

1 Drag strip (1.4 km + 200 m braking box) · 2 Skidpad 30 m · 3 Drift circle 20 m · 4 Slalom (6 cones, 18 m) ·
5 Double lane change (3.5 m) · 6 Hairpins (12 m, 6 % grade) · 7 Rough road (paralelepípedo, 8 / 15 cm curbs, potholes) ·
8 Jumps (0.5 / 1 / 2 m, 4 m viaduct drop) · 9 Contact pen (wall, barrels, 800 kg and 1,900 kg dummies).

Each zone has start/end triggers; a run appends a row to `user://telemetry/track_runs.csv`
(on Windows: `%APPDATA%\Godot\app_userdata\Brasil Blast\telemetry\`). The overlay also shows a live
0–100, 100–0, top speed and sustained lateral g meter.

## Mission builder (2026-12-08, dev only)

The Mission Builder Manual (Claude Doc) defines archetypes, map types, story weight S0-S4 and
the chapter recipe: 6 story jobs, 3 landmarks and 2 bicos, about 60 min. Every MissionDef has a
"Dev planning" group (`dev_slot`, `dev_archetype`, `dev_map_type`, `dev_route_km`, `dev_area_km2`,
`dev_gap_m`, `dev_minutes_min/max`, `dev_difficulty`, `dev_story_weight`). These are for tools and
planning only: gameplay and UI never read them, and players never see them.

`godot --headless -s res://tools/chapter_report.gd [-- --csv=PATH --out=PATH]` totals each chapter
against the recipe and puts the FeelLog playtest median (wins only, with wins/tries) next to each
estimate. Default CSV: `user://telemetry/feel_runs.csv`.

Chapter 1 now meets the recipe: porto_furgao (Escolta in the Saúde grid), porto_cais
(Sobrevivência in the Cais yard, crane drop at 35 s) and the landmark porto_pedra_sal (Postos,
new Pedra do Sal set piece in world/landmarks.gd) joined it. aterro_pega requires porto_cais.

Assalto family (2026-12-08): ZoneJob kind `piloto` (MissionDef type "piloto", "Piloto de fuga"):
stop at the bank marker, wait with the engine running while a patrol cruises, the alarm puts the
crew in the car, then lose the heat and reach the swap marker clean. Hard hits hurt the crew
(crew_hurt); all lost = fail. Objective {kind: piloto, bank, wait, board, crew, heat, swap, patrols}.
First job: lapa_piloto "Motor Ligado" (Trampo avulso until chapter 2 is built). Crew leader
Estela is a placeholder cast entry.

## Crew wingmen (2026-12-08)

The oficina crew drives with Juca in chosen jobs (Mission Builder Manual > "Crew wingmen (Equipe)").
First job: **Cerco no Cais** (`porto_cais`), Lia in the oficina's caçamba with the bed gun.

- `mission/crew_wing.gd` (preloaded by RunController, no class_name) runs every crew car: Formação
  (follows Juca), Ataque (flanks whoever is on Juca), Em apuros (a hostile is on her: comm box goes
  red, wreck it and she thanks you, +nitro), Abatido (at 15% chassis the car stalls; 12 s with no
  hostile near and she gets going at 35%; a hostile parked beside her for 8 s while Juca is away
  grabs her), Fora (wrecked straight to 0%: bailed out).
- HUD: a crew card under the minimap (face, state, chassis; when down, green = getting going vs
  red = being grabbed), a marker over her car (edge arrow when off screen and in trouble), and a
  comm box with her portrait for every line.
- A job opts in with `MissionDef.crew`: `[{id, marker | offset+lane | side+behind, on_down, script}]`.
  `on_down`: `auto` (Story Bible rule: captured before the ch3 jailbreak flag `grande_fuga_feita`,
  killed in story jobs after it), `capture`, `die`, `fail`. Script beats `{on, do, marker, bark,
  seconds, delay}`: on = a radio event (start, go, half, hurry, crane, win...), `t>=N` or `kills>=N`;
  do = say, lead, hold, split, rejoin, bait, leave.
- Crew dials (car, colour, guns, tactic, aggression, nerve, damage) are in `data/crew/crew.json`.
- Barks are radio beats in `data/story/equipe/` (`on: job_event * crew_<id>_<bark>`), one random
  variation per call; placeholder text, Daniel rewrites. Flags: `preso_<id>`, `morto_<id>`,
  `salvou_<id>`. Captured or dead crew never spawn. Chico rides only with flag `chico_livre`.
- Tests: `godot --headless --fixed-fps 120 res://tools/zone_test.tscn -- --only=porto_cais` prints
  crew state and stats. Shots: `xvfb-run ... res://tools/crew_shots.tscn -- --out=DIR`.

## Layout

Folders (2026-12-09; every runtime script, with the first line of its own doc comment, below):

```
art/       cars, people, cockpits, city kit, splash art, effects art (built in code from specs)
audio/     recorded and synthesised sound, radio, music cues (docs/AUDIO_MIX.md for levels)
camera/    chase + cockpit cameras, mirrors, crash and event cams
combat/    guns, mines, gunner aim, effects, combat director
core/      autoloads: Game (save, economy), Sfx, Story, CarRadio, GameInput, Feel
data/      missions, zones, bosses, tuning, story roteiro, splash/tips/music JSON
docs/      COMPLIANCE (every outside asset), STORY_FORMAT, STORY_MAP, AUDIO_MIX
i18n/      menu translations (EN/ES)
lookdev/   art test scenes (not exported)
mission/   run controller and its helpers, mission defs, zone jobs, civilians
render/    GameRoot pipeline, grade, sky, skyline, dynamic resolution (res_governor)
tools/     headless tests, tracers and screenshot tools (not exported); see "Headless autotest"
track/     the feel test track
ui/        menus, hub, HUD, debrief, options, cutscene player and stages, loading card
vehicle/   BBVehicle, tuning, AI and player drivers, car audio, cockpit interior
world/     districts, zones, traffic, landmarks, weather, ocean, street props
```

Rule for new scripts used at run time: reference them with `preload("res://...")`, not their
class_name (the .bat run has no editor scan to refresh the class cache).

Perf tools: `tools/hitch_trace` (frames over 40 ms in a job, with what entered the tree),
`tools/cine_hitch` (the same for a cutscene; run without --fixed-fps), `tools/perf_sweep`,
`tools/mem_census`, `tools/held_run_test` (seamless cold-open hand-off).

```
art/car_art.gd                     Game-side car art: builds the painted, lofted model for a vehicle model kind and fits it to
art/car_fleet.gd                   Every car in the game as a LoftCar spec: the four look-dev cars plus the rest of the
art/car_fx.gd                      Cars sitting on the road and kicking it up (Daniel 2026-12-09: "stronger shadows under cars,
art/car_glass.gd                   Real tinted glass for a car that carries people: the body material cuts its glass texels out
art/car_parts.gd                   LOOK-DEV (car geometry pass, 2026-12-06): real geometry where texture used to stand in.
art/car_specs.gd                   LOOK-DEV SAMPLE: four period cars built with LoftCar and painted like 256 px skins.
art/car_under.gd                   What you see through the wheel arches and under a torn-off bonnet (Daniel 2026-12-07: "close
art/characters/stage_figure.gd     A story cast member built from the character bible (PeopleKit, Bloco+ at final detail).
art/city_kit.gd                    The shared building kit for every district: a library of small painted textures (modern
art/env_kit.gd                     Environment pieces adapted from Fab Standard-licence packs (Daniel's licence, via his
art/gun_art.gd                     The guns in the approved E3 car look (Gun Art Bible v1, 2026-12-06,
art/interior_paint.gd              Hand-painted textures for the cockpit: vinyl grain, tuck-and-roll pleats, wood veneer,
art/loft_car.gd                    LOOK-DEV SAMPLE, not game content yet. A car body lofted through cross-sections along its
art/oficina/oficina_crew.gd        Who hangs around the oficina, by how far the career has got (chapter 1 slice, 2026-12-06), and 
art/oficina/oficina_set.gd         Seu Dito's oficina in Madureira as a 3D place for the cast board.
art/people/crowd_kit.gd            Crowds in the character-bible look. Near the road: real people (PeopleKit.merged, crowd detail)
art/people/driver_anim.gd          A seated driver's hands and head follow the car's steering (2026-12-08). The driver is a merged
art/people/idle_motion.gd          The animator for a posed PeopleKit figure (a root whose meta "joints" maps joint names to
art/people/occupants.gd            People in the cars (character-bible Bloco+ look): a seated driver in every car, seen through
art/people/people_cast.gd          LOOK-DEV (characters): the cast of the story arc v0.1 plus the street, as specs for PeopleKit.
art/people/people_gpu.gd           People animated on the GPU (2026-12-08): crowds, drivers in every car and bed gunners are merge
art/people/people_kit.gd           LOOK-DEV (characters, 2026-12-06), not wired into the game. Builds a posable low-poly person
art/people/people_moves.gd         How the cast moves (2026-12-08, "polish and animate the characters"). A library of procedural
art/people/people_tex.gd           LOOK-DEV (characters): the painted texture pages for Gibi (32 px) and Retrato (64 px) people.
art/pixel_paint.gd                 LOOK-DEV SAMPLE: tiny helpers for painting low-res texture pages in code, the way a
art/street_props_art.gd            Street furniture of 1970s Rio, built in code as flat-shaded vertex-colour meshes (Environment
art/vanity_art.gd                  The garage vanity kit on the car (Gun Art Bible v1, "Vanity customisation", 2026-12-06).
camera/car_cameras.gd              Cockpit cam and a chase cam at three distances. C / pad Y cycles forward through
combat/effects.gd                  Cheap late-90s effects: unshaded flat sprites and low-poly blobs, no textures.
combat/estrepes.gd                 A chain of welded caltrops dropped from the rear hopper (Gun Art Bible v1, 2026-12-06).
combat/helicopter.gd               The Major's helicopter, "Gavião 01": a boss that hunts the player along the district path.
combat/mine.gd                     A rear-dropped mine. Goes off when any car rolls over it (the owner too, once it has driven
combat/oil_slick.gd                A puddle of oil poured from the rear. Any car whose wheels cross it loses most of its grip
combat/player_gunner.gd            Mouse (or right stick) aim for the player's guns. Aim is an angle relative to the car,
combat/rocket.gd                   An unguided rocket from the roof pod: flies straight and fast with a smoke trail, and
combat/smoke_screen.gd             A thick grey wall laid behind a car for a few seconds. Drivers inside it can't see to aim
combat/spike_strip.gd              Police stinger laid across a lane at a roadblock. Rolling over it shreds the tyres that touch.
combat/tyres.gd                    Tyres as a hit zone and as a garage choice. Every car has four; bullets that land on a wheel
combat/weapon_system.gd            The guns and mines fitted to one car. Drivers write aim_point and the two triggers;
core/arsenal.gd                    The player's weapons as a shop and a loadout (Gun Art Bible v1, 2026-12-06,
core/car_radio.gd                  Autoload "CarRadio" (2026-12-05): the car's radio and cassette deck.
core/economy_def.gd                The money side of a career in one file you can open in the Inspector: part prices, repairs,
core/extras.gd                     Unlockables: the gallery (archive photos, fact cards, in-world front pages, radio bulletins,
core/feel.gd                       Autoload Feel: the "weight and steel" layer that every system can poke.
core/game_input.gd                 Registers the input map in code so it stays readable and diffable.
core/parts.gd                      Named parts (Named-Part Garage Plan v1, 2026-12-10): slots, brands, grades, caps, applying a
                                   fitted set to a VehicleTuning, gun makes, the 8 garage stat bars. Data: data/parts/catalogue.tres
                                   (PartDef = core/part_def.gd, list = core/part_catalogue.gd). Test: tools/parts_test.tscn.
core/game_state.gd                 Autoload "Game": the campaign state that survives between hub and runs, saved as JSON.
core/sfx.gd                        Autoload "Sfx": every sound in the game. Most is synthesised by tools/make_audio*.py; recorded
core/story.gd                      Autoload "Story": the campaign's narrative director. Every scene, phone call, newspaper,
core/story_parser.gd               Reads the roteiro format (data/story/*.story) into beats. Plain text, PT-BR, one file per
core/vanity.gd                     Garage vanity kit (Gun Art Bible v1, "Vanity customisation", 2026-12-06): plates, mirror
mission/boss_def.gd                A boss or sub-boss (Mission Builder Manual, "Bosses and sub-bosses", approved 2026-12-08).
mission/boss_runner.gd             Runs one boss fight inside a ZoneJob (Mission Builder Manual, approved 2026-12-08).
mission/civilians.gd               People on the street during a run (Daniel 2026-12-08).
mission/combat_director.gd         Turns combat beats (Feel.combat_event) into what the player sees and earns during a run:
mission/crew_wing.gd               Crew wingmen (Mission Builder Manual > "Crew wingmen (Equipe)", 2026-12-08).
mission/feel_log.gd                Phase 0 of the feel roadmap: measures how a run actually played, so tuning answers numbers
mission/job_mods.gd                Job modifiers (Mission Builder Manual 2026-12-08, cityscape + Assalto additions). Any job can c
mission/mission_def.gd             One job on the board. Kept deliberately small for the slice; the full trigger toolkit
mission/replay_log.gd              Records a run for the film-director replay: every car's transform at 30 Hz (last 120 s),
mission/replay_world.gd            Film-director replay of the last run (ReplayLog.last): the district rebuilt, every car
mission/run_controller.gd          One job, start to finish: builds the district, spawns the player's car (with the garage's
mission/traffic.gd                 Civilian traffic around the player: buses, stake-bed trucks, vans, pickups, cabs and family
mission/zone_job.gd                Runs a zone job from MissionDef.objectives (Mission Types and Level Layouts v1, 2026-12-07).
mission/zone_traffic.gd            Civilian traffic in a mission zone: a fixed number of cars wandering the street graph (a random
render/atmosphere.gd               Time-of-day / district presets: sky, sun, ambient, distance fog.
render/game_root.gd                Render pipeline: the 3D world draws into a SubViewport at the screen's own resolution, under
render/lod.gd                      Distance culling for the small stuff (perf pass 2026-12-08). Cars were ~70 draw calls each
render/res_governor.gd             Resolução dinâmica: holds 60 fps at 3440x1440 (Daniel 2026-12-09: "we target 60fps at 3440
render/retro_materials.gd          One shared look for every greybox surface: flat shading, vertex colour, PS1 dial.
track/test_track.gd                Physics test track: nine greybox zones from BB_VEHICLE_FEEL_SPEC v0.1, built in code.
track/track_kit.gd                 Greybox building blocks for the test track: boxes, wedges, slopes, heightmaps, props.
track/zone_logger.gd               Times each zone between its start and end triggers and appends a row to
ui/arsenal_panel.gd                Garage "Armas" block (Gun Art Bible v1, 2026-12-06): weapons grouped by hardpoint, with the
ui/campaign_panel.gd               Campaign options (Daniel 2026-12-07): damage taken and dealt, street money, repair prices and t
ui/car_preview.gd                  The car on the ramp, live, inside the garage tab (Ch1 polish phase 2, 2026-12-07): the real
ui/cine_rig.gd                     A moving chase for cutscene shots (opening v2, 2026-12-08): the cars really drive down the
ui/city_map.gd                     Hub map tab: a stylised Rio with the corridor districts. Open jobs light a route yellow
ui/cutscene_player.gd              Plays one story beat (core/story.gd) on top of anything: scenes, phone calls, newspaper
ui/debrief.gd                      After a run: what happened, what it paid, what was salvaged, what it cost.
ui/extras_panel.gd                 Extras: joy rides (passeios) and the gallery (fotos, filmes, fatos, jornal). Used by the title
ui/loadout_panel.gd                The garage as an RPG loadout: slots left, the car centre (camera dollies to the slot), stat
                                   bars with ghost preview, part browser (pátio / loja / usadas), hardpoints right, saved loadouts.
ui/stat_bars.gd                    The 8 plain-word bars (Velocidade … Peso) with green/red ghost deltas.
ui/hub.gd                          The hub between runs, all menus: the phone (job board and route map), the garage
ui/loading_card.gd                 Loading screen (2026-12-09, Daniel: "loading screens with splash screens: characters, cars and 
ui/main_menu.gd                    Title screen: Continuar, Carreira (three save slots), Trampo avulso (any job, loaner build,
ui/options_panel.gd                Opções in tabs: Vídeo, Áudio, Jogo, Interface, Controles. Shared by the main menu, the hub and
ui/route_map.gd                    The job card's little map: the district path, start (yellow) and finish (green), Faixa style.
ui/run_hud.gd                      First-person run HUD, drawn at full window resolution over the low-res world:
ui/story_scene.gd                  A story beat between jobs, the way a 70s radio drama would play it: a dark screen,
ui/story_stage.gd                  In-engine shots for cutscenes: a real district, light and weather, parked cars and the cast
ui/telemetry_overlay.gd            F3 overlay: per-wheel load, compression, slip angle, slip ratio, grip share;
ui/theme/dossie.gd                 DOSSIÊ: the story layer's look (approved with Faixa, 2026-12-06). Newsprint, typed files,
ui/theme/glyph.gd                  One input prompt, drawn: a key cap, a mouse, or the pad button for the player's controller
ui/theme/news_page.gd              A 70s front page (Dossiê layer). Fields: jornal, data, manchete, sub, texto, rodape,
ui/theme/newspaper.gd              Debrief, Dossiê layer: after a landmark job, a pega or the finale the job makes the evening
ui/theme/receipt.gd                The oficina's receipt clipped to the front page: lines in typewriter, costs in red, a total
ui/tuning_panel.gd                 F4: edits the car's VehicleTuning live. "Save copy" writes a timestamped .tres to
ui/ui_style.gd                     FAIXA: the game's UI look (approved direction, 2026-12-06).
ui/vanity_panel.gd                 Garage "Visual" column (Gun Art Bible v1, 2026-12-06): plates, mirror charms, hood mascots,
vehicle/ai_driver.gd               Spline AI for district runs. Follows the district path with pure pursuit, slows for bends
vehicle/big_models.gd              Traffic and work vehicles, same flat-shaded kit as CarModel: city bus (ônibus), stake-bed
vehicle/car_audio.gd               Engine (on-throttle and off-throttle loops crossfaded, pitched by rpm), tyre squeal from
vehicle/car_deform.gd              Bodywork you can read (damage pass, 2026-12-06). Crashes and blasts dent the real body mesh
vehicle/car_model.gd               Procedural low-poly greybox models, flat-shaded with vertex colour.
vehicle/cockpit_interior.gd        The full cockpit for the player's car, seen only by the cockpit camera (visual layer 4):
vehicle/damage_fx.gd               What damage looks like on a car: bullet holes and scrapes where it was hit, armour plates
vehicle/dash_panel.gd              The bolted-on armament panel on top of the dash, right of centre (the I'76 idea of reading the
vehicle/player_driver.gd           Reads keyboard and gamepad and writes the vehicle's inputs.
vehicle/vehicle.gd                 Custom raycast-suspension car on a RigidBody3D (not VehicleBody3D), per BB_VEHICLE_FEEL_SPEC v0
vehicle/vehicle_tuning.gd          Every handling number for one car, per BB_VEHICLE_FEEL_SPEC v0.1.
world/beach_kit.gd                 Beach life (2026-12-09, Rio reference doc enrichment 6; Daniel: "our beach and ocean is UGLY").
world/cristo.gd                    The statue on the Corcovado (2026-12-08, Daniel: "one of the 7 modern wonders, work on it as
world/district.gd                  A greybox corridor district built in code around one Curve3D: a 4-lane road with walls
world/landmarks.gd                 Set pieces for the landmark jobs, built in code next to a District like the rest of the city:
world/ocean.gd                     The sea beside a district (cityscape pass 2026-12-08): a strip that follows the route from
world/rio_skyline.gd               The Rio around every district, far beyond the playable street: a ring of forested morros with
world/street_props.gd              Destructible street furniture for a District or Zone (Daniel 2026-12-08: lamp posts, bins with
world/weather.gd                   Weather for a job (2026-12-05): clear, overcast (nublado), rain (chuva) or storm (temporal).
world/zone.gd                      A bounded mission zone built from a ZoneDef (data/zones/<id>.tres): a block grid, a block
world/zone_def.gd                  A mission zone (Mission Types and Level Layouts v1, approved 2026-12-07): a small bounded
world/zone_route.gd                One car's way through a zone: a curve stitched from street-graph edges (Zone.route), with
```

## Production art (Kodachrome direction, approved 2026-11-30)

Every car is a lofted, hand-painted body (`art/`): hero Ventania SS, rival Corsário GT, sedan,
taxi, wagon, patrol RP, three beetles (civil, police, the player's hot beetle), van, pickup,
stake-bed truck (armoured box when painted dark), city bus. Damage shows as patchy scrapes,
bullet holes and cracked glass in proportion to chassis condition; wrecks burn black. Districts
use the CityKit: painted modern slabs (Aterro, Copacabana), sobrados (Lapa, Santa Teresa), dock
sheds (Porto), shop strips whose signs and lit windows glow at night, textured asphalt, cobbles,
mosaic and wave pavements, lawn, sand and sea. All names and liveries are invented.

```
xvfb-run -a godot --rendering-driver opengl3 --rendering-method gl_compatibility res://tools/car_gallery.tscn -- --out=DIR
```

## Art direction samples (not final art)

`tools/art_samples.tscn` renders six game frames in today's look and two candidate grades from
`render/grade.gdshader` (Kodachrome 74, Gibi pulp), plus `tools/art_vignette.tscn`, one block of
Avenida Atlântica built to the proposed asset direction (64 px hand-painted textures via
`render/retro_tex.gdshader`). The grade is off by default (`settings.look = 0`); nothing here is
final art until Daniel picks a direction. (Since 2026-12-07 the game locks Kodachrome, `GameRoot.LOOK`.)

```
xvfb-run -a godot --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 res://tools/art_samples.tscn -- --out=DIR
```

### Feel targets (2026-12-05)
All seven targets from the feel review are measured; details and numbers in `TUNING_LOG.md`.
- **Pacing director** (`RunController._pace`): if you have had nobody within 60 m for a few seconds, a convoy escort drops back to deal with you, or (no escorts left) a hunter comes up from behind. It waits 26 s after your kill, never sends more than 5 hunters, and sends nobody while your car is under 30% chassis.
- **Takedowns**: a real side shove (yours at 25 km/h or more) carries the other car sideways and its driver lurches away from you for 1-1.8 s, so a committed shove usually ends in the wall. Grinding it along the wall counts. The takedown window is 4 s of game time.
- **Enemy toughness**: sedan 42/112, caçamba 54/110 (armour/chassis), +10% per tier: 5.6-7.4 s of held trigger at 55% hits.
- **Callouts and flair lines** keep clear of the crosshair and the lane ahead (HUD keep-clear zones; first free slot).
- FeelLog adds `beat_gap` (wrecks under 8 s apart are one fight), `cover_s` and `trigger_s`; when the columns change, the old CSV is kept aside with a timestamp.
- Tests: `tools/target_test.tscn [-- --only=ttk,td,cover]`, `tools/autotest.tscn -- --only=slideangle`, `tools/loop_test.tscn -- --ram` (the AI driver goes for takedowns).

## Headless autotest

Runs scripted drivers through the zones and checks the spec's numeric targets in ~20 s:

```
godot --headless --fixed-fps 120 res://tools/autotest.tscn
godot --headless --fixed-fps 120 res://tools/autotest.tscn -- --state=beaten
godot --headless --fixed-fps 120 res://tools/autotest.tscn -- --only=drag,brake "--set=peak_mu=1.0;brake_torque=4200"
```

The whole loop can be played headless by the AI (new game in a separate save, all three jobs, garage
purchases between them):

```
godot --headless --fixed-fps 120 res://tools/loop_test.tscn
godot --headless --fixed-fps 120 res://tools/loop_test.tscn -- --only=lapa_getaway --tries=3
```

Spawn-on-ocean audit (2026-12-14): every lane of every district and every zone street is swept, then
every mission and a joy ride per district is played for a few seconds and every car that spawns
(player, enemies, rivals, crew, traffic) must not read as "sea" (District/Zone.out_of_bounds) when it
lands or settles. Run it after touching routes, spawns or the sea rules (~6 min):

```
godot --headless --fixed-fps 120 res://tools/spawn_sea_test.tscn
godot --headless --fixed-fps 120 res://tools/spawn_sea_test.tscn -- --only=ponte_gaviao,passeio_ponte --skip-sweep
```

Results print as a PASS/FAIL table and save to `user://telemetry/autotest_<state>.json`.
`TUNING_LOG.md` records every change and its result.

## Helicopter boss and env kit (2026-12-05)

- Job `ponte_gaviao` ("O Gavião do Major", tier 4, before the finale): combat/helicopter.gd. Moves: approach, hover (the window for the hood MG; breaks off after 320 damage), overfly, rocket dive (phase 2+), climb. Kill it before the end of the bridge. Rockets splash it; cannon does x1.6.
- Model: the Purple Haze Huey from Daniel's VietnamPOC_Art, split into body / main rotor / tail rotor and baked to art/kit/huey/*.res (rotors pivot at Helicopter.MAST / TAIL_HUB). Markings painted out of the skin. Turntable: tools/huey_view.tscn. In-job shots: tools/heli_shots.tscn.
- Palms: Fab Tropical_Jungle_Pack coconut palms in art/kit/ (EnvKit, foliage.gdshader, chunked MultiMeshes). Shots: tools/kit_shots.tscn.
- Licences for everything we bring in: docs/COMPLIANCE.md (dev builds are Daniel's only; every release build gets a compliance pass).

## Playtest career (2026-12-05)

Main menu > Carreira > "Playtest (tudo liberado)": its own save (user://save_playtest.json), never touches the three career slots. Every story job, pega, landmark, side job, the helicopter boss and the finale are open in any order; all cars, weapons and tapes owned; Cr$ 999.999. The hub has a tier picker (1-4: shop stock, difficulty) and "Encher o caixa" to top the money back up. Pegas don't move the tier, no debt. Trampo avulso also opens every tier once a playtest save exists. Test: tools/playtest_test.tscn.

## Joy rides and extras (2026-12-05)

- Passeios: free drive down a district, traffic only, no job (MissionDef.joyride, type "passeio", RunController._tick_joyride; ends at the end of the road or from the pause menu, no debrief, nothing saved). Opens per district once any job there is cleared in any career (core/extras.gd). From the hub ("Passeios e extras" tab) you drive your own car as it is; from the title menu ("Extras") a tier-4 loaner. Pick hour and weather.
- Galeria: data/extras.json. Kinds: photo (checked archive photo), fact (real history, our text), news (in-world front page), radio (in-world bulletin, audio), ad (in-world advert), video (rare public-domain film, .ogv). Empty `file` shows a placeholder card. Unlock rules: job, district, tier, career_done, or always. The debrief lists new unlocks. Put files in art/extras/ and log sources in docs/COMPLIANCE.md.
- A playtest save opens every ride and every extra.
- Timeline is fictional (Daniel 2026-12-05): the big roads can be finished; some stretches stay under construction for variety (each district already has two roadworks closures).
- Test: tools/joyride_test.tscn.

## Full crash cam (2026-12-05, Daniel's playtest note)

- Takedowns (first of a chain), rolls and blow-ups get the full crash cam (Feel.cinema(..., full=true), CarCameras._full_crash_step): it rides beside the victim until it stops (<5 m/s after 1.6 s) or 1.2 s after it blows up, at most 3.4 s, then glides home in 0.7 s. One every Feel.FULL_GAP (12 s). Time: CarCameras.FULL_CURVE, slow on the hit (0.22), ramps through 1.0 to 1.35 for the end, eases back to 1 in the blend.
- While it plays (RunController._crash_hold): the player's car drives itself in its lane at about its speed (an AIDriver), BBVehicle.shielded blocks all damage, and enemies and the helicopter hold fire (Feel.holding). Control returns as the camera glides home; the shield stays 0.6 s more. So the 60 m hostile rule no longer applies to these cams (it still does for the short event cams).
- Beats without a cut no longer turn the driver's head toward the victim: the view and the aim stay the player's.
- Test: tools/crash_cam_test.tscn.

## Story framework: the roteiro (2026-12-06)

All story text now lives in plain-text beats under `data/story/` (format and tools:
**docs/STORY_FORMAT.md**). Autoload `Story` (core/story.gd) reads them at start-up and plays them
on triggers: the cold open, the hub, chapter starts, accepting a job, run start and run events,
the debrief (won or lost), tier-ups, Seu Dito's tab and the end of the career. Kinds: scene,
phone call, newspaper insert, freeze-frame card, in-mission radio chatter and DJ beats that break
into the car radio. Flags, choices and seen beats are saved with the career (`Game.story`).

- Player: `ui/cutscene_player.gd` (radio-drama card, talking heads, in-engine shots with
  letterbox, freeze-frame cards, front pages, phone calls, choices, VO slots, music cues).
  In-engine shots: `ui/story_stage.gd` builds a real district, light and weather with parked cars
  and placeholder people.
- The existing campaign text was converted to `data/story/campanha/` (tools/export_story.gd);
  the MissionDef intro/outro/radio fields remain only as a fallback.
- Arc v0.1 samples in `data/story/arco/`: chapter cards, rival freeze-frames (Tião, Sônia at the
  baile, Marcão), Zé Agulha naming Juca on air with BR-3, Bigode mistaking Juca for Chico (a
  choice that the police radio remembers), the chapter-4 paranoia scene, Chico's wound on the
  bridge, the subúrbio rallying, and the chosen ending (censored cake-recipe front page, Chico's
  tape, his death on the bridge at sunrise, "O Ventania vive. Essa vai pros dois.", the wake).
  The old final outro (Chico survives) is retired with `replaces:`.
- Preview: playtest career → hub → **Roteiro (preview)**; F5 re-reads the files.
- Check: `godot --headless res://tools/story_check.tscn`; tests: `res://tools/story_test.tscn`.
- Real songs for the dev build: `%APPDATA%\Godot\app_userdata\Brasil Blast\story_songs\<cue>.mp3`
  (cue names in data/story/music.json, listed in docs/COMPLIANCE.md).

## Ram pass and bodywork (2026-12-06)

- Ramming: crash damage comes from the closing speed the two cars had just before they met,
  shared by mass, and scaled by the facing that took it (nose 0.6, tail 1.0, flank 1.2). Only a
  shove the player gave opens a takedown window: being rear-ended or swerved into never does.
  AI rammers close in at no more than ~30 km/h over your speed.
- Bodywork (`vehicle/car_deform.gd`): crashes and blasts dent the real body mesh; each facing's
  armour shows as parts (bumper sags then drops, bonnet / boot lid spring then fly, doors swing
  ajar then go). A missing bonnet, boot lid or door means bare metal there: crits land 1.6x as
  often. Ordinary AI cars can lose a wheel once it runs on the rim. Enemy parts on the road are
  scrap: drive over them (paid in the debrief's "Sucata" line). Saved damage shows at job start.
- Tests: `tools/ram_test.tscn`, `tools/deform_test.tscn` (headless); screenshots
  `tools/deform_shots.tscn` (xvfb, `--only=stages,debris,cockpit`, env `SHOT_KINDS=sedan,rival`).

### Crash pass (2026-12-06, playtest notes)

- Takedown cam: the full crash cam now holds until the wreck is over. A burning wreck waits for
  the tank blast (a 0.5 s slow-mo dip lands it), then for the shell to settle below 9 km/h and
  1.5 rad/s for 0.45 s, or 3.2 s after the blast; 7 s at most (4.5 s for a car that drives on).
  C or the handbrake (pad A) skips it after 0.35 s. `CarCameras.FULL_MAX`, `STILL_KMH`, `SKIP_AFTER`.
- The killing blow: `CarDeform.crash()` crumples the struck side (one deep dent and two around it),
  tears that facing's panels off along the blow, and springs every other part loose (one per
  frame). The tank throws the rest (`blow_apart`) and the roof sags (`roof_sag`). Glass bursts out.
- Burnt look (`car_paint.gdshader`): replaces the char/rust checker. `CarArt.burn(model, 2.6)`
  ramps `burnt`; the fire spreads back from the engine bay with a thin ember line, paint goes
  dark brown but keeps its colour, char climbs from the bonnet and roof, blisters show steel.
  Wear scrapes now run along the car (bare steel with primer edges) instead of grey squares.
- Fire and smoke (`Effects`): faceted low-poly blobs in hard colour bands (`Effects.bands`,
  `FIRE_BANDS`), unshaded fire, sun-lit smoke (`smoke_mat`), ember streaks, glass chips, and a
  `wreck_fire()` that burns ~9 s after the tank with light and a crackle. Flames rise in world up.
- Sound: `crumple` on the killing blow, `clank` when a loose part lands (3 times at most),
  `fire_crackle` loop on burning wrecks. All from `tools/make_crash_sfx.py` (our own synthesis).
- Tests: `crash_cam_test` (wreck hold through the tank, settle, skip), `deform_test --only=crash`.
  Screens: `deform_shots --only=crash` (SHOT_NIGHT=1, SHOT_HUD=1).
