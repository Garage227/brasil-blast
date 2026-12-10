# Tuning log — hero coupé

Every change to `data/tuning/hero_coupe.tres` (or the VehicleTuning defaults) with the zone results it produced.
Results come from `tools/autotest.tscn` (scripted drivers, headless, Jolt, 120 Hz). Human passes go here too.

## 2026-11-27 — first pass (Claude, headless autotest)

Started from the spec v0.1 numbers. Changes, in the spec's tuning order:

| Area | Field | Spec v0.1 | Now | Why |
|---|---|---|---|---|
| Body | drag_coefficient | 0.60 | 0.55 | At 0.60 the car topped out at 173 km/h after 78 s; the spec's own sum lands exactly on 180 with no margin. |
| Suspension | arb_front / arb_rear | 9,000 / 4,000 | 11,000 / 3,000 | Car was neutral-to-loose at the skidpad limit and spun; this gives mild understeer at the limit and keeps power oversteer and lift-off tuck. |
| Suspension | zeta_rebound | 0.55 | 0.60 | 1 m ramp rebounded at 0.83 m/s after bottoming; now 0.75. |
| Suspension | max_damper_speed (new) | — | 2.5 m/s | Clamps damper velocity so an 8 cm curb doesn't launch the car on rays. Shapecast not needed so far. |
| Tyres | peak_mu | 0.95 | 1.05 | With 0.48 m CoM on a 1.41 m track the inside front unloads to ~1.6 kN at 0.75 g; 0.95 capped steady grip at 0.78 g and braking at ~50 m. 1.05 meets the 0.85 g skidpad. Period bias-ply is ~0.8, so this is "raised for fun" taken further. |
| Drivetrain | peak_torque | 290 | 335 | Period torque gives 0–100 in 10.8 s, which matches the real car (~11 s) but not the 9.0 s pace target. Gearing alone didn't close it. |
| Drivetrain | gear_ratios / final_drive | 2.85 2.02 1.35 1.00 / 3.08 | 2.50 1.75 1.30 1.00 / 3.20 | Fewer, better-placed shifts to 100 km/h; final drive set so top speed sits on the redline at ~180. |
| Drivetrain | upshift on road speed (new) | — | — | The auto box shifted on wheelspin and hunted 1↔2 every half second. |
| Brakes | brake_torque / bias | 4,300 / 65:35 | 4,100 / 70:30 | 65:35 locked the rears first (unstable). Full pedal now stops without locking on dry and locks on wet. |
| Brakes | brake_build_time (new) | — | 0.15 s | Line pressure ramp lets weight transfer arrive before full torque; otherwise the fronts locked on the first tick. |
| Brakes | engine braking under brake | — | off above 30% pedal | Engine braking in 1st on top of the rear brakes was locking the rears. |
| Assists | countersteer assist | always | off while handbrake held + 0.4 s | It was fighting deliberate handbrake turns. |

### Results, fresh car (all parts 100%)

| Test | Target | Result | |
|---|---|---|---|
| Rest | no jitter, CoM ≈ 0.48 m | 0.0009 m/s, CoM 0.48 above the strip | PASS |
| 0–100 km/h | 9.0 ± 0.5 s | 9.24 s (0–60 4.06 s) | PASS |
| Top speed | 180 ± 5 | 180.7 km/h | PASS |
| 100–0 km/h | 42 ± 3 m | 47.4 m, no lock-up | FAIL |
| Skidpad 30 m | 0.85 ± 0.05 g, mild understeer | 0.84 g at 61 km/h, runs wide past it | PASS |
| Power oversteer | 2nd, full throttle mid-corner breaks the rear | 8.4° body slip at 50 km/h (want > 12°) | FAIL |
| Lift-off | nose tucks in | yaw rate 0.50 → 0.57 rad/s | PASS |
| Handbrake turn | ≥ 150° | 138° from 50 km/h | FAIL |
| Slalom | clean at 60 km/h | scripted driver hits cones | FAIL (driver, not car: needs a human run) |
| Lane change | clears at 80, no spin | max 13.5° slip, exits at 83 km/h | PASS |
| Curbs at 60 km/h | no launch off 8 cm | 0.09 m/s up, wheels never leave | PASS (15 cm too) |
| Paralelepípedo rest | no jitter | 0.012 m/s | PASS |
| Jumps | settles in one bounce; no bottom-out bounce on 1 m; no rollover on 2 m | 1 reversal, 0.75 m/s rebound, upright | PASS |
| Contact pen | 800 kg shoved ≥ 3 m; ≥ 40% speed loss on 1,900 kg; no wall bounce | 9.9 m; 69%; 0.06 m/s | PASS |
| Downhill braking 6% | no spin | 0° slip | PASS |

### Beaten car (all parts 60%) — must pass zones 1–5 at 80% of target

