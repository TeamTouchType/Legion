#!/usr/bin/env python3
"""Generate legion/tests/cards/manifest.json -- the F26 per-card test coverage manifest.

A card's tests are found by scanning every *.gd under legion/tests for:
  * functions named  test_cNNN_...            (NNN = zero-padded card id), and
  * functions preceded by a comment line  # @cards 1,2,3  (shared/parameterised tests).

Status per card:
  * pending(<reason>) when the id is listed in legion/tests/cards/pending.json
    (an exact unresolved or suspected-wrong behaviour), whatever tests exist;
  * covered            when at least one test exists;
  * pending(no behaviour test yet) otherwise.

Deterministic: ids sorted, files and tests sorted, LF line endings.
Usage: python tools/card_test_manifest.py [--check]   (--check: exit 1 if the file is stale)
"""

import sys
if sys.argv[1:] in (["-h"], ["--help"]):   # help first: nothing runs and no library below is needed
    print(__doc__)
    sys.exit(0)
import json
import os
import re

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import project_files  # noqa: E402

PROJECT = project_files.GAME
TESTS = os.path.join(PROJECT, "tests")
PENDING = os.path.join(TESTS, "cards", "pending.json")
OUT = os.path.join(TESTS, "cards", "manifest.json")
DIFF = os.path.join(project_files.ROOT, "design", "card-database-diff-2026-10-17.md")
CHANGED_REASON = ("changed in the 2026-10-17 CSV; existing tests target pre-migration behaviour "
	"-- revalidate after the A1 migration and add the id to pending.json _revalidated")
# 2026-10-18 update: the changed/new ids come from comparing the two dated exports directly.
SOURCES = project_files.SOURCES
CSV_17 = os.path.join(SOURCES, "RLDB Master - Card Database (2026-10-17).csv")
CSV_18 = os.path.join(SOURCES, "RLDB Master - Card Database (2026-10-18).csv")
# Position and art-reference columns move with every inserted row; they carry no behaviour.
REFERENCE_COLS = {"index", "image", "card_img"}
CHANGED_REASON_18 = ("changed or added in the 2026-10-18 CSV -- revalidate against the migrated behaviour "
	"and add the id to pending.json _revalidated_2026_10_18")
# 2026-11-03 update (design/card-database-update-2026-11-03.md): the 3 Nov export has no art,
# keywords or description columns, so it is compared with the 20 Oct export on the card-data
# columns only (whitespace-trimmed).
CSV_20 = os.path.join(SOURCES, "RLDB Master - Card Database (2026-10-20).csv")
CSV_1103 = os.path.join(SOURCES, "RLDB Master - Card Database (2026-11-03).csv")
DATA_COLS_1103 = ("name", "category", "race", "type", "cost", "atk", "def", "condition",
	"On Summon/Play", "On Field", "On Destruction")
CHANGED_REASON_1103 = ("changed or added in the 2026-11-03 CSV -- revalidate against the migrated behaviour "
	"and add the id to pending.json _revalidated_2026_11_03")
# 2026-11-10 update (design/card-database-update-2026-11-10.md): compared with the 3 Nov export on the same
# columns. Two new rows have no id in the sheet; the importer assigns them (import_cards.ID_ASSIGNMENTS).
CSV_1110 = os.path.join(SOURCES, "RLDB Master - Card Database (2026-11-10).csv")
ID_ASSIGNMENTS_1110 = {"Divine Serpent - Tail": 196, "The Great Leviathan": 197}
CHANGED_REASON_1110 = ("changed or added in the 2026-11-10 CSV -- revalidate against the migrated behaviour "
	"and add the id to pending.json _revalidated_2026_11_10")
# 2026-11-17 update (design/card-database-update-2026-11-17.md): compared with the 10 Nov export on the same
# columns. Every row of the 17 Nov sheet carries its id (196 restored, 197 and 198-203 included).
CSV_1117 = os.path.join(SOURCES, "RLDB Master - Card Database (2026-11-17).csv")
CHANGED_REASON_1117 = ("changed or added in the 2026-11-17 CSV -- revalidate against the migrated behaviour "
	"and add the id to pending.json _revalidated_2026_11_17")
# 2026-11-18 update (the owner's 18 Nov sheet: Gods as transformation-only Units, the new Souls, Mithral Dome a
# Trap): compared with the 17 Nov export on the same columns. Every row carries its id.
CSV_1118 = os.path.join(SOURCES, "RLDB Master - Card Database (2026-11-18).csv")
CHANGED_REASON_1118 = ("changed or added in the 2026-11-18 CSV -- revalidate against the migrated behaviour "
	"and add the id to pending.json _revalidated_2026_11_18")
