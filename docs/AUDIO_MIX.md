# Brasil Blast audio mix

Rebuilt from scratch on 2026-12-10 after Daniel's playtest: "volume levels are just random", "we hear audio that stays playing after a mission is done", "tires sound like rolling boxes", and the Opções sliders "just don't work properly". The plan doc is https://claude.ai/artifact/6pR2tPux1mhCFrRptTB7JL. The canon it follows: pillar 1 "Weight and steel" (cars, guns and crashes carry the mix), D2 (guns and wrecks central), D4 (every car its own sound).

## Architecture

- **One catalogue** (`core/sound_catalogue.gd`): every sound's bus, gain, voice limit, priority, near/far distance and whether it loops. Call sites name a sound and add their per-event offset; levels live in one place. A sound missing from the catalogue warns once and plays on Impacts.
- **One director** (`core/sfx.gd`, autoload `Sfx`): builds the buses from Master in order, owns the voice pools, the mix states, ducking, beds and the scope cleanup.
- **Loops never play from the pool.** `Sfx.at()` plays a non-looping copy of a looped sound. Loops live on emitters (`Sfx.emitter()`), owned by the node that needs them, so they stop and free with it.
- **Scope cleanup.** `Sfx.end_scope()` fades out every pool voice and street bed. The run's `_exit_tree`, the debrief, the main menu and every `scene_changed` call it (beds the new scene laid in its first second stay). The car radio is suspended in the debrief.
- **Voice stealing by priority.** A free voice, else the sound's own oldest copy when it is at its limit, else the oldest voice of lower or equal priority, else the new sound is dropped. Never "slot 0". Sounds beyond their `far` distance from the camera don't take a voice.
- **Seamless loops by construction.** Engine and tyre loops are cut and crossfaded on a circle (`tools/make_tyre_audio.py`, `tools/fix_loops.py`); music effects run on three copies of the loop and keep the middle one (`tools/make_music.py`), so no cue carries an echo tail past the bar.

## Buses

| Bus | Sends to | Slider (setting) | Trim (Sfx.TRIM) | Effects | What plays on it |
|---|---|---|---|---|---|
| Master | out | Volume geral (`master_volume`) | 0 | compressor −22 dB 3:1 +6 (on only with Faixa dinâmica = Noite), hard limiter −1 dB | everything |
| Music | Master | Música (`music_volume`) | +5 | none | Score + Radio |
| Score | Music | | 0 | EQ6 on only in a run: 32 Hz −4, 100 −2, 1k −3, 3.2k −2 | score cues, story music, title |
| Radio | Music | | 0 | AM/FM band filters | car radio, tapes, Sua coleção |
| Cars | Master | Carros (`car_volume`) | −13 | none | PlayerCar + Traffic |
| PlayerCar | Cars | | +5 (Daniel 2026-12-10: engine too low) | none | your engine, tyres, road, wind |
| Traffic | Cars | | −1 | none | every other car, sirens, helicopter, passing trucks and trams |
| SFX | Master | Efeitos (`sfx_volume`) | −12 | none | Weapons + Impacts + World |
| Weapons | SFX | | 0 | street slap reverb | every gun, cannon, rocket |
| Impacts | SFX | | +2 | street slap reverb | hits, crashes, panels, glass, explosions, props |
| World | SFX | | +8 | none | street beds, sea, rain, crowds, story beds |
| Voice | Master | Vozes (`voice_volume`) | 0 | none | radio calls, cutscene voice, extras clips |
| UI | Master | Interface (`ui_volume`) | −2 | none | menus, HUD beeps, pickups |

Sliders run 0 to 100 %: 100 % is the designed mix, 0 % mutes the group. Nothing goes above 100 %. Settings rev 4 puts every slider back to 100 % once.

**Voice ducking:** while the Voice bus is above −45 dBFS, Music ducks −8 dB and World −4 dB. A close explosion ducks Music −4 dB for 1.2 s.

## Mix states (Sfx.set_state)

