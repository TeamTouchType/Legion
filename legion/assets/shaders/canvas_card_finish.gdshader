shader_type canvas_item;
// Legion card finishes (P2, owner 10 Dec 2026: "the finishes should be animated to glimmer rather than be a fixed
// image, and the holographic effect should be dynamic and swirling"; design finishes-borders, customlib.js `fin`).
// Target: every desktop renderer (Forward+, Mobile, Compatibility). The `mode` branches test a uniform (coherent for
// the whole draw, no divergence).
//
// Drawn ON THE CARD ART ONLY (CardCosmeticLayers' Art item, under the face's foot gradient, frame, name and badges),
// so a finish lights the picture and never washes out the name or the numbers. COLOR arrives as the art texel
// (Godot multiplies the texture into COLOR); the shader only adds light and tint on top of it.
// Budget: no texture reads beyond the art's own, ALU only (value noise); the sparkle loop is 12 taps and is skipped
// when `detail` is 0 (thumbnails). One material per card (CardCosmeticLayers), so the per-card uniforms are free.
//
//   mode 1 Foil:        a broad bright cool sheen (design "Foil Sheen", -144.7 deg, screen) drifting across without
//                       a rest, brushed-metal streaks inside it, a soft second band, twinkling silver glints and a
//                       glitter that flares where the sheen passes.
//   mode 2 Gilded:      gold wash (overlay) and a warm tint; a gilt edge round the art with light running along it; a
//                       golden shine band sweeps diagonally across (design "Shine Sweep", -125 deg, screen) every
//                       SWEEP_PERIOD s over a slow gold lustre that never rests; gold glints.
// Owner, 14 Dec 2026, #5 ("gilded and foil effects should be a bit more obvious"): the sheen, wash and edge strengths
// are uniforms (CardCosmetics.FINISH_TUNING), so Foil and Gilded read at a glance from the board token up.
//   mode 3 Holographic: a rainbow (design RAINBOW stops) whose hue flows through a domain-warped, slowly rotating
//                       noise field (the swirl), overlaid on the art; moving light bands (design "Holo Bands"); pastel
//                       glints. `tilt` (pointer over the hovered card, -1..1) shifts hue and bands: parallax.

// 1 foil, 2 gilded, 3 holographic (0 draws the art unchanged).
uniform int mode = 0;
// The art polygon's UVs are the texture's (CardArt cover fit): face uv = (UV - art_off) / art_vis.
uniform vec2 art_off = vec2(0.0);
uniform vec2 art_vis = vec2(1.0);
// Card face width / height (2:3), to keep glints round and bands at their design angles.
uniform float aspect = 0.6667;
// Per-card phase (s), so a row of foils does not twinkle in step.
uniform float seed = 0.0;
// 1 animated (TIME), 0 frozen at `still_time` (reduce motion, tiny thumbnails).
uniform float motion = 1.0;
uniform float still_time = 1.6;
// Dev / screenshots: a fixed time (s) replacing TIME when >= 0 (deterministic frames).
uniform float fixed_time = -1.0;
// 0 drops the glints and glitter (thumbnails), 1 full.
uniform float detail = 1.0;
// Overall strength (1 the design's).
uniform float intensity = 1.0;
// Pointer offset from the card centre while hovered (-1..1 each axis), for the holographic parallax.
uniform vec2 tilt = vec2(0.0);
// Foil: the sheen's peak (screen) and half-width (share of the card's diagonal).
uniform float sheen_strength = 0.72;
uniform float sheen_width = 0.17;
// Gilded: the gold wash's floor (overlay) and the gilt edge's opacity.
uniform float gold_wash = 0.3;
uniform float gold_edge = 0.85;


const float SWEEP_PERIOD = 3.8;
const float SWEEP_TIME = 1.9;
// The gilt edge's width (card widths) and the foil sheen's drift (passes per s).
const float EDGE_W = 0.065;
const float SHEEN_RATE = 0.12;

const vec2 PTS[12] = vec2[12](vec2(0.18, 0.12), vec2(0.78, 0.2), vec2(0.4, 0.32), vec2(0.86, 0.46), vec2(0.12, 0.52),
	vec2(0.62, 0.6), vec2(0.3, 0.74), vec2(0.8, 0.8), vec2(0.5, 0.9), vec2(0.22, 0.92), vec2(0.92, 0.1), vec2(0.55, 0.18));

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return s / 0.875;
}

vec3 screen(vec3 a, vec3 b) {
	return 1.0 - (1.0 - a) * (1.0 - b);
}

vec3 overlay(vec3 a, vec3 b) {
	return mix(2.0 * a * b, 1.0 - 2.0 * (1.0 - a) * (1.0 - b), step(0.5, a));
}

