# Multiplayer over Steam and the local network

19 December 2026. One hosted game is open to Steam friends and to the local network (LAN) at the same time, and Join
Game lists both. This replaces the separate, switched-off Host LAN and Join LAN panels.

## For the player

- **Host Game** opens the Steam lobby and opens the game on the local network. The **LAN** switch under the seats turns
  the local network part on or off; it is on at first and remembered. Without Steam, the game is open on LAN alone. With
  Steam off and the switch off there is no lobby, so the seat and the start button are disabled.
- **Join Game** shows one list. A small Steam or LAN icon marks each row. Games that can be joined come first.
  **Join** takes the open seat; **Watch** (LAN) means the seat is taken. No address is ever typed.
- A host found both ways is listed once: the Steam row, unless only the LAN one can be joined (Steam offers no lobby
  while a series runs).
- A LAN game on another game version shows that version and has no button.

## How it works

| Part | File (`legion/src/net/`) | Job |
|---|---|---|
| `NetSession` | `net_session.gd` | Seats, spectators, views, commands, chat. Knows peers by id, not how they connected |
| `NetSpectators` | `net_spectators.gd` | Host: who watches, whose side, and who may see which cards |
| `LobbyState` | `lobby_state.gd` | What a lobby screen shows, typed |
| `CombinedPeer` | `transport/combined_peer.gd` | One Godot server peer over several listening peers |
| `NetTransport` | `transport/net_transport.gd` | The few calls both transports share |
| `SteamTransport` | `transport/steam_transport.gd` | Steam lobby, Steam socket, verified Steam ids |
| `LanTransport` | `transport/lan_transport.gd` | ENet server and client, port choice |
| `LanBeacon` | `transport/lan_beacon.gd` | The beacon's bytes: encode, decode, check |
| `LanAnnouncer` | `transport/lan_announcer.gd` | Host: sends the beacon |
| `LanDiscovery` | `transport/lan_discovery.gd` | Guest: hears beacons, keeps the list |

`CombinedPeer` is a `MultiplayerPeerExtension` written in GDScript. Each client gets an id that is unique across
transports (its own id when free, else a new one), so two clients that pick the same id do not collide. Transfer mode,
channel and order are kept. A transport can be added or removed while the others carry on: Steam answers later than LAN,
and the LAN switch works while the lobby is open.

The alternative, one multiplayer API per transport with a relay node, was not built: every message, disconnect and
sender check would have needed two paths.

### Seats and spectators

- The first to join is the opponent, whatever the transport. Everyone later watches, at most 6 in all.
- A guest reconnects over the transport they joined with. Reconnecting never moves them to the other one.
- A LAN player whose game restarted finds the running series in Join Game, and their seat is still theirs.
- Switching LAN off disconnects the players and spectators who came over LAN, and nobody else.
- A series is recorded as Online or LAN by how the opponent was connected when it started or resumed.

### Saved series

Both kinds of save reopen in the lobby and can be resumed over either transport. Who may take the saved seat:

| Guest arrives over | The save has a Steam id | The save has no Steam id |
|---|---|---|
| Steam | The same Steam account only | The same install token |
| LAN | The same install token | The same install token |

A LAN packet's claim to be a Steam account is never used: nothing can verify it.

The install token is a random value kept in `user://legion_sessions.cfg`. From this version it is sent over Steam too;
older versions used a different one for each Steam lobby. **So a series last saved against a 0.8.26 guest over Steam
must be resumed over Steam once.** After that the save holds the new token and LAN works.

## Messages

The session's messages (Godot RPCs) are unchanged. Godot numbers them by method name and compares a checksum, so adding,
removing or renaming one in `NetSession` breaks play between versions. New data goes in existing dictionaries.

| Guest | Host | Over Steam |
|---|---|---|
| 0.8.27 | 0.8.26 | Expected to work as before. The host has no LAN part |
| 0.8.26 | 0.8.27 | Expected to work as before. The guest sees the Steam lobby only |

Over LAN the versions must be equal, because there is no Steam update to bring both players level.

### The beacon

UDP, once a second, to ports 24670, 24671 and 24672, at the broadcast address, each private network's `x.y.z.255` and
this computer. At most 132 bytes, under 2 KB/s in all. Integers are little-endian.

