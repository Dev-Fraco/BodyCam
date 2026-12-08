// BODYFRAME REALISM SHADER · ruído compartilhado pelos módulos.
// Ruído procedural em espaço de mundo (sem textura e sem UV), então não aparece costura entre as peças do mapa.
// Só funções: este arquivo não declara uniforms.

// número pseudoaleatório de 0 a 1 para um ponto 3D (hash de Dave Hoskins, sem seno, estável em GPUs móveis)
float bf_hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

// ruído de valor 3D, de 0 a 1, com interpolação suave
float bf_ruido(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(bf_hash(i), bf_hash(i + vec3(1.0, 0.0, 0.0)), f.x),
			mix(bf_hash(i + vec3(0.0, 1.0, 0.0)), bf_hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y);
	float b = mix(mix(bf_hash(i + vec3(0.0, 0.0, 1.0)), bf_hash(i + vec3(1.0, 0.0, 1.0)), f.x),
			mix(bf_hash(i + vec3(0.0, 1.0, 1.0)), bf_hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y);
	return mix(a, b, f.z);
}

// duas oitavas (a segunda com o dobro da frequência), de 0 a 1. É o ruído barato que os módulos usam para manchas
float bf_fbm(vec3 p) {
	return bf_ruido(p) * 0.6667 + bf_ruido(p * 2.03 + 17.1) * 0.3333;
}
