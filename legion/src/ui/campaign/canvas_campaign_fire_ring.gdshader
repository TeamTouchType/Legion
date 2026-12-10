shader_type canvas_item;
// The campaign map's boss hover (owner, 10 Dec 2026, batch b #15: "the boss's hover border an animated ring of
// fire"): flickering flames licking out from behind the boss card's edges, all the way round, a little taller at
// the top (flames rise). Drawn on a ColorRect behind the card, its rect the card grown by `reach` (+ a margin) on
// every side, so the card face covers the flames' roots and only the tongues show around it.
//
// Pipeline: canvas_item, Forward+ and Compatibility. Budget: no texture reads; three value-noise lookups per pixel
// over the boss card's ring (about 260 x 350 px), drawn only while the boss is hovered (the node is hidden at
// intensity 0). Fallback: `animate` 0 (reduced motion) freezes the flames (a still ring of fire).

group_uniforms shape;
// The ColorRect's size and the card's size, in the rect's own pixels (the card centred in the rect).
uniform vec2 rect_size = vec2(260.0, 350.0);
uniform vec2 card_size = vec2(180.0, 270.0);
// The card's corner radius (px).
uniform float corner = 10.0;
// How far the tallest flames reach out from the card's edge (px).
uniform float reach = 30.0;
group_uniforms look;
// 0..1: the hover eased in (fades the whole ring).
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
// 1: the flames move; 0: frozen (reduced motion).
uniform float animate : hint_range(0.0, 1.0) = 1.0;
// How fast the flames rise (noise units a second).
uniform float rise_speed = 1.6;
// The flame colours: the white-hot root, the orange body and the dark red tips.
uniform vec4 core_col : source_color = vec4(1.0, 0.93, 0.62, 1.0);
uniform vec4 body_col : source_color = vec4(1.0, 0.47, 0.1, 1.0);
uniform vec4 tip_col : source_color = vec4(0.62, 0.07, 0.02, 1.0);

// A tongue of flame's width and the noise's height (px): narrow and tall, so the flames read as licks, not a halo.
const vec2 CELL = vec2(9.0, 20.0);
// The extra height of the flames along the card's top edge (a share of `reach`).
const float TOP_BOOST = 0.5;
// How far a flame leans up as it leaves the card (the sides' flames rise rather than stick straight out).
const float LEAN = 0.45;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Signed distance from `p` (relative to the card's centre) to the card's rounded rect: < 0 inside, > 0 outside.
float sd_round_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = UV * rect_size - rect_size * 0.5;
	// The flames lean upward: a point further out is measured from a little lower down the card.
	float d0 = sd_round_box(p, card_size * 0.5, corner);
	vec2 pl = p + vec2(0.0, LEAN * max(d0, 0.0));
	float d = sd_round_box(pl, card_size * 0.5, corner);
	float t = TIME * animate;
	// The noise scrolls up the screen (flames rise) and sways a little sideways.
	vec2 q = p / CELL;
	float sway = 0.3 * sin(t * 1.3 + q.y * 0.7);
	float n = noise(q + vec2(sway, t * rise_speed)) * 0.65
		+ noise(q * 2.3 + vec2(-sway, t * rise_speed * 1.9)) * 0.35;
	float lick = noise(q * vec2(1.7, 0.9) + vec2(0.0, t * rise_speed * 1.3));
	// Taller along the top edge (0 at the bottom of the card, 1 at its top).
	float up = clamp(0.5 - p.y / card_size.y, 0.0, 1.0);
	float h = reach * (0.25 + 1.0 * n * n + 0.35 * lick) * (1.0 + TOP_BOOST * up);
	// 0 at the card's edge, 1 at the flame's tip.
	float k = clamp(d / max(h, 1.0), 0.0, 1.0);
	// The body of each tongue, its ragged edge eaten by a finer noise as it rises.
	float ragged = noise(q * 3.1 + vec2(0.0, t * rise_speed * 2.7));
	float flame = (1.0 - smoothstep(0.35, 1.0, k + (ragged - 0.5) * 0.45 * k)) * smoothstep(-3.0, 0.5, d);
	// A thin hot rim hugging the card's edge, under the tongues.
	float rim = exp(-max(d, 0.0) / 4.0) * smoothstep(-3.0, 0.0, d) * 0.8;
	vec3 col = mix(core_col.rgb, body_col.rgb, smoothstep(0.0, 0.35, k));
	col = mix(col, tip_col.rgb, smoothstep(0.35, 0.95, k));
	float a = max(flame * (1.0 - 0.35 * k), rim) * intensity;
	COLOR = vec4(col, a);
}
