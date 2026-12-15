class_name PlayerProfile
extends RefCounted
## The player's identity as the Gilt screens show it (top bar, main menu profile, host lobby seat, the
## bot and campaign games' seat name, the campaign map marker).
## Owner, 5 Dec 2026: player rank and card collection are shown with PLACEHOLDER values; the real systems
## come later. No season. Change the placeholders here only. (Owner, 9 Dec 2026, batch 4: the menu bars'
## placeholder coin count became the player's real gem count, GemBank.)
##
## Owner, 9 Dec 2026: the player picks their name and icon (MainMenu's profile dialog). An empty name is the
## default: the Steam persona, else "Player". Owner, 14 Dec 2026, #12 ("remove the default icons, just have the card
## icons, put the steam icon first"): the icons offered are the Steam avatar (while Steam is up, and the default) and
## the card icons mastery unlocked; the twelve default portraits are gone. A saved icon that is no longer offered (a
## removed portrait, a Steam avatar without Steam) reads as the default at read time (icon_id): the Steam avatar, else
## the first card icon, else the AVATAR_CARD art as a picture only (nothing to pick yet); the file is left as it is
## until the player next saves.
## Saved in the [profile] section of the same settings file as Customisation (its TEST path in automated
## runs, so a test never renames the player). Presentation and seat names only: never telemetry.
##
## Owner, 10 Dec 2026 (evening; design/card-collection.md): card mastery tier 2 unlocks the card's art as a player
## icon ("card:<id>"): card_icon_choices() lists the unlocked ones (CardCollection.icon_unlocked). The crop centres on each card's focal point (data/card_icons.json; default the
## centre of the upper third), carried to GiltAvatar as texture meta. The icon id travels to an online opponent with
## the seat's cosmetics (Customisation.local_cosmetics "icon"), so they see it on the lobby seat.

## Placeholder rank line under the player's name.
const RANK_TEXT := "Rank IV · Gilded"
const RANK_SHORT := "Rank IV"
## Placeholder card-collection progress from before the collection (the Collection now counts the cards owned:
## CardListScreen.collected_count); kept for older callers.
const COLLECTED := 148
## Card whose art is the avatar while there is nothing to pick (no Steam, no card icon yet): a warrior's face,
## cropped to the top of the art. Shown only, never offered (owner, 14 Dec 2026, #12).
const AVATAR_CARD := 20
## Icon id of the Steam avatar; a card icon's is "card:<id>".
const STEAM_ICON := "steam"
## The longest name kept (a lobby seat fits it; NetChat caps names at 24).
const NAME_MAX := 20
## The settings section and keys.
const SECTION := "profile"
const KEY_NAME := "name"
const KEY_ICON := "icon"

## Tests may point the store at a file of their own ("" = Customisation's file).
static var path_override: String = ""
## Bumped by every save; CloudProfile (src/net) watches it to back the profile up (docs/cloud-profiles.md).
static var revision: int = 0

static var _name: String = ""
static var _icon: String = ""
static var _loaded_path: String = ""


## The settings file in use: `path_override`, else Customisation's (its TEST path in automated runs).
static func settings_path() -> String:
	return path_override if path_override != "" else Customisation.settings_path()


## Forgets the loaded choices (the next read reloads the file). Test hook.
static func reset_cache() -> void:
	_name = ""
	_icon = ""
	_loaded_path = ""


static func _load() -> void:
	var p := settings_path()
	if _loaded_path == p:
		return
	_loaded_path = p
	var cf := ConfigFile.new()
	if cf.load(p) == OK:
		_name = clean_name(String(cf.get_value(SECTION, KEY_NAME, "")))
		_icon = String(cf.get_value(SECTION, KEY_ICON, ""))
	else:
		_name = ""
		_icon = ""


## The name shown for the local player: the chosen name, else the default.
static func display_name() -> String:
	var n := custom_name()
	return n if n != "" else default_name()


## The default name: the Steam persona when Steam is up, else "Player".
static func default_name() -> String:
	var n := SteamBridge.persona() if SteamBridge.available() else ""
	return n if n != "" else "Player"


## The chosen name ("" = the default).
static func custom_name() -> String:
	_load()
	return _name


## `n` as a name: tags and brackets dropped (NetChat.sanitize), spaces trimmed, at most NAME_MAX letters.
static func clean_name(n: String) -> String:
	var s := NetChat.sanitize(n).strip_edges()
	return s.substr(0, NAME_MAX).strip_edges()


## The icon ids offered, in picker order (owner, 14 Dec 2026, #12): the Steam avatar first (while Steam is up), then
## the card icons mastery unlocked (card_icon_choices). Empty without Steam before any card icon unlocks.
static func icon_choices() -> Array[String]:
	var out: Array[String] = []
	if SteamBridge.available():
		out.append(STEAM_ICON)
	out.append_array(card_icon_choices())
	return out


## The card icons unlocked by mastery (tier 2), in catalogue order: "card:<id>" each.
static func card_icon_choices() -> Array[String]:
	var out: Array[String] = []
	var ids := CardCollection.unlocked_icon_ids().filter(func(i): return CardArt.has_art(int(i)))
	for id in CardDB.sort_ids(ids):
		out.append(portrait_icon(int(id)))
	return out


