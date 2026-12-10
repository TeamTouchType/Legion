// canvas_ui_spin_title: the fill of the Treasure Spin result's title ("COMMON", "FOIL", "GILDED", "HOLOGRAPHIC",
// "ALT ART"; owner, 10 Dec 2026, evening; design card-result-*.png). A vertical three-stop gradient (like
// gilt_text_gradient) that can turn into a flowing rainbow (Holographic: design #FF5A7A..#FF6AE0) and carries a
// travelling glint (Foil silver, Gilded gold). Glyph coverage (COLOR.a) keeps the alpha.
// Pipeline: canvas_item on Forward+ and Compatibility. Budget: one gradient lookup and a few ALU ops; no branches.
// `flow` and `sweep` are driven from script so Reduce motion can hold them still.
shader_type canvas_item;

group_uniforms gradient;
uniform vec4 c0 : source_color = vec4(1.0);
uniform vec4 c1 : source_color = vec4(0.85, 0.85, 0.85, 1.0);
uniform vec4 c2 : source_color = vec4(0.6, 0.6, 0.6, 1.0);
// The middle stop's place from the top (0..1), and the gradient's box in local px.
uniform float mid = 0.5;
uniform float top = 0.0;
uniform float height = 60.0;
group_uniforms rainbow;
// 0 = the gradient, 1 = the rainbow (mixable for a cross-fade).
uniform float holo = 0.0;
uniform sampler2D rainbow : source_color, filter_linear, repeat_enable;
// The line's width in local px (one rainbow spans about it) and the flow phase (s).
uniform float width = 600.0;
uniform float flow = 0.0;
group_uniforms glint;
// The glint's centre along the line (0..1; outside -0.3..1.3 it is off the text) and its colour (alpha = strength).
uniform float sweep = -1.0;
uniform vec4 glint : source_color = vec4(1.0, 1.0, 1.0, 0.0);

varying vec2 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	float ty = clamp((lp.y - top) / max(height, 1.0), 0.0, 1.0);
	vec3 g = mix(mix(c0.rgb, c1.rgb, ty / max(mid, 0.001)), mix(c1.rgb, c2.rgb, (ty - mid) / max(1.0 - mid, 0.001)), step(mid, ty));
	// The rainbow runs along the line, leans with the height (a slight diagonal) and flows over time; the top of each
	// letter is lifted towards white like the design's pastel sheen.
	vec3 rb = texture(rainbow, vec2(fract(lp.x / max(width, 1.0) * 0.9 + ty * 0.08 - flow * 0.12), 0.5)).rgb;
	rb = mix(rb, vec3(1.0), 0.22 * (1.0 - ty));
	g = mix(g, rb, clamp(holo, 0.0, 1.0));
	// The glint: a narrow slanted band travelling along the line.
	float d = lp.x / max(width, 1.0) - sweep - (ty - 0.5) * 0.08;
	float s = exp(-d * d / 0.0018);
	g = mix(g, glint.rgb, s * glint.a);
	COLOR = vec4(g, COLOR.a);
}
