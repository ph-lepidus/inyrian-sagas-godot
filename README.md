# Inyrian Sagas em Godot

Versão do jogo *Inyrian Sagas* para Windows e Linux, feita no [Godot 4.8](https://godotengine.org/). O jogo web, em [inyrian-sagas](https://github.com/ph-lepidus/inyrian-sagas), serve de referência.

O trabalho anda por etapas, e cada uma só começa depois que a anterior é testada e aprovada.

1. **Mapa:** terreno, câmera e os primeiros modelos (aprovada)
2. **Tropas de Varograd:** seleção, movimento e combate (aprovada)
3. **Economia:** trabalhadores, recursos e construções (esta etapa)
4. **Partida completa:** IA inimiga, vitória e derrota

## O que há na etapa 3

- Camponeses coletam ouro e madeira, erguem as oito construções de Varograd e aliados e consertam o que foi danificado. As árvores cortadas caem e as minas se esgotam.
- Treino das 11 tropas, com fila, suprimento e ponto de reunião; dois níveis novos da fortaleza e três melhorias na forja. Preços e tempos são os do jogo web.
- Cartão de ordens com ícones, atalhos e dicas, barra de recursos, avisos na tela e alerta de ataque no minimapa.
- Torres e fortalezas atiram; construções pegam fogo e desabam.
- Uma base rival, em vermelho, que coleta e se defende, mas ainda não toma decisões. Os botões **Reforços**, **+500 de ouro e madeira** e **Ataque inimigo** servem para testar.
- Ficam para depois: IA, vitória e derrota (etapa 4), heróis, névoa de guerra e sons.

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
- `scripts/sim/`: as regras do jogo, separadas da cena. `simulacao.gd` cuida de movimento e combate; `partida.gd`, da economia.
- `dados/`: os números das tropas e construções, copiados do jogo web pela mesma ferramenta que gera os modelos.
- `shaders/` e `materiais/`: chão, água, modelos e efeitos.
- `modelos/`, `icones/` e `texturas/`: gerados do jogo web por `node ferramentas/exportar_do_jogo_web.js`.
- `textos/textos.csv`: todos os textos, nos três idiomas.
- `testes/`: comparação dos mapas, das lutas e da economia com o jogo web, controles simulados e fotos da cena. O modo de usar está no começo de cada arquivo.
