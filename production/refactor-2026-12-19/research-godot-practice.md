# How well-built Godot 4 projects are structured and maintained

Research of 19 December 2026, to guide a behaviour-preserving refactor of a Godot 4.7.2 GDScript game. Links go to the 4.7 docs where a versioned page exists.

**Evidence grades**

| Grade | Meaning |
|---|---|
| A | Official documentation, engine source, or release notes |
| M | Measured on 19 December 2026 with Godot 4.7.2 on this Mac: a small test project, or a scratch copy of the frozen 0.8.26 code |
| B | Several independent projects or a widely used tool agree |
| C | One author's opinion, or an inference made here; used only where it fits the facts |

Each rule gives: the rule, **Why**, **Evidence**, **Check** (how to test it mechanically).

## 0. What was measured on this project

All scripts in `src` and `tests` were loaded with every GDScript warning set to "warn". The whole pass takes a few seconds. Counts are for shipped code, which is `src` without `src/dev`; they come from matching message text, so read them as close, not exact.

| Warning | Engine default | Count |
|---|---|---|
| unsafe_call_argument | off | 6,977 |
| untyped_declaration | off | about 3,400 |
| return_value_discarded | off | 2,884 |
| unsafe_method_access | off | 1,487 |
| unsafe_cast | off | 528 |
| unsafe_property_access | off | 119 |
| shadowed_variable_base_class | on | 78 |
| integer_division | on | 61 |
| unused_parameter | on | 51 |
| shadowed_global_identifier | on | 34 |
| shadowed_variable | on | 31 |
| missing_await | off | 30 |
| incompatible_ternary | on | 12 |
| unused_variable | on | 9 |
| confusable_local_declaration | on | 8 |
| unused_signal | on | 7 |
| unused_private_class_variable, narrowing_conversion | on | 2 each |

Other facts found on the way:

- `src/dev/eog_shots.gd:341` does not compile: `Invalid cast. Cannot convert from "GiltPanel" to "HousePanel"`. Nothing reports it today.
- `src/dev` holds 231 scripts (38,197 lines), and the export presets do not exclude it, so it ships. `src/ui/main.gd` loads those drivers by path from command-line flags. The playtest and dev builds come from one export.
- `src/core` and `src/net` use `PlayerProfile` (in `src/ui/gilt`); `src/net` also uses `Customisation`; `src/ai/bot_player.gd` uses `GameScreen` and `UIStyle`. These dependencies point the wrong way.
- 5 `.uid` files in `src/dev` have no script.
- 314 `static var` declarations in 95 shipped files; about 100 places read another object's `_private` member (regex count).
- 25 shipped files exceed 1,000 lines; 10,217 shipped lines exceed 100 characters; about 2,500 comment lines carry a date or an owner note.

## 1. Project and folder structure

