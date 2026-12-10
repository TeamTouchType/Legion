# Cloud profiles: the player's name, icon and decks in Firestore

Implemented 9 Dec 2026. Owner request: "We need to start saving profiles for the players in firebase we need to
save things like their decks/profiles".

- Client: `legion/src/net/cloud_profile.gd` (`CloudProfile`), ticked by the Telemetry node.
- Rules: `firebase/firestore.rules`, in the "cloud profiles" section.
- Tests:
  - `legion/tests/unit/cloud/cloud_profile_sync_test.gd` (GdUnit, fake HTTP, no network);
  - `firebase/tests/rules.test.js` ("profiles:" tests and the REST protocol test);
  - `firebase/tests/admin.test.js` (erasure).

It uses the telemetry HTTP and auth path ([telemetry/README.md](telemetry/README.md)): the same anonymous
Firebase uid, the same `TelemetryHttp` transport, the same environments and kill switches. There is no
backend (Spark plan).

## Data model

There is one document per anonymous Firebase uid. The collection depends on the build's telemetry environment:

| Environment | Collection |
|---|---|
| `playtest`, `production` (the players' real copies) | `player_profiles/{uid}` |
| `dev` (the editor, `Legion-dev-*` builds) | `dev_player_profiles/{uid}` |
| `test` (only with `--telemetry-env=test` plus `--telemetry-emulator` or `--telemetry-live`) | `test_player_profiles/{uid}` |

The rules also require the document's `env` field to match its collection, so a dev build cannot write a
player's copy even with a hand-edited request.

Fields (all required unless marked optional, nothing else allowed; `schema: 1`):

| Field | Type | Meaning |
|---|---|---|
| `schema` | int | 1. A client never overwrites or restores from a document with a higher schema. |
| `uid` | string | Equals the path uid. |
| `env` | string | `playtest` / `production` / `dev` / `test`; it must match the collection. |
| `build` | string ≤ 48 | The build label, for example `0.8.13` or `0.8.13-editor`. |
| `display_name` | string ≤ 32 | The name the player chose. `""` means the default, which is never uploaded: the default is the Steam persona name, or "Player". |
| `icon` | string | `""` (default), `steam` (the Steam avatar) or `card:<id>` (a card portrait). |
| `has_profile` | bool | False when the install never saved a profile. |
| `steam_hash` | string | The telemetry's salted one-way hash of the Steam ID (32 hex), or `""` without Steam. It is never the raw Steam ID. |
| `steam_link` | string | `unverified` when there is a hash, otherwise `none`. |
| `has_decks` | bool | False when the install has no decks file. True with an empty list means the player deleted every deck. |
| `deck_count` | int ≤ 1000 | The number of decks. |
| `decks_enc` | string | `json`, or `gzip64` (base64 of gzip JSON) when the JSON is over 200,000 characters. |
| `decks` | string ≤ 200,000 | The deck list in `DeckStore`'s own shape: `[{name, cards: [ids], description, created}]`. |
| `saved_at` | int | Client clock (ms) at upload. Informational only. |
| `gems` | int, **optional** | The player's gem total (`GemBank`, 9 Dec 2026, batch 4), 0 to 1,000,000,000. Written only once the install has saved a total; documents without it (every build before the gem total) stay valid and read back as "no total". |
| `gems_spent` | int, **optional** | Card collection (10 Dec 2026): the gems spent so far on this profile (`GemBank.spent`), 0 to 1,000,000,000. Written with `gems`; missing reads as 0. |
| `collection_enc` | string, **optional** | `json` or `gzip64`, the encoding of `collection`. Present exactly when `collection` is. |
| `collection` | string, **optional** | Card collection (10 Dec 2026, design/card-collection.md): `CardCollection.snapshot()` (owned copies with their uid, finish and art; mastery plays and wins per card; chosen borders), JSON, or base64 gzip JSON when longer than 300,000 characters; at most 300,000 characters. Written once a collection file exists. |
| `updated_at` | timestamp | Server time (a `REQUEST_TIME` transform; the rules require `== request.time`). |

### Why one document, with the decks as a string

I picked one document per player, holding all decks as one string, over one document per deck:

- **One read per launch and one write per change.** A document per deck would need a list query at start-up
  (one read per deck). A rename or delete would need deletes, and the rules would have to allow listing.
- **Atomic.** The cloud copy is always a whole, consistent deck list. A deleted deck cannot be left behind
  as an orphan document.
- **Fits Firestore's limits.** A deck is at most about 1 KB: 99 card ids plus a 280-character description and
  a name. 200 decks is about 200 KB, well under the 1 MiB document limit. Past 200,000 characters the
  list is gzipped, which holds about 1,000 decks, the cap.
- **Rules can validate it.** Firestore rules cannot loop over an array of maps. So the rules check the type
  and size of the string, and the client checks each deck field by field when it reads one back. A cloud
  copy is treated as untrusted input (`CloudProfile.canonical_decks`).
- The `decks` field is excluded from indexing (`firestore.indexes.json`), like the telemetry bodies.

## Sync rules

**Upload.** `PlayerProfile.save`, every decks-file write (`DeckStore._write`) and every gem change (`GemBank`) bump a
`revision` counter.
These are the only edits outside `src/net` and `src/telemetry`: one line each in `player_profile.gd` and
`deck_store.gd`.
- The service waits 5 s after the last change (`cloud_profile.debounce_s`), then sends one full replacement
  of the document (`documents:commit`).
- It only writes when the content (profile plus decks) differs from the cloud copy. A save that changes
  nothing sends nothing, and an install with nothing saved never writes at all.

**Download at start-up.** It reads the document once per run, before any write:

| Local | Cloud | Result |
|---|---|---|
| Missing (new install: no `[profile]` section / no `decks.json`) | Present | The cloud copy is restored locally; nothing is written back. |
| Present | Present or absent | Local is kept and pushed over the cloud copy (local always wins). |
| Missing at start-up, but decks saved before the read answered | Present | Merged: cloud decks plus local decks, local wins on the same name. |
| `decks.json` unreadable | Present | The bad file is kept as `decks.json.corrupt`, then the cloud decks are restored. An unreadable file never overwrites the cloud decks. |
| Deleted every deck (`decks.json` holds `[]`) | Has decks | Local is kept: the empty list is pushed. Deleted decks do not come back. |
| No gem total (`[progress] gems` never saved) | Has `gems` | The cloud total is restored locally (a new install). |
| Gem total | Has `gems` | Merged (`CloudProfile.merge_gems`): earned = the larger of (total + spent) of the two copies, spent = the larger spent, total = earned - spent. Restored locally when it differs; pushed when the local copy is ahead. |
| Card collection (or none) | Has `collection` | Merged both ways (`CardCollection.merge`): the union of copies by uid, the larger mastery plays and wins per card, the newer border choice. The union is pushed. |
| Unreadable `card_collection.json` | Has `collection` | The bad file is kept as `card_collection.json.corrupt`; the cloud copies merge back in. |

**The gem merge (card collection, 10 Dec 2026).** Until gems could be spent the larger total won. Now that copies
are bought and spun, the backup also keeps the gems spent: of two copies the one that has seen more earning and the
one that has seen more spending both count, so a purchase made offline (its push never sent) is never undone by an
older, larger backup, and gems earned on another install still arrive. Builds before it wrote no `gems_spent`
(read as 0), which gives the old rule.

When something is restored, `Telemetry.cloud_profile_restored(parts)` fires (any of `"profile"`, `"decks"`,
`"gems"`, `"collection"`) so a screen that shows them can refresh. The gem counts of the menu bars follow `GemBank.revision`, so a
restored total shows at once. No screen listens yet; see the open questions below.

**Offline and failures.** The service never blocks and never shows an error.
- The local files are the queue. Whatever still differs is pushed at the next backoff step or the next launch.
- Offline, timeout, 408, 429 and 5xx back off with `min(900 s, 5 s · 2^n) · U(0.5, 1)`.
- A 401 refreshes the token.
- Three refusals in a row (403 or another 4xx) stop the cloud copy for that run, so a missing rules deploy
  costs 3 requests per launch.
- A new anonymous uid (a revoked refresh token) reads its own document first.

**When it is off.**
- With "Share anonymous gameplay statistics" off (`[privacy] share_gameplay_stats`), with any telemetry kill
  switch, or in any automated run, the backup stays on this computer only.
- Automated runs are GdUnit, every `-s` script and `--*-shots` drivers. Their decks and settings files are
  the test ones, and the service refuses to start when `DeckStore.PATH` is the test path. These runs also
  resolve to environment `test` with network target `none`.
- `cloud_profile.enabled: false` in `legion/data/telemetry_config.json` turns off only this feature.
- Turning the setting off does not delete the cloud copy.

**Quota (Spark).** 1 read per launch and about 1 write per deck-builder or profile save, at most once per 5 s.
At 20 players that is well under 1 % of the 50k reads and 20k writes allowed per day. Storage is about 1 to 50 KB per player.

## Security rules

`player_profiles/{uid}`, `dev_player_profiles/{uid}` and `test_player_profiles/{uid}`:
- **get**: only `request.auth.uid == uid`.
- **create, update**: only `request.auth.uid == uid`, and the complete shape above must be valid. That means:
  - exactly the 15 fields, plus the optional `gems` and `gems_spent` (`profileOptional()`), ints from 0 to
    1,000,000,000, and the optional `collection` / `collection_enc` (both or neither; `json` | `gzip64`, 2 to
    300,000 characters);
  - the types and sizes listed;
  - the icon pattern;
  - the hash is 32 hex characters, and the link agrees with it;
  - `env` matches the collection;
  - `updated_at == request.time`.
  A partial update fails, because the old `updated_at` is not `request.time`.
- **list, delete**: always denied. No client can enumerate players or delete anything. The owner erases one
  uid with `node tools/legion-admin.js delete-uid <uid> --confirm`, which now also deletes that uid's
  documents in all three collections.

These rules prove "the same installation" only, like all telemetry. A modified client can write any
well-formed profile into its own document. It cannot read or write anyone else's.

## Privacy

Stored:
- the player's own chosen name (if they set one);
- their icon choice;
- their decks, including deck names and descriptions, which are free text they typed;
- their gem total;
- the build;
- the environment;
- the anonymous uid;
- the salted Steam-ID hash already used by telemetry (flagged unverified).

Not stored: email, the raw Steam ID, the Steam persona name, the Steam avatar image, friends, chat or IP
addresses. Firebase may still see the IP address as part of any HTTPS request.

No personal data goes in a URL. The only path segment is the pseudonymous anonymous uid, as for the telemetry
submissions. The name and decks travel in the HTTPS request body.

The Settings privacy note (`Telemetry.PRIVACY_NOTE`) now says the name, icon and decks are backed up. The
privacy draft is updated too: [telemetry/privacy.md](telemetry/privacy.md).

## Owner step: deploy the rules (not done by the agent)

Nothing was deployed. From the repository root, logged in to the Firebase CLI as the owner:

```
cd firebase
firebase deploy --only firestore:rules,firestore:indexes --project rldb-b5593
```

Before deploying, optionally run the rules and admin tests on the emulators (needs `npm install` and Java 21):

```
cd firebase
npm install
npm test
```

The rules file differs from the 20 Oct deploy only by comments and by the new cloud-profile section. The
existing telemetry and statistics rules are unchanged. Until the rules are deployed, every client gets a 403
and stops after 3 tries per launch; the game is unaffected.

## Open questions for the owner

1. **Across machines.** The key is the per-install anonymous uid, so a backup comes back after a reinstall
   that kept `user://telemetry/credential.cfg`, not on a new computer. It also does not survive deleting
   the whole `app_userdata` folder.
   - Restoring on another computer would mean keying by the unverified Steam hash, as the statistics do (rules
     plus `stats_links`).
   - Anyone who computes a player's hash could then read and overwrite that player's decks and name. The
     salt ships in the game, and Steam IDs are enumerable.
   - A verified link needs a trusted server (not on Spark).
   - Steam Cloud syncing of the credential file (needs the game's own App ID) is a third option.
2. **Consent.** The backup follows the "Share anonymous gameplay statistics" setting. That setting's label
   says "anonymous", but it now covers a chosen name. Options:
   - keep it as is;
   - reword the label;
   - add a separate "Back up my profile and decks" setting.
3. **Playtest and production share one collection**, so playtest profiles carry over to the release. They
   could be split instead (`playtest_player_profiles`).
4. **Refreshing after a restore.** The main menu does not yet listen to `Telemetry.cloud_profile_restored`. A
   restore happens a second or two after start-up, so the menu shows the default name until it is next drawn.
5. Campaign progress and the tutorial flag (`PlayerProgress`, `[progress]`) are not backed up yet. The gem total
   is (9 Dec 2026, batch 4); the list of series already paid (`[progress] paid`, so a series' gems are paid once
   per install) is not, which is harmless: a series end is only shown on the install that played it.
6. **Gems and the rules deploy.** Until the rules with the optional `gems` field are deployed, a client that has
   gems gets a 403 on every push (the old rules allow no extra field) and stops after 3 tries per launch; its
   profile and decks are then not backed up either. Deploy the rules with this build.
7. **Card collection and the rules deploy (10 Dec 2026).** The rules with `gems_spent` / `collection` /
   `collection_enc` must be deployed with the build that writes them. Until then a push carrying them is refused
   (403); the client then sends the older shape (no collection, no `gems_spent`) for the rest of that launch
   (`CloudProfile.legacy_fields`), so the profile, decks and gem total stay backed up, only the collection is not.
