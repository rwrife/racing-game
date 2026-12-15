shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D spatter : filter_linear_mipmap, repeat_enable;
uniform vec2 lens_dirt;
uniform vec2 lens_shed;
uniform float exposure = 1.0;
uniform float clock;

float grain(vec2 pixel) {
	vec3 v = fract(vec3(pixel.xyx) * vec3(0.1031,0.11369,0.13787));
	v += dot(v,v.yzx+19.19);
	return fract((v.x+v.y)*v.z);
}

void fragment() {
	vec2 p = SCREEN_UV - 0.5;
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 sensor = p * vec2(aspect, 1.0);
	float r2 = dot(sensor,sensor);
	float corner = 0.25*(1.0+aspect*aspect);
	vec2 uv = 0.5 + p * (1.0 - 0.158*(corner-r2)/max(corner, 1.0));
	vec3 c = textureLod(screen,uv,0.10+r2*0.38).rgb;
	// The colour planes diverge radially. Keep fine asphalt grain nearly neutral.
	vec2 bleed = p * (0.0036 + 0.0049 * r2) + vec2(0.00024,-0.00032);
	vec3 outer = textureLod(screen,uv + bleed,0.43+r2*0.66).rgb;
	vec3 inner = textureLod(screen,uv - bleed,0.55+r2*0.77).rgb;
	float edge = smoothstep(0.02,0.32,length(outer - inner));
	c.rb = mix(c.rb,vec2(outer.r,inner.b),0.36 + 0.54*edge);
	float fringe = (outer.g-inner.g) * edge * 0.086;
	c += vec3(fringe,-fringe,fringe);
	vec3 glow = textureLod(screen,uv,3.45).rgb;
	c = mix(c,glow,0.024) + max(glow-vec3(0.76),vec3(0))*0.095;
	// Scatter bright sky across the silhouette, including edges near the optical axis.
	if (uv.y < 0.41) {
		vec2 step_uv = vec2(0.005/aspect,0.005);
		float left = textureLod(screen,uv-vec2(step_uv.x,0.),1.55).g;
		float right = textureLod(screen,uv+vec2(step_uv.x,0.),1.55).g;
		float top = textureLod(screen,uv-vec2(0.,step_uv.y),1.55).g;
		float bottom = textureLod(screen,uv+vec2(0.,step_uv.y),1.55).g;
		vec2 slope = vec2(right-left,bottom-top);
		float backlit = smoothstep(0.62,0.87,max(max(left,right),max(top,bottom)));
		float silhouette = smoothstep(0.06,0.43,length(slope)) * backlit * (1.0-smoothstep(0.28,0.41,uv.y));
		vec3 scatter = textureLod(screen,uv,1.92).rgb;
		vec2 shift = vec2(0.0026/aspect,0.0026) * slope / max(length(slope),0.01);
		vec3 bright = textureLod(screen,uv+shift,1.94).rgb;
		vec3 dark = textureLod(screen,uv-shift,1.94).rgb;
		scatter.rb = mix(scatter.rb,bright.rb,0.62);
		scatter.g = mix(scatter.g,dark.g,0.46);
		c = mix(c,scatter,0.72*silhouette);
		c += max(glow-c,vec3(0.0))*0.24*backlit;
	}
	c = mix(vec3(dot(c,vec3(0.28,0.57,0.15))),c,0.91);
	c = (c-0.32)*1.04 + vec3(0.323,0.319,0.327);
	c *= exposure*(1.0-0.175*r2*r2);
	// Green orders marks within a layer. Wind pushes the oldest outward before they lift off.
	float side = step(0.5, SCREEN_UV.x);
	float dose = mix(lens_dirt.x, lens_dirt.y, side);
	float shed = mix(lens_shed.x, lens_shed.y, side);
	for (float layer = floor(shed); layer < dose; layer += 1.0) {
		float wind = max(0.0, shed - layer);
		float slip = wind * (0.19 + 0.08 * sin(13.0 * SCREEN_UV.y + layer));
		vec2 glass = vec2(mix(SCREEN_UV.x, 0.5, slip), SCREEN_UV.y);
		if (mod(layer, 2.0) > 0.5) {
			glass.x = 1.0 - glass.x;
		}
		float shift = 0.07 * (fract(0.5 + layer * 0.618034) - 0.5);
		vec3 fleck = textureGrad(spatter, glass + vec2(shift, layer * 0.414214),
				vec2(SCREEN_PIXEL_SIZE.x, 0.0), vec2(0.0, SCREEN_PIXEL_SIZE.y)).rgb;
		float coverage = fleck.r * smoothstep(fleck.g, fleck.g + 0.036, dose - layer);
		coverage *= 1.0 - smoothstep(fleck.g, fleck.g + 0.05, wind);
		vec3 grit = vec3(0.19,0.14,0.09) * fleck.b + glow * 0.24;
		c = mix(c, grit, coverage * 0.76);
	}
	float t = floor(clock*30.0);
	float noise = grain(floor(uv/SCREEN_PIXEL_SIZE)+vec2(t,4.0*t));
	float coarse = grain(floor(uv/SCREEN_PIXEL_SIZE*0.49)+vec2(t,3.0*t));
	c += ((noise-0.5)*0.023 + (coarse-0.5)*0.011)*(1.0 - 0.62*smoothstep(0.55,0.9,c.g));
	COLOR = vec4(c,1.0);
}
