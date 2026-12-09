class_name PlayerProfile
extends RefCounted
## The player's identity as the Gilt screens show it (top bar, main menu profile, host lobby seat, the
## bot and campaign games' seat name, the campaign map marker).
## Owner, 5 Dec 2026: player rank and card collection are shown with PLACEHOLDER values; the real systems
## come later. No season. Change the placeholders here only. (Owner, 9 Dec 2026, batch 4: the menu bars'
## placeholder coin count became the player's real gem count, GemBank.)
##
## Owner, 9 Dec 2026: the player picks their name and icon (MainMenu's profile dialog). The icon is the
## Steam avatar (the default while Steam is up) or one of PORTRAITS (card art cropped to a face; the default
## without Steam is AVATAR_CARD). An empty name is the default: the Steam persona, else "Player".
## Saved in the [profile] section of the same settings file as Customisation (its TEST path in automated
## runs, so a test never renames the player). Presentation and seat names only: never telemetry.

## Placeholder rank line under the player's name.
const RANK_TEXT := "Rank IV · Gilded"
const RANK_SHORT := "Rank IV"
## Placeholder card-collection progress (owned of collectable); the total comes from CardDB.
const COLLECTED := 148
## Card used for the default avatar portrait without Steam (a warrior's face, cropped to the top of the art).
const AVATAR_CARD := 20
## The card portraits offered as icons, in picker order (faces near the top of their art).
const PORTRAITS := [20, 16, 30, 13, 99, 68, 24, 38, 96, 224, 223, 97]
## Icon id of the Steam avatar; a portrait's is "card:<id>".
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


## The icon ids offered, in picker order: the Steam avatar (while Steam is up), then the portraits.
static func icon_choices() -> Array[String]:
	var out: Array[String] = []
	if SteamBridge.available():
		out.append(STEAM_ICON)
	for id in PORTRAITS:
		if CardArt.has_art(int(id)):
			out.append(portrait_icon(int(id)))
	return out


## The icon id of portrait card `card_id`.
static func portrait_icon(card_id: int) -> String:
	return "card:%d" % card_id


## The default icon: the Steam avatar while Steam is up, else the AVATAR_CARD portrait.
static func default_icon() -> String:
	return STEAM_ICON if SteamBridge.available() else portrait_icon(AVATAR_CARD)


## The icon in use: the saved choice while it is still offered (a Steam avatar without Steam is not), else
## the default.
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
	var card := int(id.get_slice(":", 1)) if id.begins_with("card:") else AVATAR_CARD
	var p := CardArt.path_for(card)
	return load(p) if ResourceLoader.exists(p) else null


## Saves the player's name (`n` cleaned; "" or the default name itself = the default) and icon `icon`
## (an id of icon_choices(); an unknown id = the default).
static func save(n: String, icon: String) -> void:
	_load()
	var nm := clean_name(n)
	_name = "" if nm == default_name() else nm
	_icon = icon if icon in icon_choices() and icon != default_icon() else ""
	var cf := ConfigFile.new()
	cf.load(settings_path())   # keep the other sections ([customise], [ui], [progress] ...)
	cf.set_value(SECTION, KEY_NAME, _name)
	cf.set_value(SECTION, KEY_ICON, _icon)
	cf.save(settings_path())
	revision += 1


## Placeholder "x owned" count for a card in the collection views (until a collection exists every
## collectable card counts as owned three times, the deck copy limit).
static func owned_count(_card_id: int) -> int:
	return 3
