shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D aggregate : repeat_enable, filter_linear_mipmap_anisotropic;

varying vec3 bend;
void vertex() {
	bend = COLOR.rgb;
}

void fragment() {
	// UV is lateral offset and distance in metres; the rubber follows the apex.
	float x = UV.x;
	float s = UV.y;
	float lane = (bend.r - 0.5) * 10.0;
	float load = bend.g;
	float fine = texture(aggregate, UV * 0.34).r - 0.5;
	float patches = texture(aggregate, UV * vec2(0.071, 0.013)).r - 0.5;
	float streak = texture(aggregate, vec2(x * 0.11, s * 0.0017)).r - 0.5;
	float r = x - lane + 0.21 * sin(s * 0.04);
	float groove = texture(aggregate, vec2(r * 0.012, s * 0.00043)).r;
	float rubber = (0.018 + 0.069 * load) * (1.0-smoothstep(0.3,4.1,abs(r)));
	float trail = abs(abs(r + patches*0.041)-0.85);
	rubber += load * (0.16 * pow(groove, 3.0) + 0.066 * (1.0 - smoothstep(0.04, 0.19+streak*0.17, trail)))
			* (1.0-smoothstep(1.0,3.45,abs(r)));
	float coarse = texture(aggregate, UV * vec2(0.018,0.048)).r - 0.5;
	float seam = abs(fract((x+0.011*sin(s*0.31)+coarse*0.042)*0.32 + 0.42)-0.5);
	float wear = texture(aggregate, vec2(x * 0.031, s * 0.00022)).r-0.5;
	rubber += (1.0-smoothstep(0.001,0.008,seam))*max(0.0,0.052+patches*0.21);
	float lockup = x - 2.16*sin(s*0.018+0.6) - 0.34*sin(s*0.055);
	float skid = abs(abs(lockup)-0.82);
	rubber += (1.0-smoothstep(0.025,0.14,skid))*smoothstep(0.21,0.86,sin(s*0.103+0.15))*(0.032+load*0.081);
	rubber += max(0.,groove-0.56)*(0.054+0.14*load);
	// Repaired asphalt, loose rubber outside the line and scuffed edge paint.
	vec2 broken = UV + vec2(coarse*0.37 + 0.14*sin(s*0.42),patches*1.7+sin(x*3.1)*0.41);
	float repair = smoothstep(0.15,0.235,texture(aggregate,broken * vec2(0.002,0.00021)).r-0.5+fine*0.035);
	float outside = smoothstep(2.2,5.1,abs(r));
	float debris = smoothstep(0.263,0.385,coarse+0.28*fine) * outside;
	vec3 c = vec3(0.621, 0.617, 0.611) + fine * 0.14 + patches * 0.093 - rubber;
	c += (streak*0.067 + wear*0.074) * (0.32+0.68*load);
	c -= vec3(0.056,0.049,0.042)*repair + 0.27*debris;
	c += vec3(0.036,0.017,-0.014)*outside*(0.48+patches);
	float line = smoothstep(5.76,5.80,abs(x)+0.022*patches);
	float paint = clamp(0.93 + 0.26*coarse - 0.62*debris - 0.5*rubber,0.,1.);
	c = mix(c,vec3(0.974,0.962,0.878)+fine*0.09,line*paint);
	c *= 1.0 - bend.b * (0.13+0.17*smoothstep(2.0,6.0,abs(x)) + patches*0.18);
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(max(c,vec3(0.0)), vec3(2.2));
}
