shader_type spatial;
render_mode cull_disabled;

uniform vec4 base_color : source_color = vec4(0.75, 0.82, 0.87, 1.0);
uniform int surface_kind = 0;
varying vec3 world_position;
varying float lateral;

float hash(vec2 v) {
	return fract(sin(dot(v, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lateral = UV.x;
}

void fragment() {
	vec2 p = world_position.xz;
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float grain = mix(hash(floor(p * 15.0)), 0.5, smoothstep(0.02, 0.10, footprint));
	float large_detail = sin(p.x * 0.74 + sin(p.y * 0.36) * 1.8);
	vec3 color = base_color.rgb;
	ROUGHNESS = 0.89;
	SPECULAR = 0.29;
	if (surface_kind == 0 || surface_kind == 2) {
		vec2 grid = p * (surface_kind == 0 ? vec2(2.35, 3.3) : vec2(1.75, 2.25));
		grid.x += mod(floor(grid.y), 2.0) * 0.5;
		vec2 border = min(fract(grid), 1.0 - fract(grid));
		float aa = clamp(max(fwidth(grid.x), fwidth(grid.y)), 0.012, 0.16);
		float grout = smoothstep(0.025, 0.025 + aa, min(border.x, border.y));
		color *= mix(0.73, 0.87 + 0.12 * hash(floor(grid)) + grain * 0.04,
			mix(grout, 0.84, smoothstep(0.04, 0.22, footprint)));
	} else if (surface_kind == 5) {
		float rim = smoothstep(0.66, 1.0, abs(lateral));
		float stripes = 0.5 + 0.5 * sin(lateral * 18.0 + sin(p.y * 0.45) * 0.30);
		float fracture = pow(abs(sin(p.y * 1.43 + lateral * 9.0 + sin(p.y * 0.87))), 46.0);
		float grazing = pow(1.0 - max(dot(normalize(NORMAL), VIEW), 0.0), 3.0);
		color = mix(color * (0.80 + 0.12 * stripes), vec3(0.65, 0.79, 0.86), rim * 0.66 + grazing * 0.15);
		color += fracture * 0.065;
		ROUGHNESS = 0.25 + rim * 0.18;
		SPECULAR = 0.56;
	} else {
		float packed = 1.0 - smoothstep(0.33, 0.94, abs(lateral));
		float frosting = 0.90 + 0.045 * large_detail + grain * 0.055;
		color *= frosting - packed * 0.076;
	}
	ALBEDO = color;
}
