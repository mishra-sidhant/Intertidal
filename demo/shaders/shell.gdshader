shader_type spatial;
render_mode cull_disabled;
uniform sampler2D variation : filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://demo/shaders/grounding.gdshaderinc"
void fragment() {
	vec4 mottling = texture(variation, UV*vec2(0.73,1.09));
	float bands = sin(140.0*UV.y + 3.5*mottling.r + sin(11.0*UV.y));
	float faded = smoothstep(0.32,0.79,0.44+0.17*sin(19.0*UV.x+0.21*bands)+0.15*bands+0.31*(mottling.g-0.5));
	vec3 chalk = vec3(0.55,0.41,0.28);
	vec3 ochre = vec3(0.24,0.083,0.038);
	vec3 shell = mix(chalk,ochre,faded*(0.52+0.44*mottling.g));
	shell *= 0.73+0.44*mottling.b+0.14*bands;
	ALBEDO = shell * mix(1.0,0.66,wet);
	ROUGHNESS = mix(0.71,0.38,wet) + 0.09*mottling.b;
	SPECULAR = 0.34;
}
