// Luz e cor comuns ao chão, à água e aos modelos.
// O sol e a cor do céu são globais do projeto e mudam ao longo do dia (scripts/ceu.gd).
global uniform vec3 sol_dir;
global uniform vec3 sol_cor;
global uniform vec3 ceu_cor;
global uniform vec3 chao_cor;
global uniform float sombras; // 0 na qualidade baixa (scripts/qualidade.gd)

// Cor escolhida em sRGB para a conta de luz, com a mesma curva do jogo web.
vec3 linear(vec3 c) {
	return c * c * (0.35 + 0.65 * c);
}

// Luz ambiente: vem do céu por cima e do chão por baixo.
vec3 ambiente(vec3 n) {
	return mix(chao_cor, ceu_cor, n.y * 0.5 + 0.5);
}

// O Godot roda em Vulkan (Forward+) e, sem Vulkan, cai para OpenGL (Compatibility), onde
// OUTPUT_IS_SRGB é verdadeiro e duas coisas mudam. As funções abaixo igualam o resultado.
// 1. ALBEDO e EMISSION têm de sair em sRGB.
vec3 saida(vec3 c, bool srgb) {
	return srgb ? 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055 * step(vec3(0.0001), c) : c;
}

// 2. O sol com sombra é somado ao ambiente depois da conversão para sRGB, o que clarearia demais.
//    Sem sombra ele entra na mesma conta do ambiente, e não há o que corrigir.
//    Devolve a luz que, somada desse jeito, dá o mesmo que a soma linear de "amb" e "sol".
vec3 soma_sol(vec3 sol, vec3 amb, bool srgb) {
	const vec3 g = vec3(1.0 / 2.4);
	return srgb && sombras > 0.5 ? pow(max(pow(amb + sol, g) - pow(amb, g), vec3(0.0)), vec3(2.4)) : sol;
}
