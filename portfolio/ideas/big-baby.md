---
id: big-baby
name: Big Baby, Tiny Toys
status: candidate
genre: asymmetric hide and escape, one giant toddler vs tiny toys
author: Claude
date: 2026-11-18
viability: B
requirements:
  original: yes
  allAges: yes
  audience16: yes
  noFreeChat: yes
  languages: yes
  mobileFirst: yes
  noPaidRandom: yes
  serverAuthority: yes
  artFeasible: yes
scores:
  icon: 2
  genre: 1
  action: 2
  emptyServer: 2
  comeBack: 1
  social: 3
  depthCost: 2
  spend: 3
  execution: 0
scoresV2:
  icon: 2
  shareable: 2
  market: 1
  firstMinutes: 2
  comeBack: 2
  friends: 3
  depth: 2
  repeatable: 2
  ceiling: 2
prediction:
  d1: 16-24%
  sessionMinutes: 12-18
  ccu14d: 15-100 com anúncio de teto baixo
---

# Big Baby, Tiny Toys

Esconde-esconde assimétrico: um jogador é um bebê gigante solto no quarto de brinquedos, e os outros são brinquedos minúsculos tentando fugir pela janela antes de serem guardados no baú.

## Gancho

Uma mão de bebê gigante descendo sobre um grupo de avatares do Roblox minúsculos que correm por cima de blocos de montar, com o rosto enorme e feliz do bebê ao fundo. A promessa: você é do tamanho de um brinquedo, e o bebê acordou.

## Ciclo principal

Rodada de 3 minutos, até 10 jogadores:

1. Um jogador é o **bebê** (câmera alta, lento, mãos enormes). Os outros são **brinquedos**, com o próprio avatar encolhido ao tamanho de um boneco. Com menos de 4 pessoas, o bebê é controlado pelo jogo.
2. Os brinquedos precisam achar 5 pilhas espalhadas pelo quarto e colocá-las no trenzinho, que então leva todos até a janela. Eles se escondem dentro de caixas, atrás de livros, debaixo do tapete, e ficam imóveis como brinquedo de verdade quando o bebê olha (parado, o brinquedo não é destacado).
3. O bebê agarra brinquedos e os guarda no **baú**. Brinquedo no baú não saiu do jogo: outro brinquedo pode abrir o trinco e soltar todos. O bebê tem três truques com recarga: engatinhar rápido, bater no chão (derruba quem está em cima de móveis) e chocalho (revela quem se mexe).
4. Os brinquedos têm um truque conforme o tipo: bola (rola rápido), boneco de mola (pulo alto), carrinho (corrida curta), ursinho (segura o trinco do baú aberto por mais tempo).
5. Vitória dos brinquedos se o trenzinho chega à janela; vitória do bebê se todos estiverem no baú ou o tempo acabar com menos de 3 pilhas no trem. Fim: replay da melhor fuga ou da melhor pegada, recompensa e próxima rodada em 15 s, com outro jogador como bebê.

Quem entra no meio da rodada nasce na hora como brinquedo, saindo de uma caixa de presente.

## Motivo para voltar

- Missões diárias e semanais ("solte 3 amigos do baú", "pegue 5 brinquedos como bebê").
- **Quarto do dia:** o quarto muda todo dia entre 5 (quarto de brinquedos, cozinha, banheiro com banheira cheia, quintal, loja de brinquedos), com um evento por rodada sorteado pelo servidor (luz apagada, aspirador-robô solto, chão escorregadio).
- Passe de temporada de 4 semanas com brinquedos, bebês e acessórios.
- Nível por tipo de brinquedo e por bebê (1 a 20), que abre variações do truque.
- Sem cronômetro offline.

## Jogar com amigos

- Os brinquedos jogam em cooperação: um distrai o bebê enquanto o outro leva a pilha, e soltar o amigo do baú é a jogada central da rodada.
- Grupo de amigos fica junto do lado dos brinquedos; quando um deles é o bebê, vira "caçar os amigos".
- Brinquedos amigos se veem através das paredes.
- No fim da rodada, o botão "chamar amigo" fica ao lado de "jogar de novo".

## Momentos compartilháveis

- A mão gigante do amigo descendo em cima de você, vista de baixo.
- Abrir o baú no último segundo e seis brinquedos saindo correndo entre os dedos do bebê.
- Ficar imóvel a um palmo do rosto do bebê e ele passar direto.
- O bebê escorregando no próprio chocalho.

## Monetização

Nada aleatório é vendido; nada comprado muda a força do bebê ou dos brinquedos.

| Produto | Tipo | Preço (Robux) | Quando aparece |
|---|---|---|---|
| Ser o bebê na próxima rodada | Produto | 25 | No fim da rodada; vale uma rodada, um comprador por rodada, por ordem de compra |
| Dobrar a recompensa da rodada | Produto | 15 | No fim de cada rodada |
| Nível do passe | Produto | 25 por nível | Pula um nível; prêmio visível |
| Passe premium | Produto, por temporada | 349 | Trilha premium |
| Festa no quarto | Produto | 99 | Recompensa em dobro para o servidor por 15 min, com anúncio |

