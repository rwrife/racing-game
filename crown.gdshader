shader_type spatial;
render_mode cull_back;

uniform sampler2D coating : source_color, filter_linear_mipmap;
uniform sampler2D weathering : filter_linear_mipmap;
uniform float shade;

void fragment() {
	vec2 p = UV;
	vec2 uv = 0.5+p*vec2(267.0/560.0,269.0/548.0);
	float rim = p.y+0.24*p.x*p.x-0.22;
	float strap = smoothstep(-0.184,-0.164,rim)*(1.-smoothstep(0.036,0.06,rim));
	float wear = texture(weathering,uv).r;
	vec3 dye = texture(coating,uv).rgb;
	if (OUTPUT_IS_SRGB) {
		dye = pow(dye,vec3(2.2));
	}
	vec3 world_normal = mat3(INV_VIEW_MATRIX) * NORMAL;
	vec3 reflection = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
	float sky = smoothstep(0.0,0.95,world_normal.y);
	vec3 sun = normalize(vec3(-0.48,1.0,-0.29));
	// The sky rolls over the shoulders rather than forming a circular hotspot.
	float shoulder = abs(NORMAL.x);
	float cloud = smoothstep(0.12,0.86,reflection.y) * smoothstep(0.83,0.98,world_normal.y + 0.53*shoulder*shoulder);
	float sunward = dot(reflection,sun);
	cloud *= 0.65 + 0.40*sunward + 0.15*smoothstep(0.56,0.98,sunward);
	float side = smoothstep(0.32,0.60,shoulder) * (1.0 - smoothstep(0.62,0.83,shoulder));
	cloud += side * smoothstep(0.36,0.78,world_normal.y) * (0.43 + 0.24*reflection.x);
	cloud *= (1.0-0.58*wear) * mix(0.32, 1.0, smoothstep(0.02,0.20,dye.r));
	float edge = smoothstep(0.0,0.52,dot(NORMAL,VIEW));
	float metal = (1.0-strap) * (1.0-0.30*shade);
	dye *= mix(vec3(0.79,1.03,0.40),vec3(1.0),strap);
	ALBEDO = dye * (0.17+0.58*sky) * (0.23+edge*0.77);
	ROUGHNESS = mix(0.36+wear*0.27,0.97,strap);
	METALLIC = 0.54 * metal;
	SPECULAR = 0.22 * metal;
	EMISSION = (dye*(0.045+sky*0.23) + metal*vec3(0.44,0.33,0.26)*cloud)
			* (0.2+edge*0.8) * (1.0-0.35*shade);
	// Compatibility blends the near pass in display space, not linear light.
	if (OUTPUT_IS_SRGB) {
		EMISSION = pow(ALBEDO * 0.65 + EMISSION, vec3(1.0/2.2));
		ALBEDO = vec3(0.0);
	}
}