0–100 10.4 s (≤ 11.25 ✓), top 165 (≥ 144 ✓), 100–0 50.3 m (≤ 52.5 ✓), skidpad 0.77 g (≥ 0.68 ✓), lane change ✓. **Passes.**
Wrecked (30%) fails several, as intended: worse but still drivable.

### Open for the human pass
- 100–0 at 42 m needs peak-μ braking that a car with no ABS can't hold at full pedal: more torque locks the fronts and the stop gets longer (55 m). Options: accept ~47 m, add a light keyboard brake assist (like the counter-steer assist), or keep 42 m as the threshold-braking target for skilled pad players.
- Power oversteer and handbrake rotation are a little shy since grip went up. Candidate knobs: diff_lock 0.25 → 0.35, handbrake_rear_lat 0.55 → 0.45 (tested: made rotation worse with the current lock behaviour, so it needs a look by hand).
- Slalom and the subjective "heavy, slidey, catchable" gate need people with a pad and a keyboard.

## 2026-11-28 — polish pass after Daniel's first playtest

| Change | Why | Result |
|---|---|---|
| ride_freq 1.2/1.3 → 1.45/1.55 Hz, zeta 0.35/0.60 → 0.42/0.66 | "suspension a bit too soft" | all previous PASS still pass; jumps no longer bottom out; 100–0 47.4 → 46.8 m |
| yaw inertia 2850 → 3300, roll 600 → 650; new `impact_yaw_damping` 2.3 /s for 0.4 s after a side contact (off while handbrake held) | "too easy to spin on collision" | handbrake turn 181° → 177° (still ≥ 150°), lane change still clean |
| chassis pull: was 2° × (1 − chassis) to the right at any damage, so the free 60% gambiarra left a permanent 0.8° right pull; now 0.5° max, only below 40% chassis, toward the side hit hardest, fading with speed | "car pulls to the right" | new `straight` test: fresh and beaten track straight (0.0 m over 1 km), beaten used to end up 575 m off line |
| collision damage capped at 60 per hit, threshold 4 m/s | one crash at speed could total a healthy car | — |

## 2026-11-28 — round 3 (car work)

| Change | Why | Result |
|---|---|---|
| brake_torque → 4450, brake_bias_front → 0.72 | 100–0 was 46.8 m, target 42 ± 3 | 43.5 m, no locked-wheel ticks, straight (brake test PASS) |
| Cometa GT and Besouro Envenenado as tuning mods on the hero car (Game.CARS) | pink-slip cars are drivable | loop test: Cometa GT cleared all three tier-2 jobs |

Still open: oversteer 9.8° (wants > 12°) and the scripted slalom line, both unchanged.

## 2026-11-28 — round 4 (mines, AI on the longer routes)

| Change | Why | Result |
|---|---|---|
| Mine trigger 2.6 → 3.2 m, blast 75 → 95 at 8 m, armour absorbs 30% (blast flag), lift 7.5 m/s, −45% speed | "mines don't feel like they work" | combat_test: 4 drops, 6 hits, 2 police wrecked |
| Rival corner_grip 0.9 → 0.84; race rubber band 0.0012 → 0.002 per m, floor 0.85, and it now also scales corner grip | the 3.7 km Lapa made Sônia unbeatable for the test driver | loop test: all six jobs won first try |
| Test driver corner_grip 0.78 (autoplay only) | at 0.85 it spun the Cometa in Lapa's tight last third | — |

## 2026-11-29 — round 5 step 2 (living road)

| Change | Why | Result |
|---|---|---|
| Civilian traffic, 8–16 per job (pegas 8, intercept 12) | "more and diverse vehicles", traffic | all six jobs won with traffic in (first run); see below for pegas |
| AI lateral target rate-limited (90/v m/s, 2.5–8) | lane swaps for traffic at 115 km/h overshot to the walls | no more off-road excursions in the intercept log |
| `District.avoid_traffic`: reach 3 s of speed (30–140 m), only take a lane that's clearly longer, cap = √(v_lead² + 2·6·(gap − 12)) | the test driver hit a bus at 170 km/h in the Aterro pega | Aterro pega won again |
| Test gunner holds fire while a civilian blocks the line | it emptied 600 MG rounds into traffic and never finished the van | intercept won in 46–56 s |
| Furgão blindado 140/230, caçamba with bed gun 7 rps × 4.5 dmg, spread 2.0, rádio-patrulha torque ×1.08 | enemy variety | first numbers; balance with Daniel's playtests |

| Hood MG ammo 600 → 900 | with traffic in the way a full intercept took the test driver down to 29 rounds | — |
| Collisions with loose props (cones, barrels, newsstands) cap at 4 damage | a newsstand clipped at 130 km/h was a 60-point hit | — |
| AI "tow": wedged for 8 s with nowhere to go, it's put back in a lane 6 m ahead | the test driver sat pinned on the Lapa pavement for 40 s | — |

Open: with traffic the pegas are less predictable for the test driver (rival contact in the twisty
Lapa cost one run). Traffic density per job is in `RunController.TRAFFIC`.


