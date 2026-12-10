shader_type canvas_item;
// Legion, board UI (B3, 10 Dec 2026). Target: every desktop renderer (Forward+, Mobile, Compatibility); budget: one
// full-window quad, at most two texture samples per pixel. `split` is a uniform, so its branch is the same for every
// pixel (no divergent branching); no loops.
//
// The match table split at the field's centre line (owner, 10 Dec 2026 b, #33): the opponent's table on the top
// half, the player's (the TextureRect's own texture) on the bottom, crossfaded over a soft band with a gentle
// shadow along the seam so the join reads as intentional. Each half recedes with its own table's veil and loss of
// colour (Customisation "veil", "recede", "desat"), folded in here instead of full-screen veil rects (fewer
// full-screen layers than before: one textured quad, two samples only while the halves differ).
uniform sampler2D top_tex : source_color, filter_linear_mipmap, repeat_disable;
// True while the two halves show different tables (else top_tex is not read).
uniform bool split = false;
// top_tex's cover-fit sub-rect in the art's UV space: offset (xy) and scale (zw).
uniform vec4 top_uv = vec4(0.0, 0.0, 1.0, 1.0);
// UV y of the centre line, and the half-height of the crossfade band (UV).
uniform float seam = 0.5;
uniform float soft = 0.04;
// Darkening at the very seam (0..1), fading out over the band.
uniform float dip = 0.0;
// Loss of colour (0..1) of the top (x) and bottom (y) table.
uniform vec2 desat = vec2(0.0, 0.0);
// Brightness kept (1 - veil) * (1 - recede) of the top (x) and bottom (y) table.
uniform vec2 keep = vec2(1.0, 1.0);

void fragment() {
	vec4 c = COLOR;   // in a canvas_item fragment, COLOR is already the texture times the modulate
	float t = 0.0;    // 1 on the top half
	if (split) {
		t = 1.0 - smoothstep(seam - soft, seam + soft, UV.y);
		vec4 tc = texture(top_tex, top_uv.xy + UV * top_uv.zw);
		c.rgb = mix(c.rgb, tc.rgb, t);
		float d = 1.0 - clamp(abs(UV.y - seam) / max(soft, 1e-5), 0.0, 1.0);
		c.rgb *= 1.0 - dip * d * d * (3.0 - 2.0 * d);   // smoothstep-shaped shadow, deepest on the line
	}
	float l = dot(c.rgb, vec3(0.2126, 0.7152, 0.0722));   // Rec. 709 luminance, as the old recede shader

	c.rgb = mix(c.rgb, vec3(l), mix(desat.y, desat.x, t));
	c.rgb *= mix(keep.y, keep.x, t);
	COLOR = c;
}
