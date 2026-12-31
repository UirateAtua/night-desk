shader_type spatial;
// PSX surfaces: vertices snap to a coarse screen grid and textures are mapped
// without perspective correction. Used by level boxes and imported models.
render_mode cull_disabled, vertex_lighting, specular_disabled;  // lit per vertex, as on the PSX

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable, hint_default_white;
uniform vec4 albedo : source_color = vec4(1.0);
uniform bool cutout = false;  // drop see-through texels
uniform vec3 glow : source_color = vec3(0.0);
uniform float world_scale = 0.0;  // above 0: tile by world position instead of UVs
uniform float snap_lines : hint_range(60.0, 720.0) = 200.0;  // lower jitters more
uniform float affine : hint_range(0.0, 1.0) = 0.8;            // 0 is perspective-correct

varying vec2 flat_uv;
varying vec3 warped_uv;  // uv * w, w: dividing them in fragment() undoes perspective

void vertex() {
	vec2 uv = UV;
	if (world_scale > 0.0) {
		vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 n = abs(MODEL_NORMAL_MATRIX * NORMAL);
		if (n.y > n.x && n.y > n.z) uv = p.xz * world_scale;
		else if (n.x > n.z) uv = vec2(p.z, -p.y) * world_scale;
		else uv = vec2(p.x, -p.y) * world_scale;
	}
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	if (clip.w > 0.0) {
		vec2 grid = vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0) * snap_lines * 0.5;
		clip.xy = floor(clip.xy / clip.w * grid + 0.5) / grid * clip.w;
	}
	POSITION = clip;
	flat_uv = uv;
	warped_uv = vec3(uv * clip.w, clip.w);
}

void fragment() {
	vec2 uv = mix(flat_uv, warped_uv.xy / warped_uv.z, affine);
	vec4 texel = texture(albedo_tex, uv);
	if (cutout && texel.a < 0.5) discard;
	ALBEDO = texel.rgb * albedo.rgb;
	EMISSION = glow;
	ROUGHNESS = 0.95;
}
