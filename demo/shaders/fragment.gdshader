shader_type spatial;
render_mode cull_disabled;
uniform sampler2D scan : source_color, filter_linear_mipmap_anisotropic;
#include "res://demo/shaders/grounding.gdshaderinc"
void fragment() {
    ALBEDO = texture(scan,UV).rgb*mix(1.07,0.72,wet);
    ROUGHNESS = mix(0.65,0.35,wet);
    SPECULAR = 0.34;
}
