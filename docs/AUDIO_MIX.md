# Brasil Blast audio mix

The mix reference, set by the mix review on 2026-12-09, Daniel's ask: "check levels and make adjustments to all volumes, review, revise them".

Levels are short-term RMS in dBFS, in windows of 0.5 s, measured where each group enters Master, with every Opções slider at 100 %. `tools/mix_probe.gd` makes the measurement:

```
godot --headless -s res://tools/mix_probe.gd -- --only=aterro_intercept --secs=70
godot --headless -s res://tools/mix_probe.gd -- --scene=res://tools/story_preview.tscn --beat=abertura_akira --secs=72
godot --headless -s res://tools/mix_probe.gd -- --scene=res://ui/hub.tscn --secs=25
   [--set=car_volume=0.5;...]  [--trim=Cars=-6;Music=4]   (try a balance without editing code)
```

## Buses

| Bus | Sends to | Slider (setting) | Trim (Sfx.TRIM) | Effects | What plays on it |
|---|---|---|---|---|---|
| Master | out | Volume geral (`master_volume`, max 100 %) | 0 | glue compressor −10 dB 2:1, then hard limiter −1 dB | everything |
| Music | Master | Música (`music_volume`, max 150 %) | +4 dB | none | Score + Radio |
| Score | Music | (Música) | 0 | none | the score cues, story music, the title theme |
| Radio | Music | (Música) | 0 | AM/FM band filters, amp −11.5 FM / −5.5 AM | car radio stations, tapes, Sua coleção |
| SFX | Master | Efeitos (`sfx_volume`, max 150 %) | −9 dB | street slap reverb (wet 0.09) | guns, hits, crashes, panels, glass, explosions, props, street beds, rain, crowds, cutscene beds |
| Cars | Master | Carros (`car_volume`, max 150 %) | −7.5 dB | none | engines, tyres, gravel, wind, sirens, gear clunks, backfires, cabin road noise, helicopter rotor, cutscene chase engines |
| UI | Master | (Efeitos) | 0 | none | Sfx.ui(): menus, HUD beeps, pickups, squelch, phone, far thunder |
| Voice | Master | (Efeitos) | 0 | none | radio calls in runs, cutscene voice, extras clips |

Every slider at 100 % gives the designed mix. A slider only moves its group, by the full amount: no compressor sits ahead of a group fader. On 2026-12-09 one did, and at 100 % it squashed the cars by about 9 dB: "car volume is way lower even on 100%". The source audit in `tools/options_audio_test` fails when an audio player has no slider bus.

## Targets and measured levels (2026-12-09)

| Group | Target | aterro_intercept (day, fight) | lapa_getaway (night) | Opening cutscene |
|---|---|---|---|---|
| Cars (player engine, cockpit) | −18 | −18.2 (p90 −16.7) | −17.6 | −23.7 (chase, p90 −20) |
| SFX, gunfight | −16, peaks −1 | −17.5 (p90 −16.0, peak −0.8) | n/a | n/a |
| SFX, street beds only | −34 to −40 | n/a | −39.3 | −34.7 |
| Music, run score cue (−11 dB) | −24 | −24.4 | −25.2 | n/a |
| Music, story cue (−11 dB, "once" cues +3) | −21 | n/a | n/a | −21.5 |
| Music, hub/menu | −21 | n/a | n/a | hub −21.5 |
| Radio (FM station) | about −22 | n/a | n/a | n/a |
| UI cues | −28 RMS, peaks −4 to −10 | −28.3 | −28.3 | n/a |
| Voice | −18 (no VO takes yet) | n/a | n/a | n/a |
| Master | −16 to −18; limiter hits under 5 % of windows | −16.7, peak −1.6 | −17.7 | −20.2, peak −1.3 |

## Per-sound levels kept in code

- Ambience: `Sfx.ambience()` adds `AMB_LIFT` (+12 dB) to the caller's levels. Before the lift, beds sat 35 dB or more under the engines, and a night run had no street sound at all. The callers' relative levels stay as they were: city −14 day / −20 night, traffic −20, sea −21 Aterro / −24 Porto, botequim −29, rain −13, storm −10 / −15.
- Cutscene chase (`ui/cine_rig.gd`): `MIX_LIFT` is +5 dB on engines, tyres, wind, road and siren, so the levels tuned in PR 5 keep their balance against the new trims. Story stage beds get +7 dB (`ui/story_stage.gd`).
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
