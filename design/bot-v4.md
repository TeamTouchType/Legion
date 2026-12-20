# Bot v4: decks built on what wins, plans raced in possible worlds, four levels (owner, 19 Dec 2026)

Owner: "investigate the bot, inspect how its making its decisions, and then come up with a plan on how we could make it
even smarter", then "yes please build all improvements", then "We could have an expert version of the bot who knows the
facedown/hand/deck cards".

Builds on [bot-v2.md](bot-v2.md): the belief copy, the beam search, the remembered cards and the deck building there still
hold. Its step "Test plans in possible worlds" (the opponent's next turn in 8 worlds, then a score) is replaced by the race.

**In short:** the clear gain is in deck building. With the same deck, Hard plays about as well as v3. Expert, which also knows every card and looks 4 turns ahead, beats Hard 55% of the time.

## What the study of v3 (0.8.27) found

63 real turns from 30 bot games, every candidate plan played to the end 16 times:

| Way of choosing among its plans | Chance to win, per turn, against what it chose |
|---|---|
| play each to the end 8 times, take the best | +4.5 points (± 1.9) |
| 4 times | +3.8 (± 1.8) |
| read the score as a chance to win | +1.5 (± 1.4) |
| score after 2 or 3 turns instead of 1 | none (-1 ± 1.3) |

Also: in 78 of 124 turns the four best plans were one or two ideas in another order; every Trap was worth 3 points to it
and every Power 6; in a lost position every plan scored the same.

**The study misled.** It judged the plans by the same playouts that chose them, against the same quick stand-in. In real
games against v3 (`tests/perf/bot_arena.gd`) the fair bot gained nothing from it:

| Fair bot's setting | Games | Wins against v3 |
|---|---|---|
| no race at all | 200 | 48.0% ± 3.5 |
| `playout_turns` 10, `prior_playouts` 2 | 400 | 49.2% ± 2.5 |
| the same, `prior_playouts` 10 | 200, then 400 new games | 55.0% ± 3.5, then 51.0% ± 2.5 |
| the same, `prior_playouts` 40 | 200, then 400 new games | 56.0% ± 3.5, then 49.8% ± 2.5 |
| `playout_turns` 2 | 200 | 50.5% ± 3.5 |
| **`playout_turns` 1 (Hard)** | 200 | 52.0% ± 3.5 |

The best of several settings looks better than it is: the 55% and 56% were luck, and only new games showed it. A change to
the bot's play counts only when it wins new games against the last bot.

## How it decides now

1. **Propose** (`BotPlanner`). As before; then at most `per_idea` plans of the same idea (the same cards played), plus the
   best of `other_ideas` other ideas.
2. **Race** (`BotRace`, `BotPlayout`). Every plan is played on a few times in possible worlds for `playout_turns` turns
   (Hard: the opponent's next turn, as v3 did; Expert: 4), both sides by quick stand-ins through the real rules; the
   weaker plans drop out and the rest get more playouts (`race_keep`, `race_plays`). Every plan of a round meets the same worlds. Playouts run on up to `threads` cores; the
   result is the same on one or four. The position score counts as `prior_playouts` playouts.
3. **Rules on top.** A losing trade must win `trade_margin_win` more often than the best plan without one. A plan that does
   the same as another but leaves cards unplayed must win `idle_margin` more often. Plans that win equally often are told
   apart by the position score (`score_tiebreak`).
4. **Trap prompts** in the opponent's turn: the answers race the same way.

## Reading face-down cards (`BotReads`)

Before each move the bot asks the rules, on its belief copy, which Traps would have been offered to the opponent had each
face-down card been one of them. A card still lying there afterwards is `missed_trap` (0.4) times as likely to be each of
those. Only public information is used.

## What it learned (`BotLessons`, `data/bot_lessons.json`)

11,910 quick games between random and Structure decks (`tests/perf/bot_lessons.gd`), fitted by `tools/fit_bot_lessons.py`:

- **board**: what each unit, Power and set card and a few plain facts add to the position score. On games it did not see,
  telling the winner from the position went from AUC 0.763 to 0.829.
- **deck**: how much a copy of each card helps a deck win.

The board lessons only judge who is winning when a playout stops early. Choosing single moves by them made the quick bot
**worse** (36-52% of 960 games in each of seven variants), so the hand-written score still picks moves.

Make them again after a card update: play the games (`bot_lessons.gd`, about 20 minutes on 12 cores for 12,000), then
run the fit; its report is on games it did not see.

## Levels (`BotWeights.for_level`, `data/bot_config.json` "levels")

| Level | How it plays | Config |
|---|---|---|
| Easy | one move at a time, large random error | `deep` false, `two_step` 0, `jitter` 25 |
| Normal | one move at a time, smaller random error | `deep` false, `two_step` 0, `jitter` 12 |
| Hard | whole turns, raced over the opponent's next turn | the file's defaults |
| Expert | as Hard, 4 turns ahead, and knows every card | `sees_all`, `playout_turns` 4, `prior_playouts` 0.5 |

Expert knows the opponent's face-down cards and the order of both Draws (owner, 20 Dec: "the expert bot can know draw
order too"). Hands are discarded at the end of a turn, so on its own turn the opponent's "hand" is the top of their Draw.
All levels build decks the same way and have the same gems. Campaign enemies play at Hard (`BotPlayer.CAMPAIGN_LEVEL`).

## Results

Same decks for both sides, each pairing played from both seats (`tests/perf/bot_arena.gd`); ± is one standard error.

| Match | Games | Wins |
|---|---|---|
| Easy against v3 | 96 | 26.0% ± 4.5 |
| Normal against v3 | 200 | 41.0% ± 3.5 |
| Hard against v3 | 400 | 51.5% ± 2.5 |
| **Expert against Hard** (new games, after the Trap fix) | 600 | **55.2% ± 2.0** |
| **v4's drafted deck against v3's**, same player on both | 288 series | **83.7% ± 2.2** |

Thinking time per decision, 12 games on a quiet machine (cap 10 s): Expert mean 0.2 s, 95% under 2.2–2.7 s, longest 7.0 s;
Hard mean 0.1 s, 95% under 0.9 s, longest 4.2 s.

### What knowing the cards is worth

Quick one-move games, 960 each, the bot that knows against the same bot that doesn't (± 1.6):

| Knows | Wins |
|---|---|
| nothing (check) | 49.2% |
| everything | 52.1% |
| face-down cards only | 49.8% |
| the opponent's next unit only | 50.7% |
| its own next cards only | 49.4% |

So the knowledge alone is worth little; Expert must also look further ahead to use it.

**A fault found on the way (20 Dec).** At first Expert planned as if the opponent's face-down Traps never fired: the
Trap's answer was given after Traps had been switched off, so it never took effect (it could attack straight into a
Sorcerer's Forcefield it knew about, and a few games hit script errors). Fixed in `BotBrain._worst_trap`, with the test
`test_only_the_expert_foresees_the_trap_it_attacks_into`. Before the fix Expert won 53–55% of 200-game runs (2, 4 and 10
turns ahead) but only **50.2% ± 2.0** of 600 new games, so it was not kept. The rows "everything" and "face-down cards
only" above are the replays after the fix (before: 52.0% and 48.8%); the other rows never saw Traps and are unchanged.
Hard never reads face-down cards, so the fault did not touch it (replayed games gave identical results).
