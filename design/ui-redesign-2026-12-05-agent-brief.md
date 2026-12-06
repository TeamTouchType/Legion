# Gilt UI redesign: shared brief for the screen builders (5 Dec 2026)

Read first: `design/ui-redesign-2026-12-05.md` (the owner's request, answers and rulings), then this file,
then the root `CLAUDE.md` (the UI text rule: show, don't tell). The owner is away and has authorised working
to completion without questions: never ask, decide sensibly, note decisions in your report.

## Goal
Rebuild your screens so they look VERY close to the design screens in `~/Pictures/legion/screens/png/`
(1600x1000, the same as the game's viewport, so design pixel coordinates map 1:1 onto the game's base
resolution), keeping every existing function. Where the game has something the design lacks, add it in the
same style. Where the design shows something the game lacks, follow the owner rulings in the spec
(placeholders for coins / rank / collection; omit nonexistent settings / host options; no rarity; no season).
Thin, clean, neat gold lines and glows. Nothing janky or basic. Do not take shortcuts.

## Exact values
- PNG renders: `~/Pictures/legion/screens/png/<screen>.png`.
- HTML exports with every value (positions, sizes, fonts, colours, tracking), images stripped for reading:
  `/private/tmp/claude-501/s/284471744846/scratchpad/html/<screen>.html` (the originals in
  `~/Pictures/legion/screens/html/` embed 20-120 MB of base64; never cat them). Elements carry
  `data-pencil-name` attributes; Tailwind classes give `left-[x] top-[y] w-[w] h-[h]`, `text-[px]`,
  `tracking-[px]`, colours `#RRGGBBAA`, fonts (Cinzel = heading, Cormorant Garamond italic = label,
  EB Garamond = body).
- Shared recipes: `~/Pictures/legion/screens/html/giltlib.js`, `fieldlib.js`, `graphlib.js`.

## The kit (use it; do not hand-roll look-alikes)
`legion/src/ui/gilt/`:
- `Gilt` tokens and factories: colours (GOLD, GOLD_L, IVORY, PARCH, MUTED, DIM, LINE...), fonts
  (`Gilt.heading_font(track, weight)`, `Gilt.label_font(track)`, `Gilt.body_font()`, `Gilt.font(fam, w, track)`),
  text (`Gilt.heading()`, `Gilt.eyebrow()`, `Gilt.body()`), icons (`Gilt.icon(name)`, `Gilt.icon_rect()`, 101
  Lucide SVGs in `assets/icons/gilt/`), card parts (`Gilt.part()`, `Gilt.race_icon()`, `Gilt.type_icon()`).
- `GiltDraw` static drawing: diamond, hline/vline gradients, rule, box, shadow, panel, leather, ornaments,
  tex/tex_fit/tex_cover, text.
- Controls: `GiltPanel` (framed container; `GiltPanel.modal_style()`), `GiltModal` (eyebrow/title/sub/close,
  body, footer; `open(parent)`), `GiltButton` (kinds primary / secondary / danger / segment / ghost),
  `GiltSelect` (single or multi dropdown), `GiltCheck`, `GiltSlider`, `GiltSearch`, `GiltTag`, `GiltChips`
  (type chip, cost chip, round / square icon buttons), `GiltToggleChip`, `GiltRoundButton`, `GiltPips`,
  `GiltDiamond`, `GiltRule`, `GiltSection` (label + fading line), `GiltTopBar` (back crumb, title or tabs,
  right slot with the coin placeholder), `GiltTab`, `GiltSideNav` + `GiltNavItem` (menu sub-screens),
  `GiltLogo` (+ `GiltLogo.block()`), `GiltBackdrop` (menu / page / table / plain), `GiltAvatar`,
  `GiltStatBox`, `GiltRulesBlock` (rules sections from `GiltRulesBlock.sections_of(view)`), `GiltMedallion`,
  `GiltPopup`, `GiltTheme` (applied by `UIStyle.make_theme()`), `PlayerProfile` (name, placeholder rank /
  coins / collection / avatar).
- Do NOT edit existing kit files (another builder may depend on them). If you need a new reusable piece,
  ADD a new file in `src/ui/gilt/` named for what it is; if an existing piece has a bug or lacks an option,
  work around it locally and list it in your report (the orchestrator fixes kit files).
- Dev gallery of the kit and cards: `src/dev/gilt_gallery_shots.gd` (see its header for the command).

## The card
`CardWidget` (src/ui/card_widget.gd) now paints the Gilt card (`src/ui/card/gilt_card_face.gd`): 764:1080
proportions, modular tinted parts. Sizes (`CardWidget.SIZES`): board/power/trap 94.7x133.9 (compact field
token), hand 152.8x216, mini 110x155.5, big 240x339.3. Any other size works: give the widget a size of the
card's aspect (`GiltCardFace.ASPECT`) and it scales. New: `flip_on_hover` (true everywhere except the game
field: hovering turns the card to its rules back), `flip_t`. The card-details tooltip is gone
(`show_tooltip` does nothing). `set_ready(true)` = the pale blue "can act" glow. Do not edit the card painter
or CardWidget; report what you need.

## Rules
- Show, don't tell (CLAUDE.md): no hint captions, graphics over text, no duplicated info, short labels.
- Card wording verbatim. Do not change game rules or card data.
- No commits, no `git stash`, no publishing. Never put secrets in files. Do not run the Windows exe.
- Edit only the files your brief assigns (plus new files you create). Shared files you may touch only where
  your brief says. Re-read a file right before editing it (others work in the same checkout).
- Do not run `godot --import` (the orchestrator imports assets); do not add image assets. Need an icon that is
  not in `assets/icons/gilt/`? Use the closest existing one and list the wish in your report.
- Tests: keep every test green. When you rebuild a screen, update the tests of that screen to the new
  structure, keeping what they assert about behaviour (never delete a behaviour check to make it pass;
  replace a look-only check of the old design with one of the new). Single suite:
  `cd legion && /Applications/Godot.app/Contents/MacOS/Godot --headless --path . -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://tests/<file> --ignoreHeadlessMode -c`
  Do not run the full suite (the orchestrator does); run the suites that touch your files.
- Screenshots: windowed runs work from this shell (no sandbox). Write a SceneTree driver in `src/dev/`
  (pattern: `src/dev/rules_sections_shots.gd` or `src/dev/gilt_gallery_shots.gd`): run
  `/Applications/Godot.app/Contents/MacOS/Godot --path legion -s res://src/dev/<driver>.gd -- <out dir>`.
  Retain the final screenshots of every screen and state you touched in
  `production/qa/evidence/2026-12-05-redesign/<your area>/` (1600x1000 PNG).
- Design review loop: screenshot, compare side by side with the design PNG (crop and zoom both), list every
  difference (position, size, font, colour, spacing, line weight, glow), fix, repeat until it is very close
  and nothing looks janky. Check empty / full / long-text / disabled states too.
- Report at the end: files changed, screens and states done with evidence paths, decisions made, test
  results, anything left or needing the orchestrator (kit / card changes).
