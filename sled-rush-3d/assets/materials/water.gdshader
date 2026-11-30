shader_type spatial;
render_mode cull_disabled;
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	float wave = sin(world_pos.z*2.2 + world_pos.x*1.5 + TIME*2.0) * sin(world_pos.x*3.0-world_pos.z*0.7-TIME);
	ALBEDO = mix(vec3(0.025,0.42,0.63),vec3(0.26,0.76,0.84),0.5+0.45*wave);
	ROUGHNESS = 0.32;
}
