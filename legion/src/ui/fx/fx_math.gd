class_name FxMath
extends RefCounted
## The curves and the stable noise the drawn effects share. Pure: a redraw at any progress gives the same picture.


## A stable pseudo-random value in [0, 1) for item `i` on channel `k`; `offset` shifts the whole set (a per-event seed).
static func rnd(i: float, k: float = 0.0, offset: float = 0.0) -> float:
	return fposmod(sin(i * 12.9898 + k * 78.233 + offset) * 43758.5453, 1.0)


## Ease out: fast, then settling, of power `p` (`x` is clamped to 0..1).
static func ease_out(x: float, p: float = 3.0) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), p)


## Ease in: slow, then fast, of power `p` (`x` is clamped to 0..1).
static func ease_in(x: float, p: float = 2.0) -> float:
	return pow(clampf(x, 0.0, 1.0), p)


## How far `s` is across [a, b], clamped to 0..1.
static func span(s: float, a: float, b: float) -> float:
	return clampf((s - a) / maxf(b - a, 0.0001), 0.0, 1.0)


## The smooth S-curve of `x` (clamped to 0..1).
static func smooth(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)
