# LAN hosting and refactor: report (19 Dec 2026, version 0.8.27)

Nothing is committed or published. Every stage has a restore point: `git for-each-ref refs/checkpoints`.

## What is new: LAN

Host Game opens the game over Steam and on the local network at once, with a switch for the network. Join Game shows both in one
list. The player and the spectators can each come over either. How it works and the list to test by hand (two computers, real
Steam): `design/multiplayer-steam-and-lan.md`.

## What changed in the code

| | 0.8.26 | 0.8.27 |
|---|---|---|
| Game code | 120,488 lines in 348 files | 111,502 lines in 389 files |
| Largest file | 3,005 lines | 1,733 lines |
| Old screenshot scripts | 231 | 26 |
| Full test run | 427 s | about 110 s |
| Engine errors logged by the tests | 185 (counted halfway) | 13, mostly from tests that feed in bad data |

- One way to save a file that a crash can not break, used by every store; one owner of the settings file; one answer to "is this a
  test run".
- The biggest files are split by job: prompts, effects, main menu, main screen, card browser, campaign map, series, rewards, deck
  select, details pane.
- One kit for buttons, dialogs, scrolling, toasts and animation helpers (`kit-guide.md`), with the old copies removed.
- About 10,000 lines of game code fewer than right after the LAN work: dead or duplicated code, among it a second card painter and
  a board drawing shortcut that measured no faster.
- 24 kinds of code warning count as errors now.
- The export starts the finished Mac app and loads every script in it. It found a build that could not start.

## Bugs fixed

The list is section 1 of `MASTER-LIST.md`. Found later and fixed as well:

- A crash after a campaign run ended, before Claim, lost the run's gems.
- The tutorial clock kept the previous lesson's time.
- A button in the online pause panel could vanish under the pointer.
- The chat preview bubble could stay shrunken or shifted.
- History: games with several rewards pushed Save deck and View full deck out of view.
- A changed client could cause a script error on the host.
- Test runs signed in to the Steam account of whoever was at the computer.

## Small differences you may notice

- Cards with a varying stat (Loak, Mirrorflesh Construct, Ultimate Dragon, Mimic) show "?" on the card, as in the details pane.
- Esc and other keys do nothing on a page while Settings is open over it (Decks, deck builder, Customise, gem shop, card list, History).
- Dialogs fade without growing under Reduced motion.
- A volume slider saves when you let go.
- A guest with an empty name is called "Player".
- The bot plays about as well as before: 191 wins in 400 games against its old self. A small loss can not be ruled out.

## Checks

- **Tests:** 5,541 of 5,541 pass, and 147 of 147 for the project's own tools.
- **Rules:** 298 fixed records of seeded games, series and campaigns against 0.8.26. 270 are identical. The other 28 come from listed
  fixes: 9 show a corrected card cost (same result), 10 series have one step fewer in the draft (same result), 9 bot games play
  differently because the bot's mistakes are fixed (same winners).
- **Saves:** files written by 0.8.26 load and keep their values.
- **Screens:** 42 fixed screens. They differ in the version number, the moving glint on the HP bar, the turn clock, and one label
  hidden behind the campaign rewards page. 60 pages of drawn cards are equal to the pixel, apart from the "?" stats.
- **Online:** 6,050 recorded cloud requests are equal. 0.8.26 and the new code play each other over a local connection, either way round.
- **Builds:** all four exported. The Mac app starts without a window and loads all its 389 scripts. Nobody has played it yet.

Not tested: real Steam, two computers, the network permission prompts of macOS and Windows, and the Windows build (its scripts are
the same as the Mac's; the program itself was not started).

## Questions for you

1. Delete the 28 duplicate tests in `tests-removed.md`? Each is covered by another test. A safety check wants a person to say yes.
2. The choices in section 4 of `MASTER-LIST.md`. Nothing there was changed.
3. LAN, as built; say if you want any of it different:
   - the title of the list is "Players";
   - a game of another version is listed without a Join button;
   - someone without a chosen name is listed as "Player" (a Steam name is never sent out on the network);
   - anyone on the network may join;
   - a running LAN series is listed with Watch;
   - switching the network off disconnects those who came that way.
   LAN traffic is not encrypted.
4. Commit and publish?
