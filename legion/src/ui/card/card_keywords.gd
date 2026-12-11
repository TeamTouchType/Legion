class_name CardKeywords
extends RefCounted
## Highlighted words of a card's rules text (owner, 7 Dec 2026): on the rules back, status names, card
## categories, AP costs, races and Types (Fire, Physical...) are set in bold and in their own colour, so the
## words a rule turns on stand out of the sentence. Owner D9 (7 Dec 2026): signed stat changes ("+4 ATK", "-8 DEF",
## "+6 ATK/DEF"; in bold only since 10 Dec 2026, no stat colour) and HP changes (the "+10 HP" of "Heal +10 HP" green, the "-6 HP" of "-6 HP Damage" red; owner, 10 Dec 2026: the
## words Heal and Damage plain) too.
## The card details pane and the Card Details modal show the same highlighting as BBCode (bbcode(), owner D8).
##
##   var marks := CardKeywords.spans("Apply 1 Poison to a Dragon Unit; that Spell costs -1 AP.")
##   var tp := CardKeywords.paragraph(text, marks, body_font, bold_font, 16, width)
##   CardKeywords.draw(ci, tp, pos, Gilt.PARCH, marks)
##
## Words are matched case-sensitively with a capital first letter, as the card wording writes them ("Unit",
## "Spells", "Paralysed", "Dragon"), so ordinary words are never caught. A category before "Unit" ("Spirit
## Unit", "Basic Units") is one word in the first one's colour.

## Kinds of highlighted word.
const KIND_STATUS := "status"
const KIND_CATEGORY := "category"
const KIND_AP := "ap"
const KIND_RACE := "race"
const KIND_TYPE := "type"
## A signed ATK or DEF change ("+4 ATK", "-8 DEF"); key "atk" or "def". "+6 ATK/DEF" is two marks, "+6 ATK" and
## "DEF". Owner, 10 Dec 2026: "ATK/DEF in card effect descriptions should not be red/blue, just bold": a stat mark is
## `plain` (bold, in the text's own colour).
const KIND_STAT := "stat"
## A signed HP change, the sign, number and "HP" only (owner, 10 Dec 2026: the words "Heal" and "Damage" around it
## stay plain); key "heal" ("+10 HP" of "Heal +10 HP": a plus) or "damage" ("-6 HP" of "-6 HP Damage": a minus).
const KIND_HP := "hp"

## Category words and the category key whose colour they take (Gilt.CATEGORY_COLORS).
const CATEGORY_WORDS := {"Unit": "unit", "Spell": "spell", "Trap": "trap", "Power": "power", "Fusion": "fusion",
	"Arcane": "arcane", "Spirit": "spirit", "Basic": "basic_unit"}
## Race colours (the races have no colour elsewhere): distinct from the category and status colours they sit
## beside in a sentence.
const RACE_COLORS := {
	"Warrior": Color("dba36e"), "Mage": Color("62d2c6"), "Beast": Color("a9c860"), "Dragon": Color("f2804f"),
	"Monster": Color("e27a9a"), "God": Color("fff0b8"),
}
## Heal and damage colours (the game's raised / lowered value colours, as on the ATK / DEF boxes).
const HEAL_COLOR := Color("8fe0a0")
const DAMAGE_COLOR := Color("f08a7a")
## The weight of a highlighted word (the body face is a variable EB Garamond).
const BOLD := 700

static var _re: RegEx
static var _status_by_word: Dictionary = {}


