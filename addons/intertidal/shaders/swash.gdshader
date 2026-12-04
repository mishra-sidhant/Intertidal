shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
#include "res://addons/intertidal/shaders/shore.gdshaderinc"
uniform sampler2D foam_state : filter_linear, repeat_disable;
uniform float offshore_foam = 0.0;
uniform sampler2D foam_lace : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D variation : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 wind_offset;
uniform vec2 wind_axis = vec2(1.0,0.0);
uniform float chop = 0.5;
uniform vec4 offshore_slope_x;
uniform vec4 offshore_slope_z;
varying vec2 beach_xz;

void vertex() {
	beach_xz = VERTEX.xz + tile_center;
	VERTEX.y = sea_at(beach_xz) + 0.001;
}

void fragment() {
	vec2 p = beach_xz;
	float bed = sand_at(p).r;
	float surface = sea_at(p);
	float depth = surface-bed;
	if (depth < 0.0014) { discard; }
	vec2 coast = coastal_uv(p);
	vec4 f = texture(foam_state, coast);
	vec4 a = texture(variation, p * vec2(0.51,0.71) + -wind_offset*0.32);
	vec4 b = texture(variation, p * vec2(1.8,2.2) - wind_offset*0.47);
	float e = 0.032;
	vec2 slope;
	if (p.y<=-1.0-e) {
		// sin(q-k*e)-sin(q+k*e) = -2*cos(q)*sin(k*e).
		// These coefficients evaluate the same central differences as the swash.
		vec4 grad = cos(swell_phase(p))*clamp(wave_time/max(wave_ramp,0.001),0.0,1.0);
		slope = vec2(dot(grad,offshore_slope_x),dot(grad,offshore_slope_z));
	} else {
		slope = vec2(sea_at(p+vec2(e,0))-sea_at(p-vec2(e,0)),sea_at(p+vec2(0,e))-sea_at(p-vec2(0,e)))/(2.0*e);
	}
	vec2 packet = texture(variation,p*0.013 + vec2(0.0,clock_s*0.002)).rg;
	vec2 advected = (p-wind_offset)*0.66+packet*0.4;
	// Compress the noise along the wind to form short crosswind crests.
	advected += wind_axis*dot(wind_axis,p)*0.56*chop;
	vec2 capillary = texture(variation,advected).gb-0.5;
	float near_detail = 1.0-smoothstep(3.0,24.0,length(VERTEX));
	slope *= mix(0.45,1.0,near_detail);
	slope += (capillary*vec2(0.19,0.22) + (b.gb-0.5)*0.080*near_detail)*chop
		+ wind_axis*dot(capillary,wind_axis)*0.09*chop;
	// Short gravity-capillary waves on wind-exposed water. Filter wave slopes
	// over a pixel before specular evaluation to avoid glitter at the horizon.
	vec2 side = vec2(-wind_axis.y,wind_axis.x);
	vec2 dir1 = 0.96*wind_axis+0.28*side;
	vec2 dir2 = 0.86*wind_axis-0.51*side;
	vec2 cap_phase = vec2(dot(p-2.6*wind_offset,dir1)*53.0,dot(p-2.1*wind_offset,dir2)*91.0);
	cap_phase += (packet.gr-0.5)*3.2 + (a.rg-0.5)*4.4;
	vec2 visible_wave = 1.0-smoothstep(vec2(0.65),vec2(3.2),fwidth(cap_phase));
	vec2 cap_slope = cos(cap_phase)*visible_wave*vec2(0.060,0.032);
	slope += (dir1*cap_slope.x+dir2*cap_slope.y)*chop*smoothstep(0.004,0.065,depth);
	vec3 n = normalize(mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*vec3(-slope.x,1.0,-slope.y));
	NORMAL = n;
	float fresnel = pow(1.0-clamp(dot(n,VIEW),0.0,1.0),5.0);
	vec4 water = texture(water_state,coast);
	float speed = length(water.gb)/max(depth,0.008);
	float thin_front = (1.0-smoothstep(0.012,0.082,depth))*smoothstep(0.18,0.82,speed);
	float energy = clamp(f.r + thin_front*0.52,0.0,1.0) * exp(-max(-p.y,0.0)*1.6);
	vec2 flow = clamp(water.gb/max(depth,0.012),vec2(-1.5),vec2(1.5));
	vec2 drift = p/vec2(0.32,0.41)+0.18*(a.rg-0.5)-flow*0.10-vec2(0.0,clock_s*0.13);
	float membranes = texture(foam_lace,drift).r;
	float rafts = smoothstep(0.34,0.73,a.g*0.74+b.g*0.26);
	float foam = smoothstep(0.10,0.87,energy)*rafts*(0.14+0.86*membranes);
	if (offshore_foam > 0.0 && p.y < 1.0) {
		float offshore = (1.0-smoothstep(-1.5,1.0,p.y))*(1.0-smoothstep(15.0,50.0,-p.y));
		float surge = p.y*0.208 - clock_s*0.14 + 0.32*sin(p.x*0.38+p.y*0.16) + (packet.x-0.5)*1.7;
		float crest = abs(fract(surge+(a.r-0.5)*0.13)-0.5);
		float fringe = 1.0-smoothstep(0.011,0.10,crest);
		float breaking = smoothstep(0.37,0.70,texture(variation,p*vec2(0.071,0.11)+clock_s*0.004).g);
		foam = max(foam,offshore_foam*offshore*fringe*breaking*(0.12+0.88*rafts)*(0.25+0.75*membranes));
	}
	ALBEDO = mix(mix(vec3(0.042,0.124,0.128),vec3(0.012,0.063,0.078),smoothstep(0.04,0.42,depth)),vec3(0.76,0.82,0.77),foam);
	ROUGHNESS = mix(0.11+0.10*chop+0.065*packet.g+0.10*(1.0-near_detail),0.69,foam);
	SPECULAR = 0.43;
	ALPHA = smoothstep(0.0014,0.010,depth)*clamp(0.045+fresnel*0.88+1.0-exp(-depth*1.7)+foam,0.0,1.0);
}
