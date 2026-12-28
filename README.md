# Inyrian Sagas em Godot

Versão do jogo *Inyrian Sagas* para Windows e Linux, feita no [Godot 4.8](https://godotengine.org/). O jogo web, em [inyrian-sagas](https://github.com/ph-lepidus/inyrian-sagas), serve de referência.

O trabalho anda por etapas, e cada uma só começa depois que a anterior é testada e aprovada.

1. **Mapa:** terreno, câmera e os primeiros modelos (aprovada)
2. **Tropas de Varograd:** seleção, movimento e combate (aprovada)
3. **Economia:** trabalhadores, recursos e construções (aprovada)
4. **Partida completa:** IA inimiga, vitória e derrota (esta etapa)

## O que há na etapa 4

- Uma partida do começo ao fim: cada lado parte de uma fortaleza e cinco camponeses, e vence quem destruir todas as construções do outro.
- A IA do jogo web, em três dificuldades. Ela coleta, constrói, treina, pesquisa, ataca em ondas, recua quando perde e volta para defender a base.
- Menu inicial com dificuldade, paisagem, velocidade e idioma, e duas IAs lutando ao fundo. As escolhas ficam guardadas.
- Pausa, ajuda e um resumo dos dois lados no fim.
- O **modo de teste**, ligado no menu, mostra os botões que trazem tropas e recursos ou fazem o inimigo atacar na hora.
- Ficam para depois: heróis, criaturas neutras, névoa de guerra, sons, salvar a partida e as outras facções.

## Controles

| Ação | Comando |
| --- | --- |
| Selecionar | Clique, ou arraste um retângulo. Shift soma à seleção |
| Selecionar o tipo todo à vista | Dois cliques, ou Ctrl + clique |
| Selecionar todo o exército | A tecla à esquerda do 1 |
| Mover, atacar ou seguir | Botão direito, no mapa ou no minimapa |
| Coletar, consertar ou entregar a carga | Botão direito na mina, na árvore ou na construção, com camponeses |
| Construir | Q, a letra da construção e clique. Shift põe outra na fila |
| Treinar, melhorar e evoluir | A letra que aparece no botão. Shift treina cinco |
| Cancelar o último da fila, ou a obra | V |
| Marcar o ponto de reunião | Botão direito, com a construção selecionada |
| Próximo camponês parado | . |
| Avançar atacando | A e clique |
| Parar / manter posição | S / D |
| Patrulhar | F e clique |
| Enfileirar ordens | Shift com qualquer ordem |
| Guardar grupo | Alt, Shift ou Ctrl + 1 a 9, ou o botão + |
| Chamar grupo | 1 a 9; duas vezes leva a câmera |
| Mostrar todas as barras de vida | Alt |
| Cancelar ou tirar a seleção | Esc |
| Pausar | F10, o botão Menu, ou Esc sem nada selecionado |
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
- `scripts/sim/`: as regras do jogo, separadas da cena. `simulacao.gd` cuida de movimento e combate; `partida.gd`, da economia e do fim da partida; `ia.gd`, do inimigo.
- `dados/`: os números das tropas e construções, copiados do jogo web pela mesma ferramenta que gera os modelos.
- `shaders/` e `materiais/`: chão, água, modelos e efeitos.
- `modelos/`, `icones/` e `texturas/`: gerados do jogo web por `node ferramentas/exportar_do_jogo_web.js`.
- `textos/textos.csv`: todos os textos, nos três idiomas.
- `testes/`: comparação dos mapas, das lutas, da economia e de partidas inteiras da IA com o jogo web (`node ferramentas/exportar_partidas.js` refaz as partidas de referência), controles simulados e fotos da cena. O modo de usar está no começo de cada arquivo.
