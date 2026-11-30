shader_type spatial;
render_mode cull_disabled;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	float wave = sin(dot(p, vec2(1.4, 3.2)) + TIME * 2.1);
	float cross_wave = sin(dot(p, vec2(-3.5, 1.3)) - TIME * 1.35);
	float ripples = sin(dot(p, vec2(5.7, 9.4)) + TIME * 3.0);
	float crest = smoothstep(0.63, 0.94, wave * 0.52 + cross_wave * 0.48);
	vec3 wave_normal = normalize(vec3(wave * 0.10, 1.0, cross_wave * 0.13 + ripples * 0.03));
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(wave_normal, 0.0)).xyz, 0.84));
	float horizon = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 4.0);
	vec3 deep = vec3(0.018, 0.205, 0.24);
	vec3 reflected = vec3(0.24, 0.46, 0.51);
	ALBEDO = mix(deep + vec3(0.035, 0.13, 0.12) * crest, reflected, horizon * 0.87);
	ROUGHNESS = 0.25;
	SPECULAR = 0.62;
}
