shader_type canvas_item;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float travel;
uniform float dirt;
uniform float load;

void fragment() {
	// Flatten and spread the loaded edge without moving the hub.
	float foot = smoothstep(0.73,0.98,UV.y);
	vec2 uv = UV;
	uv.x = mix(uv.x,0.46,foot*0.035*load);
	uv.y += foot * (0.009 + 0.019*load);
	vec4 c = texture(TEXTURE,uv);
	float tread = 1.0 - smoothstep(0.41,0.69,uv.x);
	float variation = texture(grain,vec2(uv.x*0.096,uv.y*0.029+travel)).r - 0.5;
	float scuff = texture(grain,vec2(uv.x*0.2,uv.y*0.008+travel*0.014)).r - 0.5;
	c.rgb += tread*(variation*0.036+scuff*0.075)*smoothstep(0.0,0.22,c.r);
	float grit = smoothstep(0.18,0.32,variation+0.32*scuff);
	c.rgb += vec3(0.23,0.16,0.075)*dirt*tread*(0.72+scuff+0.68*grit);
	c.rgb *= 1.0-foot*0.52;
	c.a *= 1.0-smoothstep(0.931,0.951,uv.y);
	COLOR = c;
}