## Step 3: combat depth (2026-11-29)

| Change | Why | Result |
|---|---|---|
| Oil slick: 4.4 × 8 m, grip × 0.28 for 0.9 s after touching, 45 s life, 5 pours | rear device beyond mines | combat test: 2 chasing cars oiled |
| Smoke screen: 4 s of puffs, 14 s life, radius 7 m; AI can't shoot from or through it | escape tool for cargo and player | — |
| Side cannon 55 dmg, 0.8 /s, 30 shells, fires from the side nearest the aim (40° arc), recoil | heavy slot | combat test: 373 dmg, kills |
| Rocket pod 70 dmg + 5.5 m splash, 2.5 /s, 12 rockets | heavy slot | combat test: 118 dmg |
| Blindado do Major (Lapa comboio boss): armour 260, chassis 420, cannon broadsides within 30 m | mini-boss | — |
| Roadblocks in getaways every ~700 m: 3 parked police, spike strip in the open lane, cars released at 30 m | getaway variety | combat test: passed, spiked (tyre 12%), released |
| Tier ≥ 2 escort sedans carry oil, cargo carries smoke | enemies use the new devices | — |
| Only the player's own cabin shell hides in the cockpit view | traffic cars showed only their bottom half from the cockpit (Daniel) | fixed |
| Crosshair goes blue on civilians (red on enemies), faint blue ticks over traffic within 70 m | Daniel: don't confuse civilians with enemies; they can still be shot | — |


## Polish pass (2026-11-30)

| Change | Why | Result |
|---|---|---|
| Power oversteer 0.15 (player only, static load) | the car felt planted under throttle; 0.45 spun it | autotest oversteer 21.7°, slalom clean at 55 km/h, jump test passes |
| Feel autoload: trauma shake, rumble, hit-stop on crash / hurt / kill / landing / recoil | impacts had no weight | all three can be turned off in Options |
| Chase cam sinks and widens with speed, FOV kick from g; cockpit road buzz | speed sensation | — |
| Bullets are projectiles (mg 480 m/s, cannon 210 m/s with drop), inherit shooter velocity | Interstate-style lead shooting | lead pip on the HUD |
| Hit marker (grey armour, orange chassis, red kill), rocket lock within 7° / 220 m | feedback | combat test PASS |
| AI tactics: ram, flank, block, retreat under 30 % | enemies all rammed the same way | — |
| Enemy aim error scales with distance and turn rate; police fire bursts with 2.4 s rest | police became snipers with projectile lead | getaways winnable again |
| Weapon mass added to car mass (turret 70 kg, cannon 140 kg, rockets 90 kg) | loadout choice | — |
| Difficulty table (easy 2.6 / normal 1.6 / hard 0.9 aim; 0.7 / 1.0 / 1.3 damage) | — | — |
| Tião pega: top 172 km/h, corner grip 0.81 | unbeatable once he moved earlier in the economy | test driver wins on attempt 2 |
| Escort: ambush waves parked until the ally is within 150 m, ally 120 armour / 300 chassis | first version was impossible | wins first try |
| Fuga pela Lapa starts at heat 1 | police too early | passes |
| Power oversteer only past half throttle, ramping to full at 100 % | part-throttle cornering should stay planted | oversteer 21.7°, lanechange 17.3° |
| Lift-off test holds 50 km/h (was 60) | 60 km/h on the 30 m circle is past the grip limit with the throttle floored, so it was testing power oversteer, not lift-off | yaw 0.43 → 0.46 rad/s, PASS; all 16 autotests pass |
| Chapter 1 enemies deal 80 % damage | job 2 (Peruas) failed 2 of 3 for the test driver | passes first try |
| "O carro do Major" | grammar | — |

Loop test (10 story jobs, AI driver): see the thread report for the latest pass/fail.

## Production art pass (2026-11-30)

| Change | Why |
|---|---|
| Cars built by `CarArt` from lofted specs; model scaled in z to land on the game axles, in x to the body width (0.85–1.15) | physics and art agree on wheel positions |
| Glasshouse split only where the cabin rises > 0.14 m above the belt | hood and deck stay visible from the cockpit |
| Wear = (1 − chassis/100)^0.8, gathered in coarse damage patches | light damage reads as dents in one area, not uniform speckle |
| Car trim merged per material into ≤ ~6 meshes per car | draw calls with 20+ traffic cars |
| Asphalt texture contrast 0.03 | the 0.07 version shimmered under the Kodachrome grade |

## 2026-12-04 — feel pass, Phase 1 (D3: long, catchable slides; assists only on Easy)

Measured first: the 2026-11-28 notes above are stale. Power oversteer already passed (21.7°) and the
slalom passed. The real problem was found with a new `drift` test (flick into a slide at 110–130 km/h,
then a simple driver counter-steers to hold it): the car could not be caught at speed.

