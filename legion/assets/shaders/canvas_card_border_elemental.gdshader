shader_type canvas_item;
// Legion Elemental borders (P2, owner 10 Dec 2026: tier 6 "Each card is wreathed in a living effect for its type,
// animated in-game"; design finishes-borders, the owner's painted wreaths assets/fx/<type>_v4*). Target: every
// desktop renderer (Forward+, Mobile, Compatibility). Budget: ONE texture read per fragment (the wreath), value noise
// for the rest, no loops, no branches on varying data.
//
// The wreath is one painted texture drawn round the card (CardCosmetics.WREATH_RECTS place it as the design does).
// It is brought alive here, per type (CardCosmetics.WREATH_FX sets the uniforms):
//   flow distortion  - the wreath's UVs are pushed by drifting noise (water ripples, fire licks upward, wisps curl);
//   flicker          - brightness noise travelling with the flow (flames, crackling arcs);
//   crackle          - time quantised to `crackle_rate` steps (Lightning's jumpy arcs);
//   travel           - bright pulses running round the card's rim (tidewater, ribbons, arcs);
//   sparkle          - twinkling specks on the painted strokes (sparks, fireflies, starlight);
//   breath           - the whole wreath breathing softly.
// Geometry drawn with UV.x < -0.5 (the thin element rim and its glow) only breathes.

group_uniforms motion_shape;
// Noise drift (wreath UV per second): the pattern travels towards -flow, so flow.y > 0 rises.
uniform vec2 flow = vec2(0.0, 0.1);
// UV push of the distortion (share of the wreath texture) and its noise frequency.
uniform float distort_amp = 0.006;
uniform float distort_freq = 9.0;
// Brightness flicker depth, noise frequency and extra upward speed.
uniform float flicker_amp = 0.15;
uniform float flicker_freq = 7.0;
uniform float flicker_speed = 0.6;
// Lightning: steps per second the distortion jumps by (0 smooth).
uniform float crackle_rate = 0.0;
// Pulses running round the rim: strength, laps per second and how many at once.
uniform float travel_amp = 0.3;
uniform float travel_speed = 0.08;
uniform float travel_count = 2.0;
// Twinkling specks on the painted strokes.
uniform float sparkle_amp = 0.0;
uniform float sparkle_density = 60.0;
// Breathing of the whole wreath: depth and rate (rad/s).
uniform float breath_amp = 0.08;
uniform float breath_rate = 1.4;
// Colour the pulses and specks light up in (the type's glow).
uniform vec4 glow_color : source_color = vec4(1.0);

group_uniforms placement;
// The card's rect inside the wreath texture (UV: x, y, w, h), the centre the rim pulses run round.
uniform vec4 card_uv = vec4(0.16, 0.11, 0.67, 0.77);

group_uniforms time;
uniform float seed = 0.0;
// 1 animated, 0 frozen at `still_time` (reduce motion, thumbnails).
uniform float motion = 1.0;
uniform float still_time = 1.2;
// Dev / screenshots: a fixed time (s) replacing TIME when >= 0.
uniform float fixed_time = -1.0;


const float GLOW_FLAG = -0.5;
// Sharpness of a rim pulse (higher = shorter).
const float TRAVEL_POW = 10.0;
// A speck lights only on strokes at least this opaque.
const float SPARK_ALPHA = 0.35;

varying vec4 vcol;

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

void vertex() {
	vcol = COLOR;
}

void fragment() {
	float t = fixed_time >= 0.0 ? fixed_time : mix(still_time, TIME + seed, step(0.5, motion));
	float is_geo = step(UV.x, GLOW_FLAG);
	float breath = 1.0 + breath_amp * sin(t * breath_rate);
	// Lightning's crackle: the distortion's clock jumps in steps (mixed in by crackle_rate > 0).
	float tc = mix(t, floor(t * max(crackle_rate, 1.0)) * 0.37, step(0.001, crackle_rate));
	vec2 uv = UV;
	vec2 fp = uv * distort_freq;
	vec2 n = vec2(vnoise(fp + flow * t * distort_freq + tc * 3.1), vnoise(fp + vec2(7.3, 2.9) + flow * t * distort_freq * 1.13 - tc * 2.3)) - 0.5;
	vec4 c = texture(TEXTURE, uv + n * distort_amp * 2.0) * vcol;
	// Flicker travelling with the flow (and upward for flames).
	float fl = vnoise(uv * flicker_freq + flow * t * flicker_freq + vec2(0.0, t * flicker_speed));
	fl = 1.0 + flicker_amp * (fl * 2.0 - 1.0);
	// Pulses running round the card: the angle about the card centre, in the card's own proportions.
	vec2 d = (uv - (card_uv.xy + card_uv.zw * 0.5)) / card_uv.zw;
	float ang = atan(d.y, d.x) / TAU;
	float travel = pow(0.5 + 0.5 * cos(TAU * (ang * travel_count - t * travel_speed)), TRAVEL_POW) * travel_amp;
	// Specks: one in a few cells, each twinkling on its own clock, only on the painted strokes.
	vec2 cell = floor(uv * sparkle_density);
	float h = hash12(cell + 11.7);
	float tw = pow(max(sin(t * (2.0 + h * 3.0) + h * 40.0), 0.0), 14.0);
	float spk = step(0.86, h) * tw * smoothstep(SPARK_ALPHA, 0.9, c.a) * sparkle_amp;
	vec3 wreath = c.rgb * fl * breath + glow_color.rgb * (travel + spk) * c.a;
	float wa = clamp(c.a * mix(1.0, fl, 0.5) * (1.0 + travel * 0.5), 0.0, 1.0);
	// The rim geometry: its vertex colour, breathing.
	vec3 geo = vcol.rgb;
	float ga = clamp(vcol.a * breath, 0.0, 1.0);
	COLOR = vec4(mix(wreath, geo, is_geo), mix(wa, ga, is_geo));
}
