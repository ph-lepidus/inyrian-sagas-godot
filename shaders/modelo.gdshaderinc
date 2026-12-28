#include "comum.gdshaderinc"
#include "nevoa.gdshaderinc"

// Um só shader para tropas, construções e cenário. O formato dos vértices está explicado em
// ferramentas/exportar_do_jogo_web.js: COLOR.a = material / 3; UV e UV2 = pivô e parte animada.
// Partes: 1/2 pernas, 3/4 braços, 5 cabeça, 6/7 asas, 8 cauda ou capa, 9 giro, 10 flutua, 12 roda.
instance uniform vec3 cor_time = vec3(1.0);
// x: fase do passo, em radianos; y: quanto está andando, de 0 a 1; z: andamento do golpe, de 0 a 1;
// w: defasagem, para as tropas não respirarem todas juntas.
instance uniform vec4 movimento = vec4(0.0);
// x: estilo do golpe (0 arma, 1 arco, 2 magia, 3 mordida, 4 máquina, 5 imóvel, 6 duas armas, 7 lança);
// y: clarão de quem apanhou; z: queda, de 0 a 1.
instance uniform vec3 estado = vec3(5.0, 0.0, 0.0);

#ifdef EM_OBRA
instance uniform float altura_da_obra = 99.0; // o que passa disto ainda não foi erguido
varying float alto;
#endif
varying vec3 mundo;
varying vec3 normal_mundo;
varying flat float material;
varying float claro; // quanto a névoa deixa ver, para a luz

mat3 gira_x(float a) { float c = cos(a), s = sin(a); return mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c, s), vec3(0.0, -s, c)); }
mat3 gira_y(float a) { float c = cos(a), s = sin(a); return mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c)); }
mat3 gira_z(float a) { float c = cos(a), s = sin(a); return mat3(vec3(c, s, 0.0), vec3(-s, c, 0.0), vec3(0.0, 0.0, 1.0)); }

void vertex() {
#ifdef EM_OBRA
	alto = VERTEX.y;
#endif
	int parte = int(UV2.y + 0.5);
	int estilo = int(estado.x + 0.5);
	vec3 pivo = vec3(UV, UV2.x);
	float passo = movimento.x, andando = movimento.y, golpe = movimento.z, defasagem = movimento.w;
	float s = sin(passo) * andando;
	float ar = sin(TIME * 2.1 + defasagem);
	float arma = 0.0; // recua, desce de uma vez e volta
	float gesto = 0.0; // sobe, segura e volta
	if (golpe > 0.0) {
		arma = golpe < 0.4 ? mix(0.0, -1.7, smoothstep(0.0, 0.4, golpe)) : golpe < 0.58 ? mix(-1.7, 1.0, (golpe - 0.4) / 0.18) : mix(1.0, 0.0, smoothstep(0.58, 1.0, golpe));
		gesto = smoothstep(0.0, 0.3, golpe) * (1.0 - smoothstep(0.7, 1.0, golpe));
	}
	mat3 r = mat3(1.0);
	if (parte == 1) r = gira_x(s * 0.75);
	else if (parte == 2) r = gira_x(-s * 0.75);
	else if (parte == 3) {
		float a = -s * 0.5 + ar * 0.03;
		if (estilo == 1) a -= gesto * 0.55;
		if (estilo == 2) a -= gesto * 1.3;
		if (estilo == 6) a += arma * 0.8;
		r = gira_x(a);
	} else if (parte == 4) {
		float a = s * 0.5 - ar * 0.03;
		if (estilo == 0 || estilo == 4 || estilo == 6) a += arma;
		if (estilo == 1) { a -= gesto * 0.5; VERTEX.z -= gesto * 0.12; }
		if (estilo == 2) a -= gesto * 1.2;
		if (estilo == 7) { a -= gesto * 0.3; VERTEX.z += gesto * 0.5; }
		r = gira_x(a);
	} else if (parte == 5) r = gira_y(sin(TIME * 0.6 + defasagem * 3.0) * 0.22 * (1.0 - andando)) * gira_x(estilo == 3 ? -gesto * 0.4 : 0.0);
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
	if (estilo != 5) {
		if (parte != 1 && parte != 2 && parte != 12) VERTEX.y += abs(cos(passo)) * 0.06 * andando + ar * 0.012 * VERTEX.y;
		if (estilo == 3) VERTEX.z += gesto * 0.35;
		else if (golpe > 0.0 && parte != 1 && parte != 2) VERTEX.z += arma * 0.12 * max(0.0, VERTEX.y - 0.7); // o corpo acompanha
	}
	if (estado.z > 0.0) { // cai de costas
		float q = min(1.0, estado.z * 1.15);
		q *= q;
		mat3 queda = gira_x(-q * 1.45);
		VERTEX = queda * VERTEX + vec3(0.0, q * 0.18, 0.0);
		NORMAL = queda * NORMAL;
	}
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_mundo = MODEL_NORMAL_MATRIX * NORMAL;
	material = COLOR.a * 3.0;
}

void fragment() {
#ifdef EM_OBRA
	if (alto > altura_da_obra) discard;
#endif
	int m = int(material + 0.5);
	float f = a_vista(mundo.xz);
	claro = f;
	vec3 c = sob_nevoa(linear(m == 1 ? cor_time * (0.55 + 0.6 * COLOR.r) : COLOR.rgb), f);
	vec3 n = normalize(normal_mundo);
	float clarao = clamp(estado.y, 0.0, 1.0) * 0.42;
	float borda = pow(1.0 - max(0.0, dot(n, normalize(CAMERA_POSITION_WORLD - mundo))), 3.0);
	NORMAL = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	if (m == 2) {
		ALBEDO = vec3(0.0);
		EMISSION = saida(c * (1.5 + 0.35 * sin(TIME * 3.0 + mundo.x * 2.0)), OUTPUT_IS_SRGB);
	} else {
		ALBEDO = saida(c * (1.0 - clarao), OUTPUT_IS_SRGB);
		EMISSION = saida(mix(c * ambiente(n) + sob_nevoa(ceu_cor, f) * borda * (m == 3 ? 0.51 : 0.16), vec3(1.3, 1.05, 0.85), clarao), OUTPUT_IS_SRGB);
	}
#ifdef EM_OBRA
	if (alto > altura_da_obra - 0.09) EMISSION += saida(sob_nevoa(vec3(1.2, 0.8, 0.3), f), OUTPUT_IS_SRGB);
#endif
}

void light() {
	vec3 l = LIGHT_COLOR / PI * ATTENUATION;
	DIFFUSE_LIGHT += soma_sol(l * max(0.0, dot(NORMAL, LIGHT)), ambiente(normalize(normal_mundo)), OUTPUT_IS_SRGB);
	SPECULAR_LIGHT += (material > 2.5 ? smoothstep(0.4, 1.0, claro) : 0.0) * l * pow(max(0.0, dot(NORMAL, normalize(VIEW + LIGHT))), 24.0) * 0.8;
}
