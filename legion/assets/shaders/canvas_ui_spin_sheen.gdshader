// canvas_ui_spin_sheen: the finish of a card BACK on the Treasure Spin's strip and of the back that lifts out of it
// (owner, 10 Dec 2026, evening; design card-spin.png: Common plain, Foil a silver sheen, Gilded a gold sweep,
// Holographic a rainbow). Drawn as one plain rect over the back's art window (CardSpinScreen.Slot); the colour is
// computed here, the rect's alpha (COLOR.a) is the slot's fade.
// Pipeline: canvas_item on Forward+ and Compatibility. Budget: a handful of ALU ops, one gradient lookup, no loops;
// the only branch is on the uniform `finish` (the same for every pixel of a draw, so it never diverges).
// `phase` is driven from script (seconds, frozen under Reduce motion) so every slot animates in step.
shader_type canvas_item;

// 0 common (nothing), 1 foil, 2 gilded, 3 holographic.
uniform int finish = 0;
uniform float phase = 0.0;
// The rect's size in local px (the effect is laid out in its own 0..1 space and the rim is size-aware).
uniform vec2 rect_size = vec2(150.0, 225.0);
// Per-card offset so neighbouring cards do not shimmer in lockstep.
uniform float seed = 0.0;
// Overall strength (the lifted back brightens as it turns).
uniform float strength = 1.0;
// The rainbow (design: #FF5A7A #FFB25A #F8F07A #6AF0A0 #5AD0FF #8A7AFF #FF6AE0), set by script.
uniform sampler2D rainbow : source_color, filter_linear, repeat_enable;

// The foil's glint grid (px): one star may sit in each cell.
const float GLINT_CELL = 22.0;

varying vec2 lp;

void vertex() {
	lp = VERTEX;
}

// A soft band across the card, perpendicular to `dir`, centred at `pos` (0..1 along it), `w` wide.
float band(vec2 uv, vec2 dir, float pos, float w) {
	float d = dot(uv, dir) - pos;
	return exp(-d * d / max(w * w, 0.00001));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = lp / max(rect_size, vec2(1.0));
	vec2 dir = normalize(vec2(1.0, 0.55));
	float t = phase + seed * 7.0;
	vec4 outc = vec4(0.0);
	// Distance to the nearest edge in px (the rim).
	vec2 e = min(lp, rect_size - lp);
	float edge = min(e.x, e.y);
	float rim = 1.0 - smoothstep(0.0, 3.0, edge);
	if (finish == 1) {
		// Foil: a cool wash, a slow silver sheen band and a few cold glints.
		float b = band(uv, dir, fract(t * 0.32) * 2.2 - 0.35, 0.13);
		// Glints: one cell in eight holds a small four-point star that twinkles on its own beat.
		vec2 cell = floor(lp / GLINT_CELL);
		float h = hash(cell + seed * 13.0);
		vec2 f = fract(lp / GLINT_CELL) - 0.5 - (vec2(hash(cell + 3.1), hash(cell + 7.7)) - 0.5) * 0.5;
		float star = max(0.0, 1.0 - length(f) * 9.0) + max(0.0, 1.0 - abs(f.x) * 26.0) * max(0.0, 1.0 - abs(f.y) * 4.0)
			+ max(0.0, 1.0 - abs(f.y) * 26.0) * max(0.0, 1.0 - abs(f.x) * 4.0);
		float glint = step(0.875, h) * star * max(0.0, sin(t * 2.6 + h * 40.0));
		vec3 c = mix(vec3(0.74, 0.84, 1.0), vec3(1.0), b);
		float a = 0.12 + 0.42 * b + 0.8 * glint + 0.55 * rim;
		outc = vec4(c, a);
	} else if (finish == 2) {
		// Gilded: a warm wash and a bright golden sweep.
		float b = band(uv, dir, fract(t * 0.26) * 2.4 - 0.45, 0.16);
		float core = band(uv, dir, fract(t * 0.26) * 2.4 - 0.45, 0.05);
		vec3 c = mix(vec3(0.95, 0.72, 0.30), vec3(1.0, 0.95, 0.78), core);
		float a = 0.16 + 0.5 * b + 0.3 * core + 0.6 * rim;
		outc = vec4(c, a);
	} else if (finish == 3) {
		// Holographic: rainbow bands that drift and swirl, a white sheen over them, a rainbow rim.
		vec2 q = uv - 0.5;
		float swirl = 0.18 * sin(length(q) * 9.0 - t * 1.6) + 0.08 * sin(q.y * 7.0 + t * 0.9);
		float h = dot(uv, vec2(0.85, 0.6)) * 0.9 + swirl - t * 0.12;
		vec3 rb = texture(rainbow, vec2(fract(h), 0.5)).rgb;
		float b = band(uv, dir, fract(t * 0.3) * 2.2 - 0.35, 0.12);
		vec3 c = mix(rb, vec3(1.0), 0.35 * b);
		float a = 0.5 + 0.25 * b + 0.45 * rim;
		outc = vec4(c, a);
	}
	COLOR = vec4(outc.rgb, clamp(outc.a * strength, 0.0, 1.0) * COLOR.a);
}