| State | Offsets (dB, faded over 0.4 s) | Set by |
|---|---|---|
| menu | Music +4 | main menu |
| hub | SFX −2 | hub, end of a run |
| run | Music −3, Score EQ on | run start |
| cutscene | Cars +5, Music −3, World +6 | cutscene player (restores the previous state) |
| debrief | Cars −30, SFX −30 | debrief |

## Your car (vehicle/car_audio.gd)

Every layer is a loop driven by the physics each frame. Your car plays on PlayerCar with almost no distance roll-off; other cars on Traffic with doppler; distant "lite" traffic keeps one engine, roll and skid only.

| Layer | Source | Driven by |
|---|---|---|
| Engine on/off | recorded loops per engine family (D4) | rpm and throttle load |
| Roll | road_roll / road_roll_ext: shaped brown/pink noise (tools/make_roll_noise.py; Daniel: recordings sounded like "rolling rocks") | speed and the share of wheels on the ground; pitch 0.7–1.3, darker on heavy cars |
| Cobble | road_cobble | wheels on cobbles |
| Wet | road_wet (Soundholder wet asphalt) | road wetness |
| Gravel | skid_gravel | wheels on dirt, sand, grass |
| Scrub | tyre_scrub (BMW onboard skid, soft part) | slip 0.35 → 0.9 |
| Skid | tyre_skid (BMW onboard skid) | slip 0.85 → 1.5, paved only |
| Chirp | tyre_chirp ×4 (BMW exterior launches) | launch wheelspin or brake lock, 1.2 s cooldown |
| Kerb | kerb_thump (Honda speed bumps) | suspension closing faster than 1.4 m/s, or a landing |
| Wind | wind (Ivo Vicic Wind 63) | speed, your car only |

`tools/tyre_audio_probe.gd` prints every layer against speed and slip in a real run.

## Measured (2026-12-10, all sliders 100 %, autoplay through run.tscn)

BS.1770 loudness from `tools/mix_probe.gd --dump` + `tools/loudness.py`, mono, so a stereo meter reads about 3 dB higher. Targets: a run near −18 LUFS stereo (−21 here), your engine above the rival and the music, guns on top of the engine, beds audible under everything.

| Scene | Master | Music | Your car | Other cars | Guns | Impacts | World | Voice |
|---|---|---|---|---|---|---|---|---|
| aterro_intercept (combat) | −20.7 | −27.3 | −25.7 | −41.7 | −22.5 | −26.4 | −32.9 | −19.3 |
| porto_cais (zone, wingman) | −20.5 | −27.3 | −24.5 | −35.3 | −23.2 | −25.2 | −33 (est., before the +8 bed trim: −41) | −20.3 |
| lapa_pega (race) | −22.7 | −26.5 | −25.6 | −30.0 | – | – | −33 (est., before the +8 bed trim: −41) | −23.0 |
| opening cutscene | −20.6 | −24.8 | −26.6 | siren −32 | – | – | −35 | – |
| main menu | −22 | −22 | – | – | – | – | – | – |
| hub | −22.1 | −22.1 | – | – | – | – | – | – |

Leak check: in every job above, nothing from the run was still sounding 1.5 s into the debrief.

```
godot --headless -s res://tools/mix_probe.gd -- --scene=res://mission/run.tscn --job=aterro_intercept --autoplay --secs=150 --dump=/tmp/mix/a
python3 tools/loudness.py /tmp/mix/a
godot --headless -s res://tools/mix_probe.gd -- --scene=res://tools/cine_hitch.tscn --beat=abertura_akira --secs=60 --dump=/tmp/mix/c
   [--set=car_volume=0.5;...]  [--trim=Cars=-10;Music=4]   (try a balance without editing code)
godot --headless --path . res://tools/options_audio_test.tscn    (buses, sliders, lifecycle, bus audit)
python3 tools/fix_loops.py           (seam audit of every looped sound; --fix crossfades)
```

## Rules

- New sound: add it to `core/sound_catalogue.gd` first (bus, gain, loop), then call it. Loops go through `Sfx.emitter()`, never `Sfx.at()`.
- Change balance with TRIM or a catalogue gain, then measure; don't stack lifts at call sites.
- New source: add it to docs/COMPLIANCE.md.
