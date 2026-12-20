"""Checks the campaign's enemy decks (legion/data/campaign_decks.json) and writes the owner's review sheet.

    python3 -I tools/campaign_decks.py            check only
    python3 -I tools/campaign_decks.py --export   check, then write the CSV and XLSX review sheets

Hard checks (any failure exits 1): the file's shape (ids, tiers, kinds, 4 combat + 2 elite decks per floor 1-12, 3
bosses), every card id known, collectible (not a transformation-only form) and not disabled, Main Deck ids are
not Extra Deck cards and Extra Deck ids are, the deck caps of DeckStore (99 cards, 15 Extra Deck cards), the main
card is a non-basic Unit in the deck, zero-cost cards besides the main card at most 0/0/1/1/2/2 in tiers 1-6, at least 3
different non-basic cards, no basic units in a boss. Observations (printed, never a verdict): repeated main cards or names, Extra
Deck routes with no enabler in the deck (Fusion without a Fusion effect, Arcane without a Rune source), Mark of
Desire beside a 0 Cost card, The Old Way beside an Extra Deck.

Python standard library only (the XLSX is written as zipped XML).
"""

import sys
if sys.argv[1:] in (["-h"], ["--help"]):   # help first: nothing runs and no library below is needed
    print(__doc__)
    sys.exit(0)
import collections
import csv
import os
import re
import zipfile
from xml.sax.saxutils import escape

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import project_files  # noqa: E402

DECKS = os.path.join(project_files.DATA, "campaign_decks.json")
OUT_DIR = os.path.join(project_files.ROOT, "design", "campaign")
STEM = "campaign-decks-2026-12-09"

MAX_CARDS = 99          # DeckStore.MAX_CARDS
MAX_EXTRA = 15          # DeckStore.MAX_EXTRA
DISABLED = {44}         # CardDB.DISABLED (plus the sheet's disabled column)
EXTRA_CATS = {"fusion", "arcane", "spirit"}
UNIT_CATS = {"unit"} | EXTRA_CATS
# Most zero-cost cards (copies) besides the main card, by tier (owner, 9 Dec 2026, batch 4); tier 7 and up: no cap.
ZERO_CAP = {1: 0, 2: 0, 3: 1, 4: 1, 5: 2, 6: 2}
KIND_ORDER = ["basic_unit", "unit", "spell", "trap", "power", "fusion", "arcane", "spirit"]
CAT_LABEL = {"basic_unit": "Basic unit", "unit": "Unit", "spell": "Spell", "trap": "Trap", "power": "Power",
             "fusion": "Fusion", "arcane": "Arcane", "spirit": "Spirit"}
KIND_LABEL = {"combat": "Combat", "elite": "Elite", "boss": "Boss"}
# Cards whose effect Fusion Summons (the enablers a Fusion card needs).
FUSION_ENABLERS = {82, 89, 40, 68, 67, 31, 69, 186}
# Cards that put Runes on Units (Arcane summons need them).
RUNE_SOURCES = {83, 91, 74, 16, 77, 75, 17, 18, 76, 85, 65, 175, 222}


def load():
    return {c["id"]: c for c in project_files.read_cards()}, project_files.read_json(DECKS)


def transformation_only(cards):
    """Ids of the forms no deck may hold, by the game's rule (CardDB._transformation_bases): the cards with a
    `transforms_from` (the sheet's "T from"); card data without that field: every card's `transforms_into`. Two cards
    may transform into each other, so being a target is not enough."""
    if any("transforms_from" in c for c in cards.values()):
        return {i for i, c in cards.items() if c.get("transforms_from") is not None}
    return {c["transforms_into"] for c in cards.values() if c.get("transforms_into") is not None}