## The pattern of every highlighted word, built once.
static func _regex() -> RegEx:
	if _re == null:
		var statuses := []
		for k in CardDB.STATUS_ORDER + ["rune"]:
			var w: String = CardDB.status_name(k)     # 2026-12-09: "Shield" names the key "eternal"
			_status_by_word[w] = k
			statuses.append(w)
		var compound := "(?:Basic|Spirit|Arcane|Fusion) Units?"
		var cats := "|".join(CATEGORY_WORDS.keys().filter(func(w): return w != "Basic"))
		# Domain Tesseract - Race lists its races in capitals too ("MAGE:"), as the Type one does its Types.
		var race_words: Array = RACE_COLORS.keys()
		for r in RACE_COLORS.keys():
			race_words.append(String(r).to_upper())
		var races := "|".join(race_words)
		# Types, longest first ("Lightning" before "Light").
		var types: Array = CardDB.ELEMENTS.duplicate()
		# Owner, 11 Dec 2026: "on domain tesseract type the type names should be coloured correctly": its list writes
		# them in capitals ("WATER:", "FIRE:"), so the capitalised names are matched too (and coloured as the Type).
		for t in CardDB.ELEMENTS:
			types.append(String(t).to_upper())
		types.sort_custom(func(a, b): return String(a).length() > String(b).length())
		# Stat and HP changes need a sign ("20 ATK or less" is a threshold, not a change) and come first, so "+1 AP"
		# stays an AP cost.
		var stat := "(?<stat>(?<![\\w.])[+-]\\d+ ?(?:ATK(?:/DEF| and DEF)?|DEF(?:/ATK| and ATK)?)\\b)"
		# Owner, 10 Dec 2026: "the words damage and heal should not be highlighted in a colour, just the number and sign
		# and HP": the mark is the signed number and "HP" only ("-10 HP" of "-10 HP Damage", "+4 HP" of "Heal +4 HP").
		var hp := "(?<hp>(?<![\\w.])[+-]\\d+ ?HP\\b)"
		_re = RegEx.new()
		_re.compile(stat + "|" + hp + "|" + "(?<cat2>\\b%s\\b)|(?<ap>(?<![\\w.])[+-]?\\d+ ?AP\\b|\\bAP\\b)|(?<cat>\\b(?:%s)s?\\b)|(?<race>\\b(?:%s)s?\\b)|(?<type>\\b(?:%s)\\b)|(?<status>\\b(?:%s)(?:s|d|ed)?\\b)"
			% [compound, cats, races, "|".join(types), "|".join(statuses)])
	return _re


## Every highlighted word of `text`, in order: [{"from", "to" (exclusive), "kind", "key", "col"}].
static func spans(text: String) -> Array:
	var out := []
	for m in _regex().search_all(text):
		var s := m.get_string()
		var kind := ""
		var key := ""
		if m.get_string("stat") != "":
			out.append_array(_stat_marks(s, m.get_start()))
			continue
		if m.get_string("hp") != "":
			kind = KIND_HP
			key = "damage" if s.contains("-") else "heal"
		elif m.get_string("cat2") != "":
			kind = KIND_CATEGORY
			key = String(CATEGORY_WORDS[s.get_slice(" ", 0)])
		elif m.get_string("ap") != "":
			kind = KIND_AP
			key = "ap"
		elif m.get_string("cat") != "":
			kind = KIND_CATEGORY
			key = String(CATEGORY_WORDS[s.trim_suffix("s") if not CATEGORY_WORDS.has(s) else s])
		elif m.get_string("race") != "":
			kind = KIND_RACE
			key = s if RACE_COLORS.has(s) else s.trim_suffix("s")
			if not RACE_COLORS.has(key):
				key = s.capitalize()
		elif m.get_string("type") != "":
			kind = KIND_TYPE
			key = s if Gilt.TYPE_COLORS.has(s) else s.capitalize()
		else:
			kind = KIND_STATUS
			for w in _status_by_word:
				if s.begins_with(w):
					key = String(_status_by_word[w])
					break
		out.append({"from": m.get_start(), "to": m.get_end(), "kind": kind, "key": key, "col": color_of(kind, key)})
	return out


## True when mark `mk` (spans()) is set in bold only, in the surrounding text's colour (ATK / DEF changes).
static func is_plain(mk: Dictionary) -> bool:
	return bool(mk.get("plain", false))


## The marks of a signed stat change `s` found at `at`: the sign, number and first stat ("+6 ATK") in that stat's
## colour, then a second stat ("/DEF", " and DEF") as its own word in its colour.
static func _stat_marks(s: String, at: int) -> Array:
	var out := []
	var first_at := s.find("ATK")
	var def_at := s.find("DEF")
	var first := "atk"
	if def_at != -1 and (first_at == -1 or def_at < first_at):
		first_at = def_at
		first = "def"
	var first_end := first_at + 3
	out.append({"from": at, "to": at + first_end, "kind": KIND_STAT, "key": first, "col": color_of(KIND_STAT, first), "plain": true})
	if s.length() > first_end:
		var second := "def" if first == "atk" else "atk"
		var w := s.length() - 3
		out.append({"from": at + w, "to": at + s.length(), "kind": KIND_STAT, "key": second, "col": color_of(KIND_STAT, second), "plain": true})
	return out


