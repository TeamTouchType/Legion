class_name PlayerProfile
extends RefCounted
## The player's identity as the Gilt screens show it (top bar, main menu profile, host lobby seat).
## Owner, 5 Dec 2026: player rank, card collection and coins are shown with PLACEHOLDER values; the real
## systems come later. No gems, no season. Change the placeholders here only.

## Placeholder coin balance shown in the top bars.
const COINS_TEXT := "2,480"
## Placeholder rank line under the player's name.
const RANK_TEXT := "Rank IV · Gilded"
const RANK_SHORT := "Rank IV"
## Placeholder card-collection progress (owned of collectable); the total comes from CardDB.
const COLLECTED := 148
## Card used for the placeholder avatar portrait (a warrior's face, cropped to the top of the art).
const AVATAR_CARD := 20


## The name shown for the local player: the Steam persona when Steam is up, else "Player".
static func display_name() -> String:
	var n := SteamBridge.persona() if SteamBridge.available() else ""
	return n if n != "" else "Player"


## Placeholder avatar texture (a card portrait); drawn as a circle by GiltAvatar.
static func avatar() -> Texture2D:
	var p := CardArt.path_for(AVATAR_CARD)
	return load(p) if ResourceLoader.exists(p) else null


## Placeholder "x owned" count for a card in the collection views (until a collection exists every
## collectable card counts as owned three times, the deck copy limit).
static func owned_count(_card_id: int) -> int:
	return 3
