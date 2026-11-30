shader_type spatial;
varying flat float finish_id;
varying vec3 world_position;
varying vec3 world_normal;

float hash(vec2 v) {
	return fract(sin(dot(v, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 v) {
	vec2 cell = floor(v);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(v));
	return mix(mix(hash(cell), hash(cell + vec2(1, 0)), f.x),
		mix(hash(cell + vec2(0, 1)), hash(cell + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	finish_id = UV.x;
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	int material_kind = int(finish_id + 0.5);
	vec3 n = abs(normalize(world_normal));
	vec2 p = n.y > 0.55 ? world_position.xz :
		vec2(n.x > n.z ? world_position.z : world_position.x, world_position.y);
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float variation = noise(p * 1.8) * 0.11 + noise(p * 8.0) * 0.075 * (1.0 - smoothstep(0.025, 0.12, footprint));
	float detail = 0.84 + variation;
	float rough = 0.86;
	float metal = 0.0;
	if (material_kind == 0 || material_kind == 2) {
		vec2 courses = material_kind == 0 ? vec2(1.7, 2.65) : vec2(4.4, 3.7);
		vec2 brick = p * courses;
		brick.x += mod(floor(brick.y), 2.0) * 0.5;
		vec2 edge = min(fract(brick), 1.0 - fract(brick));
		float aa = clamp(max(fwidth(brick.x), fwidth(brick.y)), 0.012, 0.14);
		float mortar = smoothstep(0.025, 0.025 + aa, min(edge.x, edge.y));
		detail *= mix(0.74, 0.92 + 0.12 * hash(floor(brick)), mix(mortar, 0.85, smoothstep(0.04, 0.24, footprint)));
		rough = material_kind == 2 ? 0.69 : 0.83;
	} else if (material_kind == 1) {
		detail *= 0.92 + noise(p * 3.0 + vec2(0.0, world_position.y * -2.4)) * 0.11;
	} else if (material_kind == 3) {
		detail *= 0.84 + 0.19 * noise(vec2(p.x * 25.0, p.y * 1.8));
		rough = 0.70;
	} else if (material_kind == 4) {
		rough = 0.42;
		metal = 0.32;
	} else if (material_kind == 5) {
		rough = 0.28;
		metal = 0.18;
		detail = 0.92 + pow(1.0 - max(dot(normalize(NORMAL), VIEW), 0.0), 3.0) * 0.53;
	}
	ALBEDO = COLOR.rgb * detail;
	ROUGHNESS = rough;
	METALLIC = metal;
	if (material_kind == 6) {
		EMISSION = COLOR.rgb * 0.24;
	}
}
