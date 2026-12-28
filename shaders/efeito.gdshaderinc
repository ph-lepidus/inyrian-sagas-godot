// Partículas, marcas no chão e barras de vida, numa malha só. A partícula é escrita uma vez, ao
// nascer, e daí em diante a conta é toda daqui. Como não há peça sólida para girar, a matriz de
// cada instância carrega os dados (scripts/efeitos.gd):
//   coluna 0: velocidade, ou o outro extremo do feixe a partir da posição
//   coluna 1: gravidade, tamanho ao nascer, tamanho ao morrer
//   coluna 2: duração (0 = não some), instante em que nasceu, rotação
//   coluna 3: posição
// INSTANCE_CUSTOM: forma, soma (1 clareia o fundo, 0 cobre), orientação, valor livre.
#include "comum.gdshaderinc"

uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform float agora = 0.0;

varying vec2 q;
varying vec4 cor;
varying flat vec3 tipo; // forma, soma, valor

void vertex() {
	vec3 vel = MODEL_MATRIX[0].xyz, tam = MODEL_MATRIX[1].xyz, vida = MODEL_MATRIX[2].xyz, p = MODEL_MATRIX[3].xyz;
	int forma = int(INSTANCE_CUSTOM.x + 0.5), orienta = int(INSTANCE_CUSTOM.z + 0.5);
	tipo = vec3(INSTANCE_CUSTOM.xy, INSTANCE_CUSTOM.w);
	q = VERTEX.xy;
	cor = COLOR;
	float s = tam.y, idade = agora - vida.y, parte = 0.0;
	if (vida.x > 0.0) {
		parte = clamp(idade / vida.x, 0.0, 1.0);
		s = mix(tam.y, tam.z, 1.0 - (1.0 - parte) * (1.0 - parte));
		cor.a *= forma == 1 ? min(1.0, parte * 6.0) * (1.0 - parte) : 1.0 - parte * parte;
		if (orienta != 2) p += vel * idade - vec3(0.0, tam.x * idade * idade * 0.5, 0.0);
	}
	vec2 r = mat2(vec2(cos(vida.z), sin(vida.z)), vec2(-sin(vida.z), cos(vida.z))) * q;
	vec3 dir = INV_VIEW_MATRIX[0].xyz, cima = INV_VIEW_MATRIX[1].xyz;
	if (orienta == 0) p += (dir * r.x + cima * r.y) * s; // de frente para a tela
	else if (orienta == 1) p += vec3(r.x, 0.0, r.y) * s; // deitada no chão
	else if (orienta == 2) p += vel * (q.y * 0.5 + 0.5) + normalize(cross(vel, CAMERA_POSITION_WORLD - p)) * q.x * s; // feixe
	else if (orienta == 4) p += normalize(vel) * q.y * s * 8.0 + normalize(cross(vel, CAMERA_POSITION_WORLD - p)) * q.x * s; // risco no sentido do voo
	else p += dir * q.x * s + cima * q.y * tam.z; // barra: largura e altura
	if (vida.x > 0.0 && (idade < 0.0 || idade >= vida.x)) p = vec3(0.0, -1000.0, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

void fragment() {
	int forma = int(tipo.x + 0.5);
	float r = length(q), a = 0.0;
	vec3 k = cor.rgb;
	if (forma == 0) { a = max(0.0, 1.0 - r); a *= a; } // brilho
	else if (forma == 1) { float n = texture(ruido, q * 0.22 + tipo.z).r; a = (1.0 - smoothstep(0.35, 1.0, r + (n - 0.5) * 0.9)) * 0.8; k *= 0.7 + 0.6 * n; } // fumaça
	else if (forma == 2) { float s = max(0.0, 1.0 - abs(q.x) * abs(q.y) * 18.0 - r); a = s * s * 1.5; } // estrela
	else if (forma == 3) a = 1.0 - smoothstep(0.0, 0.14, abs(r - 0.86)); // onda
	else if (forma == 5) { float w = 1.0 - abs(q.x); a = w * w; k = mix(k, vec3(1.0), w * w * w * 0.7); } // feixe
	else if (forma == 6) { // barra de vida
		float f = q.x * 0.5 + 0.5;
		k = abs(q.y) > 0.78 || abs(q.x) > 0.97 ? vec3(0.02) : f > tipo.z ? vec3(0.1, 0.08, 0.08) : k * (0.75 + 0.45 * (q.y * 0.5 + 0.5));
		a = 1.0;
	}
	else if (forma == 7) a = 1.0; // lasca
	else if (forma == 8) a = (1.0 - smoothstep(0.02, 0.1, abs(r - 0.88))) * (0.75 + 0.25 * sin(atan(q.y, q.x) * 8.0 + agora * 2.0)); // seleção
	else if (forma == 11) a = 1.0 - smoothstep(0.8, 1.0, abs(q.x) * 1.6 + abs(q.y)); // caco de gelo
	else if (forma == 12) a = (1.0 - smoothstep(0.15, 1.0, r)) * 0.55; // clarão no chão
	a = clamp(a * cor.a, 0.0, 1.0);
	// As cores já vêm em sRGB, como na tela.
	vec3 c = pow(k, vec3(2.2)) * a;
	ALBEDO = OUTPUT_IS_SRGB ? k * a : c;
	ALPHA = a * (1.0 - tipo.y); // com alfa zero, a cor só se soma ao fundo
}
