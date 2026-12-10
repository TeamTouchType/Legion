// canvas_ui_backdrop_blur: the soft blur of the screen behind a full-screen overlay (the gem shop's success screen,
// owner 10 Dec 2026 (b), #35; design "Shop Backdrop": filter blur(3.5px)). Drawn on one click-through ColorRect over
// the window while the overlay shows.
// Pipeline: canvas_item on Forward+ and Compatibility. Budget: 13 screen-texture samples per pixel (a centre tap and
// two rings of six), no loops over uniforms, no branches. Plain linear filtering (no mip chain rebuilt per frame).
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
// Blur radius in screen pixels (the outer ring; the inner ring sits at half of it).
uniform float radius = 4.0;
// How much of the blur shows (0 = the plain screen, 1 = blurred): the overlay fades it in and out.
uniform float amount : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * radius;
	vec4 c = texture(screen_tex, SCREEN_UV) * 0.16;
	// Two rings of six taps, the inner one turned by 30 degrees.
	c += texture(screen_tex, SCREEN_UV + px * vec2(1.0, 0.0)) * 0.07;
	c += texture(screen_tex, SCREEN_UV + px * vec2(0.5, 0.866)) * 0.07;
	c += texture(screen_tex, SCREEN_UV + px * vec2(-0.5, 0.866)) * 0.07;
	c += texture(screen_tex, SCREEN_UV + px * vec2(-1.0, 0.0)) * 0.07;
	c += texture(screen_tex, SCREEN_UV + px * vec2(-0.5, -0.866)) * 0.07;
	c += texture(screen_tex, SCREEN_UV + px * vec2(0.5, -0.866)) * 0.07;
	c += texture(screen_tex, SCREEN_UV + px * vec2(0.433, 0.25)) * 0.07;
	c += texture(screen_tex, SCREEN_UV + px * vec2(0.0, 0.5)) * 0.07;
	c += texture(screen_tex, SCREEN_UV + px * vec2(-0.433, 0.25)) * 0.07;
	c += texture(screen_tex, SCREEN_UV + px * vec2(-0.433, -0.25)) * 0.07;
	c += texture(screen_tex, SCREEN_UV + px * vec2(0.0, -0.5)) * 0.07;
	c += texture(screen_tex, SCREEN_UV + px * vec2(0.433, -0.25)) * 0.07;
	vec4 base = texture(screen_tex, SCREEN_UV);
	COLOR = vec4(mix(base.rgb, c.rgb, amount), 1.0);
}
