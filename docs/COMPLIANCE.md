# Release compliance checklist

Dev builds of Brasil Blast are for Daniel only. We use whatever assets serve the game best and log
them here. Before ANY release build (demo, Next Fest, Early Access, 1.0), go through every row:
confirm the licence covers a commercial Steam release, add credits, or replace the asset.

Status: `use` = in dev builds now. `ok?` = probably fine, still confirm. `replace` = must be swapped
or cleared before release.

## Art

| Asset | Where in the game | Source / licence as we know it | Status | What to check |
|---|---|---|---|---|
| Huey helicopter (bell-uh-1-iroquois-huey OBJ + textures) | Boss job ponte_gaviao: art/kit/huey/*.res, huey_*.png (combat/helicopter.gd) | Daniel's VietnamPOC_Art, FAB_FBX folder. Its Read-Me credits a FlightGear model (helijah), which is GPL. | replace | GPL art can't ship in a closed game unless relicensed. Either get the author's permission, buy a cleared model, or model our own. Also Bell UH-1 trade dress: a recognisable Bell airframe may need a licence from Bell Textron; an invented look avoids it. German SAR markings were painted out of the skin. |
| Coconut palms (Tropical_Jungle_Pack, SM_PalmCoconut_01-04) | Aterro, Copacabana and other roadsides: art/kit/palm_*.res, palm_*.png | Fab, believed Standard licence | ok? | VN_ASSETS_v0_1.md says the library's licence scope is "private, non-commercial POC". Confirm each Fab item is Fab Standard (commercial OK, engine-agnostic) and not a personal or Epic-only licence. |
| Any further Fab packs we adapt (SM_Roads, DefectProps, Fishing_boats, PN_ foliage) | not yet in the game | Fab | ok? | Same check per pack. |
| Original cars, cockpits, CityKit facades, skyline | everywhere | Made by us in code | ok | Car shapes are "lookalikes" with invented names/badges: check none copies a real badge, grille logo or trade dress too closely (hero Opala SS lookalike above all). |
| Hero car, Opala lookalike (art/cars/opala/opala.glb, art/opala_art.gd; built 2026-12-18) | the player's car everywhere: runs, garage ramp, cutscenes; blue SS and copper Standard paints | Made by us: modelled in Blender by script (tools/blender/opala/opala.py), shape traced off Daniel's reference photos (lartbr Opala SS-4 1976 side photo, viabella Opala Standard Coupe 1976). The photos were used as tracing references only and are not in the game. | ok? | Trade dress: the shape follows the real 1976 Opala closely by design. Badge, grille emblem and name are invented (no Chevrolet bow tie or "Opala"/"SS" lettering). Before release confirm GM do Brasil trade-dress risk is acceptable or soften the identifying details. |
| UI fonts: Racing Sans One, Saira Condensed (Bold/SemiBold/Medium), Courier Prime (Regular/Bold), Abril Fatface (art/fonts/) | all menus, HUD, Dossiê story layer (ui/ui_style.gd, ui/theme/) | Google Fonts, SIL Open Font License 1.1 (OFL_*.txt next to the fonts) | ok | OFL allows embedding in a commercial game; keep the licence files in the build and list the fonts in the credits. Don't sell the fonts on their own or rename modified copies with the reserved names. |
| World sign fonts: Alfa Slab One, Kaushan Script (art/fonts/, added 2026-12-09) | hand-painted shop boards, warehouses, oficina sign, posters (art/city_kit.gd, art/oficina/oficina_set.gd) | Google Fonts, SIL Open Font License 1.1 (OFL_*.txt next to the fonts) | ok | Same OFL terms as the UI fonts: keep the licence files and credit them. |
| Beach life, ridges, ocean, seafront slabs, neon, posters, wood favelas (world/beach_kit.gd, render/beach.gdshader, render/ridge.gdshader, render/ocean.gdshader, art/city_kit.gd, world/rio_skyline.gd; 2026-12-09) | Copacabana, Niteroi, Niemeyer, every skyline | Made by us in code | ok | Hotel names, posters and slogans are invented (no real hotels, clubs or samba schools). |
| UI font: Barlow Condensed (Medium/SemiBold/Bold) (art/fonts/, added 2026-12-18, Letreiro UI) | HUD data, menus, dash dial numerals (ui/ui_style.gd, ui/theme/letreiro.gd, vehicle/letreiro_dash.gd) | Google Fonts, SIL Open Font License 1.1 (OFL_BarlowCondensed.txt) | ok | Same OFL terms as the other UI fonts: keep the licence file and credit it. Dial maker "Arauto" is invented. |
| UI font: Special Elite (art/fonts/SpecialElite-Regular.ttf) | Dossiê stamps, receipts, file cards | Google Fonts, Apache License 2.0 (LICENSE_SpecialElite.txt) | ok | Keep the licence text and a credit. |
| Weapons, hardpoint kits, mines/caltrops, vanity plates, mirror charms, hood mascots, decals, aero (art/gun_art.gd, art/vanity_art.gd) | every car's armament, garage vanity | Made by us in code; plate/decal text uses the fonts listed above | ok | Weapon shapes are generic (no real gun maker's look or marks). Plate format follows the public 1969-90 Brazilian private-plate style with invented registrations. Decal "TRI 70" refers to the 1970 Cup win as a period slogan: no CBF/FIFA marks or crests. |
| Title backdrop art/ui/title_bg.jpg | main menu | Rendered from our own game (tools/loop_shots ui_title_night) | ok | Nothing to clear. |

## Audio and music

| Asset | Where | Source / licence | Status | What to check |
|---|---|---|---|---|
| Sonniss #GameAudioGDC bundle sounds | most SFX, engine layers (tools/make_engine_rec.py, make_engine_six.py, make_sfx_hifi.py, import_dev_audio.py) | Royalty-free, commercial use; raw files may not be redistributed on their own; no AI training | ok? | Sounds must stay processed/embedded in the game (they are, in .wav/.ogg inside the pack). Keep the Sonniss licence text with the project. |
| SFX library pass 2026-12-09 (tools/import_sfx_library.py, sources listed by `--sources`): impact, crash_heavy, scrape, clank, glass, explosion, cannon_shot, rocket_launch, ricochet (recorded tick + our synth whine), bullet_world, bullet_hit, crumple, mine_drop, sea_bed (real surf), fire_crackle, splash, pickup, ui_click | crashes, wrecks, guns' impacts, cannon/rockets, burning wrecks, Aterro/Porto sea, cash, menus | Sonniss #GameAudioGDC 2026 bundle: 344 Audio (Bass Drops & Downers 1, Elemental Palette Designed 1, Extreme Winds 1), Alexander Kopeikin (100 kHz Designed Ice), Cinematic Sound Design (Colossal Impacts, UI Interaction Elements), David Dumais Audio (Melee Weapons 2), Epic Stock Media (Board Game, Elemental Mutation Whooshes, HD Game Materials, HD Lock and Mechanism, Halloween Game, Synthesized Nature Loops), Federico Soler (Effective Trailer Booms 2), InMotionAudio (Christmas Cracker, Sinister Textures 5), Ivo Vicic (Fireworks FX), Just Sound Effects (Rocky Coast of Norway), The Noisery (Moaning Metal). Royalty-free, commercial use, no attribution required; no AI training; raw files never redistributed | ok? | Cuts are processed and layered inside the game's pack only. Keep the bundle licence PDF with the project. |
| SFX pass 2, real recordings 2026-12-09 (tools/import_sfx_library.py with the 2020/2024 bundles, `--sources`; tools/make_engine_loops.py): mg_shot, turret_shot, ponto50_shot, smg_shot, bedgun_shot, explosion, cannon_shot, rocket_launch, bullet_hit, bullet_world, glass, crash_heavy, impact, crumple, scrape, clank; engine loops flat4_on/off, four_on/off, diesel_on/off | every gun, blasts, crashes, wrecks; Fusca/Kombi, sedans/cabs, buses/trucks | Sonniss #GameAudioGDC 2020 bundle: Pole Position Production (Car Destruction, Junkyard Metal Library, Thompson 1928A1, PPSh-41, Volkswagen Van 1978, Volvo 142 Rally, Volvo F6 1979 tow truck), Super Thump (M3 Grease Gun Recorded Source, Weapons of World War II Designed), Bluezone (Tank Explosion), Stefano Cremona (Explosions), PMSFX (Bullet Bys & Impacts). Sonniss #GameAudioGDC 2024 bundle: Pole Position Production (Lynx 50 Cal, The Warfare 2 Library), David Dumais (Explosion SFX Pack), Mechanical Wave (Glass, Torturing Metal). Same Sonniss licence: royalty-free, commercial use, no attribution required; no AI training; raw files never redistributed | ok? | Daniel's copies: D:/Downloads/Completed/Sonnis. Siren stays synthesized; tyres came in the 2026-12-10 rebuild (next row). |
| Audio rebuild 2026-12-10, tyres and road (tools/make_tyre_audio.py): road_roll, road_roll_ext, road_wet, road_cobble, tyre_skid, tyre_scrub, tyre_chirp(_2.._4), kerb_thump, wind | every car's tyres, road surface, kerbs and wind (replaces the synthesized tyre_squeal and cabin_road) | Sonniss #GameAudioGDC 2020 bundle: FLYSOUND (BMW 520i: BMW1104 exterior skids, BMW1502 onboard skid), Pole Position Production (Pontiac Firebird 1969 interior), Soundholder (Cars In Motion, Wet Asphalt 28), Ivo Vicic (Honda Accord speed bumps, Wind 63 attic window), Sound Sower (Vehicles pass-by). Same Sonniss licence: royalty-free, commercial use, no attribution required; no AI training; raw files never redistributed | ok? | Cut, looped circularly and level-matched inside the game's pack only. Siren stays synthesized (tools/make_siren.py). |
| Horns 2026-12-10 (tools/make_horns.py): car_horn(_2,_3), car_horn_long, bus_horn | traffic moods (AI plan phase 2): alarmed, panicking, angry and stubborn drivers honk | Synthesised in our own script, no source material | ok | Swap for recorded horns from the Sonniss bundles later, same names. |
| District beds: ship_horn, samba_bar (sea_bed is now recorded surf, row above) | Aterro/Porto/Lapa ambience (tools/make_district_beds.py) | Our own synthesis, no samples | ok | Nothing to clear. |
| UI and small one-shots: phone_ring, beep, beep_go, shift, radio_squelch, backfire (ui_click, pickup, glass, scrape now recorded, row above) | Hub phone, countdown, menus, gear change, cash, radio, rocket back-blast, glass, scrapes (tools/make_ui_sfx_hifi.py, 2026-12-07) | Our own synthesis, no samples | ok | Nothing to clear. |
| Crash layers (superseded 2026-12-09 by recorded crumple, clank, fire_crackle; make_crash_sfx.py kept as fallback) | Wreck crumple, loose parts landing, burning wrecks (tools/make_crash_sfx.py) | Our own synthesis, no samples | ok | Nothing to clear. |
| Helicopter rotor loop (audio/heli_rotor.ogg) | boss | Freesound #156906 by Rmutt, CC0 | ok | Credit optional; keep the link. |
| Score and radio music (tools/make_music.py, make_radio.py, radio_content.py) | score cues, 4 radio stations, tapes | Original compositions rendered with GeneralUser GS SoundFont (S. Christian Collins) | ok? | GeneralUser GS licence allows use in rendered music; confirm and credit. Make sure no melody borrows a real song. |
| Radio voices (Piper TTS, pt-BR "edresson") | radio DJs, jingles, ads | Piper voice model, CC BY 4.0 | replace | Temporary. Record real announcers (script: tools/radio_vo_script.md). If any TTS stays, CC BY needs a credit and the voice's dataset terms need a check. |
| Any further audio or music Daniel brings in | - | - | log here | Daniel 2026-12-05: all audio/music is for his build; add each new source to this table. |

## Names, places, brands

| Item | Status | What to check |
|---|---|---|
| Real places (Aterro do Flamengo, Lapa arches, Santa Teresa, Copacabana, Ponte Rio-Niterói, Maracanã, Corcovado, Bondinho) | ok? | Place names are generally fine; the Cristo Redentor image is controlled by the Archdiocese of Rio. Check before using it in the store art or trailer. |
| Car makes and models | ok? | Invented names and badges in-game. Check store copy and trailers too. |
| Military/police look (Major's forces, the helicopter) | ok? | Invented insignia only; no real PM/Army crests. |
| Reference games (Interstate '76, Episode I Racer, Driver, Burnout) | ok | Mechanics only. Never use their names in store copy beyond "inspired by" press talk, and no assets. |

## Code and tools

| Item | Status | What to check |
|---|---|---|
| Godot 4.7.2 (MIT), Jolt (MIT) | ok | Godot licence text in the credits screen / a third-party notices file. |
| I26 reference (GPL v3) | ok | Ideas only; no code copied. Keep it that way. |
| Daniel's CREDITS for VietnamPOC_Art | check | Several items are labelled "Fab Standard" in his notes; verify each against the Fab purchase records. |

## Extras gallery (data/extras.json)

Every entry has `source` and `licence` fields. In-world pieces (front pages, radio bulletins, adverts) are ours. Archive photos and films must each be checked: public domain in Brazil AND the US, or licensed, with the credit line the archive asks for. Research and sources: https://claude.ai/artifact/BiXyGQg6gB1FD6BLtfftUa

## Story music slots (data/story/music.json, added 2026-12-06)

Real commercial songs used as temp tracks in Daniel's dev build. The game loads them from the user folder (`user://story_songs/<cue>.mp3|ogg`), never from the project, so an export cannot carry them; `res://audio/story_songs/` also works but must stay empty in any release. **Before any release build:** confirm `audio/story_songs/` is empty or absent, and either license each song (sync + master) or replace the cue with original score. Each cue has an original-score fallback already.

| Cue | Song | Artist | Status |
|---|---|---|---|
| maria_fumaca | Maria Fumaça (1977) | Banda Black Rio | dev only, needs licence or replacement |
| curvas_santos | As Curvas da Estrada de Santos (1969) | Roberto Carlos | dev only, needs licence or replacement |
| preciso_me_encontrar | Preciso Me Encontrar (1976) | Cartola | dev only, needs licence or replacement |
| nem_vem | Nem Vem Que Não Tem (1967) | Wilson Simonal | dev only, needs licence or replacement |
| som_sangue_raca | Som, Sangue e Raça (1971) | Dom Salvador e Abolição | dev only, needs licence or replacement |
| imunizacao | Imunização Racional (Que Beleza) (1975) | Tim Maia | dev only, needs licence or replacement |
| alquimistas | Os Alquimistas Estão Chegando (1974) | Jorge Ben | dev only, needs licence or replacement |
| foi_um_rio | Foi Um Rio Que Passou em Minha Vida (1970) | Paulinho da Viola | dev only, needs licence or replacement |
| velha_roupa | Velha Roupa Colorida (1976) | Elis Regina | dev only, needs licence or replacement |
| mandamentos_black | Mandamentos Black (c. 1977) | Gerson King Combo | dev only, needs licence or replacement |
| colecao | Coleção (1976) | Cassiano | dev only, needs licence or replacement |
| gostava_tanto | Gostava Tanto de Você (1973) | Tim Maia | dev only, needs licence or replacement |
| canto_ossanha | Canto de Ossanha (1966) | Baden Powell e Vinícius de Moraes | dev only, needs licence or replacement |
| fe_cega | Fé Cega, Faca Amolada (1975) | Milton Nascimento e Beto Guedes | dev only, needs licence or replacement |
| aquele_abraco | Aquele Abraço (1969) | Gilberto Gil | dev only, needs licence or replacement |

## Daniel's music collection (Music_mp3/): REMOVED 2026-12-10

Daniel 2026-12-10: "Remove all .mp3 music, lets go back to our original tracks." core/dev_music.gd,
the radio's "Sua coleção" spot and the `dev_song` overrides are gone; real-song cues in
data/story/music.json play their fallback score cue. No build reads Music_mp3/ any more (the
.gitignore, .gdignore and export exclude stay as belt and braces). The real-song table above is
now only a list of slots for a future licence.

Story text and VO: all scene text is ours. Story VO (`audio/vo/`) is empty; when lines are recorded, keep the actor releases with the takes.

Bodywork pass (2026-12-06): dents, loose parts, engine bays and door cards are built in code from
the existing car meshes (`vehicle/car_deform.gd`); sounds reuse existing `debris`, `impact` and
`crash_heavy`. No new outside assets.

Named parts (2026-12-10): every maker in data/parts/catalogue.tres (Faísca Competição, Trovão
Envenenamentos, Ferrabrás Pesados, Gaivota, Intendência excedente, Remendo) and every part and gun-make
name is invented for the game. Before release, run a trademark search on the six maker names in Brazil
(INPI) and the US/EU, since short Portuguese words may be registered in auto-parts classes.
