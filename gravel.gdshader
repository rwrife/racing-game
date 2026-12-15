shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D aggregate : repeat_enable, filter_linear_mipmap_anisotropic;

void fragment() {
	float stones = texture(aggregate,UV*0.074).r - 0.5;
	float grit = texture(aggregate,UV*0.188).r - 0.5;
	float ground = texture(aggregate,UV*0.014).r - 0.5;
	float cross = UV.y + sin(UV.x*0.054)*0.17 + stones*0.115 + ground*0.2;
	float furrows = abs(fract(cross*4.5)-0.5);
	float prints = abs(abs(cross-1.48-0.88*sin(UV.x*0.032))-0.82);
	float rut = 1.0-smoothstep(0.065,0.213,prints);
	vec3 sand = vec3(0.773,0.697,0.605) + grit*0.33 + stones*0.42 + ground*0.16;
	sand -= 0.041 * (1.0-smoothstep(0.0,0.14,furrows)) + rut*(0.10+0.29*stones);
	sand -= smoothstep(0.19,0.35,grit + 0.57*stones)*0.35;
	sand -= 0.13 * (1.0-smoothstep(0.,0.15,cross));
	ALBEDO = OUTPUT_IS_SRGB ? sand : pow(max(vec3(0.0),sand),vec3(2.2));
}
