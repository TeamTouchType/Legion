class_name GameLeave
extends RefCounted
## Leaving the match: what Main menu, Quit and Abandon campaign do in each situation (`plan`), the question asked first,
## and the way out. A duel is forfeited, a series between duels can be saved, a campaign room is saved or the run
## abandoned; a finished series, the tutorial and a spectator leave at once. The table of every situation is
## design/ui-feedback-2026-12-09-menus.md.

## The host screen this component works on.
var gs: GameScreen
## Titles of a campaign stage's save-and-leave dialog (the menu's words, Main menu and
## Quit).
const MAIN_MENU_TITLE := "Leave for the main menu?"
const QUIT_TITLE := "Quit the game?"
## Title of every dialog that ends a campaign run (as the map's Abandon campaign).
const ABANDON_RUN_TITLE := "Abandon campaign?"
## The one line of the opening draft's leave dialog: the run is saved before the draft, so the picks made are not
## kept (its seed gives the same offers again).
const DRAFT_RESTARTS := "The draft starts over."
## plan actions that keep the series or the run (is_safe).
const SAFE_ACTIONS := ["suspend", "leave", "save_room"]
var _dialog_root: ConfirmDialog


func _init(screen: GameScreen) -> void:
	gs = screen


## True when `view` is a campaign room (the run's opening draft, a fight or a rest).
static func is_campaign(view: Dictionary) -> bool:
	return String(view.get("mode", "")) == "campaign" or view.has("campaign")


## True in the guided tutorial.
static func is_tutorial(view: Dictionary) -> bool:
	return view.has("tutorial") or String(view.get("mode", "")) == "tutorial"


## Main menu / Quit (and the window's close button): what leaving does here, as a dialog. Returns {} when the screen
## is left at once (nothing is lost: a spectator, the tutorial, a finished series, a host that is gone), else
## {"title", "text", "tag", "choices": [[label, action, style], ...]}, the cancel last. Actions: "suspend" (save the
## series and leave), "forfeit" (forfeit the series and leave), "leave" (leave, nothing sent), "save_room" (a campaign
## room's rewards end as they stand, the run takes the room and is saved, then leave), "abandon_run" (delete the
## campaign run's save and leave), "" (close the dialog). Styles: "danger" for a forfeit or anything that loses
## progress, "primary" for a save, "" for Keep playing.
##   - A duel: leaving forfeits the series (the game in a single game). No save point mid-duel.
##   - The deck choice or draft: no game played yet, leaving abandons the series.
##   - Between duels (rewards, who goes first): Save (resumable from Saved Series; online the host keeps the save)
##     or Forfeit.
##   - Campaign: leaving a duel forfeits it, and so the run (its save is deleted, as Abandon
##     campaign): no retrying a fight from the map. The opening draft is saved before it starts (the run resumes
##     there, same offers). A won fight's rewards and a rest end with what was bought: the room counts as done,
##     the gold left is kept and the run is saved on the map after it.
static func plan(view: Dictionary, quit: bool, spectator: bool = false) -> Dictionary:
	var verb := "quit" if quit else "leave"
	var stage := String(view.get("stage", ""))
	var net: Dictionary = view.get("net", {})
	if spectator or is_tutorial(view) or stage in ["", Series.STAGE_OVER] or bool(net.get("host_gone", false)):
		return {}
	var keep := ["Keep playing", "", ""]
	if is_campaign(view):
		if stage == Series.STAGE_GAME:
			return {"title": ABANDON_RUN_TITLE, "text": "", "tag": "Campaign",
				"choices": [["Abandon and %s" % verb, "abandon_run", "danger"], keep]}
		var kind := String((view.get("campaign", {}) as Dictionary).get("kind", ""))
		var draft := kind == "draft" or stage == Series.STAGE_DECKS
		return {"title": QUIT_TITLE if quit else MAIN_MENU_TITLE, "text": DRAFT_RESTARTS if draft else "",
			"tag": "Campaign", "choices": [["Save and %s" % verb, "leave" if draft else "save_room", "primary"], keep]}
	var what := "series" if int(view.get("best_of", 1)) > 1 else "game"
	if stage == Series.STAGE_DECKS:   # no game played yet (deck choice / draft)
		return {"title": "Abandon the %s?" % what, "text": "", "tag": "Leave game",
			"choices": [["Abandon and %s" % verb, "forfeit", "danger"], keep]}
	if bool(view.get("at_checkpoint", false)):
		# Between duels the dialog is its title and buttons, no explanation.
		return {"title": "Leave the series?", "text": "", "tag": "Leave game",
			"choices": [["Save and %s" % verb, "suspend", "primary"], ["Forfeit and %s" % verb, "forfeit", "danger"], keep]}
	# Mid-duel the dialog is just the question; the title names what is forfeited.
	return {"title": "Forfeit the %s?" % what, "text": "", "tag": "Leave game",
		"choices": [["Forfeit and %s" % verb, "forfeit", "danger"], keep]}


