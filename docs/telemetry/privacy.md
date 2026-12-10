# Legion gameplay statistics: privacy note (draft for the release)

Status: an accurate description of what the current build does. It is NOT legal advice. The owner's
view that the data is non-personal is recorded as an intent to minimise data, not as a legal
finding: a stable pseudonymous id plus a long gameplay history may still be personal data (for
example under the UK and EU GDPR). Review this before public distribution. Release questions are
listed at the end.

## Player-facing text (Settings, under "Share anonymous gameplay statistics", on by default)

> Sends anonymous match statistics (draft picks, decks, cards played, game times and results) to
> help balance Legion, and keeps your own statistics and game history with a one-way code made from
> your Steam account so they follow you to other computers. It also backs up the name, icon and decks you save. No Steam
> name, chat or Steam profile details are sent. Turning this off stops collection and syncing and
> deletes statistics not yet sent.

(`Telemetry.PRIVACY_NOTE`, updated 20 Oct 2026 for C1 and C2, 9 Dec 2026 for cloud profiles, and 10 Dec 2026 for the
game history.)

## What is collected

- Gameplay only: draft offers and picks, reward choices, starting decks, cards drawn, played and
  activated, duel and series results, turn counts, HP and AP totals, and (since 20 Oct 2026) how
  long each duel and each turn took, and the name of a structure deck played (fixed game content;
  custom deck names are not sent in match statistics).
- The player's own statistics and game history (see "Cloud statistics" and "Cloud game history" below).
- Identifiers: a random Firebase anonymous id for this installation, a random profile id, random
  series/duel/session ids, and, when Steam is running, a salted one-way hash of the Steam ID.
- Technical: game build, card-data version, operating system family (for example "Windows"),
  timestamps.

- The player's cloud profile (9 Dec 2026, [../cloud-profiles.md](../cloud-profiles.md)): the name
  and icon they chose (the default name is never sent) and their saved decks, including the deck names
  and descriptions they typed. One document per anonymous uid, readable and writable only by that uid.

Not collected: real names, Steam persona names, raw Steam IDs, chat, email, friends or contacts, device
fingerprints, IP addresses (Firebase may still see them as part of any HTTPS request), pointer
movement or anything outside Legion matches.

In network games the host's report includes both seats' gameplay, including cards the opponent
held. This goes only to the developer's database, never to the other player and never into the
multiplayer game log.

## Cloud statistics (20 Oct 2026)

- What: the record shown in Decks > Statistics: the player's finished duels (mode, result, turns,
  duel and own-turn time, deck name, starting deck card ids, cards played, summons, damage), series
  results and draft-pick counts. This includes the names the player gave their own custom decks.
- Where: one Firestore document per player, keyed by the salted Steam-ID hash; the raw Steam ID is
  never stored. Only an anonymous install that has claimed that hash can read or write it.
- Integrity: the claim is not verified (owner decision). A modified client could read or change
  another player's statistics if it knows or computes their hash (the salt ships in the game). Treat
  the hash as pseudonymous, and the document as self-reported.
- Without Steam, with the setting off, or offline, statistics stay on this computer only (the
  Statistics window says so). Turning the setting off stops syncing; the cloud copy stays until the
  owner deletes it (`delete-stats <hash>` or `delete-uid <uid>` in the admin tool).

## Cloud game history (10 Dec 2026)

- What: the records of the History screen: each campaign run and duel series the player finished or abandoned (result,
  date, time played, gems, the final deck's card ids and upgrades, the campaign's seed, floors, HP and path, the
  series' mode, score and per-game HP, turns, most played card and rewards), including the names the player gave their
  own decks. Opponents are NOT named in the cloud copy ("Opponent"): their name is another player's chosen name or
  Steam persona. The local file on this computer keeps it.
- Where and who: as the cloud statistics above (one document per salted Steam-ID hash, unverified claim, the same
  setting, the same fallbacks to this computer only). The owner erases it with `delete-stats <hash>` or `delete-uid`.

## Player control

- The setting is on by default. Turning it off stops all collection and upload at once, and the
  local queue of statistics not yet sent is deleted from the device.
- Statistics already sent are not deleted automatically when the setting is turned off. The owner
  can delete every record of one installation with the admin tool (`delete-uid`). The player needs to
  tell the owner their installation id: the developer tool `--inspect` prints its first characters,
  and a player-facing way to read it does not exist yet (release question 3).
- Data is kept indefinitely (owner decision, 17 Oct 2026). There is no automatic age-based deletion.

## Release questions for the owner

1. Is default-on with this note enough for the release markets (GDPR and UK GDPR consent or
   legitimate-interest basis, store-page disclosure, children)? Get advice.
2. Indefinite retention needs a stated purpose and a review point in the privacy policy.
3. Deletion requests need a contact route and a way for players to find their id.
4. The Steam hash is reversible by anyone who holds both the salt (shipped in the game) and the data.
   Treat it as pseudonymous, not anonymous.
5. Firebase (Google) is a processor. Its terms and data location (Firestore `(default)`) belong
   in the privacy policy.
6. Cloud statistics include free-text custom deck names typed by the player and can be read by
   anyone who claims the player's hash (unverified link). Decide whether the privacy policy should
   name this, or whether custom deck names should be left out of the cloud copy.
7. A player-facing way to delete the cloud statistics does not exist yet (owner tool only).
8. Cloud profiles store the player's chosen name and free-text deck names and descriptions under the
   "Share anonymous gameplay statistics" setting, whose label says "anonymous". Decide whether to reword
   the label or give the backup its own setting (docs/cloud-profiles.md, open questions).