| Change | Why | Result |
|---|---|---|
| Counter-steer allowance in `BBVehicle` (`COUNTER_MARGIN_DEG` 6): the speed-sensitive lock (34° → 10° by 120 km/h) now only limits steering *into* a corner; steering against a slide may reach body slip + 6° | at 120 km/h the fronts could turn 10° while the body was 30° sideways, so no amount of counter-steer caught it | drift test, no assist: held 0.7–0.9 s before (spun out to 60–68°); 4.7 s from 110 km/h and 6.6 s from 130 km/h now, settling at ~25° |
| Lateral curve after the peak: 0.85 → 0.90 at 15°, 0.75 → 0.82 at 30° | a wider plateau past the peak, so a slide keeps grip and doesn't scrub all its speed | power oversteer 21.7° → 27–30° (more tail under power), lane change unchanged |
| Assists: Standard counter-steer assist 0.3 → 0 (Easy keeps 0.5 and low power oversteer; Pro also drops the impact yaw damper) | Daniel D3, 2026-12-04 | full autotest passes with the assist off: skidpad 0.81 g (target 0.85 ± 0.05), 17/17 |

`tools/autotest.tscn -- --only=drift` runs the new test. Enemy cars keep their own tuning; AI drivers
skip power oversteer as before.

## 2026-12-04 — feel pass, Phase 4 (D4 per-car layouts, D6 upgrade costs)

Each car's layout lives in `Game.CARS[...]` (`mods`, `gears`, `engine`, `pitch`). Upshift is now
redline − 200 rpm for every car (it was a fixed 4,600 even on cars with a different redline).
Autotest with `--car=<id>` (stock parts, Standard assists); the targets are the Ventania's, so a
"FAIL" on another car is a difference, not a bug:

| Car | Layout | 0–100 | Top | Skidpad | Power oversteer | Drift hold (110 / 130) |
|---|---|---|---|---|---|---|
| Ventania SS | six front, 55/45, 2.67 m | 9.1 s | 181 | 0.81 g | 27° | 4.7 / 6.6 s |
| Cometa GT | small V8 set back, 52/48, 2.55 m, 5 gears | 8.0 s | 196 | 0.72 g (rear lets go first) | 39° | 6.6 / 6.6 s |
| Furacão V8 | big V8 front, 58/42, 2.75 m, tall gears | 9.0 s | 195 | 0.75 g | 30° | 6.5 / 6.5 s |
| Viúva Negra | V8 front, armoured, 56/44, 2.80 m | 8.4 s | 181 | 0.80 g | 15° | 5.7 / 6.5 s |
| Besouro | boxer behind the axle, 40/60, 2.40 m | 7.4 s | 182 | 0.81 g | 7° (traction) | 4.1 / 6.6 s |
| Lebre 1600 | four front, 57/43, 2.50 m | 9.4 s | 163 | 0.86 g | 14° | 5.3 / 6.6 s |
| Perua Brava | six front, long, 53/47, 2.85 m | 9.6 s | 178 | 0.83 g | 22° | 4.4 / 6.5 s |

The long, heavy cars (Viúva, Perua) and the Cometa hit one cone on the slalom's scripted line (tuned
for the Ventania); none spins. Yaw inertia was trimmed after the first run (Perua 1.22 → 1.10, Viúva
1.18 → 1.08) when the Perua spun out of the slalom; their 0–100 and drift columns are from the first run.

Upgrade costs (per level above stock): engine +0.025 power oversteer, +15 kg, nose weight +0.4%;
gearbox final drive +3.5%; diff −0.6° steering lock; suspension tyre relaxation −10%, damper clamp
+12%; tyres drag +4%, rolling resistance +8%; brakes +6 kg.

## 2026-12-05 — feel targets (all seven measured before the playtest)

Measured with FeelLog rows from headless AI runs (`loop_test`, one try per combat job at its own
tier, 9 jobs) and the new `tools/target_test.tscn` (TTK, takedown attempts, callout cover) plus
`autotest --only=slideangle`. The AI driver is a weaker player than a person; numbers below are
what it gets.

