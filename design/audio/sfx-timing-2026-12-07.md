# SFX timing round (7 Dec 2026): seven replacement cues and a new one

The owner listened to new ElevenLabs takes for the set-piece timing cues and picked eight replacements: five, then
`coin_flip` and `spell_cast`, then `summon`. Later that day the owner sent `turn` back to its 0.8.9 bell, and its new
take became the new cue `power_play` (see "Turn back, and power_play"). The owner's pick is the approval for these files and for the code changes below. The takes are in
`production/audio-staging/timing-1207/<cue>/` (gitignored). Each folder also holds `current.wav`, a copy of the file
the game had before this round. Mastering is the L1 chain (`sfx-design-2026-11-05.md`, `tools/sfx_master.py`), with
the same tiers and loudness targets.

## Picks

| Cue | Pick | Owner's brief |
|---|---|---|
| `fusion_vortex` | `take7.mp3` (round 2) + `current.wav` | A riser that peaks at its end (~1.5-1.6 s). Later: before and after layered, like charge. |
| `transform_burst` | `take4.mp3` + `current.wav` | "Take 4 but keep the current one playing as well". Both start from their hits, which are at 0. |
| `charge` | `take2.mp3` + `current.wav` | The killing-blow wind-up. Current's peak lands at the same moment as take2's peak. |
| `turn` | `take3.mp3` | Reverted later on 7 Dec: the take is now `power_play`. |
| `victory_big` | `take3.mp3` | |
| `coin_flip` | `r2a_take2.mp3` + `current.wav` | A wobbling spin (~14 Hz). Keep the wobble; fill the 1.7 s spin and end by the landing. Later: the old flick ping layered from 0. |
| `spell_cast` | `r2a_take1.mp3` | A short build to ~0.34 s, as the spell card lands in the spotlight. Keep the build. |
| `summon` | `r3b_take2.mp3` (r3a_take4 was the first pick, withdrawn before install) | A short swoosh into a dry slap and a deep thump. Owner (second answer): the thump's 0.18 s peak lands with the card (0.22 s), not the slap. |

## Measurements

All values come from `tools/sfx_master.py` functions:
- **Loudness** is the loudest 100 ms or 400 ms of K-weighted power (LUFS).
- **Onset** is the first sample above -40 dB of the peak sample.
- **Crest** is the loudest 50 ms. On a source take it is the tool's own smoothed envelope, which places `align`.
  On a mastered file it is the centre of a symmetric 50 ms window, because the tool's envelope reads 7-15 ms early
  after a sharp let-go.

### Source takes

| File | Length | Onset | Crest (50 ms) | M100 | M400 | True peak |
|---|---|---|---|---|---|---|
| fusion_vortex/take7.mp3 | 1.600 s | 0.429 s | 1.561 s (5 ms frame: 1.58 s, the last one) | -4.22 | -5.03 | +1.8 |
| fusion_vortex/current.wav | 0.970 s | 0.017 s | 0.539 s | -12.50 | -14.52 | -6.9 |
| transform_burst/take4.mp3 | 1.200 s | 0.000 s | 0.025 s (hit at 5 ms) | -6.87 | -8.57 | -0.7 |
| transform_burst/current.wav | 2.759 s | 0.001 s | 0.374 s (bloom) | -10.50 | -11.08 | -4.8 |
| charge/take2.mp3 | 1.600 s | 0.001 s | 1.073 s | -4.54 | -5.27 | +1.4 |
| charge/current.wav | 1.257 s | 0.254 s | 0.973 s | -12.50 | -15.31 | -5.2 |
| turn/take3.mp3 | 1.000 s | 0.000 s | 0.030 s | -16.00 | -21.06 | -10.0 |
| victory_big/take3.mp3 | 3.760 s | 0.000 s | 1.078 s | -5.45 | -6.06 | +0.2 |
| coin_flip/r2a_take2.mp3 | 1.760 s | 0.000 s | 0.103 s (sounds to its end, 1.756 s) | -10.39 | -11.65 | -3.1 |
| spell_cast/r2a_take1.mp3 | 1.600 s | 0.000 s | 0.333 s | -7.01 | -7.58 | -1.3 |
| summon/r3b_take2.mp3 | 0.680 s | 0.000 s | 0.182 s (sub-150 Hz thump; the slap is at 0.070 s) | -2.72 | -6.87 | +0.85 |

