shader_type canvas_item;
render_mode blend_add;
// The boot splash's shimmer (owner, 11 Dec 2026, group L: "an elegant short shimmer across the gilding"): a slanted
// band of warm light passing across the LEGION wordmark. Drawn on a copy of the wordmark's label laid over its
// gradient fill (SplashScreens) and added on top, so only the glyph coverage is lit.
//
// Pipeline: canvas_item, Forward+ and Compatibility. Budget: no texture reads beyond the glyph's own coverage (COLOR),
// one exp per pixel over the wordmark's glyphs only, for about one second once per launch.

group_uniforms band;
// The band's centre in the label's local x, measured at local y 0 (moved by SplashScreens.advance).
uniform float pos = -10000.0;
// The band's soft half-width (px): the Gaussian's spread.
uniform float width = 60.0;
// How far the band leans: px of x per px of y (a forward slash, top to the right).
uniform float slant = 0.4;
group_uniforms;

group_uniforms look;
// The band's peak brightness added over the gilding (0 = off).
uniform float strength : hint_range(0.0, 1.0) = 0.0;
// The light's colour (a pale warm gold, so the gilding brightens rather than turns white).
uniform vec4 tint : source_color = vec4(1.0, 0.93, 0.74, 1.0);
group_uniforms;

varying vec2 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	// Distance from the slanted band's centre line; leaning: a pixel lower down meets the band further left.
	float d = (lp.x + lp.y * slant) - pos;
	float band = exp(-(d * d) / max(width * width, 1.0));
	COLOR = vec4(tint.rgb, COLOR.a * band * strength);
}
