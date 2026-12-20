# Baselines of release 0.8.26

Made on the frozen copy of 0.8.26 before the refactor. The same commands on the changed code must give the same lines.
Run them on a copy of the project if someone is editing it, always with HOME set to an empty folder.

| File | Made with | Lines |
|---|---|---|
| `behaviour_fingerprint_0.8.26.txt` | `tests/perf/behaviour_fingerprint.gd` | 240 random games, 25 bot games, 20 series, 12 campaign maps, the cards |
| `behaviour_fingerprint_saves_0.8.26.txt` | `tests/perf/behaviour_fingerprint_saves.gd` | 12 saved series, 8 saved runs, 12 games asking the bot, 2 coverage lines |
| `warnings_0.8.26.json`, `warnings_2026-12-19.json` | `tools/check_scripts.py --warnings --json` | see `../baseline-warnings.md` |

Both text files are sorted with `sort -V`.

## Comparing

```zsh
G=/Applications/Godot.app/Contents/MacOS/Godot; P=<project>; O=<empty folder>
one() { mkdir -p $O/h$1; HOME=$O/h$1 $G --headless --path $P -s res://tests/perf/$2.gd -- ${@:3} --out=$O/$1.txt > $O/$1.log 2>&1 }

# the rules: five processes
for f in 0 48 96 144 192; do one r$f behaviour_fingerprint --from=$f --games=48 --bots=5 --series=4 & done; wait
cat $O/r*.txt | sort -V | diff production/refactor-2026-12-19/baseline/behaviour_fingerprint_0.8.26.txt -

# saves, the bot in mid-game, coverage: six processes
one a behaviour_fingerprint_saves --from=0 --series=3 --runs=2 --bots=3 --coverage=0 &
one b behaviour_fingerprint_saves --from=3 --series=3 --runs=0 --bots=3 &
one c behaviour_fingerprint_saves --from=6 --series=3 --runs=0 --bots=3 &
one d behaviour_fingerprint_saves --from=9 --series=3 --runs=0 --bots=3 &
one e behaviour_fingerprint_saves --from=0 --series=0 --runs=0 --bots=0 --coverage=240 &
one f behaviour_fingerprint_saves --from=2 --series=0 --runs=6 --bots=0 & wait
cat $O/{a,b,c,d,e,f}.txt | sort -V | diff production/refactor-2026-12-19/baseline/behaviour_fingerprint_saves_0.8.26.txt -
```

Godot answers 0 even when the script does not exist: look for the `FINGERPRINT` line in each log.

## Reading a difference

- `saved_series` / `saved_run` ending in `DIFFERS` instead of `same`: a save lost something. With `same` and another hash,
  the play itself or the content of the save changed.
- `bot_mid`: the bot decides differently (or the random game before it went differently: then `random` lines differ too).
- `coverage`: the cards the random games of both scripts never held, and the ops they never ran. The fingerprints say
  nothing about those; the card tests do. An op renamed on purpose shows up here only if it is on the list.
