"""Turns the bot's lesson games (legion/tests/perf/bot_lessons.gd) into legion/data/bot_lessons.json.

    uv run --no-project --with numpy --with scipy --with scikit-learn python tools/fit_bot_lessons.py OUT.json GAMES.jsonl [...]

Two fits, both logistic regressions on who won:
  board  what the hand-written position score misses: for each card on the Field (unit, Power, set card) and a few
         plain facts (HP, stats, cards left), how much it moves the chance to win beyond that score. Written in points
         of the position score (BotBrain.win_chance adds them), with the points that multiply the odds by e.
  deck   how much a copy of each card moves the chance to win of a deck that holds it, from games between random draft
         decks (BotDeckScore adds it).
The strength of the shrinking towards zero is chosen by cross-validation over games, and the report printed at the end is
on games the fit did not see.
"""
import argparse
import json
import math
import warnings


FACTS = ["hp", "low_hp", "units", "atk", "def", "best_atk", "guarded", "extra", "cards", "deck"]
MIN_SEEN = 40  # a card seen in fewer positions keeps no lesson of its own


def low_hp(hp):
    """The danger curve of BotBrain.hp_value, on its own scale (0 at 0 HP, 1 at many)."""
    return 1.0 - math.exp(-max(hp, 0) / 14.0)


def facts(side, deck):
    hp, units, powers, sets, hand, pool, extra, guarded = side
    cards = hand + pool
    worth = sum(deck.get(c, 0.0) for c in cards) / max(1, len(cards))
    return [hp, low_hp(hp), len(units), sum(u[1] for u in units), sum(u[2] for u in units),
            max([u[1] for u in units], default=0), guarded, len(extra), len(cards), worth]


def fit(x, y, groups, strengths, w0=None):
    """The best of `strengths` by held-out log loss, its fit on everything, and its held-out predictions."""
    best = None
    folds = list(GroupKFold(5).split(x, y, groups))
    for c in strengths:
        p = np.zeros(len(y))
        for tr, te in folds:
            p[te] = LogisticRegression(C=c, max_iter=3000, solver="lbfgs").fit(x[tr], y[tr]).predict_proba(x[te])[:, 1]
        loss = log_loss(y, p)
        print(f"    C={c:g}: held-out log loss {loss:.4f}, AUC {roc_auc_score(y, p):.4f}")
        if best is None or loss < best[0]:
            best = (loss, c, p)
    return LogisticRegression(C=best[1], max_iter=3000).fit(x, y), best[2]


def fit_decks(games):
    rows, cols, vals, y = [], [], [], []
    for g in games:
        if g["k"] != ["draft", "draft"]:
            continue
        r = len(y)
        for p in (0, 1):
            for c in g["d"][p]:
                rows.append(r), cols.append(c), vals.append(1.0 if p == 0 else -1.0)
        first = g["t"][0][1]
        rows.append(r), cols.append(0), vals.append(1.0 if first == 0 else -1.0)
        y.append(int(g["w"] == 0))
    n = max(cols) + 1
    x = csr_matrix((vals, (rows, cols)), shape=(len(y), n))
    y = np.array(y)
    print(f"deck: {len(y)} games between draft decks")
    m, p = fit(x, y, np.arange(len(y)), [0.01, 0.03, 0.1, 0.3])
    print(f"    moving first is worth {m.coef_[0][0]:+.3f} log-odds")
    return {c: float(m.coef_[0][c]) for c in range(1, n) if abs(m.coef_[0][c]) > 1e-6}