| Target | Before | Change | After |
|---|---|---|---|
| First contact ≤ 20 s | 0–64 s (aterro_intercept 64) | pacing director in `RunController._pace`: after 7 quiet s it detaches the nearest convoy escort, else sends a hunter from 120 m behind (max 5 waves); first contact also counts a hit either way | 1–12 s on all 9 jobs |
| 30–45 s between wrecks | kills in bursts 4–21 s apart | director waits 26 s after your kill and 11 quiet s before sending anyone, sends nobody while your chassis is under 30%; FeelLog `beat_gap` merges wrecks < 8 s apart (a chain is one fight) | pooled median 32 s across runs |
| 4–8 s trigger per escort kill | sedans dying in 2–3 s at tiers 1–2 | sedan armour/chassis 42/112, caçamba 54/110; autoplay gunner only fires inside the gun arc | 5.6–7.4 s median, tiers 1–4, both kinds (55% hits) |
| Takedowns 1 per 60–90 s | 1 per 250 s (incidental), 1 per 153 s ramming | side shove (≥ 1.2 m/s) carries the car sideways (`SHOVE_CARRY` 0.4) and its driver lurches away 1–1.8 s, coasting; wall grind ≥ 0.1 s inside the window counts; wall impact 1.5 m/s at 34 km/h; window 4 s on game time (was wall-clock, which flattered headless tests) | committed attempts: 11 of 12 land, median ~5 s. In jobs the AI driver (`--ram`) gets 1 per ~110 s (was 1 per 153 s; 1 per 250 s without trying): it is a clumsy rammer, so a person going for them should land in 60–90 s. Confirm in the playtest |
| ≤ 1 cut/min, none with hostile < 60 m | — | already met after Phase 1 | 0 hot cuts, max 1/min over 26 runs |
| Holdable slide 10–25° at 80–130 km/h | — | new `slideangle` autotest (setpoint driver) | 12° 4.8 s, 18° 5.3 s, 24° 4.0 s held, no spin |
| No callout over aim/lane | — | HUD keep-clear zones (crosshair + lane at 20–150 m), callouts and flair lines take the first free slot | 0 of 140 view/aim combos covered (1280x720, 1600x900, 3440x1440) |
| Player bonnet MG arc ±14° → ±75° (Daniel 2026-12-06); AI cars keep ±14° | shoot to the sides from the cockpit | autoplay gunner arc follows |
| District beds (2026-12-06): samba_bar -23 → -29 dB, ship_horn -17 → -22 dB; sea_bed aterro -21 / porto -24 kept | samba sat 5 dB over the night city bed; horn should read far off | file RMS × send: samba -47.5 vs city night -46.7; sea 4-7 dB under the day city bed |

## 2026-12-06 — ram pass (Daniel: braking in front of enemies took them down)

Cause: a takedown window opened on ANY contact with the player while the player did ≥ 25 km/h,
so an enemy that rear-ended you was "shoved by you" and its next wall scrape was your takedown.
Ram damage came from raw contact impulses, which spike when a car keeps pushing (penetration
recovery), and the AI charged in at full speed (dist < 35-40 m = top speed into the target).
The strongest corner of a box-on-box contact also read nose hits as flank hits.

| What | Before | After |
|---|---|---|
| Who owns a shove | anyone touching the player at ≥ 25 km/h | the player's pre-impact velocity toward the victim ≥ 1 m/s and ≥ the victim's toward the player (`SHOVE_PUSH`) |
| Crash dv | contact impulse / mass | min(impulse / mass, plastic dv from pre-impact closing speed shared by mass × 1.2 + 0.6) |
| Facing of a crash | strongest contact corner | impulse-weighted centre of the contact patch |
| Car-on-car damage by facing | 1.0 everywhere | `RAM_FACING` nose 0.6, tail 1.0, flank 1.2, roof 1.0 (walls unchanged) |
| AI ram approach | full speed inside 35-40 m | target speed + 9 m/s + sqrt(2·4·(d-6)), braking gain 0.6 when capped (`RAM_CLOSE`, `RAM_DECEL`) |
| Loose props / body panels | counted as walls for takedowns | ignored |

`tools/ram_test.tscn`: rear-ended while braking, no takedown (sedan 6.8 / player 9.0 dmg, was
enemy 56 / player 38); rammer takes 35-120% of the victim's damage; the player's own ram opens
the window and the victim's tail takes ~2x the player's nose; slow 4 s push does 0 damage.

## 2026-12-06 — bodywork pass (dents and parts that come off)

`vehicle/car_deform.gd` (CarDeform). Armour % per facing → parts: bumper sags < 50%, drops at 0;
bonnet / boot lid spring < 25%, fly at 0 once chassis < 60% or a hit ≥ 14; door ajar < 30%, off
at 0 once chassis < 50% or a hit ≥ 12. A missing bonnet / boot / door = that facing is exposed:
crit chance x1.6. AI wheels (not rivals, bosses or the player): a rim that takes 30 more damage,
or a crash ≥ 12 next to a rim, comes off (hub grip 0.22 x peak_mu, rolling resistance x14).
Enemy parts on the road pay scrap: bumper 40, door 60, boot 70, bonnet 80, wheel 100 (+25%/tier).
Dents: depth 0.0038 x damage (0.02-0.13 m), radius 0.34-0.8 m, any vertex ≤ 0.20 m from factory.
Cost (rival, 9,660 verts): first dent 2.4 ms copy + 0.5 dent + 0.4 rebuild; later 0.9 ms; cut 2.5 ms.
Loose parts: 24 in the world max, 14 s each.

## 2026-12-06 — crash pass (Daniel: the takedown cam cuts before the crash ends)

