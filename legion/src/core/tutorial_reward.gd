class_name TutorialReward
extends RefCounted
## Gems for finishing the tutorial the first time (owner, 14 Dec 2026, #14: "Give gems for completing the tutorial for
## the first time"; "500 is fine for tutorial"). The amount is data: mode_config.json "gems" "tutorial_complete"
## (GemBank.amount; AMOUNT_FALLBACK when missing).
##
## When: the first time every lesson of the tutorial is finished (TutorialProgress), whichever lesson completes the set,
## so a player who plays the lessons out of order is paid as the last one closes, and one who finished them all before
## this reward existed is paid as the next lesson closes. Once per profile: the payment and its flag are saved in the
## same write, in the profile's settings file next to the gems ([progress] tutorial_reward), so a crash can never pay it
## twice nor lose it. The flag is not part of the cloud backup (GemBank's earned / spent gems are; no one-time flag
## is): a fresh install that restores a profile could earn it once more there.
##
## The tutorial shows the payment with the post-game gem screen (PostGameScreen, "banked": the gems fly into the count
## and tick as they land) when the player leaves the lesson's completion card (TutorialOverlay).

const SECTION := "progress"
const KEY := "tutorial_reward"
## The data key of the amount (mode_config.json "gems").
const AMOUNT_KEY := "tutorial_complete"
const AMOUNT_FALLBACK := 500


## The gems the reward pays.
static func amount() -> int:
	return maxi(0, GemBank.amount(AMOUNT_KEY, AMOUNT_FALLBACK))


## True once the reward was paid on this profile.
static func claimed() -> bool:
	var cf := ConfigFile.new()
	return cf.load(PlayerProfile.settings_path()) == OK and bool(cf.get_value(SECTION, KEY, false))


## True when every lesson of `lessons` (TutorialLessons.all() by default) is finished (TutorialProgress).
static func tutorial_finished(lessons: Array = []) -> bool:
	var list := lessons if not lessons.is_empty() else TutorialLessons.all()
	return not list.is_empty() and TutorialProgress.recommended(list) == -1


## True when the reward is owed now: the tutorial is finished and the reward was never paid.
static func due(lessons: Array = []) -> bool:
	return not claimed() and tutorial_finished(lessons)


## Pays the reward when it is due: the gems and the flag in one write. Returns the gems added (0: not due, or paid
## before).
static func grant(lessons: Array = []) -> int:
	if not due(lessons):
		return 0
	var n := amount()
	var cf := ConfigFile.new()
	cf.load(PlayerProfile.settings_path())   # keep the other sections ([profile], [customise], ...)
	var total := GemBank.total() + n
	cf.set_value(SECTION, GemBank.KEY, total)
	cf.set_value(SECTION, KEY, true)
	if cf.save(PlayerProfile.settings_path()) != OK:
		return 0
	GemBank.reset_cache()   # reread the total just written
	GemBank.revision += 1
	return n