def fit_board(games, deck):
    rows, cols, vals = [], [], []
    plain, y, groups, ev, seen = [], [], [], [], {}
    for gi, g in enumerate(games):
        for t in g["t"]:
            if t[0] < 2:
                continue
            f = [facts(t[4], deck), facts(t[5], deck)]
            for me in (0, 1):
                r = len(y)
                e = max(-400.0, min(400.0, t[2 + me]))
                plain.append([e, 1.0 if t[1] == me else 0.0] + [a - b for a, b in zip(f[me], f[1 - me])])
                for s in (0, 1):
                    side = t[4 + s]
                    for c in [u[0] for u in side[1]] + side[2] + side[3]:
                        rows.append(r), cols.append(c), vals.append(1.0 if s == me else -1.0)
                        seen[c] = seen.get(c, 0) + 1
                y.append(int(g["w"] == me)), groups.append(gi), ev.append(e)
    y, groups, plain = np.array(y), np.array(groups), np.array(plain, float)
    n = max(cols) + 1
    cards = csr_matrix((vals, (rows, cols)), shape=(len(y), n))
    keep = np.array([c for c in range(n) if seen.get(c, 0) >= MIN_SEEN])
    scale = plain.std(0)
    scale[scale == 0] = 1.0
    card_scale = 0.5
    print(f"board: {len(y)} positions of {len(games)} games, {len(keep)} cards")
    e = plain[:, :1] / 61.0
    m0, p0 = fit(csr_matrix(np.hstack([e, plain[:, 1:2]])), y, groups, [1.0])
    print(f"  hand-written score alone: log loss {log_loss(y, p0):.4f}, AUC {roc_auc_score(y, p0):.4f}")
    x = hstack([csr_matrix(plain / scale), cards[:, keep] * card_scale]).tocsr()
    m, p = fit(x, y, groups, [0.003, 0.01, 0.03, 0.1])
    print(f"  with the lessons:         log loss {log_loss(y, p):.4f}, AUC {roc_auc_score(y, p):.4f}")
    k = m.coef_[0]
    per_point = k[0] / scale[0]
    out = {"points_per_e": 1.0 / per_point, "even": float(m.intercept_[0]) / per_point, "to_move": k[1] / scale[1] / per_point}
    out["facts"] = {name: k[2 + i] / scale[2 + i] / per_point for i, name in enumerate(FACTS)}
    out["cards"] = {int(c): k[2 + len(FACTS) + i] * card_scale / per_point for i, c in enumerate(keep)}
    per = m0.coef_[0][0] / 61.0
    out["score"] = {"points_per_e": 1.0 / per, "even": float(m0.intercept_[0]) / per, "to_move": m0.coef_[0][1] / per}
    return out


def load_libraries():
    """The fitting libraries, loaded after the arguments are read, so --help needs none of them."""
    global np, csr_matrix, hstack, LogisticRegression, log_loss, roc_auc_score, GroupKFold
    import numpy as np
    from scipy.sparse import csr_matrix, hstack
    from sklearn.linear_model import LogisticRegression
    from sklearn.metrics import log_loss, roc_auc_score
    from sklearn.model_selection import GroupKFold
    warnings.filterwarnings("ignore")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("out", help="the lessons file to write (legion/data/bot_lessons.json)")
    parser.add_argument("games", nargs="+", help="files of lesson games")
    args = parser.parse_args()
    load_libraries()
    games = []
    for path in args.games:
        with open(path) as f:
            games += [json.loads(line) for line in f if line.strip().endswith("}")]
    deck = fit_decks(games)
    board = fit_board(games, deck)
    r = lambda d, n: {str(a): round(b, n) for a, b in d.items()}
    out = {
        "_comment": "What the bot learned from its own games: made by tools/fit_bot_lessons.py, never by hand. board: points added to the position score (BotLessons); score: the position score alone read as a chance to win; deck: log-odds of winning per copy in a deck.",
        "games": len(games),
        "board": {"points_per_e": round(board["points_per_e"], 2), "even": round(board["even"], 2), "to_move": round(board["to_move"], 2),
                  "facts": r(board["facts"], 4), "cards": r(board["cards"], 2)},
        "score": r(board["score"], 2),
        "deck": r(deck, 3),
    }
    with open(args.out, "w") as f:
        json.dump(out, f, indent=1)
        f.write("\n")
    print(json.dumps(out["board"]["facts"]), out["board"]["points_per_e"], out["board"]["even"], out["board"]["to_move"])


if __name__ == "__main__":
    main()
