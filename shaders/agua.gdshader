shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "comum.gdshaderinc"
#include "nevoa.gdshaderinc"

uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D alturas : filter_linear, repeat_disable; // altura do chão no meio de cada casa
uniform float lado = 128.0;
uniform vec3 rasa;
uniform vec3 funda;
uniform bool lava = false;

varying vec3 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = mundo.y - texture(alturas, mundo.xz / lado).r;
	if (d < -0.02) {
		discard;
	}
	vec2 q = mundo.xz;
	vec4 a = texture(ruido, q * 0.07 + vec2(TIME * 0.012, TIME * 0.008));
	vec4 b = texture(ruido, q * 0.16 - vec2(TIME * 0.02, -TIME * 0.013));
	float prof = smoothstep(0.0, 1.3, d);
	float f = a_vista(q);
	if (lava) {
		float crosta = smoothstep(0.42, 0.62, a.r * 0.6 + b.b * 0.5);
		ALBEDO = saida(sob_nevoa(mix(vec3(2.6, 0.75, 0.1), vec3(0.09, 0.03, 0.03), crosta) + vec3(1.6, 0.5, 0.05) * (1.0 - smoothstep(0.0, 0.35, d)), f), OUTPUT_IS_SRGB);
		ALPHA = 1.0;
	} else {
		vec3 n = normalize(vec3((a.r + b.g - 1.0) * 0.55, 1.0, (a.g + b.r - 1.0) * 0.55));
		vec3 v = normalize(CAMERA_POSITION_WORLD - mundo);
		vec3 c = mix(linear(rasa), linear(funda), prof) * (ceu_cor + sol_cor * 0.6);
		c += ceu_cor * pow(1.0 - max(0.0, dot(n, v)), 4.0) * 0.9;
		c += sol_cor * pow(max(0.0, dot(n, normalize(v + sol_dir))), 140.0) * 1.6;
		float espuma = 1.0 - smoothstep(0.0, 0.34, d + (b.r - 0.5) * 0.35 + 0.08 * sin(TIME * 1.3 + q.x * 0.8 + q.y * 0.6));
		ALBEDO = saida(sob_nevoa(mix(c, vec3(0.9, 0.95, 1.0) * (ceu_cor + sol_cor * 0.7), espuma * 0.55), f), OUTPUT_IS_SRGB);
		ALPHA = max(mix(0.6, 0.96, prof), espuma * 0.7); // mais que no jogo web, que mistura em sRGB
	}
}
