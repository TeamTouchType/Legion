shader_type canvas_item;
// Legion mastery borders: Bronze, Silver and Gold (P2, owner 10 Dec 2026; design finishes-borders, borderlib.js
// `frameOver`). Target: every desktop renderer (Forward+, Mobile, Compatibility). Budget: ALU only, no texture reads,
// no loops; drawn over the thin frame geometry only (rim, inner line, brackets, rivets, crests: a few % of the card).
//
// CardCosmetics.draw_metal builds the frame as vertex-coloured triangles (the design's metal gradients baked into the
// vertex colours) with UV = the face position (0..1). This shader only adds the light: a soft specular glint
// that travels diagonally along the metal every `glint_period` s, and a faint shimmer so the metal never looks
// painted on. Geometry drawn with UV.x < -0.5 (glows: the jewels', Gold's and the Elemental card glow on the Under
// item) breathes instead of glinting; with UV.y < -1.5 as well (drop shadows, dark edges) it holds still.

group_uniforms look;
// Colour of the travelling glint (pale for silver, warm for bronze and gold).
uniform vec4 glint_color : source_color = vec4(1.0, 0.97, 0.88, 1.0);
// Glint strength (0 none).
uniform float glint_strength : hint_range(0.0, 2.0) = 0.8;
// Seconds between two glints.
uniform float glint_period = 5.0;
// Width of the glint band (share of the card's diagonal).
uniform float glint_width = 0.07;
// Card face width / height.
uniform float aspect = 0.6667;

group_uniforms time;
// Per-card phase (s).
uniform float seed = 0.0;
// 1 animated, 0 frozen at `still_time` (reduce motion, thumbnails).
uniform float motion = 1.0;
uniform float still_time = 1.4;
// Dev / screenshots: a fixed time (s) replacing TIME when >= 0.
uniform float fixed_time = -1.0;

// A glow vertex (UV.x below this) breathes instead of glinting.
const float GLOW_FLAG = -0.5;
// Breath of the jewels' glow: depth and rate (rad/s).
const float GLOW_BREATH = 0.25;
const float GLOW_RATE = 1.9;
// The glint crosses the card over this share of its period, then rests.
const float GLINT_RUN = 0.42;

void fragment() {
	vec4 c = COLOR;
	float t = fixed_time >= 0.0 ? fixed_time : mix(still_time, TIME + seed, step(0.5, motion));
	float is_glow = step(UV.x, GLOW_FLAG);
	// Diagonal coordinate, top-left 0 -> bottom-right 1 (y in width units so the band keeps 45 degrees).
	vec2 q = vec2(UV.x, UV.y / aspect);
	float diag = (q.x + q.y) / (1.0 + 1.0 / aspect);
	float ph = mod(t, glint_period) / (glint_period * GLINT_RUN);
	float d = diag - mix(-0.2, 1.2, ph);
	float glint = exp(-d * d / (glint_width * glint_width)) * step(ph, 1.0);
	// The metal's own sheen: a slow ripple of light along the frame.
	float shimmer = 0.06 * sin(diag * 18.0 - t * 1.3);
	vec3 metal = c.rgb * (1.0 + shimmer) + glint_color.rgb * glint * glint_strength;
	vec3 glow = c.rgb;
	float is_static = step(UV.y, -1.5);
	float ga = c.a * (1.0 + GLOW_BREATH * sin(t * GLOW_RATE) * (1.0 - is_static));
	COLOR = vec4(mix(metal, glow, is_glow), mix(c.a, clamp(ga, 0.0, 1.0), is_glow));
}
