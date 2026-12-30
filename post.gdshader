shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
const float BAYER[16] = float[](0., 8., 2., 10., 12., 4., 14., 6., 3., 11., 1., 9., 15., 7., 13., 5.);

void fragment() {
	vec2 from_centre = SCREEN_UV - 0.5;
	vec2 shift = from_centre * dot(from_centre, from_centre) * 0.012;
	vec3 c = vec3(texture(screen, SCREEN_UV + shift).r, texture(screen, SCREEN_UV).g, texture(screen, SCREEN_UV - shift).b);
	c *= 1.0 - smoothstep(0.25, 0.75, length(from_centre)) * 0.75;
	c += (fract(sin(dot(floor(FRAGCOORD.xy / 3.0) + floor(TIME * 24.0), vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * 0.035;
	// 15-bit colour with ordered dithering, in chunky 3 px blocks.
	ivec2 p = ivec2(FRAGCOORD.xy / 3.0) % 4;
	c = floor(c * 31.0 + (BAYER[p.x + p.y * 4] + 0.5) / 16.0) / 31.0;
	COLOR = vec4(c, 1.0);
}
