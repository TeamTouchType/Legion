# Owner feedback, 18 Dec 2026

| # | Item (owner's words) | Owner | Status |
|---|---|---|---|
| 1 | "can you add the menu burger icon to the main screen top right, with settings/quit options" | ui-programmer (menus) | done (awaiting owner review) |
| 2 | "the sound effect when cards flip after you select a category when drafting is too loud, it plays three in quick succession as they are revealed and it should be quieter" | lead | done (awaiting owner review) |
| 3 | "Clicking on the draft card on the campaign map should return you to the draft if one is in progress" | ui-programmer (campaign) | done (awaiting owner review) |
| 4 | "In the top menu on the campaign, when drafting the deck button should remain in that top bar, so that the draft button and map button are in the same place" | ui-programmer (campaign) | done (awaiting owner review) |
| 5 | "With the draft icon, the lines in it are a bit thick and yellow compared to the other icons?" | ui-programmer (campaign) | done (awaiting owner review) |
| 6 | "When hovering over the cards in 'your draft' on the right, there should be a short 0.2 second delay in the hover card back disappearing so that moving the mouse around does not flicker as much when moving between cards" | lead | done (awaiting owner review) |
| 7 | "There was a bug when we were in an online game and we were on the reward screen, then I left the game and saved then my opponent saw a bugged modal that took the full size of the screen and couldn't see anything/interact with anything, please fix that, make sure all the leaving/saving/quitting actions are handled nicely in multiplayer" | lead | done (awaiting owner review) |
| 8 | "when we do the coin flip, under 'you go first' we don't need the text 'coin flip' please remove that" | lead | done (awaiting owner review) |
| 9 | "we have escape and enter as cancel and accept keybinds, can we add the option to rebind these in the settings menu (don't let them bind to mouse button left/right, they are reserved) let them assign up to two keys to each, by default have just escape for cancel, and have space and enter as the default accept/next phase keybinds" | ui-programmer (menus) | done (awaiting owner review) |
| 10 | "when a response prompt is active like for traps, clicking on the card on the field should not count as activating it, only clicking inside the prompt accepts the response, clicking on a card should just select it in the right pane like normal" | lead | done (awaiting owner review) |
| 11 | "on the campaign rewards screen, when you have completed an encounter, we have a little check mark on the top right of the card on the map, when you are still picking rewards this check should instead be a present icon there, and clicking on the now dark card should take you back to the rewards screen, only when all rewards are chosen/skipped should we show the check mark instead." | ui-programmer (campaign) | done (awaiting owner review) |
| 12 | "when you complete a combat, when you check the map from the rewards screen, the room your on is already burnt/checked, but then when you finish the rewards it does the burn animation, it should instead not be burnt when you check the map from rewards and instead just have that present icon, then when you finish rewards burn/change icon to the checkmark" | ui-programmer (campaign) | done (awaiting owner review) |
| 13 | "the present icon (like the draft icon) is too yellow, it should match our other icons in colour exactly" | ui-programmer (campaign) | done (awaiting owner review) |
| 14 | "alexanders arrow shouldn't activate if you have no units on the field" | lead | done (awaiting owner review) |
| 15 | "if a spell cannot be cast and can only be set, double clicking it should allow you to set it" | lead | done (awaiting owner review) |
| 16 | "the legend on the campaign should be lower, tighter to the bottom left of the screen" | ui-programmer (campaign) | done (awaiting owner review) |
| 17 | "on wider screens in the campaign the top-bar has a maximum width and there is some border on the left and right, we should make sure the campaign map and all other screens fill the width correctly" | ui-programmer (campaign) | done (awaiting owner review) |

## Decisions log
- 2026-12-18 (#7, lead): cause: the pause panel measured its wrapped message before it had a width, so the text stood one word to a line and the panel was 1,700 to 3,260 px tall in a 1,000 px window, its button off screen. It hit every disconnect (deck choice, duel, rewards), not only Save and leave. It is now measured at its width and refitted when its content or the window changes.
- 2026-12-18 (#7): a player who saves and leaves is shown as gone at once, not when their connection times out. The panel names it: "Opponent left" (the host may wait, or Save and leave in one press), "Host left" (only Main menu: nobody is coming back, so no turning ring and no count), "Match paused" for a dropped connection. The messages are one short line each.
- 2026-12-18 (#2): each card's flip in an offer's reveal plays 10 dB lower (SpoilsOffer.FLIP_DB). The same reveal is used by the draft and by the rewards' three cards, so both are quieter.
- 2026-12-18 (#6): the 0.2 s hold is in the shared deck grid, so the deck builder's panel has it too. The next card takes the preview over at once.
- 2026-12-18 (#10): applies to every response prompt: Traps, and reacting effects' Yes / No and order. The cards named by the prompt are no longer drawn as targets on the Field. A reacting effect that asks for a target is still aimed on the board.
- 2026-12-18 (#14): Alexander's Arrow is not offered while its controller has no Unit. The card text is unchanged.
- 2026-12-18 (#15): a double click Sets a Spell only when Cast is refused and Set is allowed. With neither, it is refused as before.
- 2026-12-18 (#1, ui-programmer): the front page has the burger again (Settings, Quit to desktop). 2026-12-19, owner: "It should show those options in the main menu burger icon and the main menu list", so Settings and Quit are in both.
- 2026-12-18 (#9, ui-programmer): Cancel and Accept can be rebound in Settings > Keys, up to two keyboard keys each. Defaults are Escape, and Space with Enter. No mouse buttons. A key used by the other action moves across unless it is that action's only key (refused). Tab, the arrows, Page Up / Down, I, +, -, the dev window key and modifier keys are refused.
- 2026-12-18 (#9): Accept on a button focused by keyboard presses only that button; otherwise it presses the screen's main button.
- 2026-12-18 (tooling): windowed Godot runs go through tools/godot_bg.sh, which hands focus back to the app the owner was using.
- 2026-12-18 (#3, #4, ui-programmer): the map's Draft card returns to the draft in progress. The deck button stays in the draft's bar (and its map's) and lists the cards drafted so far.
- 2026-12-18 (#5, #13): the draft and present icons use the bar icons' own colour; the draft icon's lines are 1.63 px (were 2.25). The map's check mark takes the same parchment colour, to match the present.
- 2026-12-18 (#11, #12): a room with open rewards shows the present, unburnt and in full colour (#11 says "now dark", #12 says not burnt; 2026-12-19, owner: full colour is correct), and a click returns to the rewards. Once they are finished it burns, then the present becomes the check.
- 2026-12-18 (#16): the legend sits 16 px from the left and bottom edges.
- 2026-12-18 (#17): campaign screens fill the window and follow a resize; a wider window shows more of the map. The menu pages' title and panels are centred, and the front page's card fan moves over by half the extra width (lead).
- 2026-12-18 (lead): a campaign map opened from a draft or the rewards is closed with the screens under it (a Steam invite accepted over it would have left it on top of the lobby).
