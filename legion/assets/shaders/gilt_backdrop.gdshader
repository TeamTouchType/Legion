shader_type canvas_item;
// Gilt screen backdrops (UI redesign 5 Dec 2026), matching the designs' CSS layers:
//   base colour, an image blended in "luminosity" mode at `img_alpha`, a horizontal gradient
//   (4 stops, alpha only, colour #0B0908) and a radial vignette (ellipse `vig_size` at `vig_center`,
//   clear up to `vig_inner`, `vig_alpha` at the edge).
uniform sampler2D img : source_color, filter_linear_mipmap;
uniform bool has_img = true;
uniform vec4 base_color : source_color = vec4(0.165, 0.114, 0.071, 1.0);
uniform float img_alpha = 0.85;
uniform bool lum_blend = true; // false: the image is drawn as is (play tables)
uniform vec2 img_scale = vec2(1.0); // cover-fit UV scale (computed by the control)
uniform vec2 img_offset = vec2(0.0);
uniform vec4 lin_alpha = vec4(0.97, 0.85, 0.6, 0.7); // stops at lin_pos
uniform vec4 lin_pos = vec4(0.0, 0.34, 0.7, 1.0);
uniform bool lin_on = true;
uniform vec2 vig_center = vec2(0.6, 0.5);
uniform vec2 vig_size = vec2(0.75, 0.75);
uniform float vig_inner = 0.4;
uniform float vig_alpha = 0.9;
uniform float flat_dim = 0.0; // extra uniform dim layer (#0B0908 at this alpha)

const vec3 INK = vec3(0.043, 0.035, 0.031);

float lum(vec3 c) { return dot(c, vec3(0.3, 0.59, 0.11)); }
vec3 clip_color(vec3 c) {
	float l = lum(c);
	float n = min(min(c.r, c.g), c.b);
	float x = max(max(c.r, c.g), c.b);
	if (n < 0.0) c = l + (c - l) * l / max(l - n, 1e-4);
	if (x > 1.0) c = l + (c - l) * (1.0 - l) / max(x - l, 1e-4);
	return c;
}
vec3 set_lum(vec3 c, float l) { return clip_color(c + (l - lum(c))); }

void fragment() {
	vec3 col = base_color.rgb;
	if (has_img) {
		vec2 uv = UV * img_scale + img_offset;
		vec3 src = texture(img, uv).rgb;
		vec3 blended = lum_blend ? set_lum(base_color.rgb, lum(src)) : src;
		col = mix(col, blended, img_alpha);
	}
	if (flat_dim > 0.0) col = mix(col, INK, flat_dim);
	if (lin_on) {
		float x = UV.x;
		float a;
		if (x <= lin_pos.y) a = mix(lin_alpha.x, lin_alpha.y, clamp((x - lin_pos.x) / max(lin_pos.y - lin_pos.x, 1e-4), 0.0, 1.0));
		else if (x <= lin_pos.z) a = mix(lin_alpha.y, lin_alpha.z, clamp((x - lin_pos.y) / max(lin_pos.z - lin_pos.y, 1e-4), 0.0, 1.0));
		else a = mix(lin_alpha.z, lin_alpha.w, clamp((x - lin_pos.z) / max(lin_pos.w - lin_pos.z, 1e-4), 0.0, 1.0));
		col = mix(col, INK, a);
	}
	// CSS radial-gradient(ellipse W% H% at cx cy): radius per axis = size * box (closest-side scaling ignored).
	vec2 d = (UV - vig_center) / max(vig_size, vec2(1e-4));
	float r = length(d);
	float va = clamp((r - vig_inner) / max(1.0 - vig_inner, 1e-4), 0.0, 1.0) * vig_alpha;
	col = mix(col, INK, va);
	COLOR = vec4(col, 1.0);
}