- Cause: a takedown wrecks the car at once, so the cam's "1.2 s after the blow-up" rule fired at
  1.6 s, while the tank (0.65-1.0 game s) was still ~2.5 real s away under the slow-mo curve.
  Now the cam waits for `tank_done`, then for the shell to settle. crash_cam_test: wreck held
  4.65 s, released at 12 km/h after the blast; skip releases in 0.42 s.
- Wreck stage 1 cost: 5.2 ms (crumple + torn panels); the other parts loosen one per frame
  (~2.5 ms each). Was 17-32 ms when they all loosened in the killing frame.
- Fire bands were one step too bright under the grade (orange read as yellow): FIRE_BANDS start
  at a short white-hot core, then orange, blood red, soot.


## 2026-12-07 Guns + vanity (gun art bible)
- Hood gun pedestal height 0.07 m (was a buried 0.16 block). Gun now sits on the hood skin, so it blocks a few more rays near the nose.
- weapon_system tyre ray extension past a body hit 0.45 -> 0.6 m, so the wheel arch is still tested after the bullet clips the fender. tyre_test "radial blows to the rim" back to 16-17 hits.
- New weapon ponto50 (hood, T2, Cr$5200): speed 560, rate 5.5, dmg 14, spread 0.5, range 320, ammo 400, AI yaw 12, player yaw 60, pitch -10..18.
- New rear device estrepes (T2, Cr$1400): 4.2 m caltrop strip, 40 s, 85 tyre damage per wheel once, owner-safe 2.5 s, rate 0.7, ammo 4.
- Mk II / Mk III per weapon (core/arsenal.gd MK): tier gate + price; mods are multipliers (dmg, rate, ammo, spread...), _add keys add, "size" scales dropped devices. Selling a duplicate salvaged weapon gives 60% off the next Mk.
- Hardpoints: default hood 1 / roof 1 / side 1 / rear 2; viuva_negra and perua_brava rear 3; lebre_1600 rear 1; besouro_turbo side 0 rear 1.
- Hardpoints per car (core/arsenal.gd HARDPOINTS): slots + max size class (L/M/P) per mount and a payload in kg. Lebre 130, Besouro 110, Cometa 170, hero 230, Furacão 250, Perua 300, Viúva 330. Reforço de chassi: T2 Cr$2500 +60 kg; T3 Cr$5000 +60 kg and +1 rear slot; each step +25 kg on the car.
- Empty hardpoints show nothing (Daniel 2026-12-07). Bullet hits: damage_fx lays faceted impacts on the real skin instead of floating boxes.

## 2026-12-09 — spectacle takedowns (Daniel: multi-car takedowns should trigger the cam more)
- CombatDirector scores each takedown (`_spectacle`): +2 per other car the player took down within
  3 s / 45 m (the pile), +0..2 for speed over 50 km/h, +1.5 voadora/capotou, +1 engavetamento,
  +0.5 trânsito/ferro-velho, +0..1 spin, +1 on its side/roof, +1 bus/truck, +1 victim or player
  airborne, +0.5 revenge. Plain shove into the wall at 50 km/h = 0.
- Cam rules: the first takedown still gets the full cam whenever FULL_GAP (12 s) allows (unchanged).
  Inside the gap (or as a later chain link) `_force_roll` may skip it: pile of 3+ always; pile of 2
  at 50% + 12%/point (2.5 -> ~80%); a lone takedown only from score 3, 25%/point, max 85%.
  Forced cams below 3 cars: one per 25 s; any forced cam at least 5 s after the last full cam start
  (Feel.FORCE_MIN_GAP).