// The design's RAINBOW (customlib.js), cyclic: #FF5A7A #FFB25A #F8F07A #6AF0A0 #5AD0FF #8A7AFF #FF6AE0 -> back.
vec3 rainbow(float h) {
	h = fract(h) * 7.0;
	vec3 c[8] = vec3[8](vec3(1.0, 0.353, 0.478), vec3(1.0, 0.698, 0.353), vec3(0.973, 0.941, 0.478), vec3(0.416, 0.941, 0.627),
		vec3(0.353, 0.816, 1.0), vec3(0.541, 0.478, 1.0), vec3(1.0, 0.416, 0.878), vec3(1.0, 0.353, 0.478));
	int i = int(floor(h));
	return mix(c[i], c[i + 1], smoothstep(0.0, 1.0, fract(h)));
}

// Position along a CSS linear-gradient at `deg` over the card (0 at the start corner, 1 at the end), `q` in
// width units from the card centre.
float css_grad(vec2 q, float deg) {
	float a = radians(deg);
	vec2 dir = vec2(sin(a), -cos(a));
	float len = abs(sin(a)) + abs(cos(a)) / aspect;
	return dot(q, dir) / len + 0.5;
}

// A four-point glint at `c` (face uv), `s` its size in card widths.
float star(vec2 q, vec2 c, float s) {
	vec2 d = (q - (c - 0.5) * vec2(1.0, 1.0 / aspect)) / s;
	float r2 = dot(d, d);
	float core = exp(-r2 * 22.0);
	float rays = exp(-abs(d.x) * 16.0 - abs(d.y) * 1.9) + exp(-abs(d.y) * 16.0 - abs(d.x) * 1.9);
	return core + rays * 0.6 * exp(-r2 * 0.6);
}

// Twinkle of glint `i`: mostly off, a short bright pulse now and then.
float twinkle(float t, int i) {
	float fi = float(i);
	float w = sin(t * (1.1 + 0.37 * fract(fi * 0.618)) + fi * 2.39);
	return pow(max(w, 0.0), 4.0);
}

float glints(vec2 q, float t, float sz, int n) {
	float g = 0.0;
	for (int i = 0; i < 12; i++) {
		if (i >= n) {
			break;
		}
		float s = sz * (i % 3 == 0 ? 1.35 : 0.85);
		g += star(q, PTS[i], s) * twinkle(t, i);
	}
	return g;
}

