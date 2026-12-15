shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float speed;
uniform vec2 left_patch;
uniform vec2 right_patch;
uniform float left_load;
uniform float right_load;
uniform float steer;
uniform float braking;

// Ground occlusion multiplies the moving surface, including painted kerbs.
float contact(vec2 p, float side, float load) {
	p.x -= p.y * (0.72 * side - steer * 0.26);
	vec2 footprint = p / vec2(0.063 + 0.018*load,0.017+0.007*load);
	float core = exp(-dot(footprint,footprint));
	vec2 soft = p / vec2(0.104+load*0.016,0.075+load*0.021);
	float shadow = exp(-dot(soft,soft));
	float trace = smoothstep(0.0,0.025,p.y) * (1.0-smoothstep(0.03,0.19,p.y));
	trace *= 1.0-smoothstep(0.036,0.073,abs(p.x)/(1.+p.y*1.6));
	return (1.0-0.91*core)*(1.0-0.45*shadow)*(1.-trace*(0.075+0.23*braking)*speed);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 ray = uv - vec2(0.5,0.344);
	vec2 delta = ray * (0.0005 + speed * (0.001 + 0.033 * dot(ray,ray) + 0.024 * max(ray.y,0.0)));
	vec3 c = vec3(0.0);
	for(int i=0; i<7; i++){
		c += textureLod(screen, uv + delta * (float(i)-3.0)*0.46, 0.12+dot(ray,ray)*0.93).rgb;
	}
	c /= 7.0;
	vec3 glare = textureLod(screen,uv,4.2).rgb;
	c += max(glare - 0.72,vec3(0.0))*0.17;
	if (uv.y > 0.48) {
		vec2 scale = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
		c *= contact((uv-left_patch)*scale,-1.,left_load) * contact((uv-right_patch)*scale,1.,right_load);
	}
	COLOR = vec4(c,1.0);
}
