extends RefCounted
## Whole bot-vs-bot series on mixed custom decks (every card category, Extra Deck methods included), for the tests
## that check every bot command is legal.


## Deterministic mixed deck: `n_main` Main Deck cards and `n_extra` Extra Deck cards drawn from
## the whole database with a seeded generator.
static func mixed_deck(seed_value: int, n_main: int, n_extra: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var main := []
	var extra := []
	for df in CardDB.all():
		var id: int = int(df["id"])
		if CardDB.is_extra_category(df["category"]):
			extra.append(id)
		else:
			main.append(id)
	var out := []
	for i in n_main:
		out.append(main[rng.randi_range(0, main.size() - 1)])
	for i in n_extra:
		out.append(extra[rng.randi_range(0, extra.size() - 1)])
	return out


## Plays a whole series between two bots. Returns {refused, steps, stage}.
static func bot_series(seed_value: int, best_of: int) -> Dictionary:
	var s := Series.new()
	s.setup({"seed": seed_value, "best_of": best_of, "deck_mode": "starter"})
	var bots := [BotBrain.new(0, seed_value * 3 + 1), BotBrain.new(1, seed_value * 3 + 2)]
	var refused := []
	for p in 2:
		var e := s.submit(p, {"t": "custom_deck", "name": "probe", "cards": mixed_deck(seed_value * 10 + p, 36, 12)})
		if e != "":
			refused.append("deck: " + e)
	var steps := 0
	var specials := {}
	var turns := []
	var last_game: MatchEngine = null
	while s.stage != Series.STAGE_OVER and steps < 6000:
		steps += 1
		if s.game != null and s.game != last_game:
			if last_game != null:
				turns.append(last_game.turn)
			last_game = s.game
		var acted := false
		for p in 2:
			var cmd: Dictionary = bots[p].series_command(s) if s.stage != Series.STAGE_GAME else bots[p].decide(s.game)
			if cmd.is_empty():
				continue
			if s.stage == Series.STAGE_GAME and String(cmd.get("t", "")) in ["arcane", "spirit", "ability", "cast", "activate_set"]:
				specials[cmd["t"]] = int(specials.get(cmd["t"], 0)) + 1
			var err := s.submit(p, cmd)
			if err != "":
				refused.append("seed %d %s -> %s" % [seed_value, cmd, err])
				s.submit(p, {"t": "next_phase"} if s.stage == Series.STAGE_GAME and s.game.pending.is_empty() else {"t": "concede"})
			acted = true
			break
		if not acted:
			refused.append("seed %d stalled at stage %s pending %s" % [seed_value, s.stage, s.game.pending if s.game != null else {}])
			break
	if last_game != null:
		turns.append(last_game.turn)
	print("probe seed %d: steps %d turns %s commands %s" % [seed_value, steps, turns, specials])
	return {"refused": refused, "steps": steps, "stage": s.stage}
