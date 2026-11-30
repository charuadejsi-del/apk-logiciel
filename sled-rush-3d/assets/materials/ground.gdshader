shader_type spatial;
render_mode cull_disabled;
uniform vec4 base_color : source_color = vec4(0.75,0.82,0.87,1.0);
uniform int surface_kind = 0;
varying vec3 p;
void vertex(){ p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
float hash(vec2 v){return fract(sin(dot(v,vec2(127.1,311.7)))*43758.5453);}
void fragment(){
 vec2 uv=p.xz;
 float grain=hash(floor(uv*19.0));
 vec3 col=base_color.rgb;
 if(surface_kind==0){
  vec2 grid=uv*vec2(1.6,2.1);
  grid.x+=mod(floor(grid.y),2.0)*0.5;
  vec2 f=fract(grid);
  float seam=smoothstep(0.015,0.055,min(min(f.x,1.0-f.x),min(f.y,1.0-f.y)));
  col*=mix(0.48,0.87+0.22*hash(floor(grid)),seam);
 }else if(surface_kind==5){
  float bands=0.5+0.5*sin(uv.x*1.9+sin(uv.y*0.33)*0.8);
  col=mix(col*0.69,col*1.12,bands);
 }else{
  col*=0.89+grain*0.13;
 }
 ALBEDO=col;
 ROUGHNESS=surface_kind==5?0.25:0.87;
}
