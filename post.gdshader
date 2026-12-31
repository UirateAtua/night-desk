shader_type canvas_item;
// VHS / CRT. Set the strengths to 0 to switch an effect off.
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float block = 2.0;  // window pixels per internal pixel, set by post_fx.gd
uniform float curvature : hint_range(0.0, 0.2) = 0.035;
uniform float aberration : hint_range(0.0, 0.05) = 0.012;
uniform float scanlines : hint_range(0.0, 0.5) = 0.16;
uniform float grain : hint_range(0.0, 0.2) = 0.045;
uniform float tracking : hint_range(0.0, 0.3) = 0.0;
uniform float roll = 0.0;  // height of the tracking band, moved by post_fx.gd
uniform float narrow : hint_range(0.0, 1.0) = 0.0;  // tunnel vision, from main.gd
uniform float frost : hint_range(0.0, 1.0) = 0.0;  // ice creeping in from the edges
uniform float vignette : hint_range(0.0, 1.0) = 0.7;
const float BAYER[16] = float[](0., 8., 2., 10., 12., 4., 14., 6., 3., 11., 1., 9., 15., 7., 13., 5.);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 centred = SCREEN_UV - 0.5;
	// Bulge the picture like a tube; corners fall off the edge and go black.
	vec2 uv = 0.5 + centred * (1.0 + curvature * (dot(centred, centred) - 0.25) * 4.0);
	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	float tick = floor(mod(TIME, 64.0) * 24.0);
	// Under threat a tracking band sweeps down the tape and drags its lines sideways.
	float band = smoothstep(0.04 + tracking * 0.3, 0.0, abs(uv.y - roll));
	float line = floor(FRAGCOORD.y / block);
	uv.x += band * (hash(vec2(line, tick)) - 0.5) * tracking * 0.2;
	vec2 shift = centred * dot(centred, centred) * aberration + vec2(block * SCREEN_PIXEL_SIZE.x * 0.5, 0.0);
	vec3 c = vec3(texture(screen, uv + shift).r, texture(screen, uv).g, texture(screen, uv - shift).b);
	c *= 1.0 - smoothstep(0.25, 0.75, length(centred)) * vignette;
	c *= 1.0 - smoothstep(0.12, 0.55, length(centred)) * narrow;
	float rime = smoothstep(0.62 - frost * 0.3, 0.72, length(centred) + (hash(floor(FRAGCOORD.xy / (block * 3.0))) - 0.5) * 0.14);
	c = mix(c, vec3(0.62, 0.77, 0.85), rime * frost);
	c *= (1.0 - scanlines * step(0.5, fract(FRAGCOORD.y / block))) * (1.0 + scanlines * 0.5);  // same brightness overall
	c += (hash(floor(FRAGCOORD.xy / block) + tick) - 0.5) * grain;
	c += band * hash(vec2(floor(FRAGCOORD.x / (block * 6.0)), line + tick)) * tracking;
	// 15-bit colour with ordered dithering, one step per internal pixel.
	ivec2 p = ivec2(FRAGCOORD.xy / block) % 4;
	c = floor(c * 31.0 + (BAYER[p.x + p.y * 4] + 0.5) / 16.0) / 31.0;
	COLOR = vec4(c * inside, 1.0);
}
