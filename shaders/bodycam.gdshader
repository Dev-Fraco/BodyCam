shader_type canvas_item;

// Filtro da câmera corporal: granulado do sensor, vinheta, aberração cromática leve, dessaturação e visão noturna.
uniform float grao : hint_range(0.0, 0.3) = 0.07;
uniform float vinheta : hint_range(0.0, 1.0) = 0.5;
uniform float aberracao : hint_range(0.0, 0.01) = 0.0018;
uniform float dessaturacao : hint_range(0.0, 1.0) = 0.45;
uniform float noturna : hint_range(0.0, 1.0) = 0.0;
uniform float tempo = 0.0;
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap;

float ruido(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - vec2(0.5);
	vec2 desloc = c * aberracao;
	vec3 cor;
	cor.r = texture(tela, uv + desloc).r;
	cor.g = texture(tela, uv).g;
	cor.b = texture(tela, uv - desloc).b;
	float lum = dot(cor, vec3(0.299, 0.587, 0.114));
	cor = mix(cor, vec3(lum), dessaturacao);
	cor = mix(cor, vec3(0.1, 1.0, 0.25) * lum * 1.6, noturna);
	float dist = length(c) * 1.42;
	cor *= mix(1.0, smoothstep(1.0, 0.25, dist), vinheta);
	float g = ruido(uv * vec2(1280.0, 720.0) + vec2(fract(tempo) * 97.0, tempo));
	cor += (g - 0.5) * grao;
	COLOR = vec4(clamp(cor, 0.0, 1.0), 1.0);
}
