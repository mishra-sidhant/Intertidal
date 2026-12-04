shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://addons/intertidal/shaders/shore.gdshaderinc"
uniform sampler2D fine_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shell_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fine_surface : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shell_surface : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grains : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D variation : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 hearth_scar = vec3(0.0); // XZ centre in xy, outer radius in z.
uniform vec2 scar_shape = vec2(1.0,1.23);
uniform float liquid_sheen = 0.0;
uniform sampler2D foam_state : filter_linear, repeat_disable;
uniform sampler2D foam_lace : filter_linear_mipmap_anisotropic, repeat_enable;
varying float water_cover;
varying float stranded;
varying vec2 beach_xz;
varying vec3 surface_state;
varying float surface_height;

void vertex() {
	beach_xz = VERTEX.xz + tile_center;
	vec4 sand = sand_at(beach_xz);
	VERTEX.y = sand.r;
	surface_height = sand.r;
	vec2 coast = coastal_uv(beach_xz);
	water_cover = textureLod(water_state,coast,0.0).r-sand.r;
	stranded = textureLod(foam_state,coast,0.0).b;
	surface_state = sand.gba;
}

void fragment() {
	vec2 p = beach_xz;
	vec4 broad = texture(variation, p * 0.082 + vec2(0.14, 0.53));
	vec2 warp = (broad.rg-0.5)*0.20;
	vec2 a_uv = p/1.50 + warp;
	vec2 b_uv = p/1.60 - warp + vec2(0.17,0.39);
	float shell = 0.43*smoothstep(0.55,0.81,broad.r*0.78 + broad.g*0.22);
	float water_table = 1.0-smoothstep(0.0,0.15,surface_height-sea_level+(broad.g-0.5)*0.03);
	float wet = max(surface_state.x,water_table);
	float fresh = surface_state.z;
	shell *= (1.0-0.98*fresh);
	vec3 albedo = texture(fine_color,a_uv).rgb;
	vec4 maps = texture(fine_surface,a_uv);
	vec2 bx = dFdx(b_uv), by = dFdy(b_uv);
	if (shell > 0.0) {
		albedo = mix(albedo,textureGrad(shell_color,b_uv,bx,by).rgb,shell);
		maps = mix(maps,textureGrad(shell_surface,b_uv,bx,by),shell);
	}
	vec4 mineral = texture(grains,p/0.145 + 0.4*warp);
	float grit = mineral.b - 0.47;
	vec3 dry_tint = vec3(1.34,1.20,1.02);
	ALBEDO = albedo * dry_tint * mix(1.12,0.32,wet) * (0.84+0.28*broad.g+mix(0.96,0.36,wet)*grit);
	float film = smoothstep(0.70,0.995,wet);
	if (hearth_scar.z > 0.0) {
		float radius = length((p-hearth_scar.xy)*scar_shape)/hearth_scar.z;
		float ash = 1.0-smoothstep(0.54,1.0,radius+grit*0.29+(maps.a-0.65)*0.15);
		ALBEDO = mix(ALBEDO,vec3(0.030,0.025,0.022)*(0.50+1.7*maps.b+grit),ash);
		film = max(film,0.82*liquid_sheen*ash);
	}
	float d = span / float(textureSize(sand_state,0).x);
	vec2 slope = vec2(sand_at(p+vec2(d,0)).r - sand_at(p-vec2(d,0)).r,
		sand_at(p+vec2(0,d)).r - sand_at(p-vec2(0,d)).r) / (2.0*d);
	vec2 micro = maps.rg*2.0-1.0;
	// The scan's +V is world +Z. OpenGL normal Y points toward decreasing image row.
	float ripple_detail = mix(0.09,0.47,smoothstep(0.33,0.69,broad.g)) * (1.0-0.77*film);
	slope += vec2(-micro.x,micro.y) * mix(ripple_detail,0.72,shell) * (1.0-0.94*fresh);
	float pressed = smoothstep(0.72,0.97,surface_state.y)*fresh;
	slope += (mineral.rg-0.5)*mix(1.6,0.62,film)*(1.0-0.40*pressed);
	vec3 n = normalize(vec3(-slope.x,1.0,-slope.y));
	NORMAL = normalize(mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*n);
	float rough = mix(0.70+0.26*maps.b,0.36+0.16*maps.b,wet);
	rough = mix(rough,0.17+0.13*maps.b,film) - 0.035*pressed*wet;
	// Widen unresolved normal highlights under a grazing sun or a small moving light.
	float variance = min(0.10,0.22*(dot(dFdx(n),dFdx(n))+dot(dFdy(n),dFdy(n))));
	ROUGHNESS = sqrt(rough*rough+variance);
	// Only the air-facing film has a water/air interface. Submerged grains have
	// much lower interface reflectance; the swash mesh carries the sky highlight.
	float exposed = 1.0-smoothstep(0.003,0.035,water_cover);
	ROUGHNESS = mix(max(ROUGHNESS,0.57),ROUGHNESS,exposed);
	CLEARCOAT = 0.74*film*exposed;
	CLEARCOAT_ROUGHNESS = 0.12+0.12*maps.b;
	SPECULAR = mix(0.14,mix(0.27,0.43,wet),exposed);
	AO = mix(1.0,maps.a,0.72);
	// Bubbles deposited by retreating swash stay anchored to the bed as they drain.
	if (stranded > 0.015) {
		float lace = texture(foam_lace,p/vec2(0.32,0.41)+0.18*(broad.rg-0.5)).r;
		float bubbles = smoothstep(0.015,0.50,stranded)*smoothstep(0.33,0.84,lace);
		ALBEDO = mix(ALBEDO,vec3(0.66,0.71,0.65),bubbles);
		ROUGHNESS = mix(ROUGHNESS,0.72,bubbles);
		CLEARCOAT *= 1.0-bubbles;
	}
}