def check(cards, data):
    errors, notes = [], []
    only_forms = transformation_only(cards)
    decks = data.get("decks")
    if not isinstance(decks, list):
        return ["'decks' is not a list"], notes
    seen_ids = set()
    slots = collections.Counter()
    mains = collections.Counter()
    names = collections.Counter()
    for d in decks:
        did = d.get("id")
        where = "deck %s" % did
        for key in ("id", "name", "theme", "tier", "kind", "main_card", "main", "extra"):
            if key not in d:
                errors.append("%s: missing %r" % (where, key))
        if did in seen_ids:
            errors.append("%s: id repeated" % where)
        seen_ids.add(did)
        kind, tier = d.get("kind"), d.get("tier")
        if kind not in KIND_LABEL:
            errors.append("%s: kind %r" % (where, kind))
        if kind == "boss":
            if tier != 13 or not re.fullmatch(r"boss-\d+", str(did)):
                errors.append("%s: a boss is tier 13 with id boss-N" % where)
        elif kind in ("combat", "elite"):
            m = re.fullmatch(r"t(\d\d)-([ce])(\d+)", str(did))
            if not isinstance(tier, int) or not 1 <= tier <= 12 or not m or int(m.group(1)) != tier \
                    or m.group(2) != ("c" if kind == "combat" else "e"):
                errors.append("%s: id, tier and kind disagree" % where)
        slots[(tier, kind)] += 1
        names[d.get("name")] += 1
        mains[d.get("main_card")] += 1
        ids = [i for i in d.get("main", [])] + [i for i in d.get("extra", [])]
        bad = [i for i in ids if not isinstance(i, int) or isinstance(i, bool) or i not in cards]
        if bad:
            errors.append("%s: unknown card ids %s" % (where, bad))
            continue
        for zone in ("main", "extra"):
            for i in d[zone]:
                c = cards[i]
                if (c["category"] in EXTRA_CATS) != (zone == "extra"):
                    errors.append("%s: %s (%d) is a %s card in the %s list" % (where, c["name"], i, c["category"], zone))
                if i in only_forms:
                    errors.append("%s: %s (%d) is transformation-only" % (where, c["name"], i))
                if i in DISABLED or c.get("disabled"):
                    errors.append("%s: %s (%d) is disabled" % (where, c["name"], i))
        mc = d.get("main_card")
        if len(ids) > MAX_CARDS:
            errors.append("%s: %d cards (cap %d)" % (where, len(ids), MAX_CARDS))
        if len(d["extra"]) > MAX_EXTRA:
            errors.append("%s: %d Extra Deck cards (cap %d)" % (where, len(d["extra"]), MAX_EXTRA))
        if mc not in ids:
            errors.append("%s: main_card %s is not in the deck" % (where, mc))
        elif cards[mc]["category"] not in UNIT_CATS:
            errors.append("%s: main_card %s is a %s, not a non-basic Unit" % (where, cards[mc]["name"], cards[mc]["category"]))
        # Owner, 9 Dec 2026, batch 4 (also tests/unit/campaign/campaign_decks_test.gd): zero-cost cards besides the main
        # card capped in tiers 1-6, at least 3 different non-basic cards, bosses play no basic units.
        cap = ZERO_CAP.get(tier) if isinstance(tier, int) else None
        zeros = sum(1 for i in ids if i != mc and cards[i]["cost_kind"] == "ap" and (cards[i]["cost"] or 0) == 0)
        if cap is not None and zeros > cap:
            errors.append("%s: %d zero-cost cards besides the main card (tier %d allows %d)" % (where, zeros, tier, cap))
        if len({i for i in ids if cards[i]["category"] != "basic_unit"}) < 3:
            errors.append("%s: fewer than 3 different non-basic cards" % where)
        if kind == "boss" and any(cards[i]["category"] == "basic_unit" for i in ids):
            errors.append("%s: a boss plays no basic units" % where)
        if kind == "boss" and len(d["extra"]) < 10:
            notes.append("%s: only %d Extra Deck cards (owner: about 10-15)" % (where, len(d["extra"])))
        # Observations.
        cats = collections.Counter(cards[i]["category"] for i in ids)
        if cats["fusion"] and not FUSION_ENABLERS & set(ids):
            notes.append("%s: Fusion cards but no Fusion effect in the deck" % where)
        if cats["arcane"] and not RUNE_SOURCES & set(ids):
            notes.append("%s: Arcane cards but no Rune source in the deck" % where)
        if 149 in ids and any(cards[i]["cost_kind"] == "ap" and cards[i]["cost"] == 0 for i in ids):
            notes.append("%s: Mark of Desire beside a 0 Cost card" % where)
        if 210 in ids and d["extra"]:
            notes.append("%s: The Old Way beside an Extra Deck" % where)
        if ids.count(211) >= 4:
            notes.append("%s: 4 or more Prophecy of FATE (an instant win)" % where)
    for t in range(1, 13):
        if slots[(t, "combat")] != 4 or slots[(t, "elite")] != 2:
            errors.append("tier %d: %d combat and %d elite decks (want 4 and 2)" % (t, slots[(t, "combat")], slots[(t, "elite")]))
    if slots[(13, "boss")] != 3:
        errors.append("%d boss decks (want 3)" % slots[(13, "boss")])
    for k, v in mains.items():
        if v > 1 and k in cards:
            notes.append("main card %s used by %d decks" % (cards[k]["name"], v))
    for k, v in names.items():
        if v > 1:
            notes.append("deck name %r used %d times" % (k, v))
    return errors, notes


