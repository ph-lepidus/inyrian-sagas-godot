// Névoa de guerra (scripts/nevoa.gd). A metade de cima da imagem é a de antes, e a de baixo, a de
// agora; "nevoa" diz quanto já se passou de uma para a outra, ou é negativa quando não há névoa.
global uniform float nevoa;
uniform sampler2D nevoa_mapa : filter_linear, repeat_disable;
uniform bool sem_nevoa = false; // retratos e a obra que segue o ponteiro

// De um ponto do mapa: 0 nunca visto, 0,5 já visto, 1 à vista.
float a_vista(vec2 casa) {
	if (nevoa < 0.0 || sem_nevoa) return 1.0;
	vec2 uv = clamp(casa / 128.0, vec2(0.004), vec2(0.996)) * vec2(1.0, 0.5);
	return min(1.0, mix(texture(nevoa_mapa, uv).r, texture(nevoa_mapa, uv + vec2(0.0, 0.5)).r, nevoa) * 1.004);
}

// Cor linear sob a névoa: apagada no que já foi visto, quase preta no que nunca foi.
vec3 sob_nevoa(vec3 c, float f) {
	vec3 apagada = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 0.45) * 0.42 * vec3(0.86, 0.92, 1.1);
	return mix(apagada, c, smoothstep(0.5, 1.0, f)) * smoothstep(0.0, 0.5, f);
}
