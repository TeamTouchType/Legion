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
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GODOT = os.path.join(ROOT, "legion")
TESTS = os.path.join(GODOT, "tests")
CARDS_JSON = os.path.join(GODOT, "data", "cards.json")
PENDING = os.path.join(TESTS, "cards", "pending.json")
OUT = os.path.join(TESTS, "cards", "manifest.json")
DIFF = os.path.join(ROOT, "design", "card-database-diff-2026-10-17.md")
CHANGED_REASON = ("changed in the 2026-10-17 CSV; existing tests target pre-migration behaviour "
	"-- revalidate after the A1 migration and add the id to pending.json _revalidated")
# 2026-10-18 update: the changed/new ids come from comparing the two dated exports directly.
SOURCES = os.path.join(ROOT, "rules", "sources")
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
			res = "res://" + os.path.relpath(path, GODOT).replace(os.sep, "/")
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


def changes_2026_10_18():
	"""{id: "new" | "changed" | "unchanged"} between the 2026-10-17 and 2026-10-18 exports."""
	import csv

	def rows(path):
		with open(path, encoding="utf-8-sig", newline="") as fh:
			return {int(r["id"]): r for r in csv.DictReader(fh) if r["name"].strip()}
	old, new = rows(CSV_17), rows(CSV_18)
	out = {}
	for i, r in new.items():
		if i not in old:
			out[i] = "new"
		elif any(r[k] != old[i].get(k) for k in r if k not in REFERENCE_COLS):
			out[i] = "changed"
		else:
			out[i] = "unchanged"
	return out


def changes_2026_11_03():
	"""{id: "new" | "changed" | "unchanged"} between the 2026-10-20 and 2026-11-03 exports."""
	import csv

	def rows(path):
		with open(path, encoding="utf-8-sig", newline="") as fh:
			return {int(r["id"]): r for r in csv.DictReader(fh) if (r.get("name") or "").strip()}
	old, new = rows(CSV_20), rows(CSV_1103)
	out = {}
	for i, r in new.items():
		if i not in old:
			out[i] = "new"
		elif any((r.get(k) or "").strip() != (old[i].get(k) or "").strip() for k in DATA_COLS_1103):
			out[i] = "changed"
		else:
			out[i] = "unchanged"
	return out


def changes_2026_11_10():
	"""{id: "new" | "changed" | "unchanged"} between the 2026-11-03 and 2026-11-10 exports."""
	import csv

	def rows(path):
		out = {}
		with open(path, encoding="utf-8-sig", newline="") as fh:
			for r in csv.DictReader(fh):
				name = (r.get("name") or "").strip()
				if not name:
					continue
				cid = int(r["id"]) if (r.get("id") or "").strip() else ID_ASSIGNMENTS_1110[name]
				out[cid] = r
		return out
	old, new = rows(CSV_1103), rows(CSV_1110)
	out = {}
	for i, r in new.items():
		if i not in old:
			out[i] = "new"
		elif any((r.get(k) or "").strip() != (old[i].get(k) or "").strip() for k in DATA_COLS_1103):
			out[i] = "changed"
		else:
			out[i] = "unchanged"
	return out


def changes_2026_11_17():
	"""{id: "new" | "changed" | "unchanged"} between the 2026-11-10 and 2026-11-17 exports."""
	import csv

	def rows(path):
		out = {}
		with open(path, encoding="utf-8-sig", newline="") as fh:
			for r in csv.DictReader(fh):
				name = (r.get("name") or "").strip()
				if not name:
					continue
				cid = int(r["id"]) if (r.get("id") or "").strip() else ID_ASSIGNMENTS_1110[name]
				out[cid] = r
		return out
	old, new = rows(CSV_1110), rows(CSV_1117)
	out = {}
	for i, r in new.items():
		if i not in old:
			out[i] = "new"
		elif any((r.get(k) or "").strip() != (old[i].get(k) or "").strip() for k in DATA_COLS_1103):
			out[i] = "changed"
		else:
			out[i] = "unchanged"
	return out


def changes_2026_11_18():
	"""{id: "new" | "changed" | "unchanged"} between the 2026-11-17 and 2026-11-18 exports."""
	import csv

	def rows(path):
		out = {}
		with open(path, encoding="utf-8-sig", newline="") as fh:
			for r in csv.DictReader(fh):
				if (r.get("name") or "").strip():
					out[int(r["id"])] = r
		return out
	old, new = rows(CSV_1117), rows(CSV_1118)
	out = {}
	for i, r in new.items():
		if i not in old:
			out[i] = "new"
		elif any((r.get(k) or "").strip() != (old[i].get(k) or "").strip() for k in DATA_COLS_1103):
			out[i] = "changed"
		else:
			out[i] = "unchanged"
	return out


def changes_2026_11_24():
	"""{id: "new" | "changed" | "unchanged"} between the 2026-11-18 and 2026-11-24 exports."""
	import csv

	def rows(path):
		out = {}
		with open(path, encoding="utf-8-sig", newline="") as fh:
			for r in csv.DictReader(fh):
				if (r.get("name") or "").strip() and (r.get("id") or "").strip().isdigit():
					out[int(r["id"])] = r
		return out

	def norm(s):
		s = " ".join((s or "").split()).lower()
		return s[len("transformation:"):].strip() if s.startswith("transformation:") else s

	def cond(r):
		c = (r.get("condition") or "").strip()
		t = (r.get("transformation") or "").strip()
		if t:
			c = (c + " " if c else "") + "Transformation: " + t
		# The 18 Nov Spirit rows carried their material text before the Transformation one.
		return norm(c)
	if not os.path.exists(CSV_1124):
		return {}
	old, new = rows(CSV_1118), rows(CSV_1124)
	cols = [k for k in DATA_COLS_1103 if k != "condition"]
	out = {}
	for i, r in new.items():
		if i not in old:
			out[i] = "new"
		elif any((r.get(k) or "").strip() != (old[i].get(k) or "").strip() for k in cols) or cond(r) != cond(old[i]):
			out[i] = "changed"
		else:
			out[i] = "unchanged"
	return out


def build():
	with open(CARDS_JSON, encoding="utf-8") as fh:
		cards = json.load(fh)["cards"]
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
	csv18 = changes_2026_10_18()
	csv1110 = changes_2026_11_10()
	csv1117 = changes_2026_11_17()
	csv1118 = changes_2026_11_18()
	csv1124 = changes_2026_11_24()
	csv1103 = changes_2026_11_03()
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
	with open(OUT, "w", encoding="utf-8", newline="\n") as fh:
		fh.write(text)
	data = json.loads(text)["cards"]
	cov = sum(1 for v in data.values() if v["status"] == "covered")
	print("cards=%d covered=%d pending=%d" % (len(data), cov, len(data) - cov))


if __name__ == "__main__":
	main()
