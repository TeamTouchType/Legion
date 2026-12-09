shader_type canvas_item;
// The campaign map's burn (owner, 8 Dec 2026): a room just done catches fire from the bottom up, a glowing
// ragged edge eating the card, and is left charred dark grey. `burn` sweeps 0 -> 1; `char_amt` is the charred
// grey of the whole card (1 = a room already entered).

uniform float burn : hint_range(0.0, 1.0) = 0.0;
uniform float char_amt : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float grey = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	vec3 charred = vec3(grey * 0.32 + 0.06);
	float n = noise(UV * vec2(6.0, 8.0)) * 0.6 + noise(UV * vec2(15.0, 19.0)) * 0.4;
	float h = (1.0 - UV.y) * 0.55 + n * 0.45;
	float t = burn * 1.2;
	float burnt = burn > 0.0 ? 1.0 - smoothstep(t - 0.14, t - 0.06, h) : 0.0;
	float edge = burn > 0.0 ? smoothstep(t - 0.16, t - 0.04, h) * (1.0 - smoothstep(t - 0.04, t + 0.02, h)) : 0.0;
	vec3 col = mix(c.rgb, charred, max(burnt, char_amt));
	col += vec3(1.0, 0.48, 0.12) * edge * 2.2 * (1.0 - char_amt * 0.7);
	COLOR = vec4(col, c.a);
}