### `coin_flip`, `spell_cast` and `summon`

- **`coin_flip`:**
  - The wobble is a 14.8 Hz amplitude modulation at depth 0.72 (envelope std / mean, after the 200 ms shape is
    removed). It is the same on the left, right and mono signals (L/R correlation 0.995), so the card tier's fold to
    mono keeps it.
  - Reaching -16 LUFS takes a -5.6 dB gain, which leaves the true peak at -8.8, so the limiter never acts. Mastered,
    the depth is 0.73.
  - The take stays within 5-9 dB of its peak until its abrupt end. The selection's `"to": 1.7` cuts it at 1.70 s,
    and the tier's 120 ms fade eases it into the landing at `CoinFlip.SPIN_TIME` (1.7 s).
  - `len` is **[1.0, 1.7]** (was [1.0, 2.0]), so the length test holds it to the spin.
- **`spell_cast`:** mastered to the spotlight tier (-12 LUFS, -5 dB). The true peak is -6.3, so there is no limiting.
- **`summon`:**
  - Measured in bands (10 ms frames), the take has three parts:
    1. a swoosh at 0-0.06 s, mostly 150-600 Hz;
    2. a broadband **slap at 0.070 s**: every band from 600 Hz to 20 kHz jumps about 10 dB within one frame, and the
       high-passed (2 kHz) 5 ms envelope rises steepest and peaks there; the sample peak (+0.75 dBFS) is at 0.0795 s,
       inside the slap;
    3. a sub-150 Hz thump that swells from 0.09 s to a plateau at 0.10-0.21 s.
  - The loudest 50 ms (0.18 s) is that thump. Its peak is a ~30 Hz swell (29.6 Hz dominant at 0.15-0.22 s; the
    15-30 Hz band reaches -3.5 / -2.2 dB at 0.18 / 0.20 s).
  - **Hit, first install:** the slap, 0.07 s. The ear times a landing by its transient, and the first master, with
    the tier's 30 Hz high-pass, had cut the thump's peak to -5.6 dB and moved its loudest 50 ms to 0.09 s.
  - **Hit now (owner's answer):** the 0.18 s thump. Re-mastered with `"hpf": 20` so the 30 Hz peak the owner picked
    survives: the loudest 50 ms of the game file is centred at **0.179 s** (0.182 s in the take). -13.50 LUFS, true
    peak -8.9, so there is no limiting or clipping. 0.60 s long. The slap still sounds 0.11 s before the card
    stops.

### Layering

Each layer is matched to the main take's loudness (M100) before the two are summed. The sum is then mastered to
the tier target.

- **`charge`:**
  - `current.wav` goes in at **+7.96 dB** (-4.54 against -12.50).
  - Its offset is **0.10 s**, take2's crest less current's crest (1.073 - 0.973). Symmetric 50 ms windows give
    1.074 - 0.977 = 0.097 s, so the two estimators agree.
  - The mix crests at 1.073 s, where take2 crests.
- **`transform_burst`:** `current.wav` goes in at **+3.63 dB** (-6.87 against -10.50), at 0. Both start on their
  first sample, and the mix's onset is 0.000 s.

### Risers

Both risers keep the take's own swell: `"curve": 0` makes the tool's rising gain flat. They are only let go at the
crest, with the 45 ms time constant (H29).

- **`charge`:** `align` is **1.07** (was 1.3). This is the mix crest measured from the trimmed start (1.0697 s), so
  the tool moves nothing.
- **`fusion_vortex`:**
  - The take is cut off by the generator on its loudest frame, so nothing is left after the crest to let go over.
    Mastered at its own crest, the end sat only 2.6 dB under the crest, and the "build-ups crest and let go" test
    (6 dB) failed.
  - The selection's new `"crest": 1.5` sets the crest at 1.50 s in the take, inside the last rise and within 1.6 dB
    of the loudest 50 ms. The last 0.1 s then lets go.
  - `align` is **1.07** (was 0.72): 1.50 s less the trimmed start (0.43 s, the part under -40 dB).
  - `len` is **[1.0, 1.6]** (was [0.8, 1.1]), so the take is never capped.

### Mastered files (`legion/assets/audio/sfx/`)

All files are 44.1 kHz, 16-bit WAV, stereo except `coin_flip` (mono, as its card tier folds). "Let-go" is the last 50 ms frame under the loudest one.

| Cue | Length | Onset | Crest | M100 | M400 | True peak | Let-go | Before |
|---|---|---|---|---|---|---|---|---|
| `fusion_vortex` (layered) | 1.215 s | 0.020 s (30 ms fade-in) | **0.93 s** (let-go from 0.965 s) | -12.50 | -14.66 | -5.3 | 52.7 dB | 0.97 s, crest 0.54 s |
| `charge` | 1.320 s | 0.026 s (30 ms fade-in) | **1.05 s** | -12.50 | -14.60 | -5.2 | 44.7 dB | 1.26 s, crest 0.97 s |
| `transform_burst` | 2.449 s | 0.0002 s | 0.22 s (hit at the onset) | -10.50 | -11.53 | -3.8 | 80.8 dB | 2.76 s, crest 0.37 s |
| `turn` | 0.918 s | 0.0003 s | 0.02 s | -14.50 | -19.56 | -8.5 | 65.5 dB | 1.94 s |
| `victory_big` | 3.756 s | 0.0002 s | 1.08 s | -12.00 | -12.61 | -6.3 | 83.6 dB | 5.00 s |
| `coin_flip` (mono, layered) | 1.696 s | 0.000 s | the ping 0-0.35 s, then the wobble (15.8 Hz, depth 0.71 over 0.4-1.6 s, as before layering) | -16.00 | -18.2 | -10.1 | | 2.00 s |
| `spell_cast` | 1.596 s | 0.001 s | **0.33 s** | -12.00 | -12.58 | -6.3 | | 2.56 s, crest 0.13 s |
| `summon` (`hpf` 20) | 0.60 s | 0.001 s | **thump 0.18 s** (loudest 50 ms 0.179 s; slap 0.07 s) | -13.50 | -17.7 | -8.9 | | 0.77 s, crest 0.43 s |

## Code

| Where | Constant | Was | Now | Why |
|---|---|---|---|---|
| `fx_summon.gd` | `CHARGE_PEAK["fusion"]` | 0.78 | **0.93** (1.03 before the layering) | The crest of the layered file. `charge_cue()` starts the cue `CLIMAX - CHARGE_PEAK` = 1.45 - 0.93 = 0.52 s into the build, so the crest lands on the Fusion climax. With fast animations it starts at once, 0.305 s into the file. |
| `fx_strike.gd` | `CHARGE_PEAK` (new) | | **1.05** | The crest of the new file. |
| `fx_strike.gd` | `LETHAL_WIND`, `LETHAL_LUNGE` (new) | literals 0.25, 0.3 | 0.25, 0.3 | The lethal wind-up and lunge times, named so the impact time can be computed. |
| `fx_spotlight.gd` | `CUE_PEAK` (new) | | **{"spell_cast": 0.33}** | The crest of the new file. `cue_for()` lands it on the card's landing. |
| `fx_card_effects.gd` | `ARRIVE_HIT` (new) | | **{summon: 0.18, card_play: 0.10, card_set: 0.02}** | Each arrival cue's hit. `arrive_cue()` lands it on the landing. card_play's snap and tap peak in the 0.100 s 5 ms frame (sample peak 0.1029 s, after a slide from 0.055 s); card_set's thud peaks in the 0.020 s frame (sample peak 0.0204 s). Both files are unchanged. |
| `fx_control_move.gd` | `CALM_IN`, `CALM_GLOW` (new) | literals 0.1, 0.3 | 0.1, 0.3 | The calm move's fade-in and glow. Under reduced motion `length_for()` returns their sum (0.4 s). |
| `fx_card_effects.gd` | `ARRIVE_FLY` (new) | literal 0.22 | 0.22 | The arrival's flight to the landing. |
| `fx_pile_effects.gd` | the B5 summon ghost's flight | 0.24 | `ARRIVE_FLY` (0.22) | The ghost "arrives like a summon", and now lands with it, so one cue time fits both. |

- **Removed workaround (Fusion):** the old file was cut for the 0.78 s build, so the first 0.67 s of the 1.45 s
  build played without it. The layered riser covers the build from 0.52 s to the climax.
- **Killing blow:**
  - `charge` used to play at once at the start of the lethal sequence, so its crest (0.97 s) came 0.53 s before
    the impact.
  - The impact time is now `FxStrike.lethal_impact_at()` = `dur(LETHAL_WIND) / SLOW_WIND + dur(LETHAL_LUNGE) /
    SLOW_LUNGE`. That is 0.5 + 1.0 = **1.50 s** real time, or 0.75 s with fast animations. The slow motion replaces
    the batch's catch-up speed.
  - `_lethal_begin` plays the cue through `FxPlayer.cue_at("charge", FxStrike.charge_cue())`, so its crest lands
    on the impact. At normal speed it waits 0.45 s. With fast animations it starts at once, 0.30 s into the file.
- **`transform_burst`:** the hit is at the file's onset, so `Sfx.play` at the Transform climax (1.2 s) is unchanged.
- **`coin_flip`:** no code change. `CoinFlip.play` starts it with the flick, and the spin and landing are 1.7 s of
  real time (that tween uses neither UIStyle.dur nor the batch speed). The file now ends by the landing.
- **`spell_cast`: its crest lands on the landing.** The 0.33 s build is as long as the card's 0.34 s fly-in
  (`FLY_IN`), so the swell rides the flight and peaks with the glint, sparks and flash.
  - Starting at the landing instead would leave the landing near silent and put the peak 0.33 s later, on nothing.
  - `FxSpotlight` schedules the cue inside its own tween at `cue_for(snd, time_scale())`, which waits
    `FLY_IN * scale - CUE_PEAK` (0.01 s at normal speed). With fast animations it starts at once, 0.16 s into the
    file.
  - `trap_spring` has no `CUE_PEAK`, so it still starts on the landing.
  - `play_sfx` (swapped by tests) now takes the seconds into the file and calls `Sfx.play_from`.
  - Reduced motion still plays the cue at once, 3 dB down.
- **`summon`, `card_play` and `card_set`: each hit lands on the landing** (owner, 7 Dec: summon's 0.18 s thump;
  card_play and card_set like summon).
  - FxPlayer schedules a "summon" or "play" cue with `arrive_cue(snd, time_scale())`. The wait is the 4th,
    in-effect field, so it is never batch-compressed and is scaled like the visual.
  - At normal speed the waits are 0.22 - hit: summon 0.04 s, card_play 0.12 s, card_set 0.20 s.
  - When the landing comes sooner than the hit (fast animations land at 0.11 s, which is sooner than summon's 0.18 s
    peak), the cue starts further in through `Sfx.play_from`. Otherwise it keeps its pitch jitter.
  - **Reduced motion:** the card is there at once (`arrive_land_at()` = 0), so each cue starts from its hit: summon
    from its thump, card_play from its snap, card_set from its thud.
  - The B5 ghost takes the same sound path and now lands at the same time.
- **Hypnotise / control move (owner, 7 Dec: other effects wait for it):** FxPlayer holds the batch for
  `FxControlMove.length_for()`. That is 1.61 s, or 0.4 s for the calm variant, and is scaled like every hold.
  - The move no longer advances the batch clock by 0.2 s, because the hold covers it.
  - A unit sent to Spent on its return (the swirl) keeps its old 0.2 s step.
  - Several moves in one batch now play one after another.
- **`turn`** (with the turn banner) and **`victory_big`** (at the start of the game-end look): checked. Both strike
  on their first sample, and neither timing depends on the file's length. No change.

## Turn back, and `power_play` (owner, later on 7 Dec)

- **`turn`:** the 0.8.9 bronze bell again (b4, 1.94 s, -14.5 LUFS).
  - `legion/assets/audio/sfx/turn.wav` is the staging `turn/current.wav` copied back byte for byte. Its SHA-256
    `16d664d1...ee3d` matches the file in HEAD, and `test_sfx_set.py` pins it.
  - Its selection entry is back to its pre-7-Dec text. Its cue-sheet entry and design-table row never changed, or
    are restored.
- **`power_play` (new cue):** the flourish installed as `turn` earlier that day. The mastered file was copied before
  `turn` was restored: 0.918 s, stereo, -14.50 LUFS, true peak -8.5.
  - It is in the notice tier, and its selection entry (`../timing-1207/turn/take3.mp3`) re-masters to the same
    bytes.
  - It is in `Sfx.NAMES`, the cue sheet, the selection and the design table. The SFX README and credits name no
    cues and count none, so they are unchanged.
- **When it plays:** only when a Power is played (the "play" fx in zone "power").
  - `card_play` sounds as before, its 0.10 s hit on the 0.22 s landing.
  - `power_play` starts as soon as `card_play` has finished: card_play's start, plus its file length
    (`Sfx.length_of`, 0.201 s), less any part the cue skipped. This is on the same time scale, through the 4th,
    in-effect field of the plan.
  - At normal speed it starts 0.12 + 0.201 = 0.32 s after the card starts its flight. With fast animations
    (card_play starts at 0.01 s) it starts at 0.21 s. Under reduced motion card_play starts from its hit, so
    power_play starts 0.10 s later.
  - A backrow set (`card_set`) and a unit played face up get nothing extra.

## Before and after layered (owner, later on 7 Dec)

The owner asked to hear the previous file and the new take together in `fusion_vortex` and `coin_flip`, like
`charge`, and to check that the old layer is really heard in `charge` and `transform_burst`.

- **Method:** each layer is matched to the main take's loudest 100 ms before the sum. Its level in the final file is
  then measured by running each layer alone through the mix's own linear chain (high-pass, trim, gain ramp, fades,
  gain). No limiter acts on any of these four mixes, so the chain is linear.

