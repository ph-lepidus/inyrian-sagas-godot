class_name Qualidade
## Quanto a placa de vídeo trabalha: sombras, contornos suaves e, no Vulkan, a resolução do mapa. A interface é
## sempre desenhada na resolução da tela.

const NIVEIS := ["QUALIDADE_ALTA", "QUALIDADE_MEDIA", "QUALIDADE_BAIXA"]


static func aplicar(tela: Viewport, sol: DirectionalLight3D) -> void:
	var n: int = Preferencias.ler("qualidade")
	tela.msaa_3d = [Viewport.MSAA_4X, Viewport.MSAA_2X, Viewport.MSAA_DISABLED][n]
	# No OpenGL, o Godot corta as cores claras quando a resolução do mapa é menor que a da tela.
	var vulkan := RenderingServer.get_current_rendering_method() != "gl_compatibility"
	tela.scaling_3d_scale = 0.75 if n == 2 and vulkan else 1.0
	sol.shadow_enabled = n < 2
	RenderingServer.global_shader_parameter_set("sombras", 1.0 if n < 2 else 0.0)
	sol.shadow_bias = [0.06, 0.12, 0.12][n] # pontos de sombra maiores riscariam as paredes
	sol.shadow_normal_bias = [1.0, 2.0, 2.0][n]
	RenderingServer.directional_shadow_atlas_set_size([4096, 2048, 1024][n], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_HARD][n])
