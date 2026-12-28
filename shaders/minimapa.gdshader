shader_type canvas_item;
#include "nevoa.gdshaderinc"

// O relevo do minimapa com a névoa por cima.
void fragment() {
	COLOR.rgb *= mix(0.05, 0.52, clamp(a_vista(UV * 128.0) * 2.0, 0.0, 1.0)) + 0.48 * clamp(a_vista(UV * 128.0) * 2.0 - 1.0, 0.0, 1.0);
}
