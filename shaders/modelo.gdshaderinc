#include "comum.gdshaderinc"
#include "nevoa.gdshaderinc"

// Um só shader para tropas, construções e cenário. O formato dos vértices está explicado em
// ferramentas/exportar_do_jogo_web.js: COLOR.a = material / 3; UV e UV2 = pivô e parte animada.
// Com PINTADO, o modelo tem ossos e textura, e vem de ferramentas/converter_modelos.mjs.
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
#ifdef PINTADO
uniform sampler2D cor_pintada : filter_linear_mipmap, repeat_disable;
uniform sampler2D mascara : filter_linear_mipmap, repeat_disable; // r: cor do time, g: brilha sozinho, b: metal
uniform sampler2D ossos : filter_linear, repeat_disable; // três linhas por osso, uma coluna por quadro
uniform vec4 parado_e_andando; // de cada clipe, o primeiro quadro e quantos são
uniform vec2 atacando;
uniform bool articulado = false;
#endif
varying float metal;
varying flat float material;
varying float claro; // quanto a névoa deixa ver, para a luz

mat3 gira_x(float a) { float c = cos(a), s = sin(a); return mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c, s), vec3(0.0, -s, c)); }
mat3 gira_y(float a) { float c = cos(a), s = sin(a); return mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c)); }
mat3 gira_z(float a) { float c = cos(a), s = sin(a); return mat3(vec3(c, s, 0.0), vec3(-s, c, 0.0), vec3(0.0, 0.0, 1.0)); }

#ifdef PINTADO
// Matriz de um osso num quadro, em três linhas (mat4, com a última sem uso).
mat4 quadro(int osso, float x) {
	ivec2 t = textureSize(ossos, 0);
	float u = (x + 0.5) / float(t.x), v = float(osso * 3) + 0.5, d = 1.0 / float(t.y);
	return mat4(textureLod(ossos, vec2(u, v * d), 0.0), textureLod(ossos, vec2(u, (v + 1.0) * d), 0.0), textureLod(ossos, vec2(u, (v + 2.0) * d), 0.0), vec4(0.0));
}

// Parado, andando e atacando, misturados. O passo é um pouco mais rápido que o dos modelos antigos,
// porque as pernas destes abrem menos.
mat4 pose(int osso, float agora, vec4 mov) {
	mat4 m = quadro(osso, parado_e_andando.x + fract(agora * 0.5 + mov.w) * parado_e_andando.y);
	if (mov.y > 0.01) m = m * (1.0 - mov.y) + quadro(osso, parado_e_andando.z + fract(mov.x * 1.25 / TAU) * parado_e_andando.w) * mov.y;
	float g = smoothstep(0.0, 0.1, mov.z) * (1.0 - smoothstep(0.9, 1.0, mov.z));
	if (g > 0.0) m = m * (1.0 - g) + quadro(osso, atacando.x + mov.z * atacando.y) * g;
	return m;
}
#endif

void vertex() {
#ifdef EM_OBRA
	alto = VERTEX.y;
#endif
#ifdef PINTADO
	if (articulado) {
		mat4 m = pose(int(COLOR.r * 255.0 + 0.5), TIME, movimento);
		if (COLOR.b > 0.01) m = m * (1.0 - COLOR.b) + pose(int(COLOR.g * 255.0 + 0.5), TIME, movimento) * COLOR.b;
		VERTEX = (vec4(VERTEX, 1.0) * m).xyz;
		NORMAL = (vec4(NORMAL, 0.0) * m).xyz;
	}
#else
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
#endif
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
	float f = a_vista(mundo.xz);
	claro = f;
#ifdef PINTADO
	vec3 materiais = texture(mascara, UV).rgb;
	vec3 tinta = texture(cor_pintada, UV).rgb;
	tinta *= mix(vec3(1.0), cor_time * 1.15, materiais.r);
	float luz = materiais.g;
	metal = materiais.b;
#else
	int m = int(material + 0.5);
	vec3 tinta = m == 1 ? cor_time * (0.55 + 0.6 * COLOR.r) : COLOR.rgb;
	float luz = m == 2 ? 1.0 : 0.0;
	metal = m == 3 ? 1.0 : 0.0;
#endif
	vec3 c = sob_nevoa(linear(tinta), f);
	vec3 n = normalize(normal_mundo);
	float clarao = clamp(estado.y, 0.0, 1.0) * 0.42;
	float borda = pow(1.0 - max(0.0, dot(n, normalize(CAMERA_POSITION_WORLD - mundo))), 3.0);
	NORMAL = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	ALBEDO = saida(c * (1.0 - clarao) * (1.0 - luz), OUTPUT_IS_SRGB);
	vec3 iluminado = mix(c * ambiente(n) + sob_nevoa(ceu_cor, f) * borda * mix(0.16, 0.51, metal), vec3(1.3, 1.05, 0.85), clarao);
	EMISSION = saida(mix(iluminado, c * (1.5 + 0.35 * sin(TIME * 3.0 + mundo.x * 2.0)), luz), OUTPUT_IS_SRGB);
#ifdef EM_OBRA
	if (alto > altura_da_obra - 0.09) EMISSION += saida(sob_nevoa(vec3(1.2, 0.8, 0.3), f), OUTPUT_IS_SRGB);
#endif
}

void light() {
	vec3 l = LIGHT_COLOR / PI * ATTENUATION;
	DIFFUSE_LIGHT += soma_sol(l * max(0.0, dot(NORMAL, LIGHT)), ambiente(normalize(normal_mundo)), OUTPUT_IS_SRGB);
	SPECULAR_LIGHT += metal * smoothstep(0.4, 1.0, claro) * l * pow(max(0.0, dot(NORMAL, normalize(VIEW + LIGHT))), 24.0) * 0.8;
}
