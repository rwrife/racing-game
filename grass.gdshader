shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D aggregate : repeat_enable, filter_linear_mipmap_anisotropic;

void fragment() {
	float tufts = texture(aggregate,UV * 0.069).r - 0.5;
	float slope = texture(aggregate,UV * vec2(0.004,0.009)).r;
	float bare = texture(aggregate,UV * vec2(0.011,0.057)).r;
	float edge = 1.0-smoothstep(0.0,0.4,UV.y+tufts*0.24);
	vec3 grass = mix(vec3(0.245,0.26,0.127), vec3(0.51,0.46,0.22), slope);
	grass += 0.19*tufts+0.15*(bare-0.5)+0.026*sin(UV.y*1.9+tufts);
	grass = mix(grass,vec3(0.65,0.53,0.39)+tufts*0.22,edge*0.67);
	ALBEDO = OUTPUT_IS_SRGB ? grass : pow(max(grass,vec3(0.0)),vec3(2.2));
}
