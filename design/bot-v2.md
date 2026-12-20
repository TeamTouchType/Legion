# Bot v2: planning, memory, possible worlds (owner, 8 Dec 2026)

> Superseded in part by [bot-v4.md](bot-v4.md) (19 Dec 2026): plans now race in possible worlds, the bot builds decks
> on what won its own games, and there are four difficulty levels. The weights `worlds`, `replan_worlds`,
> `blend`, `risk` and `score_cap` below are gone.

Owner's brief: "build a way for it to plan moves ahead ... give it knowledge of opponent's cards it's
seen ... the bot should always know its whole deck ... only know the cards of your opponent's it's
already seen ... be aware of the current opponent field context, what your opponent is likely to do on
their turn, what their traps could be ... in a series it should remember your deck like an opponent
would ... I want an oppressive bot that we can then tone down later." Machine-learned card ratings are
left for later (owner's decision).

## What the bot knows (fairness)

| It knows | It never knows |
|---|---|
| Its own Hand, Spent, Exhaust, Extra Deck and the contents of its Draw | The order of its own Draw |
| Everything on the Field, face-up cards, revealed cards | The opponent's Hand, Draw order, face-down cards |
| Every card of the opponent's it has seen this game (`MatchEngine.seen` / `seen_ever`): on the Field, resolving, face up or revealed, and where it went if that was public (Spent, Hand) | A seen card's place once it is shuffled back into the Draw |
| The opponent's cards it saw in earlier games of the series (`Series.seen_cards`, saved with the series) | The opponent's real deck list or draft picks |

The bot thinks on `BotBrain.belief()`: a copy of the match in which every card it may not see is an
effectless stand-in marked `hidden` (its upgrades cleared too). Everything else is built from that copy,
so a hidden card's identity cannot leak. Test: `bot_v2_test.gd`
`test_the_opponents_hidden_cards_never_change_the_bots_decision`.

## How it plays its turn (`BotPlanner`)

1. **Propose plans.** The line the L27 one-move search would play for the rest of the turn is always one
   candidate. Then a beam search over its whole turn: every legal move (and moving on) from the
   position now, each resolved with its own choices, scored with `BotBrain.evaluate` (the L27 position
   score with its battle forecast). The best `BEAM` positions of each phase are kept at each step, up to
   `MAX_STEPS` moves, so plans of any length are found (fetch a card from the Draw then play it,
   sacrifice then summon, buff then attack, the best attack order).
2. **Test plans in possible worlds** (`BotWorlds`). The best `PLANS` complete plans are played out in
   `WORLDS` possible worlds each. A world fills the opponent's unseen cards:
   - first with cards it knows they own but cannot place (seen this game or earlier in the series),
   - then cards like the ones it has seen (the same card, the same Race or Type, their basic unit),
   - rarely any other card;
   - a face-down card becomes a Spell or Trap (the Traps it has seen first) and **their Traps fire**.
   In each world the plan is replayed, then the opponent's whole next turn is played through the real
   rules by a quick stand-in brain (summons, spells, effects, attacks, Trap responses), and the position
   its next turn starts from is scored. A plan's value is the mean over the worlds pulled towards the
   worst world (`RISK`), so it plays around likely Traps and does not walk into a likely lethal reply.
3. **Play the plan** one move at a time, with the choices it recorded (zones, targets, materials), while
   the position is the one it predicted. Anything unexpected (a Trap, a random effect, a draw) makes it
   plan again.

During the opponent's turn, each answer to a Trap response prompt is tested the same way (the rest of
their turn played out in possible worlds).

Thinking runs on a worker thread; the time spent counts towards the pause before each move.

## Deck building (`BotDrafter`, `BotDeckScore`, `BotSynergy`)

Split out of BotBrain. Everything is read from the card data and rule text, never by card id, so it
follows card changes:

- **Card profiles** (`BotSynergy`): value when played, AP cost and AP it gives back, the Races / Types /
  card kinds it cares about, what it supplies (Runes, Burn, Nimble, sacrifice fodder), Fusion material
  requirements and enablers, Arcane Rune needs, Spirit cost, named-card references, deck conditions,
  and what it answers or fears.
