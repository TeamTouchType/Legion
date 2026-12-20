class_name TutorialMenu
extends RefCounted
## Names and subtitles of the tutorial lessons, as the lesson list (GiltLessonList) and the tutorial overlay show them.


## The lesson's own name: "Lesson 2 · Summoning and stances" -> "Summoning and stances".
static func lesson_name(title: String) -> String:
	return title.get_slice("·", 1).strip_edges() if title.contains("·") else title


## The subtitle line of a lesson: its first "what you learned" line, as plain text.
static func subtitle(lesson: Dictionary) -> String:
	var learned: Array = lesson.get("learned", [])
	if learned.is_empty():
		return TutorialMarkup.plain(String(lesson.get("summary", "")))
	return TutorialMarkup.plain(String(learned[0]))
