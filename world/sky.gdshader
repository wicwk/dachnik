shader_type sky;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
void sky() {
	vec2 uv = EYEDIR.xz / (max(0.,EYEDIR.y) + .13);
	float density = texture(cloud,uv*.126).r*.74 + texture(cloud,uv*.39).r*.26;
	vec3 overcast = mix(vec3(.58,.615,.64),vec3(.85,.865,.868),density);
	COLOR = mix(vec3(.83,.846,.85),overcast,smoothstep(.0,.48,EYEDIR.y));
}
