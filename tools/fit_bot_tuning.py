"""Reads the games of legion/tests/perf/bot_tuner.gd and says which way each weight of the bot should move.

    uv run --no-project --with numpy python tools/fit_bot_tuning.py GAMES.jsonl [...]

One linear fit of winning on every nudge and its square: the gain in win rate per doubling, its standard error and, where
the curve has a top, the nudge it is at. Weights whose gain is under twice its error are left alone.
"""
import argparse
import json


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("games", nargs="+", help="files of tuning games")
    args = parser.parse_args()
    import numpy as np

    rows = []
    for path in args.games:
        with open(path) as f:
            rows += [json.loads(line) for line in f if line.strip().endswith("}")]
    names = list(rows[0]["x"])
    x = np.array([[r["x"][n] for n in names] for r in rows])
    y = np.array([r["w"] for r in rows], float)
    print(f"{len(y)} games, the nudged side won {100 * y.mean():.1f}%")
    design = np.hstack([np.ones((len(y), 1)), x, x ** 2])
    cov = np.linalg.inv(design.T @ design)
    b = cov @ design.T @ y
    err = np.sqrt(np.diag(cov) * np.var(y - design @ b))
    k = len(names)
    print(f"{'weight':24}{'gain/doubling':>15}{'error':>8}{'curve':>9}{'error':>8}  move")
    for i in sorted(range(k), key=lambda i: -abs(b[1 + i] / err[1 + i])):
        g, c = b[1 + i], b[1 + k + i]
        move = ""
        if abs(g) > 2 * err[1 + i]:
            top = -g / (2 * c) if c < -err[1 + k + i] else np.sign(g) * 0.7
            move = f"x{2 ** float(np.clip(top, -1, 1)):.2f}"
        print(f"{names[i]:24}{100 * g:>14.1f}%{100 * err[1 + i]:>7.1f}%{100 * c:>8.1f}%{100 * err[1 + k + i]:>7.1f}%  {move}")


if __name__ == "__main__":
    main()
