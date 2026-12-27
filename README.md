# Inyrian Sagas em Godot

Versão do jogo *Inyrian Sagas* para Windows e Linux, feita no [Godot 4.8](https://godotengine.org/). O jogo web, em [inyrian-sagas](https://github.com/ph-lepidus/inyrian-sagas), serve de referência.

O trabalho anda por etapas, e cada uma só começa depois que a anterior é testada e aprovada.

1. **Mapa:** terreno, câmera e os primeiros modelos (esta etapa)
2. **Tropas de Varograd:** seleção, movimento e combate
3. **Economia:** trabalhadores, recursos e construções
4. **Partida completa:** IA inimiga, vitória e derrota

## O que há na etapa 1

- Mapas gerados por número, com as mesmas contas do jogo web: o mesmo número dá o mesmo mapa nos dois.
- As quatro paisagens, com água, lava, sombras e o ciclo de dia e noite de 8 minutos.
- As tropas e construções de Varograd paradas na base, só para conferir os modelos.
- Minimapa e textos em inglês, português do Brasil e espanhol.

## Controles

| Ação | Comando |
| --- | --- |
| Mover a câmera | Setas, borda da tela ou clique no minimapa |
| Arrastar o mapa | Botão do meio do mouse |
| Aproximar e afastar | Roda do mouse |
| Voltar à base | Espaço |
| Tela cheia | F11 |

## Abrir o projeto

Baixe o Godot 4.8, importe `project.godot` e aperte F5. Para gerar os executáveis, use Projeto > Exportar, ou:

```sh
mkdir -p builds/linux builds/windows
godot --headless --path . --export-release Linux
godot --headless --path . --export-release Windows
```

O jogo usa Vulkan (Forward+). Sem Vulkan, o Godot passa sozinho para OpenGL, e os shaders tratam os dois casos. Para forçar o OpenGL, abra com `--rendering-method gl_compatibility`.

## Pastas

- `scripts/`: o código. `gerador_mapa.gd` faz as contas do mapa e `mapa.gd` monta a cena.
- `shaders/` e `materiais/`: chão, água e modelos.
- `modelos/` e `texturas/`: gerados do jogo web por `node ferramentas/exportar_do_jogo_web.js`.
- `textos/textos.csv`: todos os textos, nos três idiomas.
- `testes/`: comparação dos mapas com o jogo web, controles simulados e fotos da cena. O modo de usar está no começo de cada arquivo.
