# Roteiro: how the story is written (data/story)

Every piece of story in the campaign is a **beat** in a plain-text `.story` file under
`data/story/`. Open the files in any text editor (UTF-8), write in PT-BR, save, and press **F5**
in the preview to see the change without restarting. Nothing else needs editing: no `.tres`,
no code.

- `data/story/campanha/` holds the existing campaign text, converted from the missions (cold open,
  every job's intro and outro, every radio line, Seu Dito's calls).
- `data/story/arco/` holds the samples from the story arc v0.1 (chapter cards, rival
  freeze-frames, Zé Agulha naming Juca, the Bigode mix-up, the paranoia scene, Chico's wound,
  the censored-recipe ending and the wake). Start new files anywhere under `data/story/`.
- `data/story/cast.json` is the cast: names, aliases, subtitle colour, portrait and model slots.
- `data/story/music.json` is the music sheet: our score cues and the real-song slots.

## Tools

| Tool | How |
|---|---|
| **Preview** | Playtest career → hub → **Roteiro (preview)**, or run `res://tools/story_preview.tscn`. Lists every beat (arc beats in amber, beats whose condition fails dimmed), shows its lines, conditions and VO status, plays it (Enter / double-click), toggles flags, sets the tier, marks jobs done, re-reads the files (F5) and validates. Uses its own scratch save. |
| **Validator** | `godot --headless res://tools/story_check.tscn` (also the *Validar* button). Errors: syntax, unknown jobs, stations, labels, music cues, sounds, districts, cars, cast. Warnings: speakers missing from the cast, flags read but never set, long subtitles. Info: real songs without a file, VO coverage. |
| **VO script** | `godot --headless res://tools/story_check.tscn -- --vo-script=res://docs/VO_SCRIPT.csv` writes every line with its file name for the recording session. |
| **Beat map** | `... -- --map=res://docs/STORY_MAP.md` writes what plays when, one row per beat. |
| **Tests** | `godot --headless res://tools/story_test.tscn` |
| **Converter** | `godot --headless -s res://tools/export_story.gd -- --force` rewrites `campanha/` from the missions. Only for reference now: the .story files are the source. |

## A beat

```
=== bigode_engano                 id: lower case, digits, _ ; unique across all files
on: hub                           when it plays (trigger, below)
kind: phone                       scene (default) | phone | news | card | radio | dj
if: tier>=2 !done:aterro_noturno  every condition must hold
speaker: Bigode                   phone: who's calling (else the first speaker who isn't Juca)
title: Madureira, de noite        a title card before the first line
once: yes                         default yes (radio: no)
priority: 10                      higher plays first when several beats share a trigger
station: suingue                  dj: which station breaks in (suingue, mare, cuica, tagarela)
replaces: final_coronel_outro     retire another beat (rewrite without deleting the old one)
note: anything                    for writers; ignored by the game

Bigode: Chico! Até que enfim, rapaz.      a line: Speaker: text
Chico (fraco): Grampo.                     (mood) picks a portrait variant, shown in the preview
Juca {vo=juca_grito_01}: Chico?            {vo=...} names the voice file instead of the auto id
> O telefone faz um clique.                narration
```

Comments start with `#`. Blank lines are ignored.

## Triggers (`on:`)

| Trigger | When |
|---|---|
| `prologue` | New career, before the cold open run |
| `new_career` | Hub, after the cold open |
| `hub` | Every time the hub opens (use `if:` and once-only to place it in the story) |
| `chapter N` | Accepting the first job of tier N, before the job's own scene |
| `job_accept JOB` | Accepting a job for the first time |
| `job_start JOB` | The run starts (radio and dj beats) |
| `job_event JOB EVENT` | In the run: half, hurry, win, lose, backup, heat_down, block, target_down, ally_hurt, ambush, go, heli_hover, heli_rockets, heli_phase2, heli_phase3, heli_down |
| `job_won JOB` / `job_lost JOB` | The debrief, before the numbers |
| `tier N` | Next hub after reaching tier N |
| `debt_missed N` | Next hub after the Nth missed instalment (3 = third and later) |
| `debt_paid` | Seu Dito's tab paid off |
| `career_end` | Next hub after beating the Major |
| `manual` | Only from the preview or code |

`JOB` can be `*` for every job (`on: job_start *` with an `if:` is how a line follows a choice
into whatever job comes next).

## Conditions (`if:`, `[if: ...]`, `? {...}`)

`flag` · `!flag` · `done:JOB` · `seen:BEAT` · `chose:BEAT.KEY` · `car:ID` · `owns:ID` ·
`tier>=2` (also `day`, `cash`, `debt`, `rep`, `debt_missed` with `= != > < >= <=`) · `playtest`.

## Directives

