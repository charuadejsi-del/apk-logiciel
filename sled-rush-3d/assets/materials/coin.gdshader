shader_type spatial;

void vertex() {
	float angle = TIME * 3.0;
	float c = cos(angle);
	float s = sin(angle);
	mat3 turn = mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c));
	VERTEX = turn * vec3(VERTEX.x, -VERTEX.z, VERTEX.y);
	NORMAL = turn * vec3(NORMAL.x, -NORMAL.z, NORMAL.y);
}

void fragment() {
	ALBEDO = vec3(1.0, 0.71, 0.16);
	METALLIC = 0.46;
	ROUGHNESS = 0.37;
	EMISSION = vec3(0.19, 0.08, 0.01);
}
