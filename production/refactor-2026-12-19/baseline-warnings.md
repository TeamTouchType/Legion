# Script warnings before the refactor

Counted with `tools/check_scripts.py --warnings` (Godot 4.7.2, every script warning on except `inferred_declaration`, which
flags our own `:=` style). Each cell is release 0.8.26 -> the working tree on 19 Dec 2026, 05:17, while the network and test
refactors were under way. "Shipped" is `src` without `src/dev`. The test columns include the files of this safety net.

What changed since: `python3 -I tools/check_scripts.py --warnings --compare production/refactor-2026-12-19/baseline/warnings_2026-12-19.json`

Does not compile, in both: `src/dev/eog_shots.gd:341` (invalid cast from GiltPanel to HousePanel).

| Warning | Shipped | src/dev | tests |
|---|---|---|---|
| unsafe_call_argument | 7849 -> 7917 | 1652 -> 1655 | 6598 -> 6798 |
| untyped_declaration | 3432 -> 3434 | 1424 -> 1439 | 3908 -> 4139 |
| return_value_discarded | 2884 -> 2910 | 1335 -> 1340 | 23873 -> 24406 |
| unsafe_method_access | 1660 -> 1656 | 859 -> 869 | 1304 -> 1366 |
| unsafe_cast | 553 -> 556 | 298 -> 299 | 741 -> 751 |
| unsafe_property_access | 126 | 756 -> 767 | 285 -> 286 |
| shadowed_variable_base_class | 78 | 75 | 150 -> 182 |
| integer_division | 64 -> 65 | 19 | 42 |
| unused_parameter | 51 | 0 | 60 |
| shadowed_global_identifier | 34 | 8 | 41 |
| shadowed_variable | 31 -> 32 | 14 | 0 |
| missing_await | 30 -> 29 | 38 | 5 |
| incompatible_ternary | 12 | 28 | 5 |
| unused_signal | 7 -> 12 | 0 | 0 |
| confusable_local_declaration | 8 | 3 | 13 -> 14 |
| unused_variable | 9 -> 8 | 12 | 9 |
| int_as_enum_without_cast | 5 | 11 | 6 |
| narrowing_conversion | 2 | 0 | 0 |
| unused_private_class_variable | 2 | 1 | 0 |
| redundant_await | 0 | 0 | 6 -> 22 |
| standalone_ternary | 0 | 1 | 2 |
| static_called_on_instance | 0 | 1 | 2 |

## Per folder

The five rarer kinds worth reading one by one as possible bugs have their own columns.

| Folder | All | missing_await | integer_division | shadowed (any) | unused (any) | incompatible_ternary |
|---|---|---|---|---|---|---|
| src/ai | 1058 | 0 | 5 | 2 | 2 | 0 |
| src/core | 3719 -> 3717 | 0 | 7 | 27 | 37 | 4 |
| src/dev | 6535 -> 6580 | 38 | 19 | 97 | 13 | 28 |
| src/net | 451 -> 538 | 5 | 1 -> 2 | 5 -> 6 | 3 -> 7 | 0 |
| src/stats | 767 | 0 | 13 | 4 | 0 | 0 |
| src/telemetry | 489 | 0 | 0 | 0 | 0 | 0 |
| src/tutorial | 397 | 0 | 0 | 1 | 1 | 0 |
| src/ui | 623 -> 618 | 7 -> 6 | 1 | 5 | 4 | 0 |
| src/ui/audio | 75 | 0 | 0 | 13 | 0 | 0 |
| src/ui/board | 336 | 0 | 2 | 7 | 1 | 0 |
| src/ui/campaign | 300 | 2 | 0 | 3 | 0 | 0 |
| src/ui/card | 668 | 0 | 3 | 4 | 5 | 1 |
| src/ui/collection | 1175 | 0 | 4 | 3 | 1 | 0 |
| src/ui/cursor | 43 | 0 | 0 | 0 | 0 | 0 |
| src/ui/field | 41 | 0 | 0 | 2 | 0 | 0 |
| src/ui/fx | 1309 | 0 | 8 | 16 | 5 | 0 |
| src/ui/game | 2702 | 10 | 10 | 16 | 2 | 4 |
| src/ui/gilt | 269 | 0 | 0 | 2 | 0 | 0 |
| src/ui/inspect | 270 | 0 | 0 | 7 | 0 | 0 |
| src/ui/menu | 895 -> 915 | 5 | 2 | 5 | 1 | 1 |
| src/ui/series | 189 | 0 | 1 | 2 | 3 | 0 |
| src/ui/widgets | 1061 | 1 | 7 | 19 | 4 | 2 |
| tests | 12 | 0 | 0 | 0 | 0 | 0 |
| tests/cards | 554 | 0 | 0 | 2 | 0 | 0 |
| tests/helpers | 62 -> 75 | 0 | 0 | 0 | 0 | 0 |
| tests/integration | 7109 -> 7430 | 0 | 20 | 36 -> 37 | 61 | 0 |
| tests/perf | 1277 | 4 | 13 | 4 | 3 | 4 |
| tests/steam | 35 | 0 | 0 | 0 | 0 | 0 |
| tests/tools | 66 | 0 | 0 | 0 | 0 | 0 |
| tests/unit | 27682 -> 28434 | 1 | 8 | 149 -> 180 | 5 | 1 |
| tests/visual | 253 | 0 | 1 | 0 | 0 | 0 |
