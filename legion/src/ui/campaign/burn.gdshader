shader_type canvas_item;
// The campaign map's burn (owner, 8 Dec 2026): a room just done catches fire from the bottom up, a glowing
// ragged edge eating the card, and is left charred dark grey. `burn` sweeps 0 -> 1; `char_amt` is the charred
// grey of the whole card (1 = a room already entered).
// Owner, 9 Dec 2026 (second round): the rooms are real card faces (a CardWidget drawing frame, art and text, its
// face taking this material), so the colour is the drawn COLOR and the place on the card comes from the local
// vertex position over `size` (the card's size in its own pixels), not from a texture's UV.
// Pipeline: canvas_item, Forward+ and Compatibility. Budget: no texture reads, two value-noise lookups per pixel.
// Fallback: under reduced motion the burn never runs (only `char_amt` is set).

uniform float burn : hint_range(0.0, 1.0) = 0.0;
uniform float char_amt : hint_range(0.0, 1.0) = 0.0;
// The card's size in its own (unscaled) pixels: the CardWidget's "big" size, or the ? room's art rect.
uniform vec2 size = vec2(84.0, 126.0);

varying vec2 card_uv;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	card_uv = VERTEX / max(size, vec2(1.0));
}

void fragment() {
	vec4 c = COLOR;
	vec2 uv = clamp(card_uv, vec2(0.0), vec2(1.0));
	float grey = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	vec3 charred = vec3(grey * 0.32 + 0.06);
	float n = noise(uv * vec2(6.0, 8.0)) * 0.6 + noise(uv * vec2(15.0, 19.0)) * 0.4;
	float h = (1.0 - uv.y) * 0.55 + n * 0.45;
	float t = burn * 1.2;
	float burnt = burn > 0.0 ? 1.0 - smoothstep(t - 0.14, t - 0.06, h) : 0.0;
	float edge = burn > 0.0 ? smoothstep(t - 0.16, t - 0.04, h) * (1.0 - smoothstep(t - 0.04, t + 0.02, h)) : 0.0;
	vec3 col = mix(c.rgb, charred, max(burnt, char_amt));
	col += vec3(1.0, 0.48, 0.12) * edge * 2.2 * (1.0 - char_amt * 0.7);
	COLOR = vec4(col, c.a);
}