**1.1 Use snake_case for every file and folder, and PascalCase for node names.**
- Why: Windows and macOS usually ignore case and the exported pack does not, so a wrong-case path works in the editor and fails in the build.
- Evidence: A, [project organization](https://docs.godotengine.org/en/4.7/tutorials/best_practices/project_organization.html).
- Check: `git ls-files | grep '[A-Z]'` on code and asset folders; compare each `res://` string with the exact file name.

**1.2 Group by feature inside a layer, and keep code that changes together in one folder.**
- Why: the docs recommend keeping assets close to what uses them. For a code-built UI, the equivalent is one folder per screen or widget family, which `src/ui/<area>` already does. Keeping all source under `src/` is a matter of taste, and common.
- Evidence: A for grouping ([project organization](https://docs.godotengine.org/en/4.7/tutorials/best_practices/project_organization.html)); C for `src/` ([architecture advice](https://github.com/abmarnie/godot-architecture-organization-advice)). Pixelorama, a large code-heavy Godot app, also keeps its code in `src/` ([repository](https://github.com/Orama-Interactive/Pixelorama)).
- Check: list files used only by one other folder; those are candidates to move.

**1.3 Let dependencies point one way: rules know nothing of UI, UI reads rules, nothing shipped depends on dev tools.**
- Why: GDQuest's write-up of a studio structure uses the rule that no code should depend on code it does not need to know about: UI displays data from systems and holds no game logic, and sandbox folders stay out of builds with no outside references to them. The docs give the same reason in general terms: loose coupling and single-purpose classes.
- Evidence: B, [modular architecture](https://www.gdquest.com/library/modular_game_architecture/) (one studio) plus A, [scene organization](https://docs.godotengine.org/en/4.7/tutorials/best_practices/scene_organization.html).
- Check: a script that collects every `class_name` per layer and greps for it in lower layers, with an allow-list that may only shrink. [gdkit](https://github.com/cafecito-games/gdkit) offers layer checks, but it is a very new project with almost no users.

**1.4 Keep third-party code in `addons/`, unmodified.**
- Why: it stays easy to identify and replace, and warnings are off there by default.
- Evidence: A, [project organization](https://docs.godotengine.org/en/4.7/tutorials/best_practices/project_organization.html) and [directory_rules](https://docs.godotengine.org/en/4.7/classes/class_projectsettings.html).
- Check: diff each addon against its released version.

**1.5 Keep tests and dev tools out of exports with `exclude_filter`, and verify the pack itself.**
- Why: "Export all resources" exports everything that no filter removes. In a test, `exclude_filter="dev/*"` removed the scripts and also left their `class_name` entries out of the exported class list. A shipped script that names an excluded class would then fail to compile, so dev code must be loaded by path, behind `ResourceLoader.exists()`.
- Evidence: A, [exporting projects](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_projects.html); M for the pack contents.
- Check: `--export-pack` to a zip and list it. `tools/export_all.py` already looks for leaked paths; add `src/dev/` to that list if the owner agrees.
- Caution: excluding `src/dev` removes the driver flags from exported dev builds. That is a behaviour change, so the owner decides.

**1.6 Do not use `.gdignore` on a folder of scripts you still run.**
- Why: `load()` and `preload()` cannot reach files in an ignored folder. It suits art sources, not test or dev scripts.
- Evidence: A, [project organization](https://docs.godotengine.org/en/4.7/tutorials/best_practices/project_organization.html).
- Check: no `.gd` file that another script loads lives under a `.gdignore` folder.

**1.7 Commit `.uid` files, and move or delete each one together with its script.**
- Why: since 4.4 each script has a `.uid` file that holds its identity. The language server's file rename does not carry it over ([#105515](https://github.com/godotengine/godot/issues/105515), open).
- Evidence: A, [UID article](https://godotengine.org/article/uid-changes-coming-to-godot-4-4/).
- Check: every tracked `.gd` has a `.uid` and the reverse (5 strays today).

**1.8 Delete one-off scripts once their job is done; keep the few that are reused as tools.**
- Why: they must still compile after every rename, and one already does not. Git keeps the old ones.
- Evidence: M for the broken script; C for the policy.
- Check: list drivers that nothing references and that have not run since their feature shipped.

## 2. Script composition

**2.1 One script, one responsibility; treat size as a signal, not a target.**
- Why: the docs ask for focused, single-purpose classes. gdlint's default limit is 1,000 lines. Pixelorama raises it to 2,000 and turns off the limits on returns and public methods.
- Evidence: A for responsibility ([scene organization](https://docs.godotengine.org/en/4.7/tutorials/best_practices/scene_organization.html)); B for the numbers ([gdlint defaults](https://github.com/Scony/godot-gdscript-toolkit/blob/master/gdtoolkit/linter/__init__.py), [Pixelorama .gdlintrc](https://github.com/Orama-Interactive/Pixelorama/blob/master/.gdlintrc)). No official line limit was found.
- Check: list files over 1,000 lines and ask of each whether it has more than one reason to change.
- Context: the median script in eight public Godot repositories is 1 to 4.5 KB, with outliers of 75 KB (Pixelorama) and 112 KB (a card game framework). Large files are normal in UI-heavy projects and are not proof of a fault.

**2.2 Follow the official member order.** `@tool`, `class_name`, `extends`, doc comment, signals, enums, constants, static variables, exports, other variables, `@onready`, `_static_init`, static methods, built-in virtual methods, overridden methods, other methods, inner classes; public before private.
- Why: readers find things in the same place in every file.
- Evidence: A, [style guide, code order](https://docs.godotengine.org/en/4.7/tutorials/scripting/gdscript/gdscript_styleguide.html#code-order).
- Check: gdlint `class-definitions-order` (it covers declarations, not method order).
- Caution: variable initialisers run in order, so moving variables can change behaviour. Reorder by hand, only in files you are already changing.

**2.3 Give `class_name` only to types that other files use.**
- Why: each one is a project-wide name, and `class_name` is also what makes statics and types reachable without `preload`. File-local helpers can be inner classes.
- Evidence: A for the mechanism ([GDScript basics](https://docs.godotengine.org/en/4.7/tutorials/scripting/gdscript/gdscript_basics.html)); C for the limit.
- Check: list `class_name`s never mentioned outside their own file.

**2.4 Static functions are right for stateless helpers.**
- Why: the docs recommend `static func` with `class_name` for helper libraries, and prefer it to an autoload for shared functions.
- Evidence: A, [autoloads versus regular nodes](https://docs.godotengine.org/en/4.7/tutorials/best_practices/autoloads_versus_regular_nodes.html).
- Check: a static class with no `static var` needs no change.

**2.5 Treat mutable `static var` as global state: few, with one owner and a reset function.**
- Why: any code can change it, so a bug can come from anywhere. It also survives between games and between tests. Scripts are currently never unloaded, even with `@static_unload`, because of a known engine bug, so whatever a static holds stays in memory.
- Evidence: A, [static variables](https://docs.godotengine.org/en/4.7/tutorials/scripting/gdscript/gdscript_basics.html#static-variables); B, [Game Programming Patterns, Singleton](https://gameprogrammingpatterns.com/singleton.html).
- Check: list every `static var` and label it as cache, setting or session state. Session state moves to an object; caches need a clear function that tests call; none may hold a Node.

**2.6 Use an autoload only for a broad system that manages its own data.**
- Why: the docs warn about global state, global access and global resource use. This project has none and needs none. Swapping statics for autoloads keeps the same global state and adds start-up order and name lookup problems.
- Evidence: A, [autoloads versus regular nodes](https://docs.godotengine.org/en/4.7/tutorials/best_practices/autoloads_versus_regular_nodes.html).
- Check: the `[autoload]` section stays empty unless a decision record says otherwise.

**2.7 Prefer small objects that a screen owns to deep inheritance; use `@abstract` for real shared contracts.**
- Why: since 4.5 an `@abstract` class cannot be instantiated and its abstract methods must be implemented, which replaces "override me" stubs that fail only at run time.
- Evidence: A, [abstract classes](https://docs.godotengine.org/en/4.7/tutorials/scripting/gdscript/gdscript_basics.html#abstract-classes-and-methods); C for "composition first" as a general rule.
- Check: grep for base methods whose body is only `pass`, `push_error` or a "must override" comment.

**2.8 A parent calls down; a child reports up with a signal or a Callable it was given.**
- Why: the docs list signals (to respond to behaviour), method calls (to start it), and Callables or references handed in by the parent. Reaching into `other._private` breaks all of these.
- Evidence: A, [scene organization](https://docs.godotengine.org/en/4.7/tutorials/best_practices/scene_organization.html).
- Check: grep for `\w\._[a-z]` outside `self` and `super` (about 100 hits).

**2.9 Code-built UI: set properties before `add_child`, build each repeated widget in one place, and store references.**
- Why: some setters do slow update work, and the docs advise setting values before the node enters the tree. Building in code gives no visual preview, so one builder per widget keeps the look consistent.
- Evidence: A for the order ([logic preferences](https://docs.godotengine.org/en/4.7/tutorials/best_practices/logic_preferences.html)); C for the rest.
- Check: search for blocks of 6 or more similar lines that build controls; grep `get_node("` and `find_child(` on nodes that the same script created.
- Caution: the order of `add_child` and property changes can alter layout, focus and the moment `_ready` runs. Keep the original order when extracting a builder.

**2.10 Put shared looks in the project theme with type variations; keep local overrides for one-off layout.**
- Why: theme lookup is local override, then themes up the tree, then the project theme. The docs call local overrides less useful where consistency matters, but essential for container spacing. Styleboxes are shared resources, so duplicate one before changing it.
- Evidence: A, [GUI skinning](https://docs.godotengine.org/en/4.7/tutorials/ui/gui_skinning.html), [theme type variations](https://docs.godotengine.org/en/4.7/tutorials/ui/gui_theme_type_variations.html), [Control](https://docs.godotengine.org/en/4.7/classes/class_control.html).
- Check: count `StyleBoxFlat.new()` (61 in 40 files) and identical override groups; each group of three or more identical uses gets one shared function or variation.
- Caution: overrides beat every theme, so replacing one with a theme entry can change pixels. Compare screenshots.

## 3. Typing

**3.1 Type every parameter, return value and member; use `:=` only where the type is plain on that line.**
- Why: more errors are found before running, completion works, and typed code uses faster instructions. The docs advise sticking to one style across a codebase.
- Evidence: A, [static typing](https://docs.godotengine.org/en/4.7/tutorials/scripting/gdscript/static_typing.html).
- Check: `untyped_declaration` (about 3,400 in shipped code).

**3.2 A typed variable does not make a missing method an error.**
- Why: calling a method that does not exist on a variable typed as your own class passes the parser, because a subclass might have it. Only `unsafe_method_access` reports it. After a rename this is the warning that finds the missed call sites.
- Evidence: M; A, [unsafe access](https://docs.godotengine.org/en/4.7/tutorials/scripting/gdscript/static_typing.html).
- Check: compare the `unsafe_method_access` and `unsafe_property_access` lists before and after each rename. New lines are suspects.

**3.3 Use `var x: Type = value` rather than `as` when a mismatch would be a bug.**
- Why: `as` silently gives `null` for the wrong object type; the typed declaration reports it at once.
- Evidence: A, [safe lines](https://docs.godotengine.org/en/4.7/tutorials/scripting/gdscript/static_typing.html).
- Check: grep ` as [A-Z]` without a null test after it.

**3.4 Type collections where it helps, and know the limits.** `Array[T]` and `Dictionary[K, V]` work. Nested forms such as `Array[Array[int]]` are not supported, and methods such as `push_back` and `get` stay untyped.
- Why: dictionary typing arrived in 4.4, and this code uses it nowhere yet.
- Evidence: A, [static typing](https://docs.godotengine.org/en/4.7/tutorials/scripting/gdscript/static_typing.html).
- Check: grep `: Dictionary` and `: Array` without a bracket.
- Caution: assigning an untyped array to a typed one can fail at run time, and JSON returns untyped ones. Convert with `assign()`.

**3.5 Replace string-keyed Dictionaries step by step, choosing the cheapest form that stops typos.**

| Form | Gain | Cost | Use for |
|---|---|---|---|
| String constants for keys | One place per key; misspelled names fail to compile | Values stay untyped | Wire messages, saves, JSON, telemetry |
| Typed reader functions over a Dictionary | One place for defaults and conversions | One more layer | The view passed to UI and AI |
| RefCounted class with typed fields | Field names and types checked, completion, methods | Needs to/from Dictionary; no built-in deep copy or value equality; slower to create | Long-lived state inside one process |
| Resource class | The same, plus Inspector and file support | Files can carry scripts; `duplicate` rules changed in 4.5 | Data edited in the Godot editor |

- Why: the docs say objects guarantee that a property exists, while dictionaries do not, and that RefCounted is usually enough for data in a custom class. GDScript has no structs; the [proposal](https://github.com/godotengine/godot-proposals/issues/7329) is still open.
- Evidence: A, [data preferences](https://docs.godotengine.org/en/4.7/tutorials/best_practices/data_preferences.html), [node alternatives](https://docs.godotengine.org/en/4.7/tutorials/best_practices/node_alternatives.html); C for the order of choice.
- Speed (M, 3 million reads, best of three rounds, loop cost removed): typed class field about 21 ns, `d["key"]` about 32 ns, `int(d.get("key", 0))` about 68 ns. Creating a three-field object took about 0.5 microseconds against 0.27 for a Dictionary. So typed fields win for state that is read often, and Dictionaries win for short-lived copies.
- Check: count literal keys used in three or more files; start with those.

**3.6 Use enums inside one process and strings at its edges.**
- Why: enum values are integers, so saving or sending them makes the order of the list part of the format. Strings stay readable and stable in JSON. Convert once, where data enters.
- Evidence: A for enum values ([GDScript basics](https://docs.godotengine.org/en/4.7/tutorials/scripting/gdscript/gdscript_basics.html)); C for the boundary rule.
- Check: grep `match` and `==` against the same string literals in several files. Do not change any string that is saved or sent.

**3.7 Raise warnings in stages, with a count that may only fall.** Suggested levels:

| Stage | Setting |
|---|---|
| 1 | Clear the roughly 300 default warnings in shipped code, then set those types to error |
| 2 | `missing_await` on; fix or annotate the 30 cases |
| 3 | `unsafe_property_access` (119), then `unsafe_method_access` (1,487), tracked by count per folder |
| 4 | `untyped_declaration` as error, one finished folder at a time |
| Leave off | `return_value_discarded`, `inferred_declaration`; `unsafe_call_argument` and `unsafe_cast` until Dictionaries shrink |

- Why: the engine turns the unsafe group off because it is too common in untyped code, and calls `return_value_discarded` too noisy for `connect` and tweens ([source](https://github.com/godotengine/godot/blob/4.7-stable/modules/gdscript/gdscript_warning.h)). Pixelorama also turns that one off.
- Evidence: A and M; C for the order.
- Check: `debug/gdscript/warnings/directory_rules` can only include or exclude a folder, not set a level per folder, so per-folder limits need a small counting script. A single line can use `@warning_ignore`, a region `@warning_ignore_start` ([warning system](https://docs.godotengine.org/en/4.7/tutorials/scripting/gdscript/warning_system.html)).
- Caution: an error-level warning stops the script from loading. Switch only after the count is zero in `src` and `tests`.

## 4. Signals, lifetime, await and memory

**4.1 Signals announce what happened; direct calls ask for something.**
- Evidence: A, [scene organization](https://docs.godotengine.org/en/4.7/tutorials/best_practices/scene_organization.html). Signal names are in the past tense ([style guide](https://docs.godotengine.org/en/4.7/tutorials/scripting/gdscript/gdscript_styleguide.html)).
- Why: a signal with exactly one listener that must act is a hidden call, and is harder to follow.
- Check: list signals never connected, never emitted, or named as commands.

**4.2 Connections end with the listener; disconnect by hand only when the listener outlives its interest.**
- Why: the docs state that a connection is lost when the callable's object is freed. In a test, freeing a node removed both its `await` and its own lambda from the signal. Connecting the same Callable twice is an error, and two lambdas are never the same Callable, so a rebuild function that connects lambdas can stack them silently.
- Evidence: A, [Object.connect](https://docs.godotengine.org/en/4.7/classes/class_object.html); M.
- Check: grep `.connect(func` inside functions that run more than once on a long-lived emitter.

**4.3 Do not capture a node in a lambda that may outlive it.**
- Why: if the captured node was freed, the engine passes `null` and prints an error on every call, even if the lambda checks validity first ([#117840](https://github.com/godotengine/godot/issues/117840), open). In a test, `_method.bind(node)` ran without that error and `is_instance_valid` worked. Captured local variables are also copied once, so reassigning them inside does not reach the outside.
- Evidence: A, [lambda functions](https://docs.godotengine.org/en/4.7/tutorials/scripting/gdscript/gdscript_basics.html#lambda-functions) and [source](https://github.com/godotengine/godot/blob/4.7-stable/modules/gdscript/gdscript_lambda_callable.cpp); M.
- Check: run the suite and grep the log for `Lambda capture at index`.

**4.4 In a RefCounted class, do not connect its own signal to a lambda that uses its members.**
- Why: the object then keeps itself alive forever. In a test the object leaked with a lambda and was freed with a method.
- Evidence: M; [#102327](https://github.com/godotengine/godot/issues/102327), open.
- Check: `--verbose` at exit lists leaked objects; grep `.connect(func` in `extends RefCounted` files.

**4.5 After every `await`, assume the world changed.**
- Why, from tests on 4.7.2:
  - The waiting object was freed: the function never resumes.
  - The node was only removed from the tree: it resumes, outside the tree.
  - A static function waited: it resumes, and any node passed in may be gone.
  - The signal's owner was freed: it never resumes.
- A caller awaiting a function on a freed object hangs. The reporter says 4.6 did not do this ([#120998](https://github.com/godotengine/godot/issues/120998), open).
- Evidence: M for the four cases; one open report for the change.
- Check: for each `await` in shipped code (110 lines), answer two questions: is state checked afterwards, and does anyone await this function?

**4.6 Create tweens with `node.create_tween()`, keep a reference if it can restart, and kill the old one first.**
- Why: that form binds the tween to the node, so it stops when the node leaves the tree and dies with it. `get_tree().create_tween()` does not. Awaiting `finished` on a tween that is killed, or whose node is freed, never resumes.
- Evidence: A, [Tween](https://docs.godotengine.org/en/4.7/classes/class_tween.html); M for the await.
- Check: grep `get_tree().create_tween` (0 today, keep it so) and `await .*finished` on tweens that something can kill.

**4.7 Fix ownership instead of adding `is_instance_valid`.**
- Why: the check is right after an await, in a callback with a bound node, or for a cached reference. Elsewhere it hides the question of who frees the object. `queue_free()` acts at the end of the frame, so a queued node is still valid until then, and its children do not report as queued.
- Evidence: A, [Node.queue_free](https://docs.godotengine.org/en/4.7/classes/class_node.html), [Object.is_queued_for_deletion](https://docs.godotengine.org/en/4.7/classes/class_object.html); C for the rule.
- Check: 386 uses in `src`; review the files with the most.

**4.8 Give each created node a parent at once, or free it on every exit path.**
- Why: nodes are not reference counted, so one that never gets a parent leaks.
- Evidence: A, [memory management](https://docs.godotengine.org/en/4.7/tutorials/scripting/gdscript/gdscript_basics.html#memory-management).
- Check: `Node.get_orphan_node_ids()` and the orphan monitor (debug builds only), plus gdUnit4's orphan report.

**4.9 Break RefCounted cycles with `weakref` or a clear function.**
- Why: objects that point at each other are never freed.
- Evidence: A, [RefCounted](https://docs.godotengine.org/en/4.7/classes/class_refcounted.html).
- Check: compare two ObjectDB snapshots, available since [4.6](https://godotengine.org/releases/4.6/), before and after a full game.

## 5. Data, constants, configuration and saves

**5.1 JSON for content is fine; validate it once, when it loads.**
- Why: the docs list the advantages of Resources over JSON, mostly Inspector editing and automatic loading. With JSON from an outside source, the gap is closed by a loader that checks keys and types.
- Evidence: A, [resources](https://docs.godotengine.org/en/4.7/tutorials/scripting/resources.html); C for keeping JSON here.
- Check: a test that loads every data file and fails on unknown keys, wrong types and dangling ids.

**5.2 Convert numbers from JSON on purpose.**
- Why: `JSON.parse_string` returned every number as a float in a test, and writing it back gave `1.0` for `1`. `JSON.from_native` and `to_native` keep integers, but write a different format.
- Evidence: M; A, [JSON](https://docs.godotengine.org/en/4.7/classes/class_json.html).
- Check: round-trip each save type and compare types as well as values.

**5.3 Keep tuning numbers in data or in named constants beside their use, each defined once.**
- Evidence: house rule; C.
- Why: the same number in two files drifts apart.
- Check: gdlint has no magic-number rule, so list numeric literals that appear in several files.

**5.4 Never load a player's file as a Resource.**
- Why: resource files can contain scripts that run on load. JSON and `store_var` without objects do not run code by default.
- Evidence: B, [GDQuest on saves](https://www.gdquest.com/library/save_game_godot4) and [safe resource loader](https://github.com/derkork/godot-safe-resource-loader); A for `full_objects` ([FileAccess](https://docs.godotengine.org/en/4.7/classes/class_fileaccess.html)).
- Check: grep `load(` and `ResourceLoader` with `user://` paths, `get_var(true)`, `store_var(x, true)`, `bytes_to_var_with_objects`.

**5.5 Put a version number in each save, migrate on load, and keep old sample files as tests.**
- Why: renaming a field can stop old saves from loading. GDQuest advises migration code that keeps the old shape readable.
- Evidence: B, [GDQuest on saves](https://www.gdquest.com/library/save_game_godot4). The official [saving guide](https://docs.godotengine.org/en/4.7/tutorials/io/saving_games.html) does not cover versions.
- Check: one real save file per released format in the test data, each loaded and compared.

**5.6 Write to a temporary file, then rename it over the old one.**
- Why: a crash while writing then leaves the old save intact. `DirAccess.rename` overwrites an existing target.
- Evidence: A for the rename ([DirAccess](https://docs.godotengine.org/en/4.7/classes/class_diraccess.html)); C for the pattern.
- Check: all `user://` writes go through one function; grep `FileAccess.open(.*WRITE`.

## 6. Networking layers

**6.1 Keep four layers apart: transport, session, messages, rules.** The transport (Steam or ENet) moves bytes, the session tracks peers and rejoining, a message module defines and checks each message, and the rules engine knows none of it.
- Why: Godot's own `MultiplayerPeer` separates transport from the API above it, and the official lobby and bomber samples report to the UI through signals only.
- Evidence: A, [high-level multiplayer](https://docs.godotengine.org/en/4.7/tutorials/networking/high_level_multiplayer.html), [bomber demo](https://github.com/godotengine/godot-demo-projects/blob/master/networking/multiplayer_bomber/gamestate.gd); C for the exact split.
- Check: no UI class is named in `src/net`; message names and keys exist in one file.

**6.2 Treat RPC declarations as a frozen contract.**
- Why: all RPCs of a script are compared as one checksum that covers the annotation, function name, return type and node path. Adding, renaming or moving one breaks play between versions. Argument changes are not detected at all.
- Evidence: A, [remote procedure calls](https://docs.godotengine.org/en/4.7/tutorials/networking/high_level_multiplayer.html#remote-procedure-calls).
- Check: a test that compares the list of `@rpc` lines (13, in one file) and node names with a saved copy.

**6.3 The host decides, and checks the sender of every `any_peer` call.**
- Why: `any_peer` lets any client call it; `get_remote_sender_id()` tells who did. Objects cannot be sent.
- Evidence: A, same page.
- Check: every `any_peer` function reads the sender and validates the types and ranges of its data.

**6.4 Send each player only what that player may see.**
- Evidence: C, though a necessity in a card game with hidden hands.
- Why: hiding data only in the UI leaves it readable on the other machine.
- Check: a test that builds each seat's view and asserts that no hidden card id appears in it.

## 7. Tests

**7.1 Freeze behaviour before changing it.**
- Why: characterization tests record what the code does now, including odd results, so a change is seen at once. For this refactor that means fixed-seed games whose full event logs are compared, save round trips, the message list, and reference screenshots.
- Evidence: B, [Feathers](https://michaelfeathers.silvrback.com/characterization-testing).
- Check: the same seeds give byte-identical logs before and after each step.

**7.2 Reset all state in `before_test` and `after_test`, including statics and `user://` paths.**
- Why: statics survive from test to test within one process, so results can depend on order.
- Evidence: A for statics; B, [gdUnit4 test suites](https://github.com/godot-gdunit-labs/gdUnit4/blob/v6.2.2/documentation/doc/_testing/test-suite.md).
- Check: run suites in a different order or split and compare the results.

**7.3 Wrap created objects in `auto_free()`, and treat orphan warnings as failures to fix.**
- Why: gdUnit4 counts orphans per test step, and with Godot 4.5 or newer `collect_orphan_node_details()` shows where each was created.
- Evidence: B, [orphan nodes](https://github.com/godot-gdunit-labs/gdUnit4/blob/v6.2.2/documentation/doc/_advanced_testing/orphan.md).
- Check: total orphan count from the test report; it may only fall.

**7.4 Make engine errors fail the tests.**
- Why: gdUnit4 can fail a test on `push_error`, but this is off by default, so a refactor can add errors that nobody sees.
- Evidence: B, [settings](https://github.com/godot-gdunit-labs/gdUnit4/blob/v6.2.2/documentation/doc/_first_steps/settings.md).
- Check: at least compare the count of `ERROR:` and `SCRIPT ERROR:` lines in the log before and after.

**7.5 Test rules without nodes, and wait for signals rather than fixed times.**
- Why: plain objects need no frames, and a fixed sleep is slow and unreliable.
- Evidence: C, consistent with the house test rules.
- Check: grep `create_timer` and `await_millis` in tests; list the slowest suites from `tools/test_timings.json`.

**7.6 Put shared fixtures in `tests/helpers`, and test through public functions.**
- Why: tests that read `_private` members break on every refactor and block renames.
- Evidence: C.
- Check: count `\._[a-z]` in tests; duplicated setup blocks move to a helper.

## 8. Comments and history

**8.1 Write `##` doc comments on public classes and functions: what it does now, its limits, and surprises.**
- Why: the editor shows them, and the engine can export them with `--gdscript-docs`.
- Evidence: A, [documentation comments](https://docs.godotengine.org/en/4.7/tutorials/scripting/gdscript/gdscript_documentation_comments.html).
- Check: gdlint has no rule for missing doc comments; use a small script that lists public functions without one.

**8.2 Keep dates, requests and version notes in git and design files, not in code.**
- Why: a comment that tells history has to be read and cannot be trusted as the present. Keep the reason when it still matters ("the host must send this first because..."), and drop who asked and when.
- Evidence: house rule; C. GDQuest also advises sparing comments for the non-obvious ([guidelines](https://gdquest.gitbook.io/gdquests-guidelines/godot-gdscript-guidelines), partly written for Godot 3).
- Check: grep comments for dates, `owner` and ticket codes (about 2,500 lines).

**8.3 Delete commented-out code, and keep bulk edits out of blame.**
- Why: git has the old code. Commits that only reformat can be listed in a file that `git blame` skips.
- Evidence: A, [git blame](https://git-scm.com/docs/git-blame).
- Check: grep for lines such as `#var` and `#func`; the style guide writes disabled code with no space after `#`, so it is easy to find.

## 9. Safe refactoring at this size

### Which tools work on 4.7 code

Only the engine was run here. The rest was judged from release notes, source and issue lists, because installing packages needs the owner's approval.

| Tool | State | 4.5+ syntax | Known trouble |
|---|---|---|---|
| Godot `--headless` with a load-all script | Works, M | Complete, it is the engine | Parses and reports warnings; does not run code |
| Godot `--check-only` | Use with care, M | Complete | See the note below |
| gdtoolkit 4.8.0 (`gdlint`, `gdparse`, `gdformat`, `gdradon`), 13 Dec 2026 | Actively maintained; needs Python 3.11+ | `@abstract` and variadic functions since 4.5.0, typed dictionaries since 4.3.2; its tests run against Godot 4.8 | A variable named `set` or `get` fails to parse when read ([#442](https://github.com/Scony/godot-gdscript-toolkit/issues/442)), which likely hits `src/ai/bot_worlds.gd:145` and a few dev files; its own readme warns that formatting may lose data |
| GDQuest GDScript-formatter 0.28.0, Oct 2026 | Active | Aims at current Godot 4 | Open reports of output that does not parse ([#383](https://github.com/GDQuest/GDScript-formatter/issues/383)) and of reordering failing on `@abstract` ([#382](https://github.com/GDQuest/GDScript-formatter/issues/382)) |
| [gdck](https://docs.rs/crate/gdck/latest), [gdstyle](https://github.com/atelico/gdstyle), gdkit | New, few users | Not verified | Try only beside a proven tool |

Sources: [gdtoolkit changelog](https://github.com/Scony/godot-gdscript-toolkit/blob/master/CHANGELOG.md), [formatter readme](https://github.com/GDQuest/GDScript-formatter).

**`--check-only` returned exit code 0 here for a script with a type error and even for a missing file.** The macOS start-up code ignores that result, while the Linux code passes it on ([macOS](https://github.com/godotengine/godot/blob/4.7-stable/platform/macos/os_macos.mm), [Linux](https://github.com/godotengine/godot/blob/4.7-stable/platform/linuxbsd/godot_linuxbsd.cpp)). On a Mac, search the output for `SCRIPT ERROR`. It also checks only one script per start, reports unknown autoloads falsely ([#78587](https://github.com/godotengine/godot/issues/78587)), and can loop forever when combined with `--debug` ([#117123](https://github.com/godotengine/godot/issues/117123)).

**A working whole-project check (M).** Run a `SceneTree` script that loads every `.gd` file from a deferred call, then prints `DONE`:
- For errors: run `--headless` without `-d` and search for `SCRIPT ERROR`.
- For warnings: run with `-d`, because warnings are printed only when a debugger is active. Feed `c` lines to its input, or a parse error will stop it at a prompt.
- Require the `DONE` line. Without it, a crash looks like a clean result.
- Run it on a scratch copy with the warning levels raised, so the real `project.godot` stays untouched.

### Rules for changing the code

**9.1 Change structure or behaviour in one commit, never both.**
- Evidence: C, standard refactoring practice.
- Why: if a test fails, the cause is clear, and the commit can be undone alone.
- Check: refactor commits leave test expectations unchanged.

**9.2 Before renaming, search strings as well as code.**
- Why: `call("name")`, `has_method`, `get("prop")`, `"signal_name"`, tween property paths, RPC names, JSON effect names and tests use names as text. No tool here follows those. The engine's language server does offer rename, which helps only with real references.
- Evidence: A for the language server ([source](https://github.com/godotengine/godot/blob/4.7-stable/modules/gdscript/language_server/gdscript_text_document.cpp)); C.
- Check: grep the old name in `.gd`, `.json`, `.tscn`, `.tres`, `.cfg` and `.py`; zero hits afterwards.

**9.3 Move files with their `.uid`, then run `--import` so the class list is rebuilt.**
- Evidence: A, [UID article](https://godotengine.org/article/uid-changes-coming-to-godot-4-4/), [command line](https://docs.godotengine.org/en/4.7/tutorials/editor/command_line_tutorial.html).
- Why: global class names are read from a generated cache that can be stale.
- Check: load-all script shows no errors after the import.

**9.4 For a large replacement, let old and new live side by side and move callers in groups.**
- Why: the game keeps working after each step.
- Evidence: B, [branch by abstraction](https://martinfowler.com/bliki/BranchByAbstraction.html).
- Check: a count of remaining old calls that reaches zero, after which the old path is deleted.

**9.5 Do not reformat or reorder the whole project during this refactor.**
- Why: 10,217 shipped lines are over 100 characters, so a formatter at default settings would rewrite much of the code and bury the real changes. Both formatters have open correctness reports.
- Evidence: M and the issue lists above.
- Check: use `gdlint` for reports only. If the owner later wants a format pass, do it alone, with the list in `.git-blame-ignore-revs`.

### Order of work

1. Record the baseline: full test run, fixed-seed logs, save samples, RPC list, screenshots, warning counts, orphan and error counts.
2. Add the load-all check. Fix or delete `eog_shots.gd`, then remove stray `.uid` files.
3. Delete proven dead code and finished one-off drivers. Less code makes every later step smaller.
4. Clear the default warnings. Review each `missing_await`, shadowing and integer division case as a possible bug, and report bugs separately.
5. Correct wrong-way dependencies, starting with `PlayerProfile` and `Customisation`.
6. Remove duplication: shared widgets, styles, tween and file helpers.
7. Introduce key constants and typed readers for the shared view Dictionaries, then typed classes where state lives long.
8. Split files that have several jobs.
9. Raise the typing level folder by folder: core, ai, net, then UI.
10. Tidy comments and member order in files already touched.

After each step: load-all check, targeted suites, log comparison. Run the full suite at the end of each stage.

## 10. Anti-patterns in projects that grew feature by feature

The list is a synthesis (C); the linked rules carry the evidence.

| Pattern | Sign | Better | Rule |
|---|---|---|---|
| Screen that does everything | Thousands of lines, dozens of state flags | Owned parts with one job each | 2.1 |
| Flags correcting flags | `_skip_next`, `_already_done` booleans | One explicit state value | 2.1 |
| Copy and adjust | Same widget built in several files | One builder with parameters | 2.9 |
| String keys everywhere | `.get("key")` with differing defaults | Constants, typed readers | 3.5 |
| Global statics as session state | Tests pass alone and fail together | An object owned by the session | 2.5 |
| Validity checks on every line | `is_instance_valid` with no await nearby | Clear ownership | 4.7 |
| Timers as ordering | `create_timer(0.1)` so that something else finishes | Await the real signal | 4.5 |
| Rebuild without cleanup | Handlers fire twice after a refresh | Connect once, or free the emitter | 4.2 |
| Reaching into private members | `other._x` | A method or a signal | 2.8 |
| Rules in the UI | The same condition in UI and engine | Ask the engine | 1.3 |
| Dev tools as permanent code | Dated, unused scripts that no longer compile | Delete, or make one real tool | 1.8 |
| Comments as a diary | Dates and requests in code | Git and design files | 8.2 |

## Version notes that matter for this code

- **4.4:** typed dictionaries and `.uid` files ([static typing](https://docs.godotengine.org/en/4.7/tutorials/scripting/gdscript/static_typing.html), [UID article](https://godotengine.org/article/uid-changes-coming-to-godot-4-4/)).
- **4.5:** `@abstract`, variadic functions, script backtraces in release builds and custom loggers ([release notes](https://godotengine.org/releases/4.5/)). `Resource.duplicate(true)` no longer copies external resources ([migration guide](https://docs.godotengine.org/en/4.7/tutorials/migrating/upgrading_to_godot_4.5.html)).
- **4.6:** ObjectDB snapshots and script tracing ([release notes](https://godotengine.org/releases/4.6/)).
- **4.7:** `Tween.tween_await()` and Control offset transforms ([release notes](https://godotengine.org/releases/4.7/)). Overrides of a typed method now inherit its return type, setting an element of a packed array no longer calls the property's setter, and the mouse and keyboard device ids changed from 0 ([migration guide](https://docs.godotengine.org/en/4.7/tutorials/migrating/upgrading_to_godot_4.7.html)).

## Checklist, most valuable first

1. Record the baseline before the first change (7.1).
2. Load every script after each change; require `DONE` and zero `SCRIPT ERROR` (9).
3. Keep structural changes and behaviour changes in separate commits (9.1).
4. Search strings, data and tests before any rename (9.2).
5. Leave RPC names, return types, annotations and node paths alone (6.2).
6. Leave save keys and message strings alone (3.6, 5.5).
7. Delete proven dead code and finished drivers first (1.8).
8. Clear the default warnings, then make them errors (3.7).
9. Use unsafe-access warnings to find missed call sites (3.2).
10. No UI class named in core, ai or net (1.3).
11. Check state after every `await`; never await something that can be freed (4.5).
12. Label every `static var`; session state moves to an object (2.5).
13. Use constants for shared Dictionary keys, then typed readers (3.5).
14. One builder per repeated widget, one source per style (2.9, 2.10).
15. No node captured by a lambda that can outlive it (4.3).
16. No lambda on a RefCounted object's own signal (4.4).
17. Connect once; never stack handlers in a refresh (4.2).
18. `node.create_tween()` only; kill before restarting (4.6).
19. Reset statics and save paths in each test (7.2).
20. Orphan and error counts may only fall (7.3, 7.4).
21. No access to another object's `_private` members (2.8).
22. Type all public functions, folder by folder (3.1).
23. Convert JSON numbers explicitly (5.2).
24. One function for safe file writes (5.6).
25. Move each `.uid` with its script, then run `--import` (9.3).
26. Split files by responsibility, not by length (2.1).
27. Comments describe the present (8.2).
28. Keep tests and, if the owner agrees, dev tools out of the pack (1.5).

## Popular advice that does not apply here

| Advice | Why not here |
|---|---|
| Build every screen as a scene | The code-built UI is a settled choice, and the docs allow both. Converting would risk pixels for no change the player sees. |
| Compose entities from component nodes | It suits moving actors with physics. Card rules are better as plain objects that run without a tree. |
| Use an autoload event bus | It makes every signal global. Parents that connect their children are easier to follow. |
| Turn static helpers into autoloads | The docs prefer static functions for stateless helpers (2.4). |
| Store all cards as Resources | This helps when designers edit in the Inspector. Here the JSON comes from outside tools, and a change would touch every loader and test. |
| Save games as Resources | Files can run code on load, and existing saves are JSON (5.4). |
| Use MultiplayerSynchronizer and Spawner | They mirror node properties. A turn-based game with hidden hands needs checked messages and a view per seat. |
| Replace every Dictionary with a class | Wire and save data are Dictionaries anyway, and short-lived copies are cheaper that way (3.5). |
| Turn on every warning as an error now | The scripts would stop loading until more than 15,000 warnings are fixed (3.7). |
| Run a formatter over everything first | It hides the real changes, and the tools have open bugs (9.5). |
| Keep files under a few hundred lines | No official limit exists; needless splitting adds cross-file private access. |
| Use StringName keys for speed | No gain was measured: about 33 ns against 32 ns for a String key. |
| Cache, pool and micro-optimise while refactoring | The docs say to measure first ([general optimization](https://docs.godotengine.org/en/4.7/tutorials/performance/general_optimization.html)). |
| Use `@static_unload` to free memory | A known engine bug means scripts are never freed (2.5). |

## Limits of this research

- gdtoolkit and the other formatters were not run on this code. Before relying on one, run `gdparse` over `src` and `tests` and list the files it rejects.
- The await, lambda and leak results come from small tests on 4.7.2 for macOS. Other versions may differ.
- The speed figures are one micro-benchmark on one machine. They show order of size, not frame-time gains.
- Public open-source Godot games of this size with code-built UI are rare, so comparisons rest mainly on Pixelorama, a drawing app.
