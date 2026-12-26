shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform sampler2D crystals : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;

uniform int cut = 0;
uniform sampler2D treads : filter_linear, repeat_disable;
varying vec3 site;
varying vec2 marks;
float field(vec2 p) { return textureLod(noise_map,p,0.).x - .55; }
float cleared(int i) {
	return i>=0 && i<12 && (cut & (1<<clamp(i,0,11)))!=0 ? 1. : 0.;
}
vec2 channel(vec2 p) {
	// Shared edges disappear when both neighbouring sections are cleared.
	vec2 q = vec2(dot(p,vec2(.986576,-.1633)),dot(p,vec2(-.1633,-.986576)));
	float x = abs(q.x + field(p*.24)*.293 + field(p*.86)*.094);
	float z = (q.y + field(p*.31)*.23)/1.2;
	float i = floor(z);
	float t = fract(z);
	float f = mix(cleared(int(i)-1),cleared(int(i)),smoothstep(-.097,.097,t));
	f = mix(f,cleared(int(i)+1),smoothstep(.903,1.097,t));

	float bank = 1.-smoothstep(.01,.335,abs(x-.805));
	return vec2(1.-smoothstep(.473,.701,x), bank)*f;
}
float drift(vec2 p) {
	float base = field(p*.112)*.077 + field(p*.42)*.027;
	// Snow piled against posts, trunks and walls.
	float wall = min(min(10.-abs(p.x),30.+p.y), min(length(vec2(max(abs(p.x+4.05)-3.5,0.),max(abs(p.y+19.6)-3.,0.))),
		length(vec2(max(abs(p.x-6.08)-2.,0.),max(abs(p.y+24.)-1.5,0.)))));
	wall = min(abs(wall), max(abs(p.y),1.-abs(p.x)));
	float porch = length(vec2(max(abs(p.x+2.35)-1.21,0.), max(abs(p.y+15.93)-.95,0.)));
	wall = min(wall,max(porch,.94-abs(p.x+2.35)));
	base += (1.-smoothstep(.0,1.14,wall+field(p*.113)*.85))*(.21+field(p*.158)*.27);
	base += (1.-smoothstep(.3,1.62,abs(p.y-4.+field(p*.053))))*(.54+field(p*.09)*.5);
	base -= smoothstep(31.,34.,-p.y)*.14;
	base += (1.-smoothstep(.03,.61,length(vec2(abs(p.x+2.35)-1.04,p.y+14.69))+field(p*.25)*.41))*.205;
	if(cut!=0 && abs(p.x+1.24)<2.78 && abs(p.y+7.13)<7.69) {
		vec2 trail = channel(p);
		base = mix(base,-.104+.037*field(p*.33),trail.x);
		base += trail.y*(.14+.24*field(p*.37)+.15*field(p*.99));
	}
	return base;
}

void vertex(){
	vec2 p = VERTEX.xz;
	float h = drift(p);
	VERTEX.y = h;
	NORMAL = normalize(vec3(h-drift(p+vec2(.045,0.)), .045, h-drift(p+vec2(0.,.045))));
	TANGENT = normalize(cross(NORMAL,vec3(0.,0.,1.)));
	BINORMAL = cross(NORMAL,TANGENT);
	site = VERTEX;
	marks = cut!=0 ? channel(p) : vec2(0.);
}

void fragment() {
	vec2 p = site.xz;
	vec2 uv = vec2(p.x,-p.y)*.68;
	float fleck = texture(noise_map,p*.68).x-.55;
	float variation = texture(noise_map,p*.14).x-.55;
	float road = (1.-smoothstep(1.38,1.72,abs(p.y-1.93)+variation*.6));
	float tire = (1.-smoothstep(.12,.22,abs(abs(p.y-1.97)-.78)+fleck*.08))*road;
	float scuff = 1.-smoothstep(.3,1.56,length((p+vec2(2.35,14.4))*vec2(.72,1.))+variation*.92+fleck*.42);
	scuff += (1.-smoothstep(.32,1.8,length((p-vec2(1.94,-8.25))*.76)+variation*.89+fleck*.7))*.85;
	float dirt = max(.26*road+.24*tire,scuff*.52);
	dirt = clamp(dirt*(1.+variation+fleck*1.52),0.,1.);
	vec2 boot_uv = (p+vec2(12.,32.))/vec2(24.,36.);
	float foot = texture(treads,boot_uv).r;
	vec2 tread_slope = vec2(dFdx(foot),dFdy(foot));
	float path = clamp(marks.x+fleck*.32*marks.x,0.,1.);
	dirt = max(dirt,path*clamp(.19+variation*.49+fleck*.85,.04,.68));
	vec3 virgin = texture(crystals,uv).rgb;
	vec3 albedo = mix(virgin,vec3(.39,.336,.284),dirt);
	albedo *= 1.-marks.y*.046 - .1*path - .29*foot + .24*tread_slope.y;
	ALBEDO = .849 * albedo * COLOR.rgb * (1.+variation*.11+fleck*.09);
	ROUGHNESS = texture(rough,uv).r;
	NORMAL_MAP = texture(relief,uv).rgb;
	NORMAL_MAP_DEPTH = .31+dirt*.95+marks.y*.45+path*.84;
	SPECULAR = .12;
}