- Pile-ups register more: a car the player took down chains others for 5 s (was 4) at dv 1.8 m/s
  (was 2.5); a car still flying from the player's shove at takedown speed also takes down what it
  hits (its own takedown can land on the same frame, after the struck car's contact).
- Canon (feel review D2 / targets): full cams already skip the 60 s cut rule and the hostile <60 m
  rule (the run holds the car and enemies hold fire), so piles can now add up to ~1 extra cut per
  25 s on top of the 12 s full-cam gap. Bends "<=1 cut/min" further for big moments, per Daniel.
- Test: `tools/pile_test.tscn` (headless, 13 checks).

## 2026-12-10 — rolling hand-off into the cold open, less shake (Daniel playtest)
- "After opening cutscene players car should be running continuing the chase, not spawned":
  the cold open (type ambush) starts at 130 km/h along the nose, wheels turning, in the right gear
  (`BBVehicle.rolling_start`, `RunController.ROLLING_KMH`). The opening's last shot runs the chase at
  135 km/h, so the cut lands mid-chase. The three chasers already awake come in at 126 km/h on
  your tail; the ones parked down the road still wake when you get close. The cockpit head's
  acceleration memory is reset on snap so the hand-off doesn't throw the head. `held_run_test`
  prints ROLLING player=130 km/h gear=4 chasers=[126, 126, 126].
- "Car shakes too much". Canon: cockpit is the default view (feel review D1) and weight comes from
  the sprung head (Phase 1), so jitter is what goes:
  | knob | was | now |
  |---|---|---|
  | cockpit suspension shake (`shake_strength`) | 0.012, unbounded | 0.006, capped at 1.2 cm |
  | cockpit speed wobble | spd x 0.004 | spd x 0.0015 |
  | cockpit road buzz | spd² x 0.006 at 97–113 rad/s (aliased to random jitter at 60 fps) | spd² x 0.002 at 41–47 rad/s |
  | trauma share in the cockpit | 0.5 | 0.35 |
  | trauma offset / roll at full trauma (all cameras) | 0.35 m / 0.06 rad | 0.22 m / 0.035 rad |
  | trauma decay | 1.4 /s | 1.8 /s |
  | head knock impulse / roll, neck damping | 1.7 / 2.5, ζ 0.45 | 1.25 / 1.8, ζ 0.6 |
  The Options "Tremor" setting (0 / 0.5 / 1) still scales trauma on top.

## 2026-12-10 — grip pass (Daniel: "no corner is ever possible to be turned into", "we will also have controllers")

Canon: this overrides feel review D3 toward grip. Slides stay, but as a choice (handbrake flick or a
floored throttle in a low gear), not what a steady corner does. Measured on **Standard** assists (no
counter-steer help): until now the plain autotest ran the .tres default `countersteer_assist` 0.3,
which the game only gives on Easy, so it flattered the tail. `autotest` now zeroes it unless `--car`.

Cause, measured with the new `turnin` test (hold a speed, keyboard full lock for 2 s): full lock put
the front tyres at 16-23° of slip, far past their 7° grip peak. The fronts ploughed and screeched
92% of every corner and the car pulled only 0.65-0.70 g (the skidpad car holds 0.85). On a pad it
was worse: past half stick the car turned *less* and screeched more (`pad` test).

| Change | Why |
|---|---|
| Grip-limited lock (`steer_slip_limit_deg` 7.5, `BBVehicle`): turning into a corner, the fronts stop where their slip reaches 7.5°, measured from where the front axle is really travelling | full lock = the fastest turn the car can make, no plough, no screech. Only trims how far you turn in; never counter-steers for you; off below ~15 km/h, while the handbrake is held, and once body slip passes `steer_slip_free_deg` 15° (a deliberate slide). Pro: 11° |
| Pad stick spans that lock (`steer_spread`, set by PlayerDriver) | half stick = half the grip-limited angle, so the whole stick travel steers. AI drivers and scripted tests keep fractions of the old lock, clipped at the limit |
| `rear_grip` 1.15, fading out between 11° and 17° of rear slip (`rear_grip_slide_deg`) | with the fronts now gripping, the tail stepped out at 90-110 km/h. Wider rear rubber, as muscle cars ran, keeps the tail behind the nose; once the rear really slides it is just rubber sliding, so handbrake and power slides still hold |
| `power_oversteer` 0.15 → 0.25; Pro is now +0.08 on the car's value (was a flat 0.2) | the extra rear grip made the throttle too polite in 2nd |
| `slideangle` now requires only the 18° hold | shallow (12°) and deep (24°) slides at speed settle back into grip: that is the grip ask |

### Results (Standard assists)

| Test | Before | After |
|---|---|---|
| turnin, Ventania, 30/50/70/90/110 km/h | 0.65/0.67/0.70/0.75/0.81 g, screech 87-93%, front slip 16-23° | 0.77/0.85/0.87/0.88/0.90 g, screech 0%, tail ≤ 10° |
| turnin, all seven cars | 0.63-0.81 g, screech 85-94% | 0.75-0.90 g, screech 0%, tail ≤ 10.3° |
| pad, 70 km/h, stick 25/50/75/100% | 0.61/0.84/0.76/0.70 g, screech 0/60/85/99% | 0.19/0.45/0.71/0.87 g, screech 0% (all cars alike) |
| lane change 80 km/h | 17.4° body slip | 6.9° |
| power oversteer (2nd, floored) | 27.3° | 20.1° |
| drift hold 110/130 km/h | 4.7 / 6.6 s | 4.5 / 6.5 s |
| slideangle 18° | 4.9 s | 4.8 s |
| skidpad / slalom / handbrake | 0.85 g / clean / 177° | 0.86 g / clean / 174° |

Full autotest 20/20 fresh, beaten passes all but the 100-0 brake (56.7 m, same before this pass).
Per car (`--car`): Lebre 7°, Perua 10°, Besouro 5° of power oversteer (were 14°, 22°, 7°): the
front-heavy and traction cars no longer break the tail with throttle alone, by design. Besouro's
18° slide holds 1.2 s (was 4.1 s drift). Other per-car FAILs (drag, top, brake, cobble) are the
layout differences already noted on 2026-12-04.

## 2026-12-10 — nitro v2 (Claude, Daniel: "kind of useless, really short burst, flames not on the pipes")

The meter moved off CombatDirector into a per-car bottle, `vehicle/nitro.gd`; every number a garage part could change is a VehicleTuning field (group Nitro), so PartDef mods reach it through `Game._apply_mods`.

| Field | Was | Now | Why |
|---|---|---|---|
| bottle | 4 s, job start 25% (1 s) | `nitro_capacity_s` 6 s, job start 35% (2.1 s), pega 60% | A start of one second read as "a really short burst". |
| thrust | 4.2 m/s², x0.25 floor at 260 km/h | `nitro_thrust` 6.5 m/s², x0.2 floor at 240 km/h | Felt like nothing; now +30 km/h over 2 s from 70 (85 vs 115 in tyre_test) and the top end goes ~186 -> ~230 km/h. |
| tranco | — | `nitro_kick` x2 for the first 0.5 s of a light after 0.7 s off; each light costs 3% | The moment you press it has to hit (bang, FOV punch, rumble). |
| heat | — | `nitro_heat_s` 4.5 s of burn without a break boils it: 2.5 s lockout, steam; cools in 3 s off | Holding it down is the weak play; pulsing is the skill. |
| ram | — | burning car's ram damage x1.5 (x1.8 in the tranco), its nose takes x0.7, cap 85 | Nitro is a weapon, not only speed (D2). |
| earn | takedown +40%, raspão +8/12% | same, takedown made on nitro +50% | Canon P3 sources kept. |
| pad | hold LS click | LS click latches (click again, brake, empty or boil cuts) | A stick click can't be held while steering. |

Pega rivals carry a full bottle: a tranco off the line, bursts on straights when behind, never into a bend, never to the boil.
FX: flame cones, glow, embers and boil steam out of every tailpipe the car art registers (`CarParts.exhaust_tip`); backfire pops use the same tips. Sounds from `tools/make_nitro_audio.py`.
Tests: `tyre_test --only=nitro` (meter, tips on the pipes, faster, boil, cool, pad latch, raspão) PASS; autotest PASS; aterro_pega loop run won.

## 2026-12-10 — no loading card before the opening (Daniel: "We dont really need a loading screen before the opening cinematic")
- The 2026-12-09 card covered ~10 s of main-thread work: the three opening stages (aterro 2.4 s,
  lapa 2.2 s, porto 0.7 s), the cast and cars of the shots, and the held cold open (6 s, of which
  4.8 s is `_prewarm` painting car templates). Headless numbers on Daniel's PC.
- Now: the "Rio de Janeiro, 1974" title types and holds while the first stage builds (~3.5 s),
  then the film runs. `core/bg_build.gd` builds lapa, porto and the cold open's district on one
  worker thread (`District.build_detached`, `RioSkyline.build`); RetroMaterials and PixelPaint's
  font cache are locked for it. A worker's RenderingServer calls wait for the main frame, so a
  district takes ~11 s of wall time there, but main frames stay at 16 ms. Order and timing in the
  opening: lapa ready ~12 s into the film (needed at 20 s), porto ~23 s (needed 36 s), the cold
  open's ~35 s (needed 48 s). A shot whose district isn't ready waits for it (slow PC only).
- Main-thread work goes in the still frames of the cards (freeze + card, the music plays on):
  car paint templates (`RunController.paint_jobs`) in O Bigode / Trovão Black, the held cold open in
  the Major Sousa card (it built at 52 s of 74). The cut into the cockpit is 5 ms.
- Skipping the opening: the worker stops at its next phase, the loading card goes up at once and
  the run loads the normal way after it (13 s when skipped 12 s in, worst case).
- Test: `tools/opening_live_test.tscn` (headless; `-- --skip=<s>` to skip at a time) prints the
  lead-in, the slow frames with whether a card was up, when the held run built, and the swap.
- Not measured: GPU pipeline compile on the first draw of the Lapa and Porto stages (they used to
  be drawn once behind the card). Godot 4.7's ubershaders should cover it; check the Lapa cut.

## 2026-12-10 Named parts on the grip baseline

- Parts lean the car's own tuning with per-part caps (Parts.PART_CAP: grip ±6%, torque ±18%,
  brakes ±20%, springs ±25%) and whole-loadout caps (grip ±10%, torque ±35%, brakes ±30%).
- Stat bars vs the autotest drag strip (hero, 0-100): stock 9.03 s real / 9.01 s bar; Trovão Bloco
  Bravo 7.63 / 7.51; Faísca Motor Interlagos 7.02 / 6.83; Ferrabrás Chapa de Caminhão 9.75 / 9.78;
  Trovão Marcha Longa 9.28 / 9.35. The straight-line estimate is scaled by Parts.ACCEL_CAL 1.07.
- Trovão Autoblocante de Rua had no measurable cost (D6): now steer_rate_in ×1.06 ("empurra na
  entrada da curva"). parts_test fails any part with no cost.
- Re-measure with `tools/autotest.tscn -- --only=drag --car=hero_coupe --parts=engine:<id>`.
