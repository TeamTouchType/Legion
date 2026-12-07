shader_type canvas_item;
render_mode blend_add;
// Legion UI (hud agent, owner feedback B17, 7 Dec 2026). Target: every desktop renderer (Forward+,
// Mobile, Compatibility). Budget: 13 texture reads per fragment over one button-sized quad (the phase
// button only), no branches, no loops, no variants.
//
// The breathing glow of the Gilt line button's two hairlines (card part name_bg: a smoky band between
// two gold hairlines, each with a glowing diamond), drawn ADDITIVELY over the button's own art
// (canvas_ui_line_button). Only the warm (gold) pixels light up: the hairlines, their diamonds and the
// painted halo, plus a soft bloom of them (an inner ring of 8 taps and an outer ring of 4); the neutral
// smoky band adds nothing, so no box ever appears. The button drives `glow` (0 off .. 1 the breath's peak).

group_uniforms state;
// Strength of the glow (0 off .. 1 the breath's peak; a little above 1 is allowed).
uniform float glow : hint_range(0.0, 2.0) = 0.0;
// UV offset of the inner bloom ring (the outer ring is twice as far); the button sets it from its size so
// the bloom spans the same few screen pixels on any button.
uniform vec2 spread = vec2(0.012, 0.08);

group_uniforms look;
// Colour of the glow (a warm gold-white).
uniform vec3 tint : source_color = vec3(1.0, 0.86, 0.56);
// Share of the core (the line itself brightening) and of the bloom (the soft light around it).
uniform float core_k : hint_range(0.0, 2.0) = 0.85;
uniform float bloom_k : hint_range(0.0, 2.0) = 1.1;
// Saturation range read as "warm" (gold line or glow) rather than the neutral smoky band (as the
// line button shader).
uniform vec2 warm_range = vec2(0.12, 0.55);

// Weights of one inner-ring tap and one outer-ring tap (8 x 0.085 + 4 x 0.06 = 0.92: the bloom of a
// pixel surrounded by line is a little under the line itself).
const float INNER_W = 0.085;
const float OUTER_W = 0.06;
// cos(45 degrees): the diagonal taps of the inner ring.
const float DIAG = 0.70710678;

// How much of `c` is lit gold: warm and opaque, times its brightness.
float gold_of(vec4 c) {
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float sat = (mx - mn) / max(mx, 0.001);
	return smoothstep(warm_range.x, warm_range.y, sat) * c.a * mx;
}

void fragment() {
	float core = gold_of(texture(TEXTURE, UV));
	vec2 s = spread;
	vec2 d = spread * DIAG;
	// Inner ring: the four axes and the four diagonals.
	float inner = gold_of(texture(TEXTURE, UV + vec2(s.x, 0.0))) + gold_of(texture(TEXTURE, UV - vec2(s.x, 0.0)))
		+ gold_of(texture(TEXTURE, UV + vec2(0.0, s.y))) + gold_of(texture(TEXTURE, UV - vec2(0.0, s.y)))
		+ gold_of(texture(TEXTURE, UV + d)) + gold_of(texture(TEXTURE, UV - d))
		+ gold_of(texture(TEXTURE, UV + vec2(d.x, -d.y))) + gold_of(texture(TEXTURE, UV + vec2(-d.x, d.y)));
	// Outer ring: the axes only (the hairlines are horizontal, so the vertical reach matters most).
	float outer = gold_of(texture(TEXTURE, UV + vec2(2.0 * s.x, 0.0))) + gold_of(texture(TEXTURE, UV - vec2(2.0 * s.x, 0.0)))
		+ gold_of(texture(TEXTURE, UV + vec2(0.0, 2.0 * s.y))) + gold_of(texture(TEXTURE, UV - vec2(0.0, 2.0 * s.y)));
	float bloom = inner * INNER_W + outer * OUTER_W;
	float k = (core * core_k + bloom * bloom_k) * glow;
	COLOR = vec4(tint * k, 1.0);
}