# 2026-11-24 update (the owner's 24 Nov sheet: index/disabled/transformation/T from/T to columns, id last): compared
# with the 18 Nov export. The 18 Nov "condition" carried the Transformation text; the 24 Nov sheet splits it into
# "condition" and "transformation", so both sides are compared as one normalised condition.
CSV_1124 = os.path.join(SOURCES, "RLDB Master - Card Database (2026-11-24).csv")
CHANGED_REASON_1124 = ("changed or added in the 2026-11-24 CSV -- revalidate against the migrated behaviour "
	"and add the id to pending.json _revalidated_2026_11_24")

FUNC_RE = re.compile(r"^func (test_\w+)\s*\(")
NAME_ID_RE = re.compile(r"^test_c(\d{3})_")
CARDS_RE = re.compile(r"^\s*#\s*@cards\s+([\d,\s]+)$")


def scan():
	found = {}
	for dirpath, _dirs, files in os.walk(TESTS):
		for fn in sorted(files):
			if not fn.endswith(".gd"):
				continue
			path = os.path.join(dirpath, fn)
			res = "res://" + os.path.relpath(path, PROJECT).replace(os.sep, "/")
			prev = ""
			with open(path, encoding="utf-8", newline="") as fh:
				for line in fh.read().splitlines():
					m = FUNC_RE.match(line)
					if m:
						name = m.group(1)
						ids = set()
						n = NAME_ID_RE.match(name)
						if n:
							ids.add(int(n.group(1)))
						c = CARDS_RE.match(prev)
						if c:
							ids.update(int(x) for x in re.findall(r"\d+", c.group(1)))
						for i in ids:
							found.setdefault(i, {}).setdefault(res, set()).add(name)
					if line.strip() != "":
						prev = line
	return found


def unchanged_ids():
	"""Ids the 2026-10-17 diff lists as having no parsed field changes."""
	text = open(DIFF, encoding="utf-8").read()
	sec = text.split("## Unchanged card IDs", 1)[1].split("\n- Matched", 1)[0]
	nums = re.findall(r"\d+", sec)
	return set(int(x) for x in nums[1:])   # the first number is the count ("82 identified cards")


def read_rows(path):
	"""{id: row} of an export's named rows; a row without an id gets the one the importer assigned it."""
	out = {}
	for r in project_files.read_sheet(path):
		name = (r.get("name") or "").strip()
		if name:
			out[int(r["id"]) if (r.get("id") or "").strip() else ID_ASSIGNMENTS_1110[name]] = r
	return out


def changes(old_path, new_path, differs):
	"""{id: "new" | "changed" | "unchanged"} for every row of the newer export; `differs(new row, old row)` decides."""
	old, new = read_rows(old_path), read_rows(new_path)
	return {i: "new" if i not in old else "changed" if differs(r, old[i]) else "unchanged" for i, r in new.items()}


def any_cell_differs(r, o):
	"""The 2026-10-18 comparison: every column but the reference ones, exactly as written."""
	return any(r[k] != o.get(k) for k in r if k not in REFERENCE_COLS)


def card_data_differs(r, o, cols=DATA_COLS_1103):
	"""The comparisons from 2026-11-03: the card-data columns, whitespace-trimmed."""
	return any((r.get(k) or "").strip() != (o.get(k) or "").strip() for k in cols)


def whole_condition(r):
	"""A row's condition with the 2026-11-24 "transformation" column put back behind it, for comparison."""
	c = (r.get("condition") or "").strip()
	t = (r.get("transformation") or "").strip()
	if t:
		c = (c + " " if c else "") + "Transformation: " + t
	c = " ".join(c.split()).lower()
	# The 18 Nov Spirit rows carried their material text before the Transformation one.
	return c[len("transformation:"):].strip() if c.startswith("transformation:") else c


def card_data_or_condition_differs(r, o):
	"""The 2026-11-24 comparison: the condition and its transformation text count as one cell."""
	return card_data_differs(r, o, [k for k in DATA_COLS_1103 if k != "condition"]) or whole_condition(r) != whole_condition(o)