- **Deck score** (`BotDeckScore`): the best turn sampled 4-card hands can pay for with 2 AP (plus a
  sacrifice), the Extra Deck's value times the chance its route is open, synergy, unit count, answers to
  the opponent's seen cards, and upgrades weighted by how often the copy is played.
- **Draft**: it opens every category (as a player can on the draft screen) and takes the best card
  across all open offers for the deck so far; then the bonus card and the basic unit's Type and Race
  together.
- **Starter deck**: the best-scoring Structure deck (J24 kept: it waits when the player chooses).
- **Rewards**: every affordable reward scored, the whole budget planned; Add / Draft offers valued by
  their expected best card. Upgrades chosen per card.
- **Memory**: rewards answer what it has seen of the opponent (`Series.seen_cards[me]` only).

## Tuning knobs (to tone it down later)

Every weight and budget is in `legion/data/bot_config.json`; `src/ai/bot_weights.gd` says what each one means. The ones
that set how strong the bot is:

| Knob | Default | Effect |
|---|---|---|
| `deep` | true | false: the L27 one-move search (no plans, no worlds) |
| `beam` | 3 | positions kept per phase per step |
| `max_steps` | 12 | longest plan |
| `greedy` | true | also test the one-move search's line |
| `plans` | 4 | beam plans tested in worlds (`replan_plans` when planning again mid-turn) |
| `worlds` | 8 | worlds per plan (`replan_worlds` when planning again mid-turn) |
| `blend` | 0.5 | weight of the world test against the beam score |
| `risk` | 0.1 | 0 = average world, 1 = worst world |
| `move_cost` | 0.4 | cost per move: no pointless moves on a tie |
| `plan_sims` | 1500 | search budget per plan (copies of the match) |
| `time_cap_ms` | 10000 | longest one decision may think (owner, 8 Dec: up to 10 s is fine) |
| section `worlds` | | how strongly it expects cards it has seen; the deck shape it assumes |
| sections `decks`, `cards` | | deck building |

All can be set in the arenas with `--tune=K=V` (`BotWeights.tune`).

## Measuring

`tests/perf/bot_arena.gd -- --a=new --b=v1` plays the new bot against the frozen bot of 8 Dec 2026
(`tests/perf/bot_baseline_v1/`), Structure and random draft decks, both seats, 32 games per seed;
`tests/perf/draft_arena.gd` compares drafters with the same play brain on both sides.
`tests/perf/bot_speed_probe.gd` times the building blocks (a copy of the match ~0.08 ms, a tried move
~0.6 ms).

| Run (8 Dec 2026) | Games | New bot wins | Decision time |
|---|---|---|---|
| Play: final defaults (8 worlds) | 256 | **60.5%** | median <1 ms (it follows its plan), 95% under ~2.7 s, cap 10 s |
| Play: same with 4 worlds | 256 | 59.4% | 95% under ~1.8 s |
| Play: 4 worlds without the one-move line | 256 | 56.2% | |
| Play: beam search alone, no worlds | 128 | 46.9% | |
| Play: planner off (`DEEP=0`) | 470 decisions | identical to v1 | |
| Draft: new drafter vs v1 drafter (v1 play both sides) | 448 series | **78.1%** of series | ~0.1-0.7 s between games |

The play bot's lead over v1 (about 60%) is the same size as v1's lead over the bot before it (L27).
The world test is what makes it stronger; the beam search alone proposes worse plans than the tuned
one-move search, which is why that line is always a candidate. The two together (deck building and
play) were not measured as one number.

## Known limits

- Card effects are valued by the deck scorer from rule-text patterns, so some cards are over- or
  under-rated (Elemental Mastery gets almost nothing).
- In starter mode it always takes the top-scoring Structure deck (World Dragon's Dimension today).
- A dropped plan (a Trap, a random effect, a draw) costs a smaller re-plan; positions with very
  expensive effect chains hit the 10 s cap.
- Three card-specific rules remain in BotBrain.choose (always Transform, Man's Best Friend's guard,
  Auspicious Premonition's declared name).
