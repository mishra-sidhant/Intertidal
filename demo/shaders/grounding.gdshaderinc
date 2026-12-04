uniform sampler2D sand_state : filter_linear, repeat_disable;
uniform float span = 8.192;
instance uniform vec2 anchor;
instance uniform float radius = 0.045;
instance uniform float burial = 0.010;
varying float wet;

void vertex() {
	vec2 uv = anchor/span;
	vec4 sd = textureLod(sand_state,uv,0.0);
	float e = radius;
	vec2 slope = vec2(
		textureLod(sand_state,uv+vec2(e/span,0.0),0.0).r-textureLod(sand_state,uv-vec2(e/span,0.0),0.0).r,
		textureLod(sand_state,uv+vec2(0.0,e/span),0.0).r-textureLod(sand_state,uv-vec2(0.0,e/span),0.0).r)/(2.0*e);
	vec3 relative = mat3(MODEL_MATRIX)*VERTEX;
	float actual_bed = textureLod(sand_state,(anchor+relative.xz)/span,0.0).r;
	float lift = mix(sd.r+dot(relative.xz,slope),actual_bed,0.82) - burial;
	VERTEX += inverse(mat3(MODEL_MATRIX))*vec3(0.0,lift,0.0);
	wet = sd.g;
}