def build():
	cards = project_files.read_cards()
	pending = {}
	if os.path.exists(PENDING):
		with open(PENDING, encoding="utf-8") as fh:
			raw = json.load(fh)
			pending = {int(k): v for k, v in raw.items() if not k.startswith("_")}
			revalidated = set(int(x) for x in raw.get("_revalidated", []))
			revalidated_18 = set(int(x) for x in raw.get("_revalidated_2026_10_18", []))
			revalidated_1103 = set(int(x) for x in raw.get("_revalidated_2026_11_03", []))
			revalidated_1110 = set(int(x) for x in raw.get("_revalidated_2026_11_10", []))
			revalidated_1117 = set(int(x) for x in raw.get("_revalidated_2026_11_17", []))
			revalidated_1118 = set(int(x) for x in raw.get("_revalidated_2026_11_18", []))
			revalidated_1124 = set(int(x) for x in raw.get("_revalidated_2026_11_24", []))
	else:
		revalidated = set()
		revalidated_18 = set()
		revalidated_1103 = set()
		revalidated_1110 = set()
		revalidated_1117 = set()
		revalidated_1118 = set()
		revalidated_1124 = set()
	csv18 = changes(CSV_17, CSV_18, any_cell_differs)
	csv1103 = changes(CSV_20, CSV_1103, card_data_differs)
	csv1110 = changes(CSV_1103, CSV_1110, card_data_differs)
	csv1117 = changes(CSV_1110, CSV_1117, card_data_differs)
	csv1118 = changes(CSV_1117, CSV_1118, card_data_differs)
	csv1124 = changes(CSV_1118, CSV_1124, card_data_or_condition_differs)
	unchanged = unchanged_ids()
	found = scan()
	out = {}
	for c in sorted(cards, key=lambda c: int(c["id"])):
		i = int(c["id"])
		files = found.get(i, {})
		tests = [{"file": f, "tests": sorted(files[f])} for f in sorted(files)]
		# A card is judged only by the exports that contain it: one first added in a later export
		# (absent from an older comparison) is judged by the comparison that added it and the newer ones.
		if i in pending:
			status = "pending(%s)" % pending[i]
		elif csv1124.get(i, "new") != "unchanged" and i not in revalidated_1124:
			status = "pending(%s)" % CHANGED_REASON_1124
		elif i in csv1118 and csv1118.get(i, "new") != "unchanged" and i not in revalidated_1118:
			status = "pending(%s)" % CHANGED_REASON_1118
		elif i in csv1117 and csv1117[i] != "unchanged" and i not in revalidated_1117:
			status = "pending(%s)" % CHANGED_REASON_1117
		elif i in csv1110 and csv1110[i] != "unchanged" and i not in revalidated_1110:
			status = "pending(%s)" % CHANGED_REASON_1110
		elif i in csv1103 and csv1103[i] != "unchanged" and i not in revalidated_1103:
			status = "pending(%s)" % CHANGED_REASON_1103
		elif i in csv18 and csv18[i] != "unchanged" and i not in revalidated_18:
			status = "pending(%s)" % CHANGED_REASON_18
		elif i in csv18 and csv18[i] != "new" and i not in unchanged and i not in revalidated:
			status = "pending(%s)" % CHANGED_REASON
		elif tests:
			status = "covered"
		else:
			status = "pending(no behaviour test yet)"
		out[str(i)] = {"name": c["name"].strip(), "category": c["category"],
			"csv_2026_10_17": "new" if csv18.get(i, "new") == "new" else ("unchanged" if i in unchanged else "changed"),
			"csv_2026_10_18": csv18.get(i, "new"), "csv_2026_11_03": csv1103.get(i, "new"),
			"csv_2026_11_10": csv1110.get(i, "new"), "csv_2026_11_17": csv1117.get(i, "new"),
			"csv_2026_11_18": csv1118.get(i, "new"), "csv_2026_11_24": csv1124.get(i, "new"),

			"status": status, "tests": tests}
	return {"_about": "Generated by tools/card_test_manifest.py -- do not edit; edit legion/tests/cards/pending.json or the tests.",
		"card_count": len(out), "cards": out}


def main():
	text = json.dumps(build(), indent="\t", ensure_ascii=False) + "\n"
	if "--check" in sys.argv:
		old = open(OUT, encoding="utf-8", newline="").read() if os.path.exists(OUT) else ""
		if old != text:
			print("manifest.json is stale; run python tools/card_test_manifest.py")
			sys.exit(1)
		print("manifest.json is up to date")
		return
	project_files.write_text(OUT, text)
	data = json.loads(text)["cards"]
	cov = sum(1 for v in data.values() if v["status"] == "covered")
	print("cards=%d covered=%d pending=%d" % (len(data), cov, len(data) - cov))


if __name__ == "__main__":
	main()
