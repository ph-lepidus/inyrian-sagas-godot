shader_type spatial;
render_mode ambient_light_disabled;
#include "comum.gdshaderinc"

// Um só shader para tropas, construções e cenário. O formato dos vértices está explicado em
// ferramentas/exportar_do_jogo_web.js: COLOR.a = material / 3; UV e UV2 = pivô e parte animada.
// Partes: 1/2 pernas, 3/4 braços, 5 cabeça, 6/7 asas, 8 cauda ou capa, 9 giro, 10 flutua, 12 roda.
instance uniform vec3 cor_time = vec3(1.0);
instance uniform float defasagem = 0.0; // para as tropas não respirarem todas juntas
instance uniform float passo = 0.0; // fase do passo, em radianos
instance uniform float andando = 0.0; // 0 parado, 1 andando
instance uniform bool imovel = false; // construções e cenário: sem respiração

varying vec3 mundo;
varying vec3 normal_mundo;
varying flat float material;

mat3 gira_x(float a) { float c = cos(a), s = sin(a); return mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c, s), vec3(0.0, -s, c)); }
mat3 gira_y(float a) { float c = cos(a), s = sin(a); return mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c)); }
mat3 gira_z(float a) { float c = cos(a), s = sin(a); return mat3(vec3(c, s, 0.0), vec3(-s, c, 0.0), vec3(0.0, 0.0, 1.0)); }

void vertex() {
	int parte = int(UV2.y + 0.5);
	vec3 pivo = vec3(UV, UV2.x);
	float s = sin(passo) * andando;
	float ar = sin(TIME * 2.1 + defasagem);
	mat3 r = mat3(1.0);
	if (parte == 1) r = gira_x(s * 0.75);
	else if (parte == 2) r = gira_x(-s * 0.75);
	else if (parte == 3) r = gira_x(-s * 0.5 + ar * 0.03);
	else if (parte == 4) r = gira_x(s * 0.5 - ar * 0.03);
	else if (parte == 5) r = gira_y(sin(TIME * 0.6 + defasagem * 3.0) * 0.22 * (1.0 - andando));
	else if (parte == 6) r = gira_z(sin(TIME * 7.0 + defasagem) * 0.55 + 0.1);
	else if (parte == 7) r = gira_z(-sin(TIME * 7.0 + defasagem) * 0.55 - 0.1);
	else if (parte == 8) r = gira_y(sin(TIME * 3.0 + defasagem) * 0.28) * gira_x(s * 0.12);
	else if (parte == 9) r = gira_y(TIME * 0.9 + defasagem);
	else if (parte == 10) VERTEX.y += sin(TIME * 1.7 + defasagem) * 0.12;
	else if (parte == 12) r = gira_x(passo * 0.8);
	if (parte != 0 && parte != 10) {
		VERTEX = r * (VERTEX - pivo) + pivo;
		NORMAL = r * NORMAL;
	}
	if (!imovel && parte != 1 && parte != 2 && parte != 12) {
		VERTEX.y += abs(cos(passo)) * 0.06 * andando + ar * 0.012 * VERTEX.y;
	}
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_mundo = MODEL_NORMAL_MATRIX * NORMAL;
	material = COLOR.a * 3.0;
}

void fragment() {
	int m = int(material + 0.5);
	vec3 c = linear(m == 1 ? cor_time * (0.55 + 0.6 * COLOR.r) : COLOR.rgb);
	vec3 n = normalize(normal_mundo);
	float borda = pow(1.0 - max(0.0, dot(n, normalize(CAMERA_POSITION_WORLD - mundo))), 3.0);
	NORMAL = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	if (m == 2) {
		ALBEDO = vec3(0.0);
		EMISSION = saida(c * (1.5 + 0.35 * sin(TIME * 3.0 + mundo.x * 2.0)), OUTPUT_IS_SRGB);
	} else {
		ALBEDO = saida(c, OUTPUT_IS_SRGB);
		EMISSION = saida(c * ambiente(n) + ceu_cor * borda * (m == 3 ? 0.51 : 0.16), OUTPUT_IS_SRGB);
	}
}

void light() {
	vec3 l = LIGHT_COLOR / PI * ATTENUATION;
	DIFFUSE_LIGHT += soma_sol(l * max(0.0, dot(NORMAL, LIGHT)), ambiente(normalize(normal_mundo)), OUTPUT_IS_SRGB);
	SPECULAR_LIGHT += (material > 2.5 ? 1.0 : 0.0) * l * pow(max(0.0, dot(NORMAL, normalize(VIEW + LIGHT))), 24.0) * 0.8;
}