## The colour of a highlighted word of `kind` and `key`.
static func color_of(kind: String, key: String) -> Color:
	match kind:
		KIND_STATUS:
			return CardStatusIcons.accent(key)
		KIND_CATEGORY:
			return Gilt.category_color(key)
		KIND_AP:
			return UIStyle.COST_COLORS["ap"]
		KIND_RACE:
			return RACE_COLORS.get(key, Gilt.GOLD)
		KIND_TYPE:
			return Gilt.TYPE_COLORS.get(key, Gilt.PARCH)
		KIND_STAT:
			return Gilt.PARCH   # owner, 10 Dec 2026: no stat colour (drawn in the text's own colour, is_plain)
		KIND_HP:
			return HEAL_COLOR if key == "heal" else DAMAGE_COLOR
	return Gilt.PARCH


## `text` shaped as a paragraph `w` px wide in `font` at `fs` px, the words of `marks` (spans()) in `bold`
## (so the lines wrap with the bold words' real widths). `line_sp` is the extra line spacing.
static func paragraph(text: String, marks: Array, font: Font, bold: Font, fs: int, w: float, line_sp: float = 0.0) -> TextParagraph:
	var tp := TextParagraph.new()
	tp.width = w
	tp.alignment = HORIZONTAL_ALIGNMENT_LEFT
	tp.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	var at := 0
	for mk in marks:
		if int(mk["from"]) > at:
			tp.add_string(text.substr(at, int(mk["from"]) - at), font, fs)
		var word := text.substr(int(mk["from"]), int(mk["to"]) - int(mk["from"]))
		if String(mk["kind"]) in [KIND_HP, KIND_AP, KIND_STAT]:
			# "-10 HP", "+1 AP", "+4 ATK" never break between the number and its unit (a no-break space: the same
			# length, so the marks' offsets still hold).
			word = word.replace(" ", "\u00a0")
		tp.add_string(word, bold, fs)
		at = int(mk["to"])
	if at < text.length() or text == "":
		tp.add_string(text.substr(at), font, fs)
	if line_sp > 0.0:
		tp.line_spacing = line_sp
	return tp


## Draws `tp` (from paragraph()) with its top-left at `pos` on `ci` as TextParagraph.draw does, the plain text
## in `col` and each word of `marks` in its own colour. `oversampling` is the draw's text oversampling.
static func draw(ci: CanvasItem, tp: TextParagraph, pos: Vector2, col: Color, marks: Array, oversampling: float = 0.0) -> void:
	var srv := TextServerManager.get_primary_interface()
	var canvas := ci.get_canvas_item()
	var y := pos.y
	for i in tp.get_line_count():
		var rid: RID = tp.get_line_rid(i)
		var ofs := Vector2(pos.x, y + srv.shaped_text_get_ascent(rid))
		var rng: Vector2i = tp.get_line_range(i)
		var hot: Array = []   # [x range (line space), colour] of the marked words on this line
		for mk in marks:
			var a := maxi(int(mk["from"]), rng.x)
			var b := mini(int(mk["to"]), rng.y)
			if a < b:
				for r in srv.shaped_text_get_selection(rid, a, b):
					hot.append([r, col if is_plain(mk) else mk["col"]])
		hot.sort_custom(func(p, q): return p[0].x < q[0].x)
		for g in StatusHelp.plain_ranges(hot.map(func(h): return h[0])):
			srv.shaped_text_draw(rid, canvas, ofs, g.x, g.y, col, oversampling)
		for h in hot:
			srv.shaped_text_draw(rid, canvas, ofs, h[0].x, h[0].y, h[1], oversampling)
		y += srv.shaped_text_get_size(rid).y + tp.line_spacing


## `text` as RichTextLabel BBCode with every highlighted word in bold and its colour (the card details pane and
## the Card Details modal: owner D8, 7 Dec 2026); set the label's bold font to the body face at BOLD. With
## `link_status` each status word is also a StatusHelp link ([url=status:<key>]), so hovering it shows its
## effect (StatusHelp.watch_rich). Square brackets in the text are escaped.
static func bbcode(text: String, link_status: bool = true) -> String:
	var out := ""
	var at := 0
	for mk in spans(text):
		var a := int(mk["from"])
		var b := int(mk["to"])
		out += _escape(text.substr(at, a - at))
		var word := ("[b]%s[/b]" % _escape(text.substr(a, b - a))) if is_plain(mk) \
			else "[b][color=#%s]%s[/color][/b]" % [(mk["col"] as Color).to_html(false), _escape(text.substr(a, b - a))]
		if link_status and mk["kind"] == KIND_STATUS:
			word = "[url=%s%s]%s[/url]" % [StatusHelp.META, mk["key"], word]
		out += word
		at = b
	return out + _escape(text.substr(at))


static func _escape(t: String) -> String:
	return t.replace("[", "[lb]")
