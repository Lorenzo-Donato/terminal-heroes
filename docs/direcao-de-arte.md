# Direção de arte

Baseada nas duas pranchas de conceito e nos onze mockups em [referencias/](referencias/). Essas imagens orientam composição e atmosfera; não são assets de produção.

![Prancha de conceito 1](referencias/prancha-conceito-1.png)

## Modos de interface

| Modo | Referência | Pontos que valem levar |
| --- | --- | --- |
| Exploração + terminal docked | Prancha 1 ①, prancha 2 A, mockup 07 | Mundo à esquerda, terminal e painel de missão à direita; rodapé com `[E] Interact`, `[Tab] Terminal`, `[M] Map` |
| Overlay de missão | Prancha 2 C, mockup 08 | Abas Quest / Inventory / Knowledge / System; objetivos com caixas de seleção; dica no formato `Try: systemctl status radio` |
| Multi-host | Prancha 1 ②, prancha 2 B, mockup 09 | Abas por host com cor própria (local verde, radio azul, archive âmbar) |
| Terminal fullscreen | Prancha 1 ③, prancha 2 D, mockup 10 | Interface mínima, tecla para voltar |
| Topologia | Mockup 11 | Hosts com IP fixo ligados a um switch: Phosphor Village 10.10.0.10, Polar Radio 10.10.0.20, Amber Archives 10.10.0.30, Kernel Sanctuary 10.10.0.40 |

A cor do host no terminal é a cor da região. Isso ajuda o jogador a saber onde está digitando.

## Regiões e paletas

| Região | Tema técnico | Paleta (do documento de visão) |
| --- | --- | --- |
| Green Phosphor Village | home, hub, comandos básicos | `#0C1612` `#1B3025` `#41634A` `#85C78A` `#D5E9C2` |
| Amber Archives | dados, logs, histórico | `#19150F` `#44341D` `#8C622E` `#D6A24C` `#F1DCAC` |
| Blue Polar Radio Station | rede, serviços | `#17252E` `#395768` `#7198AA` `#B6D5DE` `#E9EFF0` |
| Violet Kernel Sanctuary | sistema, kernel | `#201627` `#432F53` `#745B94` `#B195D1` `#E7DCEF` |

Paleta geral: carvão `#222B38`, marfim `#EAE5D5`, âmbar `#E9AC48`, verde fósforo `#7BCF89`, azul glacial `#638EAD`, couro `#A96748`, vermelho de alerta `#B95252`. Cor nunca é a única forma de indicar estado.

## Conjunto modular (prancha 1, faixa 3)

Pisos 16×16 por região, CRTs e terminais em quatro cores, racks de servidor, portas e portais por região, ícones de arquivo (pasta, arquivo, executável, config, archive, imagem), cabos e canos modulares. Os pinguins do jogo são os da [auditoria](assets/auditoria-sprites.md), não as silhuetas das pranchas.

## Regras técnicas

- Pixel art com filtro nearest-neighbor, escala inteira, viewport base 640×360.
- Tiles de 16×16; personagens com rotação de 48×48.
- Ordenação visual pelos pés.
- Fonte do terminal monoespaçada sem ligaduras (JetBrains Mono NL ou IBM Plex Mono, ambas OFL), separada da fonte pixelada dos títulos.
- Shader CRT e scanlines opcionais, desligáveis nas opções de acessibilidade.
