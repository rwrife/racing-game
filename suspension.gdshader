shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

vec4 tube(float y, float collar) {
	// The cylindrical normal reflects the sky above and a strip of road below.
	float z = sqrt(max(0.0, 1.0 - y*y));
	float sky = smoothstep(-0.42, 0.86, -2.0*y*z);
	float glint = (y + 0.43) / 0.32;
	float road = smoothstep(0.44, 0.92, y) * z;
	vec3 steel = vec3(0.041, 0.038, 0.056) + vec3(0.27, 0.27, 0.29)*sky;
	steel += vec3(0.32, 0.32, 0.30)*exp(-glint*glint) + vec3(0.26, 0.23, 0.20)*road;
	steel += vec3(0.23, 0.21, 0.18)*z*collar;
	return vec4(steel, 1.0) * (1.0 - smoothstep(0.80, 1.15, abs(y)));
}

void fragment() {
	// Both sides run hub to chassis. Keep the lit face up when the strip reverses.
	float end = min(UV.x, 1.0 - UV.x);
	float radius = 1.0 + 0.22 * (1.0 - smoothstep(0.055, 0.075, end));
	float collar = 1.0 - smoothstep(0.0, 0.022, abs(end - 0.05));
	float y = (UV.y - 0.5) * 4.0;
	float step_y = min(0.36, 0.16 * length(vec2(dFdx(y), dFdy(y))) + 0.045);
	y *= sign(dFdy(y)) / radius;
	// Filter the highlight together with the silhouette, even on the thinnest tie rod.
	vec4 metal = (tube(y - 3.0*step_y, collar) + tube(y - step_y, collar)
			+ tube(y + step_y, collar) + tube(y + 3.0*step_y, collar)) * 0.25;
	metal.rgb *= 0.64 + 0.36*smoothstep(0.0, 0.25, end);
	COLOR *= metal;
}