## The card id of icon `id` ("card:<id>"; -1 for the Steam avatar or anything else).
static func icon_card(id: String) -> int:
	var tail := id.get_slice(":", 1) if id.begins_with("card:") else ""
	return int(tail) if tail.is_valid_int() else -1


static var _icon_data: Variant = null


## Where the crop of card `card_id`'s art centres (fractions of the art) and how far it zooms in:
## {"focus": Vector2, "zoom": float} from data/card_icons.json.
static func icon_crop(card_id: int) -> Dictionary:
	if not (_icon_data is Dictionary):
		var d: Variant = null
		if FileAccess.file_exists(ICON_DATA):
			d = JSON.parse_string(FileAccess.get_file_as_string(ICON_DATA))
		_icon_data = d if d is Dictionary else {}
	var data: Dictionary = _icon_data
	var df: Variant = data.get("default_focus", [0.5, 0.3])
	var f: Variant = (data.get("focus", {}) as Dictionary).get(str(card_id), df) if data.get("focus") is Dictionary else df
	var focus := Vector2(0.5, 0.3)
	if f is Array and (f as Array).size() == 2:
		focus = Vector2(clampf(float(f[0]), 0.0, 1.0), clampf(float(f[1]), 0.0, 1.0))
	var z: Variant = (data.get("zoom", {}) as Dictionary).get(str(card_id), data.get("default_zoom", GiltAvatar.DEFAULT_ZOOM)) \
		if data.get("zoom") is Dictionary else GiltAvatar.DEFAULT_ZOOM
	return {"focus": focus, "zoom": clampf(float(z), 1.0, 4.0) if (z is float or z is int) else GiltAvatar.DEFAULT_ZOOM}


## The icon crop data (per-card focal points).
const ICON_DATA := "res://data/card_icons.json"


## The icon id of card `card_id`'s art ("card:<id>").
static func portrait_icon(card_id: int) -> String:
	return "card:%d" % card_id


## The default icon: the Steam avatar while Steam is up, else the first card icon, else the AVATAR_CARD art (shown,
## not offered: nothing to pick yet).
static func default_icon() -> String:
	if SteamBridge.available():
		return STEAM_ICON
	var cards := card_icon_choices()
	return cards[0] if not cards.is_empty() else portrait_icon(AVATAR_CARD)


## The icon in use: the saved choice while it is still offered (a removed default portrait, a Steam avatar without
## Steam or a card icon no longer unlocked is not), else the default. Read time only: the file is not rewritten.
static func icon_id() -> String:
	_load()
	return _icon if _icon != "" and _icon in icon_choices() else default_icon()


## The avatar texture of the icon in use; drawn as a circle by GiltAvatar.
static func avatar() -> Texture2D:
	return icon_texture(icon_id())


## The texture of icon `id`: the Steam avatar (null while Steam is still loading it) or a portrait's art.
## The Steam avatar is a whole face: it carries GiltAvatar's "avatar_zoom" 1.0 (card art is zoomed in).
static func icon_texture(id: String) -> Texture2D:
	if id == STEAM_ICON:
		var t := SteamBridge.avatar_of(SteamBridge.my_id())
		if t != null:
			t.set_meta(GiltAvatar.ZOOM_META, 1.0)
		return t
	var card := icon_card(id)
	if card < 0:
		card = AVATAR_CARD
	var p := CardArt.path_for(card)
	if not ResourceLoader.exists(p):
		return null
	var t: Texture2D = load(p)
	var crop := icon_crop(card)
	t.set_meta(GiltAvatar.FOCUS_META, crop["focus"])
	t.set_meta(GiltAvatar.ZOOM_META, crop["zoom"])
	return t


## The avatar of a lobby seat whose player chose icon `icon` (NetSession.lobby_state "host_icon" / "guest_icon"): a
## card icon's art, else `steam_avatar` (their Steam avatar, or null).
static func seat_avatar(icon: String, steam_avatar: Variant) -> Texture2D:
	if icon_card(icon) > 0:
		var t := icon_texture(icon)
		if t != null:
			return t
	return steam_avatar as Texture2D


## Saves the player's name (`n` cleaned; "" or the default name itself = the default) and icon `icon`
## (an id of icon_choices(); an unknown id or the Steam avatar = the default). A card icon is kept by its id even when
## it is the default today, so an earlier card's icon unlocking later does not change the player's pick.
static func save(n: String, icon: String) -> void:
	_load()
	var nm := clean_name(n)
	_name = "" if nm == default_name() else nm
	_icon = icon if icon in icon_choices() and icon != STEAM_ICON else ""
	var cf := ConfigFile.new()
	cf.load(settings_path())   # keep the other sections ([customise], [ui], [progress] ...)
	cf.set_value(SECTION, KEY_NAME, _name)
	cf.set_value(SECTION, KEY_ICON, _icon)
	cf.save(settings_path())
	revision += 1


## The copies of card `card_id` the player owns (CardCollection; it was a placeholder 3 before the collection).
static func owned_count(card_id: int) -> int:
	return CardCollection.owned_count(card_id)
