shader_type sky;
uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;

void sky() {
	vec2 p = EYEDIR.xz / (max(EYEDIR.y, 0.0) + 0.085);
	float mist = texture(clouds, p * 0.026).r - 0.5;
	float haze = texture(clouds, p * 0.051).r - 0.5;
	vec3 sky = mix(vec3(0.73,0.719,0.663), vec3(0.66,0.66,0.679), smoothstep(0.0, 0.42, EYEDIR.y));
	sky += mist * 0.047 + haze * 0.018 + sin(EYEDIR.y*31.0+p.x*0.28)*0.012;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	sky = pow(sky, vec3(1.0/2.2));
#endif
	COLOR = sky;
}
