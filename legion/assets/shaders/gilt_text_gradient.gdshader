shader_type canvas_item;
// Vertical 3-stop gradient fill for glyphs (the Gilt LEGION logo and gold numerals): the colour is chosen
// by the fragment's local y between `top` and `top + height`; the glyph coverage keeps the alpha.
uniform vec4 c0 : source_color = vec4(0.984, 0.922, 0.753, 1.0);
uniform vec4 c1 : source_color = vec4(0.851, 0.698, 0.416, 1.0);
uniform vec4 c2 : source_color = vec4(0.612, 0.443, 0.212, 1.0);
uniform float mid = 0.6;
uniform float top = 0.0;
uniform float height = 100.0;
varying float ly;

void vertex() {
	ly = VERTEX.y;
}

void fragment() {
	float t = clamp((ly - top) / max(height, 1.0), 0.0, 1.0);
	vec3 g = t < mid ? mix(c0.rgb, c1.rgb, t / mid) : mix(c1.rgb, c2.rgb, (t - mid) / (1.0 - mid));
	vec4 src = COLOR;
	COLOR = vec4(g, src.a);
}