| Directive | Does |
|---|---|
| `[shot: black]` | The radio-drama card (default look) |
| `[shot: heads left=juca right=seu_dito]` | Talking heads. Speakers light up as they talk; new speakers take a side. Juca and the crew go left |
| `[shot: stage district=ponte tod=dawn at=1200 cam=side move=pan time=30 cars=hero_coupe,viuva_negra burn=viuva_negra people=juca,chico landmark=...]` | In-engine shot under letterbox bars. districts: aterro, lapa, copacabana, porto, santa_teresa, ponte. tod: noon, dusk, night, dawn. weather: clear, overcast, rain, storm. cam: wide, low, side, front, sky, skyline, cockpit, close. move: none, push, pull, pan, orbit, rise. `at` is metres along the road. Cars: Game.CARS ids or sedan, pickup, van, blindado, patrol, wagon. People: cast ids |
| `[shot: still img=res://art/story/x.png]` | A picture |
| `[camera: cam=skyline move=rise time=12]` | New camera on the same stage |
| `[freeze]` | Freeze the stage picture |
| `[card: Este é o Tião Cromado. \| Cometa GT amarelo... \| who=tiao]` | Freeze-frame name card |
| `[news] ... [/news]` | Front page. Fields: jornal, data, preco, manchete, sub, foto (censura, none or a res:// image), texto, rodape. `\n` in texto breaks a paragraph |
| `[music: br3]` · `[music: stop]` | Score cue from music.json |
| `[tape: curvas_santos]` | Same, shown as the car's tape deck |
| `[sfx: phone_ring]` | Any sound in audio/ |
| `[ring]` · `[hangup]` | Phone ring and click |
| `[wait: 1.5]` | Pause (in radio and dj beats: the gap before the next line) |
| `[fade: out t=0.8]` · `[fade: in]` | To black; the next shot comes up out of it |
| `[letterbox: on]` · `[letterbox: off]` | Bars |
| `[set: flag other]` · `[clear: flag]` | Story flags (saved with the career) |
| `[cash: +800]` | Money |
| `[label: nome]` · `[goto: nome]` · `[if: cond -> nome]` · `[end]` | Flow |
| `? Texto -> label` | A choice option; consecutive `?` lines make one choice. `? {tier>=3} Texto` shows only if the condition holds. Picking sets the flag `BEAT.label` and `chose:BEAT.label` |

**Esc** skips to the next choice or the end; flags, money and choices on the way still apply.

## Split-screen cutscenes (panels)

Switched off in the game (Daniel 2026-12-22: the boxes don't work); `abertura_montagem` keeps the only example, on `manual`. Only in a cine beat (`[cine: bpm=120 now=2 prebuild=...]`).
Rule: panels show things happening at the same time, the full frame belongs to Chico.

| Directive | What it does |
|---|---|
| `[panels: bars=4 mus=passeio]` | A stretch of the edit, in bars (120 bpm: 1 bar = 4 beats = 2 s). Everything below belongs to it. `mus` picks the section of the score |
| `[panel: id t=2 r=25,0,33,50 open=v district=... cam=...]` | Opens a panel on beat `t`. `r` = left,top,width,height in % of the picture. `open`: h, v or none (a cut). The rest is a `[shot: stage ...]` |
| `with=id` on a panel | Films that panel's people and cars through another lens: one moment, several cameras |
| `[move: id t=4 r=0,0,100,100 d=1]` | New rectangle, `d` beats long |
| `[hold: id t=0]` | The picture stops (freeze) |
| `[name: BIGODE \| in=id t=2 d=8 style=tag]` | A name on a panel: `tag` (small) or `card` (the freeze card) |
| `[close: id t=8]`, `[close: all t=0]` | Closes panels |
| `[sfx: shift t=4 db=-8]`, `[credit: ... \| t=4 x=60 y=12]` | On the beat; a credit's place in % of the picture |

Shots made for it that work full frame (the opening uses them): `cam=portrait who= dist= deg= eye= look= lens= key=1`, `cam=walk` (the lens backs away from
someone walking; `faixa="TEXT@metres"` hangs a banner, `muro="TEXT@metres"` paints a hoarding, `tail=car` follows them),
`cam=insert on=tape|plate|gun|mask`, `campos=right/up/forward camlook=...` for an exact camera,
`acts=who:clip@seconds,who:turn-40@3`, `lamps=seconds` (headlamps come on).

If segments change, render the score again: `python3 tools/make_music.py SF2 montagem`. To see it frame by frame:
`tools/cine_shots.tscn` with `--step=24 --from= --to=`.

## Radio and DJ beats

- `kind: radio` beats are the in-mission chatter: lines appear on the HUD radio strip one after
  another (each waits for the one before, plus its `[wait]`). For a job and event that has a
  radio beat, the mission's old radio lines are not used.
- `kind: dj` beats go **on air**: the next time the car radio can play (a few seconds into the
  next run, or right away for a `job_event` trigger), the station breaks in over whatever is on
  (score, another station or a tape): its jingle, the DJ's lines, then the beat's `[music]`,
  then the dial goes back where it was. Lines show as subtitles. The workshop radio in the hub
  repeats the last thing a DJ said about Juca.

## Voice-over slots

Every line has an id: `<beat>_<nn>` (01 is the first line of the beat) or the `{vo=...}` name.
Drop `audio/vo/<id>.ogg` (or .wav) in and the line plays its voice and moves on by itself when it
ends; the subtitle stays. The VO script CSV lists every id. Renumbering: inserting a line
shifts the auto ids after it, so pin recorded lines with `{vo=...}`.

## Real songs (dev build only)

`music.json` cues with `"real": true` are slots for the temp tracks in Daniel's playlist. Put the
file in the game's user folder, **not** in the project, so no export can ship it:

`%APPDATA%\Godot\app_userdata\Brasil Blast\story_songs\<cue>.mp3` (or .ogg)

for example `story_songs\br3.mp3`. Until the file is there, the cue's fallback score plays and
the music tag says so. Every slot is listed in docs/COMPLIANCE.md.

## Portraits and character models

Placeholders until the character art lands. The slots:

- Portrait: `art/portraits/<cast id>.png`, mood variants `art/portraits/<cast id>_<mood>.png`
  (the `(mood)` written in a line). Any size, portrait aspect (about 3:4).
- Stage figure: `art/characters/<cast id>.tscn` replaces the placeholder figure in `people=`.
