shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

void fragment() {
	if (UV.y < 0.57 || abs(UV.x-0.5) > 0.46) {
		discard;
	}
	// Blur coverage with the shell so the rim picks up the background cleanly.
	vec2 r = vec2(TEXTURE_PIXEL_SIZE.x/TEXTURE_PIXEL_SIZE.y,1.) * mix(0.0029,0.0047,smoothstep(0.7,0.97,UV.y));
	vec4 color = texture(TEXTURE,UV) * 0.16;
	for(int i=0; i<12; i++){
		float a = 2.39996 * float(i);
		vec2 tap = vec2(cos(a),sin(a)) * sqrt((float(i)+0.5)/6.0);
		color += texture(TEXTURE,UV + r*tap) * 0.07;
	}
	COLOR = color;
}
