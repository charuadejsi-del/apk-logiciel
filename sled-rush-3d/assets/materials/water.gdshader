shader_type spatial;
render_mode cull_disabled;
varying vec3 p;
void vertex(){p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
 vec2 u=p.xz;
 float a=sin(u.x*3.1+u.y*1.7+TIME*2.0);
 float b=sin(u.x*1.2-u.y*4.3-TIME*1.4);
 float c=sin(u.x*8.4+u.y*7.7+TIME*2.5);
 float rip=0.5+0.5*a*b;
 float foam=smoothstep(0.84,0.97,rip)*0.42;
 ALBEDO=mix(vec3(0.025,0.24,0.36),vec3(0.06,0.55,0.61),rip)+vec3(0.37,0.51,0.52)*foam+c*0.014;
 NORMAL_MAP=vec3(0.5+a*0.16,0.5+b*0.16,1.0);
 ROUGHNESS=0.23;
 SPECULAR=0.65;
}
