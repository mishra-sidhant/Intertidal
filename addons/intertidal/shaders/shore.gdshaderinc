instance uniform vec2 tile_center;
uniform sampler2D sand_state : filter_linear, repeat_disable;
uniform sampler2D water_state : filter_linear, repeat_disable;
uniform sampler2D rest_state : filter_linear, repeat_disable;
uniform float span = 8.192;
uniform float sea_level = 0.0;
uniform vec4 swell[4]; // wave vector XZ, angular frequency, phase at the origin
uniform vec4 wave_amplitudes;
uniform float wave_ramp = 4.0;
uniform float wave_time = 0.0;
uniform float clock_s = 0.0;

float outside_distance(vec2 p) {
	vec2 d = max(-p, p - span);
	return max(0.0, max(d.x, d.y));
}
// Continue the local coastal profile across the sides. Offshore swell takes over
// along the seaward edge, where the solver uses the same incident wave spectrum.
vec2 coastal_uv(vec2 p) {
	return vec2(1.0-abs(mod(p.x/span,2.0)-1.0),clamp(p.y/span,0.0,1.0));
}
vec4 sand_at(vec2 p) {
	float outside = outside_distance(p);
	if (outside <= 0.0) return textureLod(sand_state,p/span,0.0);
	vec2 uv = coastal_uv(p);
	vec4 rest = textureLod(rest_state,uv,0.0);
	rest.r += min(p.y,0.0)*0.055 + min(max(p.y-span,0.0),14.0)*0.04;
	if (outside>=1.0) return rest;
	return mix(textureLod(sand_state,uv,0.0),rest,smoothstep(0.0,1.0,outside));
}
vec4 swell_phase(vec2 p) {
	vec4 space = vec4(dot(swell[0].xy,p),dot(swell[1].xy,p),dot(swell[2].xy,p),dot(swell[3].xy,p));
	return wave_time*vec4(swell[0].z,swell[1].z,swell[2].z,swell[3].z)-space
		+vec4(swell[0].w,swell[1].w,swell[2].w,swell[3].w);
}
float sea_at(vec2 p) {
	float offshore = max(-p.y,0.0);
	vec2 uv = (p.x>=0.0 && p.x<=span) ? p/span : coastal_uv(p);
	if (offshore <= 0.0) return textureLod(water_state,uv,0.0).r;
	float far_wave = sea_level + dot(wave_amplitudes,sin(swell_phase(p)))*clamp(wave_time/max(wave_ramp,0.001),0.0,1.0);
	if (offshore>=1.0) return far_wave;
	return mix(textureLod(water_state,uv,0.0).r, far_wave, smoothstep(0.0, 1.0, offshore));
}