# ---------------------------------------------------------------- rows

def band(tier):
    return 4 if tier == 13 else (tier - 1) // 3


def card_rows(cards, d):
    """One row per distinct card of deck d, Main Deck first, in kind order then name."""
    rows = []
    for zone, label in (("main", "Main"), ("extra", "Extra")):
        counts = collections.Counter(d[zone])
        order = sorted(counts, key=lambda i: (KIND_ORDER.index(cards[i]["category"]), cards[i]["cost"] or 0, cards[i]["name"], i))
        for i in order:
            rows.append({"zone": label, "id": i, "name": cards[i]["name"], "cat": CAT_LABEL[cards[i]["category"]],
                         "qty": counts[i], "is_main": i == d["main_card"],
                         "tr": " ".join(x for x in (cards[i].get("type") or "", cards[i].get("race") or "") if x)})
    return rows


SHEET_HEAD = ["Deck ID", "Tier", "Kind", "Deck name", "Main card", "Main card ID", "Theme", "Zone", "Card name",
              "Card ID", "Category", "Type and Race", "Quantity", "Main card?"]
SUMMARY_HEAD = ["Deck ID", "Tier", "Kind", "Deck name", "Main card", "Main card ID", "Theme", "Deck size", "Main Deck",
                "Extra Deck", "Basic units", "Units", "Spells", "Traps", "Powers", "Fusions", "Arcanes", "Spirits"]


def tier_label(t):
    return "Boss" if t == 13 else t


def sheet_rows(cards, data):
    out = []
    for d in data["decks"]:
        mc = cards[d["main_card"]]["name"]
        for r in card_rows(cards, d):
            out.append(([d["id"], tier_label(d["tier"]), KIND_LABEL[d["kind"]], d["name"], mc, d["main_card"], d["theme"],
                         r["zone"], r["name"], r["id"], r["cat"], r["tr"], r["qty"], "Yes" if r["is_main"] else ""], d["tier"], r["is_main"]))
    return out


def summary_rows(cards, data):
    out = []
    for d in data["decks"]:
        ids = d["main"] + d["extra"]
        cats = collections.Counter(cards[i]["category"] for i in ids)
        out.append(([d["id"], tier_label(d["tier"]), KIND_LABEL[d["kind"]], d["name"], cards[d["main_card"]]["name"], d["main_card"],
                     d["theme"], len(ids), len(d["main"]), len(d["extra"])] + [cats[k] for k in KIND_ORDER], d["tier"], False))
    return out


def write_csv(path, cards, data):
    with open(path, "w", encoding="utf-8", newline="") as f:
        w = csv.writer(f)
        w.writerow(SHEET_HEAD)
        for row, _, _ in sheet_rows(cards, data):
            w.writerow(row)


