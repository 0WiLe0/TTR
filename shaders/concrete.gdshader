shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.34, 0.33, 0.31, 1.0);
uniform vec4 line_color : source_color = vec4(0.16, 0.15, 0.14, 1.0);
uniform float scale = 0.28;
uniform float roughness_v : hint_range(0.0, 1.0) = 0.9;
uniform float metallic_v : hint_range(0.0, 1.0) = 0.04;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(world_normal);
	vec2 uv = world_pos.xy;
	if (n.y >= n.x && n.y >= n.z) {
		uv = world_pos.xz;
	} else if (n.x >= n.z) {
		uv = world_pos.yz;
	}
	uv *= scale;
	vec2 cell = floor(uv);
	vec2 f = abs(fract(uv) - 0.5);
	float seam = smoothstep(0.455, 0.495, max(f.x, f.y));
	float grime = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	vec3 col = base_color.rgb * (0.86 + 0.18 * grime);
	col = mix(col, line_color.rgb, seam);
	ALBEDO = col;
	ROUGHNESS = clamp(roughness_v + (grime - 0.5) * 0.08, 0.04, 1.0);
	METALLIC = metallic_v;
	AO = mix(1.0, 0.72, seam);
}