void fragment() {
	vec4 base = COLOR;
	vec2 uv = (UV - art_off) / max(art_vis, vec2(0.0001));
	float t = fixed_time >= 0.0 ? fixed_time : mix(still_time, TIME + seed, step(0.5, motion));
	// Width units from the card centre (y stretched so a circle stays round).
	vec2 q = (uv - 0.5) * vec2(1.0, 1.0 / aspect);
	vec3 c = base.rgb;
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	float k = intensity;
	if (mode == 1) {
		// The sheen: a broad cool band with a bright core and a softer second band half a cycle behind (so one is always
		// on the card), drifting across without a rest.
		float ang = radians(-144.722);
		vec2 dir = vec2(sin(ang), -cos(ang));
		float g = fract(css_grad(q, -144.722) - t * SHEEN_RATE - tilt.x * 0.1);
		float w = max(sheen_width, 0.02);
		float d1 = (g - 0.5) / w;
		float d2 = (fract(g + 0.5) - 0.5) / (w * 0.8);
		float band = exp(-d1 * d1 * 2.2) * 0.72 + exp(-d1 * d1 * 16.0) * 0.4 + exp(-d2 * d2 * 2.2) * 0.46
			+ exp(-d2 * d2 * 16.0) * 0.16;
		// Brushed foil: fine streaks along the band, so it reads as metal rather than a white haze.
		vec2 st = vec2(dot(q, dir) * 3.0, dot(q, vec2(-dir.y, dir.x)) * 90.0);
		float streak = 0.84 + 0.32 * vnoise(st + vec2(seed * 3.1, 0.0));
		// Silvered: a touch desaturated, cooler and lighter (design: the foil card reads paler than the Common).
		c = mix(c, vec3(lum), 0.2 * k);
		c = mix(c, c * vec3(0.94, 0.99, 1.08) + 0.03, 0.65 * k);
		vec3 silver = vec3(0.9, 0.95, 1.0);
		c = screen(c, silver * clamp(band * streak, 0.0, 1.2) * sheen_strength * k);
		// Silver glints and a glitter on the light parts of the art, flaring where the sheen passes.
		float sp = glints(q, t * 1.4, 0.068, 12) * detail;
		vec2 gc = uv * vec2(70.0, 70.0 / aspect);
		float h = hash12(floor(gc) + 3.1);
		float tw = pow(max(sin(t * (1.6 + h * 2.2) + h * TAU * 3.0), 0.0), 14.0);
		// Round soft points rather than square cells.
		float dot_k = smoothstep(0.5, 0.1, length(fract(gc) - 0.5));
		float glit = step(0.76, h) * tw * dot_k * smoothstep(0.22, 0.7, lum) * (0.55 + 1.4 * band) * detail;
		c += vec3(0.92, 0.96, 1.0) * (sp * 1.05 + glit) * k;
	} else if (mode == 2) {
		// Gold wash (overlay #F3C95A: `gold_wash` everywhere, more at the top and the foot) and a warm tint.
		float wash = mix(0.15, 0.0, smoothstep(0.0, 0.5, uv.y)) + mix(0.0, 0.2, smoothstep(0.5, 1.0, uv.y));
		vec3 gold = vec3(0.953, 0.788, 0.353);
		c = mix(c, overlay(c, gold), clamp(wash + gold_wash, 0.0, 1.0) * k);
		c = mix(c, c * vec3(1.08, 0.98, 0.82), 0.4 * k);
		// The gilt edge: the art's margin turns to burnished gold (the art's light and shade kept as relief), with a
		// highlight running round it.
		float ed = min(0.5 - abs(q.x), 0.5 / aspect - abs(q.y));
		float rim = 1.0 - smoothstep(EDGE_W * 0.35, EDGE_W, ed);
		float run = pow(0.5 + 0.5 * sin(atan(q.y, q.x) * 2.0 - t * 1.3 + seed), 3.0);
		vec3 gilt = mix(vec3(0.46, 0.29, 0.07), vec3(1.0, 0.84, 0.42), clamp(lum * 1.15 + 0.15 + run * 0.35, 0.0, 1.0));
		gilt = screen(gilt, vec3(1.0, 0.93, 0.7) * run * 0.45);
		c = mix(c, gilt, rim * gold_edge * k);
		// A slow broad lustre so the gold is alive between sweeps.
		float lu = 0.5 + 0.5 * sin(css_grad(q, 125.0) * TAU * 0.8 - t * 0.7 + seed);
		c = screen(c, vec3(1.0, 0.86, 0.5) * pow(lu, 5.0) * 0.16 * k);
		// The shine: a #FFE9A0 band with a white core sweeping from the top-left corner to the bottom-right, then a rest.
		float ph = mod(t, SWEEP_PERIOD) / SWEEP_TIME;
		float gg = css_grad(q, 125.0);
		float d = gg - mix(-0.35, 1.35, ph);
		float sweep = ph < 1.0 ? 1.0 : 0.0;
		float band = exp(-d * d / 0.008) * 0.7 + exp(-d * d / 0.0005) * 0.35;
		c = screen(c, vec3(1.0, 0.914, 0.627) * band * sweep * k);
		float sp = glints(q, t * 1.2, 0.066, 9) * detail;
		c += vec3(1.0, 0.914, 0.627) * sp * 1.1 * k;
	} else if (mode == 3) {
		// The swirl: rotate about the centre (faster near it), then warp the domain with drifting noise twice.
		float r = length(q);
		float ang = t * 0.12 + r * 1.6;
		mat2 rot = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang)));
		vec2 p = rot * q * 2.1 + tilt * 0.35;
		vec2 w1 = vec2(fbm(p + vec2(t * 0.06, -t * 0.05)), fbm(p + vec2(5.2, 1.3) - vec2(t * 0.04, t * 0.07)));
		float n = fbm(p + w1 * 1.9 + vec2(-t * 0.03, t * 0.02));
		float hue = css_grad(q, -50.782) * 1.15 + n * 1.25 - t * 0.07 + tilt.x * 0.22 + tilt.y * 0.12;
		vec3 rb = rainbow(hue);
		// Spectrum overlaid (design 36-55%), stronger on mid tones, plus a soft colour wash so dark art still shimmers.
		c = mix(c, overlay(c, rb), 0.55 * k);
		c = screen(c, rb * 0.17 * k);
		// Light bands (design: 3 white bands at -157.8 deg, 33/27/20%) flowing through the swirl.
		float g = css_grad(q, -157.783) + n * 0.22 - t * 0.05 + tilt.y * 0.18;
		float b = 0.5 + 0.5 * sin(g * TAU * 2.6);
		float bands = pow(b, 9.0) * 0.3;
		c = screen(c, vec3(bands) * k);
		float sp = glints(q, t * 1.3, 0.045, 12) * detail;
		vec3 spc = rainbow(hue + 0.35) * 0.5 + 0.5;
		c += spc * sp * 0.85 * k;
	}
	COLOR = vec4(clamp(c, 0.0, 1.0), base.a);
}