| Cue | New take in the file | Old file in the file | Alignment |
|---|---|---|---|
| `charge` | -14.90 LUFS (build 0.6-1.07 s: -14.90) | -16.00 (build: -16.17) | crests together (layer 0.10 s in, +7.96 dB) |
| `transform_burst` | -12.74 (the hit, 0-0.15 s: -12.74; bloom 0.15-0.8 s: -14.36; tail: -48.6) | -12.68 (hit: -20.9; bloom: -12.68; tail 0.8-2.4 s: -19.1) | both from their hits at 0 (+3.63 dB) |
| `fusion_vortex` | -15.67 (build 0.3-0.965 s: -15.68) | -15.34 (build: -15.35) | crests together (layer 0.961 s in, +8.28 dB) |
| `coin_flip` | -19.01 (ping 0-0.35 s: -19.01; spin 0.35-1.7 s: -19.22) | -18.99 (ping: -18.99; after: -41.4) | both from 0 (+5.61 dB) |

- **`charge` and `transform_burst` are unchanged.** The old layer in `charge` is 1.1 LU under the new one.
  In `transform_burst` the two are level overall: the new take carries the hit, and the old file carries the bloom
  (1.7 LU over the new take) and the whole tail. Neither old layer is more than 3 LU under or masked, so neither mix
  was rebalanced.
