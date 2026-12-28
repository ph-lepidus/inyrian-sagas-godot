shader_type spatial;
render_mode ambient_light_disabled;
#include "comum.gdshaderinc"
#include "nevoa.gdshaderinc"

uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 cores[7]; // grama 1, grama 2, estrada, rocha, praia, chão de floresta, neve

varying vec3 mundo;
varying vec3 normal_mundo;

void vertex() {
	// UV = (estrada, floresta)
	mundo = VERTEX;
	normal_mundo = NORMAL;
}

void fragment() {
	vec3 n = normalize(normal_mundo);
	vec4 a = texture(ruido, mundo.xz * 0.031);
	vec4 b = texture(ruido, mundo.xz * 0.13);
	vec4 c = texture(ruido, mundo.xz * 0.55);
	float k = a.r * 0.5 + b.g * 0.35 + c.b * 0.15;
	vec3 g = mix(linear(cores[0]), linear(cores[1]), smoothstep(0.36, 0.62, k)) * (0.82 + 0.36 * c.r);

	float estrada = smoothstep(0.3, 0.62, UV.x + (b.r - 0.5) * 0.55 + (c.g - 0.5) * 0.35);
	g = mix(g, linear(cores[2]) * (0.72 + 0.5 * c.r) * (0.85 + 0.3 * b.b), estrada);
	float floresta = smoothstep(0.25, 0.75, UV.y + (b.b - 0.5) * 0.5);
	g = mix(g, linear(cores[5]) * (0.65 + 0.7 * c.g), floresta * 0.85);
	float rocha = smoothstep(0.16, 0.34, 1.0 - n.y + (c.r - 0.5) * 0.14 + (b.g - 0.5) * 0.08);
	g = mix(g, linear(cores[3]) * (0.5 + 0.8 * texture(ruido, vec2(mundo.x + mundo.z, mundo.y * 2.2) * 0.12).r) * (0.75 + 0.5 * c.b), rocha);
	float praia = 1.0 - smoothstep(-0.12, 0.32, mundo.y + (b.r - 0.5) * 0.3);
	g = mix(g, linear(cores[4]) * (0.8 + 0.35 * c.r), praia);
	float neve = smoothstep(3.2, 5.2, mundo.y + (b.g - 0.5) * 2.0) * smoothstep(0.5, 0.75, n.y);
	g = mix(g, linear(cores[6]) * (0.8 + 0.3 * c.g), neve);

	g = sob_nevoa(g, a_vista(mundo.xz));
	n = normalize(n + vec3(b.r - 0.5, 0.0, b.g - 0.5) * 0.28 + vec3(c.g - 0.5, 0.0, c.b - 0.5) * 0.25);
	NORMAL = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	ALBEDO = saida(g, OUTPUT_IS_SRGB);
	EMISSION = saida(g * ambiente(n), OUTPUT_IS_SRGB);
}

void light() {
	vec3 sol = LIGHT_COLOR / PI * ATTENUATION * max(0.0, dot(NORMAL, LIGHT));
	DIFFUSE_LIGHT += soma_sol(sol, ambiente((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), OUTPUT_IS_SRGB);
}
