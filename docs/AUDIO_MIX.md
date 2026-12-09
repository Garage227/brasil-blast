# Brasil Blast audio mix

The mix reference, set by the mix review on 2026-12-09, Daniel's ask: "check levels and make adjustments to all volumes, review, revise them". Revision 2, the same evening, answered "sounds of cars even at 150% is too low": engine EQ, louder engines, other cars under yours, an eased master compressor.

Levels are short-term RMS in dBFS, in windows of 0.5 s, measured where each group enters Master, with every Opções slider at 100 %. `tools/mix_probe.gd` makes the measurement:

```
godot --headless -s res://tools/mix_probe.gd -- --only=aterro_intercept --secs=70
godot --headless -s res://tools/mix_probe.gd -- --scene=res://tools/story_preview.tscn --beat=abertura_akira --secs=72
godot --headless -s res://tools/mix_probe.gd -- --scene=res://ui/hub.tscn --secs=25
godot --headless -s res://tools/mix_probe.gd -- --scene=res://mission/run.tscn --job=lapa_getaway --autoplay --secs=45
   (the real flow: run.tscn through GameRoot's SubViewport, as the .exe plays it; adds a PlayerCar line)
   [--set=car_volume=0.5;...]  [--trim=Cars=-6;Music=4]   (try a balance without editing code)
```

## Buses

| Bus | Sends to | Slider (setting) | Trim (Sfx.TRIM) | Effects | What plays on it |
|---|---|---|---|---|---|
| Master | out | Volume geral (`master_volume`, max 100 %) | 0 | glue compressor −8 dB 2.5:1, then hard limiter −1 dB | everything |
| Music | Master | Música (`music_volume`, max 150 %) | +4 dB | EQ6, on only in a run (`Sfx.set_run_mix`): 32 Hz −4, 100 −2, 1k −3, 3.2k −2 | Score + Radio |
| Score | Music | (Música) | 0 | none | the score cues, story music, the title theme |
| Radio | Music | (Música) | 0 | AM/FM band filters, amp −11.5 FM / −5.5 AM | car radio stations, tapes, Sua coleção |
| SFX | Master | Efeitos (`sfx_volume`, max 150 %) | −9 dB | street slap reverb (wet 0.09) | guns, hits, crashes, panels, glass, explosions, props, street beds, rain, crowds, cutscene beds |
| Cars | Master | Carros (`car_volume`, max 150 %) | −7 dB | none | tyres, gravel, wind, sirens, gear clunks, backfires, cabin road noise, plus Engines |
| Engines | Cars | (Carros) | 0 | EQ10 `Sfx.CARS_EQ`: 31 Hz −6, 62 −2, 500 +5, 1k +8, 2k +8, 4k +5, 8k +2 | every engine loop (CarAudio rec and synth layers), cutscene chase engines, helicopter rotor |
| UI | Master | (Efeitos) | 0 | none | Sfx.ui(): menus, HUD beeps, pickups, squelch, phone, far thunder |
| Voice | Master | (Efeitos) | 0 | none | radio calls in runs, cutscene voice, extras clips |

Why the Engines EQ: the recorded engine loops (v8rec and sixrec) carry almost all their energy under 320 Hz. Their mids (320 Hz to 5 kHz) sit 20 dB or more under the lows. Guns and music cover that rumble, and small speakers and headphones drop it, so the engine "reads" quiet at any RMS. The EQ moves 500 Hz–4 kHz to about −13 dB relative, so the engine snarls through the mix.

Every slider at 100 % gives the designed mix. A slider only moves its group, by the full amount: no compressor sits ahead of a group fader. On 2026-12-09 one did, and at 100 % it squashed the cars by about 9 dB: "car volume is way lower even on 100%". The source audit in `tools/options_audio_test` fails when an audio player has no slider bus.

## Targets and measured levels (revision 2, 2026-12-09, real flow through run.tscn)

| Group | Target | aterro_intercept (day, fight) | lapa_getaway (night, cops) | Opening cutscene |
|---|---|---|---|---|
| Your engine (cockpit, PlayerCar line) | −16, the loudest bed | −16.7 (p90 −15.4) | −15.8 | n/a |
| Cars bus total (your car, traffic, cops, tyres, sirens) | −15 | −15.5 | −14.4 (p90 −8.9 with cops alongside) | −20.7 (chase engines, p90 −16) |
| SFX, gunfight | −17, peaks −1 | −17.3 (p90 −15.9) | n/a | n/a |
| SFX, street beds only | −30 to −36 | n/a | −31.4 | −35.4 |
| Music, run score cue (−11 dB, run EQ on) | −24 | −24.2 | −24.3 | n/a |
| Music, story cue (−11 dB, "once" cues +3) | −21 | n/a | n/a | −21.5 |
| Music, hub/menu | −21 | n/a | n/a | hub −21.5 |
| Radio (FM station) | about −22 | n/a | n/a | n/a |
| UI cues | −28 RMS, peaks −4 to −10 | about −29 | about −28 | n/a |
| Voice | −18 (no VO takes yet) | n/a | n/a | n/a |
| Master | −15 to −17; limiter hits under 5 % of windows | −15.8 (4 %) | −15.7 (3 %) | −19.4 |

Revision 1, earlier the same day, measured your engine at −19 to −20 with no EQ. Revision 2 is +3 to +4 dB RMS, and the mids are about 9 dB stronger.

## Per-sound levels kept in code

- Ambience: `Sfx.ambience()` adds `AMB_LIFT` (+12 dB) to the caller's levels. Before the lift, beds sat 35 dB or more under the engines, and a night run had no street sound at all. The callers' relative levels stay as they were: city −14 day / −20 night, traffic −20, sea −21 Aterro / −24 Porto, botequim −29, rain −13, storm −10 / −15.
- Cutscene chase (`ui/cine_rig.gd`): `MIX_LIFT` is +5 dB on engines, tyres, wind, road and siren, so the levels tuned in PR 5 keep their balance against the new trims. Story stage beds get +7 dB (`ui/story_stage.gd`).
- CarAudio: other cars' engines sit `_own_db` −6 dB under the player's. Inside the 10 m unit size (max_db +3), a cop's V8 alongside was as loud as your own engine. Siren loop −10 (was −6).
- Music cue levels:
  - run score: −11
  - story: `Story.play_music` default −11, "once" cues +3
  - title: −12
  - hub and debrief: −8
- Radio: Sua coleção plays at −5 dB, because commercial masters run about 5 dB hotter than our stations.
- Source files: the importer level-matches the SFX cuts to `tools/sfx_ref_levels.json`, so a `volume_db` in code keeps its meaning when a recording is swapped.

## Settings migration

`settings_rev` 3 sets `music_volume`, `sfx_volume` and `car_volume` back to 1.0 once, because the old positions were set to fight the old, unbalanced mix. `master_volume` stays as the player set it.

## Open

- No voice takes exist yet. When VO lands, measure it against the −18 target.
- Gunfight levels come from the AI loop driver, which fires almost all the time. A human player's fights are sparser, so expect the SFX median to sit a few dB lower in real play.
