shader_type spatial;
render_mode cull_back;

uniform sampler2D coating : source_color, filter_linear_mipmap;
uniform sampler2D weathering : filter_linear_mipmap;
uniform float shade;
varying vec3 local_normal;

void vertex() {
	local_normal = NORMAL;
}

void fragment() {
	vec3 n = normalize(local_normal);
	vec2 p = vec2(n.x,-n.y) * (2.88 / (3.10-n.z));
	vec2 uv = 0.5+p*vec2(267.0/560.0,269.0/548.0);
	float rim = p.y+0.343*p.x*p.x;
	float strap = smoothstep(-0.184,-0.164,rim)*(1.-smoothstep(0.036,0.06,rim));
	float wear = texture(weathering,uv).r;
	vec3 dye = texture(coating,uv).rgb;
	if (OUTPUT_IS_SRGB) {
		dye = pow(dye,vec3(2.2));
	}
	vec3 world_normal = mat3(INV_VIEW_MATRIX) * NORMAL;
	vec3 reflection = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
	float sky = smoothstep(0.0,0.95,world_normal.y);
	vec3 sun = normalize(vec3(0.13,1.0,-0.21));
	float cloud = smoothstep(0.31,1.0,dot(reflection,sun)) * smoothstep(0.48,0.91,world_normal.y);
	cloud *= 1.0-0.58*wear;
	float edge = smoothstep(0.0,0.52,dot(NORMAL,VIEW));
	float metal = (1.0-strap) * (1.0-0.74*shade);
	dye *= mix(vec3(0.88,1.18,0.74),vec3(1.0),strap);
	ALBEDO = dye * (0.21+0.54*sky) * (0.23+edge*0.77);
	ROUGHNESS = mix(0.36+wear*0.27,0.97,strap);
	METALLIC = 0.54 * metal;
	SPECULAR = 0.22 * metal;
	EMISSION = (dye*(0.055+sky*0.24) + metal*vec3(0.46,0.40,0.37)*cloud)
			* (0.2+edge*0.8) * (1.0-0.35*shade);
	// Compatibility blends the near pass in display space, not linear light.
	if (OUTPUT_IS_SRGB) {
		EMISSION = pow(ALBEDO * 0.65 + EMISSION, vec3(1.0/2.2));
		ALBEDO = vec3(0.0);
	}
}
