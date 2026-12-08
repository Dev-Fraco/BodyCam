// BODYFRAME REALISM SHADER · módulo 5, luz de contorno (rim light).
// Só acende quando a luz vem de trás do objeto: a borda que olha para a câmera e para a luz recebe mais. É a fresnel
// multiplicada pela luz que vem de trás. Entra dentro de light(), então vale para cada luz da cena sem passe extra.

uniform float bf_aro_forca : hint_range(0.0, 2.0) = 0.0;
uniform float bf_aro_potencia : hint_range(1.0, 8.0) = 3.5;
uniform vec4 bf_aro_cor : source_color = vec4(1.0, 0.95, 0.85, 1.0);

// n, v e l em espaço de vista, como NORMAL, VIEW e LIGHT dentro de light()
vec3 bf_aro(vec3 n, vec3 v, vec3 l, vec3 cor_luz) {
	float borda = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), bf_aro_potencia);
	// v aponta para a câmera e l para a luz: se a luz está do lado oposto à câmera, -dot(v, l) é positivo
	float de_tras = smoothstep(0.0, 0.5, -dot(v, l));
	float para_a_luz = clamp(dot(n, l), 0.0, 1.0);
	return bf_aro_cor.rgb * cor_luz * borda * de_tras * para_a_luz * bf_aro_forca;
}
