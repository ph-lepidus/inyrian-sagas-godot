class_name Paisagens
## As quatro paisagens do jogo. As cores são as de MAPS, em data.js, do jogo web.

const LISTA: Array[Dictionary] = [
	{ # Vale de Varograd
		cores = [0x4f7a2a, 0x7d9a3a, 0x8a6a42, 0x857c72, 0xb8a272, 0x3f5a24, 0xd8d8d0],
		agua_rasa = 0x5aa8a8, agua_funda = 0x1a4a66, lava = false,
		neblina = Vector3(.62, .72, .8), sol = Vector3(1.75, 1.5, 1.12), ceu = Vector3(.5, .58, .72), chao = Vector3(.26, .24, .17),
	},
	{ # Bosque de Nymirel
		cores = [0x2f3f6a, 0x47598a, 0x5a4a6a, 0x4a4668, 0x6a6a9a, 0x2a2452, 0x9a9ad0],
		agua_rasa = 0x5ad0e8, agua_funda = 0x1a2a6a, lava = false,
		neblina = Vector3(.2, .22, .42), sol = Vector3(1.05, 1.05, 1.5), ceu = Vector3(.46, .46, .82), chao = Vector3(.2, .16, .28),
	},
	{ # Cinzas de Kharg
		cores = [0x7a4a32, 0x9a6440, 0x4a342c, 0x54423e, 0x2c2020, 0x4a2a20, 0x3a302e],
		agua_rasa = 0xff7a1a, agua_funda = 0x3a0f0a, lava = true,
		neblina = Vector3(.52, .32, .22), sol = Vector3(1.75, 1.25, .85), ceu = Vector3(.52, .42, .44), chao = Vector3(.32, .18, .13),
	},
	{ # Inverno de Zimograd
		cores = [0xc9d6e2, 0xe6eef5, 0x9a8c7c, 0x7c8798, 0xb4cbdc, 0xaebfcc, 0xffffff],
		agua_rasa = 0x9ad4e8, agua_funda = 0x2a5a80, lava = false,
		neblina = Vector3(.78, .85, .93), sol = Vector3(1.3, 1.22, 1.1), ceu = Vector3(.55, .64, .82), chao = Vector3(.34, .37, .44),
	},
]


static func rgb(h: int) -> Vector3:
	return Vector3((h >> 16) & 255, (h >> 8) & 255, h & 255) / 255.0