- **`fusion_vortex`:**
  - The old file's crest (0.539 s, the tool's envelope and the symmetric 50 ms window agree) meets take7's 1.50 s
    crest, so the layer goes in at 0.961 s, raised 8.28 dB (-4.22 against -12.50).
  - The louder sum raises the -40 dB onset threshold, so the trimmed start moves from 0.43 to 0.535 s in the take.
    `align` becomes **0.965** (1.50 - 0.535) so the crest and let-go stay at 1.50 s in the take. With the old 1.07
    the let-go would have fallen at 1.605 s, after take7's abrupt end at 1.60 s.
  - The mastered crest moves to **0.93 s** (loudest 50 ms; 0.931), so `CHARGE_PEAK["fusion"]` is now 0.93.
- **`coin_flip`:** the old flick ping and the new spin both start at 0, the old one raised 5.61 dB (-10.39 against
  -16.00). The layer is also cut at 1.70 s, so the sum ends by the landing without the longer capped fade. The wobble
  over 0.4-1.6 s is unchanged (15.8 Hz, depth 0.71 in the mix and in the spin-only file).
- **Comparison page:** `fusion_vortex.wav` and `coin_flip.wav` are copied over
  `production/audio-staging/timing-1207/before-after/<cue>_after.wav`. The `charge` and `transform_burst` after-files
  already match the game files.