## True when Main menu / Quit lose nothing here: they leave at once or offer a save (leave_plan has
## no choice, or one that keeps the series or the run). False when every way out forfeits or abandons.
static func is_safe(view: Dictionary, spectator: bool = false) -> bool:
	var p := plan(view, false, spectator)
	if p.is_empty():
		return true
	for c in p["choices"]:
		if String(c[1]) in SAFE_ACTIONS:
			return true
	return false


## Asks before leaving (plan), then leaves the way the choice says.
func ask(quit: bool) -> void:
	gs.menu.hide_now()
	var p := plan(gs.view, quit, gs.is_spectator())
	if p.is_empty():
		# Nothing to keep or forfeit (a spectator, the tutorial, a finished series...): leaving goes at once, but
		# quitting still asks.
		if quit:
			_choices("Quit to desktop?", "", [ConfirmDialog.choice("Quit", func(): _leave(true, ""), "danger"),
				ConfirmDialog.choice("Cancel")], "Quit")
		else:
			_leave(quit, "")
		return
	var list := []
	for c in p["choices"]:
		list.append(ConfirmDialog.choice(String(c[0]), _action(String(c[1]), quit), String(c[2])))
	_choices(String(p["title"]), String(p["text"]), list, String(p["tag"]))


## The callable of plan action `act` (an empty Callable closes the dialog).
func _action(act: String, quit: bool) -> Callable:
	if act == "suspend":
		return func(): _save_and_leave(quit)
	if act == "forfeit":
		return func(): _leave(quit, "forfeit_series")
	if act == "leave":
		return func(): _leave(quit, "")
	if act == "abandon_run":
		return func(): _abandon_run(quit)
	if act == "save_room":
		return func(): _leave(quit, "leave_room")
	return Callable()


## Campaign: Abandon campaign asks first (red), then ends the run: its save is deleted (as the map's Abandon) and
## the game goes back to the main menu.
func ask_abandon_run() -> void:
	gs.menu.hide_now()
	_choices(ABANDON_RUN_TITLE, "", [ConfirmDialog.choice("Abandon", func(): _abandon_run(false), "danger"),
		ConfirmDialog.choice("Keep playing")], "Campaign")


## Deletes the campaign run's save (CampaignRun.delete_save, the map's abandon path) and leaves.
func _abandon_run(quit: bool) -> void:
	RunHistory.record_campaign(CampaignRun.load_saved(), "abandoned")   # the game history
	CampaignRun.delete_save()
	_leave(quit, "")


## The pause panel's Save and leave (the opponent saved and left: the series waits under Resume).
func save_and_leave() -> void:
	_save_and_leave(false)


## Save and quit / leave. Online the other player can start the next duel while this dialog is
## open; a series is only saved between duels, so if that happened the choice is asked again
## (now forfeit-only) instead of leaving without a save.
func _save_and_leave(quit: bool) -> void:
	if bool(gs.view.get("at_checkpoint", false)):
		_leave(quit, "suspend")
	else:
		ask(quit)


## The pause panel's Main menu once the host is gone: leaves at once, nothing is sent.
func leave_now() -> void:
	_leave(false, "")


## Leaves the screen after sending `cmd` ("suspend": saved, "forfeit_series", "leave_room": a campaign room's
## rewards end and the run is saved with the room done (main.gd _watch_room, at once), or "" for nothing).
func _leave(quit: bool, cmd: String) -> void:
	if cmd != "":
		gs.send({"t": cmd})
	if quit or gs.is_network():
		@warning_ignore("missing_await")   # fire and forget: it leaves a couple of frames later
		_leave_when_flushed(quit)
		return
	gs.leave_to_menu.emit()


## Leaves (or quits) after a couple of frames, so a network command is flushed before the connection closes.
func _leave_when_flushed(quit: bool) -> void:
	var tree := gs.get_tree()
	await tree.process_frame
	await tree.process_frame
	if not is_instance_valid(gs):
		# The screen closed meanwhile (for example a dropped connection took it down).
		if quit:
			tree.quit()
		return
	if quit:
		gs.get_tree().quit()
	else:
		gs.leave_to_menu.emit()


## Concede game asks first; the title says it all.
func ask_concede() -> void:
	close_dialog()
	_dialog_root = ConfirmDialog.open(gs, "Concede this game?", "", "Concede", func(): gs.send({"t": "concede"}), "Keep playing", "Concede", "danger")
	gs.hover.clear()


## Opens the shared dialog with `list` choices (one at a time).
func _choices(title: String, text: String, list: Array, tag: String = "Leave game") -> void:
	close_dialog()
	_dialog_root = ConfirmDialog.open_choices(gs, title, text, list, tag)
	gs.hover.clear()


## The open confirmation dialog, or null.
func dialog() -> ConfirmDialog:
	if _dialog_root != null and is_instance_valid(_dialog_root) and not _dialog_root.is_queued_for_deletion():
		return _dialog_root
	return null


## Closes the open confirmation dialog; returns true when there was one.
func close_dialog() -> bool:
	if _dialog_root != null and is_instance_valid(_dialog_root) and not _dialog_root.is_queued_for_deletion():
		_dialog_root.close()
		_dialog_root = null
		return true
	_dialog_root = null
	return false
