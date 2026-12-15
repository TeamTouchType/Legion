shader_type canvas_item;
// Legion UI (menus agent, owner feedback MM7, 7 Dec 2026). Target: every desktop renderer (Forward+,
// Mobile, Compatibility); one texture read per fragment, no branches, no variants.
//
// The Gilt line button's art (card part name_bg: a smoky band between two gold hairlines, each with a
// glowing diamond) at rest and hovered. `hover` 1 draws the art as painted (the look the button had
// before, now its hover state); 0 the muted rest look: the gold desaturated and darkened towards old
// bronze and the soft glow pulled in (its faint, warm halo pixels lose most of their alpha while the
// opaque hairline cores keep theirs). The smoky band is neutral and barely changes.

group_uniforms state;
// 0 = rest look, 1 = as painted (hovered); the button tweens it.
uniform float hover : hint_range(0.0, 1.0) = 0.0;
// Brightness multiplier (the press dip, a slight hover lift).
uniform float bright : hint_range(0.0, 2.0) = 1.0;
// Opacity multiplier (the disabled fade).
uniform float alpha : hint_range(0.0, 1.0) = 1.0;

group_uniforms rest_look;
// Share of the gold's colour kept at rest (0 grey, 1 as painted).
uniform float rest_sat : hint_range(0.0, 1.0) = 0.62;
// Brightness of the gold at rest.
uniform float rest_value : hint_range(0.0, 1.0) = 0.62;
// How much of the halo goes at rest (0 none, 1 all of the faint warm pixels).
uniform float rest_glow : hint_range(0.0, 1.0) = 0.85;
// Old-bronze tint of the rest gold.
uniform vec3 rest_tint : source_color = vec3(1.0, 0.9, 0.76);
// Saturation range read as "warm" (gold line or glow) rather than the neutral smoky band.
uniform vec2 warm_range = vec2(0.12, 0.55);

group_uniforms warning;
// Owner, 11 Dec 2026: a warning button (the phase button while it skips the Battle Phase) shows its hairlines,
// diamonds and glow in red instead of gold; 0 gold, 1 red. The smoky band is not warm and keeps its colour.
// Owner, 14 Dec 2026 (#22): "the red glow should be more red, looks too white still": the hairlines' and diamonds'
// near-white cores (bright but barely saturated, so not "warm") turn red too, and the red is deeper.
uniform float warn : hint_range(0.0, 1.0) = 0.0;
uniform vec3 warn_tint : source_color = vec3(1.0, 0.13, 0.08);
// Brightness range read as a line's lit core (the smoky band is dark and stays out of it).
uniform vec2 core_range = vec2(0.42, 0.8);

const vec3 LUMA = vec3(0.299, 0.587, 0.114);

void fragment() {
	vec4 src = COLOR;   // the texture times the (white) draw modulate
	float l = dot(src.rgb, LUMA);
	float mx = max(src.r, max(src.g, src.b));
	float mn = min(src.r, min(src.g, src.b));
	// HSV saturation; the epsilon keeps black pixels at 0 without a branch.
	float sat = (mx - mn) / max(mx, 0.001);
	float warm = smoothstep(warm_range.x, warm_range.y, sat);
	vec3 bronze = mix(vec3(l), src.rgb, rest_sat) * rest_tint * rest_value;
	vec3 rest_rgb = mix(src.rgb, bronze, warm);
	// Faint warm pixels are the glow: alpha a becomes a^3 there (a halo at 0.3 drops to 0.03);
	// an opaque core (a = 1) is unchanged.
	float rest_a = src.a * mix(1.0, src.a * src.a, warm * rest_glow);
	vec4 o = mix(vec4(rest_rgb, rest_a), src, hover);
	float lit = max(warm, smoothstep(core_range.x, core_range.y, mx));
	o.rgb = mix(o.rgb, vec3(max(o.r, max(o.g, o.b))) * warn_tint, lit * warn);
	COLOR = vec4(o.rgb * bright, o.a * alpha);
}