| Bytes | Field | Accepted |
|---|---|---|
| 4 | Magic `LGNB` | Exact |
| 1 | Format | 1 |
| 1 | Flags: in a series, seat open, full, closed | No other bit |
| 1 | Best of | Odd, 1 to 99 |
| 1 | Game being played | 0 to best of |
| 2 | Game port | Not 0 |
| 8 | Random session id, new each time LAN opens | Any |
| 1 + n | Game version | 1 to 16 of `- . 0-9 A-Z a-z` |
| 1 + 4n | Name, as code points | 1 to 24, no control or text-direction characters |

A beacon with the closed flag removes the game at once; otherwise it goes 3.5 seconds after its last beacon.

### Numbers

| Setting | Value | Where |
|---|---|---|
| Game port | 24680 to 24687, then any free port | `LanTransport.HOST_PORTS` |
| Beacon ports | 24670 to 24672 | `LanBeacon.PORTS` |
| Beacon interval / expiry | 1 s / 3.5 s | `LanAnnouncer`, `LanDiscovery` |
| Games listed | 16, at most 4 from one address | `LanDiscovery` |
| Packets read per second | 200, at most 20 from one address | `LanDiscovery` |
| Time to say hello (LAN) | 10 s | `NetSession.HELLO_SECONDS` |
| Unanswered connection tried again | 5 s on LAN, 25 s on Steam | `connect_seconds()` of each transport |

A port counts as free only when it is free for IPv4 alone and for every address. macOS lets two programs share a port that
way, and the IPv4 one then takes every packet (measured: a system-chosen port was already held 127 times in 20,000 with
100 ports in use).

## Security notes

- The host decides everything, as before. A dishonest host can still cheat.
- **Anyone on the same network can join or watch a game while LAN is on.** There is no password and no kick button. On
  public Wi-Fi, switch LAN off.
- The beacon never holds a Steam id, lobby id, token or Steam name. A player who has not chosen a name in their profile
  appears as "Player" in the list. Their displayed name is sent only to people they connect to.
- Steam ids and the lobby id are left out of everything sent to LAN players.
- LAN traffic is not encrypted. Someone recording the network, or a dishonest host you have joined, could learn your
  install token and take your seat in a saved LAN game. They gain nothing else: the token opens no account. Closing this
  gap needs a new message, and so a break with 0.8.26.
- Received beacons are limited, checked byte by byte, and accepted from local addresses only. A view that claims more
  than 16 MB is dropped before it is unpacked.

## Systems

- **macOS 15 and later** asks once whether Legion may use the local network. The text comes from
  `NSLocalNetworkUsageDescription` in the export preset. If refused, LAN games are not found and cannot be hosted for
  others; Steam is not affected. It can be changed in System Settings, Privacy & Security, Local Network. macOS may ask
  again for a new build.
- **Windows** may show a firewall prompt the first time a game is hosted or Join Game is opened. Allow private networks.
- Some guest and office Wi-Fi networks block traffic between computers. Nothing in the game can change that.

## Decisions the owner may change

1. Panel title "Players" (was "Friends"), and "No games found" when the list is empty.
2. A LAN game on another version is shown without a button instead of hidden.
3. "Player" is broadcast instead of the Steam name when no name was chosen (`NetSession.beacon_game`).
4. Anyone on the network may join; there is no approval step.
5. A running LAN series stays listed, so it can be watched or rejoined.
6. Switching LAN off disconnects LAN players at once.

## To test by hand

Real Steam and a second computer cannot be tested automatically. Both computers need the same build.

**Two computers, same network, Steam off on both**

- [ ] A opens Host Game. Allow the network prompt. B opens Join Game: A appears within about two seconds.
- [ ] B joins, both ready up, play one game.
- [ ] Turn B's Wi-Fi off for ten seconds during a game. A shows the pause, then B returns by itself.
- [ ] Save between games and quit. Resume on A; B joins again and the score is kept.
- [ ] A leaves Host Game: A disappears from B's list.

**Steam on, two accounts that are friends**

- [ ] On the same network, A is listed once on B, with the Steam icon. Join and play a game.
- [ ] From another network, B still sees and joins A over Steam.
- [ ] Save that series, close Steam on B, resume on A: B gets the seat back over LAN.
- [ ] With a third player on LAN only: one plays over Steam, the other watches over LAN. Try chat and letting them see cards.
- [ ] A 0.8.26 build and this build play a game over Steam, hosting once each way.
