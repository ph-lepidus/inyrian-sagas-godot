shader_type spatial;
render_mode unshaded, cull_front, fog_disabled, shadows_disabled, depth_draw_never;
// Céu pintado do menu: degradê, nuvens redondas em dois tons e, no bosque, estrelas.
#include "comum.gdshaderinc"
uniform vec3 alto : source_color;
uniform vec3 baixo : source_color;
uniform vec3 nuvem : source_color;
uniform vec3 sombra_da_nuvem : source_color;
uniform float nuvens = 0.5; // quanto do céu elas tomam
uniform float estrelas = 0.0;
varying vec3 dir;

void vertex() { dir = VERTEX; }

float sorte(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float ruido(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(sorte(i), sorte(i + vec2(1, 0)), f.x), mix(sorte(i + vec2(0, 1)), sorte(i + vec2(1, 1)), f.x), f.y);
}

float fofo(vec2 p) {
	return ruido(p) * 0.55 + ruido(p * 2.1 + 7.0) * 0.29 + ruido(p * 4.3 + 3.0) * 0.16;
}

void fragment() {
	vec3 d = normalize(dir);
	float h = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(baixo, alto, smoothstep(0.02, 0.55, h));
	if (estrelas > 0.0) {
		vec2 q = vec2(atan(d.x, d.z) * 26.0, d.y * 30.0);
		vec2 casa = floor(q);
		float s = sorte(casa);
		vec2 meio = vec2(sorte(casa + 3.1), sorte(casa + 9.7)) * 0.6 + 0.2;
		vec2 perto = abs(fract(q) - meio);
		float brilho = smoothstep(0.17, 0.0, perto.x + perto.y) * step(0.72, s) * (0.6 + 0.4 * sin(TIME * (1.0 + s) + s * 60.0));
		c += brilho * estrelas * smoothstep(0.05, 0.3, h);
	}
	vec2 p = d.xz / (h + 0.22) * 1.5 + vec2(TIME * 0.012, 0.0);
	float n = fofo(p);
	float corpo = smoothstep(1.0 - nuvens, 1.06 - nuvens, n);
	float luz = smoothstep(-0.02, 0.1, n - fofo(p + vec2(-0.1, 0.16)) + 0.03);
	c = mix(c, mix(sombra_da_nuvem, nuvem, luz), corpo * smoothstep(0.03, 0.14, h));
	ALBEDO = saida(c, OUTPUT_IS_SRGB);
}
