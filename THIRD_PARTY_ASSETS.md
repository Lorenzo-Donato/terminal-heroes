# Assets e bibliotecas de terceiros

Nenhum asset ou biblioteca de terceiros foi incorporado ao repositório até agora.

| Nome | Autor | Origem | Licença | Versão | Alterações | Atribuição |
| --- | --- | --- | --- | --- | --- | --- |
| — | — | — | — | — | — | — |

## Planejados

| Item | Licença | Quando |
| --- | --- | --- |
| [libghostty-vt](https://github.com/ghostty-org/ghostty) | MIT | M2 |
| Godot Engine (runtime exportado) | MIT | Distribuição |
| JetBrains Mono NL ou IBM Plex Mono | OFL 1.1 | M2 |
| Imagem Debian slim do laboratório | Licenças dos pacotes Debian | M1 |

## Sprites dos pinguins

Os cinco pinguins iniciais, os oito da atualização de Bootstead e Clank (peng-mechanic) são próprios do projeto, gerados no PixelLab ([auditoria](docs/assets/auditoria-sprites.md)) e importados para `apps/godot/assets/personagens/` por `tools/sprites/importar.py` (só reposicionados pelos pés, sem outra alteração). Os [termos do PixelLab](https://www.pixellab.ai/termsofservice), lidos em 2026-12-09, dão ao usuário os direitos autorais do que ele gera, com uso comercial permitido, e pedem conformidade com a licença Open RAIL-M. Reler os termos antes de distribuir.

## Tiles e objetos

Os oito tilesets e os 85 objetos da estação também são próprios do projeto, gerados no PixelLab e importados para `apps/godot/assets/tiles/` e `apps/godot/assets/objetos/` ([tiles](docs/assets/tiles.md)). Alterações: peças recortadas e reorganizadas em atlas, duas peças montadas com quadrantes de outras, variações giradas e espelhadas. Valem os mesmos termos do PixelLab acima.

## Imagens de referência

`docs/referencias/` guarda pranchas e mockups de conceito usados só como referência de composição. Não são assets de produção.
