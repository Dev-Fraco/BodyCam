shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;

// Material das armas do modelo CS2 (AK-47, de 6lucius, CC-BY 4.0): cor, normal e metal/rugosidade vêm das texturas do
// próprio modelo. O canal verde é a rugosidade e o azul é o metal (o pacote do glTF).
uniform sampler2D albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D metal_rugosidade : filter_linear_mipmap, repeat_enable;
// realce de contorno: a borda da arma (onde a superfície foge da câmera) clareia de leve, para ler bem no escuro
uniform vec4 cor_borda : source_color = vec4(0.55, 0.7, 0.95, 1.0);
uniform float forca_borda : hint_range(0.0, 1.0) = 0.12;

void fragment() {
	ALBEDO = texture(albedo, UV).rgb;
	vec3 mr = texture(metal_rugosidade, UV).rgb;
	ROUGHNESS = mr.g;
	METALLIC = mr.b;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	float borda = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = cor_borda.rgb * borda * forca_borda;
}
