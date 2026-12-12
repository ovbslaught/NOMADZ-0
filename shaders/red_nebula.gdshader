shader_type sky;
float h(vec3 p){p=fract(p*0.3183099+0.1);p*=17.0;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float n(vec3 p){vec3 i=floor(p);vec3 q=fract(p);q=q*q*(3.0-2.0*q);
return mix(mix(mix(h(i),h(i+vec3(1,0,0)),q.x),mix(h(i+vec3(0,1,0)),h(i+vec3(1,1,0)),q.x),q.y),
mix(mix(h(i+vec3(0,0,1)),h(i+vec3(1,0,1)),q.x),mix(h(i+vec3(0,1,1)),h(i+vec3(1,1,1)),q.x),q.y),q.z);}
float fbm(vec3 p){float v=0.0;float a=0.55;for(int i=0;i<6;i++){v+=a*n(p);p=p*2.03+vec3(3.1,1.7,2.3);a*=0.55;}return v;}
void sky(){
 vec3 d=EYEDIR; float w=fbm(d*2.2+TIME*0.004);
 float c=fbm(d*3.4+vec3(w*2.4,w*1.2,-w*1.8));
 float core=smoothstep(0.42,0.86,c); float hot=smoothstep(0.68,0.95,c);
 vec3 col=vec3(0.012,0.004,0.025);
 col+=vec3(0.16,0.012,0.05)*core; col+=vec3(0.55,0.05,0.035)*pow(core,2.4);
 col+=vec3(1.0,0.28,0.10)*pow(hot,3.0)*0.75;
 float st=step(0.9985,h(floor(d*420.0))); col+=vec3(0.8,0.82,1.0)*st;
 COLOR=col;
}
