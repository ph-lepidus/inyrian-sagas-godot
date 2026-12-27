# Inyrian Sagas em Godot

Versão do jogo *Inyrian Sagas* para Windows e Linux, feita no [Godot 4.8](https://godotengine.org/). O jogo web, em [inyrian-sagas](https://github.com/ph-lepidus/inyrian-sagas), serve de referência.

O trabalho anda por etapas, e cada uma só começa depois que a anterior é testada e aprovada.

1. **Mapa:** terreno, câmera e os primeiros modelos (aprovada)
2. **Tropas de Varograd:** seleção, movimento e combate (esta etapa)
3. **Economia:** trabalhadores, recursos e construções
4. **Partida completa:** IA inimiga, vitória e derrota

## O que há na etapa 2

- As 11 tropas de Varograd e aliados andam, desviam de obstáculos, lutam e usam as habilidades automáticas, com os mesmos números do jogo web.
- Seleção, grupos, fila de ordens, painel com retrato e números, e ordens pelo minimapa.
- Animações de golpe e de queda, projéteis, faíscas, fumaça, gelo e cura.
- Um campo de provas: seu exército perto da base e uma tropa rival, em vermelho, junto da mina do meio mais próxima. Os botões **Reforços** e **Ataque inimigo** põem mais tropas na luta.
- As construções ainda são só cenário e obstáculo.

## Controles

| Ação | Comando |
| --- | --- |
| Selecionar | Clique, ou arraste um retângulo. Shift soma à seleção |
| Selecionar o tipo todo à vista | Dois cliques, ou Ctrl + clique |
| Selecionar todo o exército | A tecla à esquerda do 1 |
| Mover, atacar ou seguir | Botão direito, no mapa ou no minimapa |
| Avançar atacando | A e clique |
| Parar / manter posição | S / D |
| Patrulhar | F e clique |
| Enfileirar ordens | Shift com qualquer ordem |
| Guardar grupo | Alt, Shift ou Ctrl + 1 a 9, ou o botão + |
| Chamar grupo | 1 a 9; duas vezes leva a câmera |
| Mostrar todas as barras de vida | Alt |
| Cancelar | Esc |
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
- `scripts/sim/`: as regras de movimento e combate, separadas da cena.
- `dados/tropas.json`: os números das tropas, copiados do jogo web pela mesma ferramenta que gera os modelos.
- `shaders/` e `materiais/`: chão, água, modelos e efeitos.
- `modelos/` e `texturas/`: gerados do jogo web por `node ferramentas/exportar_do_jogo_web.js`.
- `textos/textos.csv`: todos os textos, nos três idiomas.
- `testes/`: comparação dos mapas e das lutas com o jogo web, controles simulados e fotos da cena. O modo de usar está no começo de cada arquivo.