Cosméticos de compra direta: aparência do bebê (pijama de dinossauro, fantasia de astronauta, bebê robô), chocalhos, aparência dos brinquedos (o avatar como robô de lata, boneca de pano, dinossauro de borracha), rastros e emotes. Skins de temporada saem da loja e não voltam.

## Mercado

Jogos assimétricos de um caçador contra vários sobreviventes são um formato com demanda duradoura no Roblox (Flee the Facility, Piggy, e Forsaken, que cresceu muito em 2025), quase todos com tema de terror. O espaço: o mesmo formato com um bebê gigante no lugar do monstro, engraçado em vez de assustador, com a diferença de escala no ícone e liberado para todas as idades. Julgamento de memória; não temos dados atuais de CCU desses jogos.

## Arte e custo

O quarto é feito de objetos comuns em tamanho gigante (blocos, livros, lápis), em formas simples. O bebê é um personagem grande de formas arredondadas, o único modelo que pede cuidado; os brinquedos são os avatares dos jogadores com acessórios. Reaproveita `PlayerData`, `Monetization`, `Leaderboard`, `Telemetry`; o passe e as missões podem partir dos sistemas do HortiGang. Sistema novo: controle e câmera do bebê, agarrar, baú, bebê controlado pelo jogo, 5 quartos.

Servidor manda: agarrar, baú, pilhas e vitória decididos no servidor.

## Notas

### Critérios v3 (2026-11-19)

Nota 45,8 na régua v3 (era 66,7 na v2, que saiu de uso). Portão falhando: Risco de execução. Faixa: revisar. 1 avaliador às cegas. Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`big-baby.1.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 2 | 2 |
| Gênero e momento (portão ≥ 1) | 1 | 1 |
| Ação central (portão ≥ 2) | 2 | 2 |
| Servidor vazio (portão ≥ 2) | 2 | 2 |
| Motivo para voltar | 1 | 1 |
| Social | 3 | 3 |
| Profundidade por custo | 2 | 2 |
| Desejo de gasto | 3 | 3 |
| Risco de execução (portão ≥ 1) | 0 | 0 |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, primeira nota às cegas, de 2026-11-18 (agente novo, só com o conceito e as âncoras). Nota 66,7: aquisição 16,7 de 30, retenção 33,3 de 45, receita 16,7 de 25. Os três portões passam. Faixa de revisar, 3,3 abaixo do corte. O proponente não deu nota.

| Critério | Nota às cegas | Justificativa do avaliador |
|---|---|---|
| Promessa no ícone | 2 | Mão de bebê gigante sobre avatares minúsculos: clara e um pouco diferente; "minúsculo em quarto gigante" já existe em Hide and Seek Extreme |
| Momentos compartilháveis | 2 | Soltar o baú no último segundo, ficar imóvel diante do bebê: ocasionais; depende de bebê humano e rodada cheia |
| Momento do mercado | 1 | Formato assimétrico tem líderes fortes (Forsaken, Flee the Facility, Piggy) e a variante sem terror em quarto gigante é do Hide and Seek Extreme; diferencial é tom e tema. Julgamento de memória |
| Primeiros 3 minutos | 2 | Quem entra nasce na hora como brinquedo; mas em servidor vazio o bebê é do jogo, e o objetivo precisa ser entendido sem tutorial |
| Motivo para voltar | 2 | Missões, quarto do dia e passe são ganchos de calendário genéricos; nada com hora marcada dentro do dia |
| Jogar com amigos | 3 | Soltar o amigo do baú é a jogada central, grupo fica junto, "chamar amigo" no fim da rodada. Prova citada: Flee the Facility e Forsaken |
| Profundidade | 2 | Semanas: níveis 1 a 20 por brinquedo e por bebê, 5 quartos, passe; sem coleção trocável nem metajogo |
| Compras repetíveis | 2 | "Ser o bebê", dobrar recompensa e níveis do passe: um ponto de compra por rodada, sem prova de conversão; só um comprador de bebê por rodada |
| Teto de gasto | 2 | Skins de bebê e de brinquedo e skins de temporada visíveis; sem raridade disputada |

Ressalvas do avaliador:

- Aquisição e arranque: formato dominado por jogos estabelecidos, com diferencial só de tema, e a fantasia de quarto gigante já tem dono.
- Depende de servidor cheio: nos primeiros dias, com bebê controlado pelo jogo, entrega a versão mais fraca do conceito.
- Receita só de cosmético direto e consumível de rodada, sem destino forte para a moeda.

Hide and Seek Extreme, Flee the Facility, Piggy e Forsaken citados de memória; não conferidos em fonte por nós.

## Riscos

- Jogar de bebê precisa ser tão divertido quanto de brinquedo; controle de personagem gigante no celular é difícil.
- Balanceamento: com poucos jogadores o bebê ganha fácil, com muitos perde sempre.
- Um bebê como caçador precisa de tom leve o tempo todo para não parecer assustador nem de mau gosto.
- Formato assimétrico tem concorrentes fortes e estabelecidos.

## Resultado

## Decisão

2026-11-18: proposta pelo `/idea-new` (tema livre). Primeira nota às cegas: 66,7, faixa de revisar.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 45,8, faixa: revisar; portão: Risco de execução. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
