shader_type spatial;
render_mode ambient_light_disabled;
// Construção sendo erguida. Fica à parte porque "discard" custa desempenho em tudo que usa o shader.
#define EM_OBRA
#include "modelo.gdshaderinc"