## Tool

`tools/sfx_master.py`:
- `master` normalises the take path, so a selection entry can point at `../timing-1207/<cue>/takeN.mp3` without a
  `production/audio-staging/<cue>/` folder. It also creates that folder for `master.json`.
- The new `"crest"` selection key sets a build-up's crest time (see Risers).
- `coin_flip` uses the existing `"to"` key, on the main take and on its layer.

## Tests

- `tools/tests/test_sfx_set.py`: 12/12 pass. New: `turn.wav` is the 0.8.9 bell, by SHA-256, and byte for byte against
  the staging `current.wav` when it is present.
- Godot: the 42 suites that touch Sfx, the fx set pieces, control moves or card_play / card_set, 460/460 pass.
  They include `fx_av_sync_test`, `fx_set_piece_timing_test`, `fx_f04_test`, `fx_k1_spotlight_sound_test` and
  `hud_feedback_2026_12_07_test`.
- **New tests in `fx_av_sync_test`:**
  - the lethal impact constant matches the measured visual impact (1.50 s);
  - the charge crest lands on the impact at normal and fast speed;
  - both crest constants fall inside their files;
  - the spell crest lands on the spotlight landing at every speed, and the Trap starts on it;
  - the coin spin fills the spin and ends by the landing;
  - a summoned card and the B5 ghost land at `arrive_land_at()` (measured on their tweens);
  - each arrival hit (summon on the card and on the ghost, card_play, card_set) lands on the landing in the batch
    plan, at normal and fast speed and in reduced motion. With the offset removed, or "play" left out, this test
    failed, as it should;
  - each hit falls inside its file, and summon's is the owner's 0.18 s;
  - the effects after a control move wait `length_for()` (normal, fast, reduced; 1.61 s and 0.4 s). Without the
    hold this test failed, as it should;
  - a Power's play schedules `card_play`, then `power_play` as soon as it has finished (normal, fast, reduced);
  - a backrow set and a unit play get no flourish.
  - Both power_play tests failed under the matching mutation (the flourish on every play, or on none), as they
    should.
- **Updated pins:**
  - `hud_feedback_2026_12_07_test`: the Fusion charge delay is now 1.45 - 0.93.
  - `fx_f04_test`: the lethal sequence length uses the named constants.
  - `fx_k1_spotlight_sound_test`: the recorder takes the new `play_sfx` argument. The "nothing before the card
    lands" check now queues the Trap first, because a Spell's cue now starts during the fly-in.