# ---------------------------------------------------------------- xlsx (zipped SpreadsheetML)

# Fills: 0 none, 1 gray125 (both required), then one per tier band, then the main-card highlight, then the header.
BAND_FILLS = ["FFE8F5E9", "FFFFF8E1", "FFFFE0B2", "FFFFCDD2", "FFE1BEE7"]   # tiers 1-3, 4-6, 7-9, 10-12, bosses
MAIN_FILL = "FFFFD54F"
HEAD_FILL = "FF37474F"


def _styles():
    fills = ['<fill><patternFill patternType="none"/></fill>', '<fill><patternFill patternType="gray125"/></fill>']
    fills += ['<fill><patternFill patternType="solid"><fgColor rgb="%s"/><bgColor indexed="64"/></patternFill></fill>' % c
              for c in BAND_FILLS + [MAIN_FILL, HEAD_FILL]]
    fonts = ['<font><sz val="11"/><name val="Calibri"/><family val="2"/></font>',
             '<font><b/><sz val="11"/><name val="Calibri"/><family val="2"/></font>',
             '<font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/><family val="2"/></font>']
    borders = ['<border><left/><right/><top/><bottom/><diagonal/></border>',
               '<border><left/><right/><top/><bottom style="thin"><color rgb="FFB0BEC5"/></bottom><diagonal/></border>']
    xfs = ['<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>',                                   # 0 plain
           '<xf numFmtId="0" fontId="2" fillId="%d" borderId="0" xfId="0" applyFont="1" applyFill="1" applyAlignment="1">'
           '<alignment vertical="center"/></xf>' % (2 + len(BAND_FILLS) + 1)]                                    # 1 header
    for b in range(len(BAND_FILLS)):                                                                            # 2..6 bands
        xfs.append('<xf numFmtId="0" fontId="0" fillId="%d" borderId="1" xfId="0" applyFill="1" applyBorder="1"/>' % (2 + b))
    xfs.append('<xf numFmtId="0" fontId="1" fillId="%d" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1"/>'
               % (2 + len(BAND_FILLS)))                                                                         # 7 main card
    return ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
            '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
            '<fonts count="%d">%s</fonts><fills count="%d">%s</fills><borders count="%d">%s</borders>'
            '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
            '<cellXfs count="%d">%s</cellXfs>'
            '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
            '</styleSheet>') % (len(fonts), "".join(fonts), len(fills), "".join(fills), len(borders), "".join(borders),
                                len(xfs), "".join(xfs))


def _col(n):
    s = ""
    n += 1
    while n:
        n, r = divmod(n - 1, 26)
        s = chr(65 + r) + s
    return s


def _cell(ref, v, style):
    if isinstance(v, (int, float)) and not isinstance(v, bool):
        return '<c r="%s" s="%d"><v>%s</v></c>' % (ref, style, v)
    return '<c r="%s" s="%d" t="inlineStr"><is><t xml:space="preserve">%s</t></is></c>' % (ref, style, escape(str(v)))


def _sheet(head, rows, widths):
    out = ['<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
           '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
           'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
           '<sheetViews><sheetView workbookViewId="0"><pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>'
           '<selection pane="bottomLeft" activeCell="A2" sqref="A2"/></sheetView></sheetViews>'
           '<sheetFormatPr defaultRowHeight="15"/><cols>']
    for i, w in enumerate(widths):
        out.append('<col min="%d" max="%d" width="%s" customWidth="1"/>' % (i + 1, i + 1, w))
    out.append('</cols><sheetData>')
    out.append('<row r="1" ht="20" customHeight="1">' + "".join(_cell("%s1" % _col(i), h, 1) for i, h in enumerate(head)) + '</row>')
    for n, (row, tier, is_main) in enumerate(rows, start=2):
        style = 7 if is_main else 2 + band(tier)
        out.append('<row r="%d">' % n + "".join(_cell("%s%d" % (_col(i), n), v, style) for i, v in enumerate(row)) + '</row>')
    out.append('</sheetData><autoFilter ref="A1:%s%d"/></worksheet>' % (_col(len(head) - 1), len(rows) + 1))
    return "".join(out)


def write_xlsx(path, cards, data):
    sheets = [("Decks", _sheet(SUMMARY_HEAD, summary_rows(cards, data),
                               [9, 6, 8, 30, 36, 12, 70, 10, 10, 10, 11, 7, 7, 7, 7, 8, 8, 8])),
              ("Cards", _sheet(SHEET_HEAD, sheet_rows(cards, data),
                               [9, 6, 8, 30, 36, 12, 60, 7, 40, 8, 11, 16, 9, 11]))]
    ct = ['<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
          '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
          '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
          '<Default Extension="xml" ContentType="application/xml"/>'
          '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
          '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
          '<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>'
          '<Override PartName="/docProps/app.xml" ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/>']
    for i in range(len(sheets)):
        ct.append('<Override PartName="/xl/worksheets/sheet%d.xml" '
                  'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>' % (i + 1))
    ct.append('</Types>')
    rels = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
            '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>'
            '<Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/extended-properties" Target="docProps/app.xml"/>'
            '</Relationships>')
    wb = ['<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
          '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
          'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets>']
    wrels = ['<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
             '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">']
    for i, (name, _) in enumerate(sheets):
        wb.append('<sheet name="%s" sheetId="%d" r:id="rId%d"/>' % (name, i + 1, i + 1))
        wrels.append('<Relationship Id="rId%d" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" '
                     'Target="worksheets/sheet%d.xml"/>' % (i + 1, i + 1))
    wb.append('</sheets><definedNames>')
    for i, (name, xml) in enumerate(sheets):
        last = re.search(r'<autoFilter ref="A1:([A-Z]+\d+)"', xml).group(1)
        wb.append('<definedName name="_xlnm._FilterDatabase" localSheetId="%d" hidden="1">\'%s\'!$A$1:$%s$%s</definedName>'
                  % (i, name, re.match(r"[A-Z]+", last).group(0), re.search(r"\d+", last).group(0)))
    wb.append('</definedNames></workbook>')
    wrels.append('<Relationship Id="rId%d" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" '
                 'Target="styles.xml"/></Relationships>' % (len(sheets) + 1))
    core = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
            '<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" '
            'xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/" '
            'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">'
            '<dc:title>Legion campaign decks</dc:title><dc:creator>Legion</dc:creator>'
            '<dcterms:created xsi:type="dcterms:W3CDTF">2026-12-09T00:00:00Z</dcterms:created></cp:coreProperties>')
    app = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
           '<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties"><Application>Legion tools</Application></Properties>')
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("[Content_Types].xml", "".join(ct))
        z.writestr("_rels/.rels", rels)
        z.writestr("docProps/core.xml", core)
        z.writestr("docProps/app.xml", app)
        z.writestr("xl/workbook.xml", "".join(wb))
        z.writestr("xl/_rels/workbook.xml.rels", "".join(wrels))
        z.writestr("xl/styles.xml", _styles())
        for i, (_, xml) in enumerate(sheets):
            z.writestr("xl/worksheets/sheet%d.xml" % (i + 1), xml)


def main(argv):
    cards, data = load()
    errors, notes = check(cards, data)
    decks = data.get("decks", [])
    print("%d decks, %d cards in all" % (len(decks), sum(len(d.get("main", [])) + len(d.get("extra", [])) for d in decks)))
    for n in notes:
        print("note: " + n)
    for e in errors:
        print("ERROR: " + e)
    if errors:
        return 1
    print("OK: every deck is legal")
    if "--export" in argv:
        os.makedirs(OUT_DIR, exist_ok=True)
        csv_path = os.path.join(OUT_DIR, STEM + ".csv")
        xlsx_path = os.path.join(OUT_DIR, STEM + ".xlsx")
        write_csv(csv_path, cards, data)
        write_xlsx(xlsx_path, cards, data)
        print("wrote %s\nwrote %s" % (csv_path, xlsx_path))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
