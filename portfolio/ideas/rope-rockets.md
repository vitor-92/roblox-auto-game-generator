---
id: rope-rockets
name: Rope Rockets
status: candidate
genre: co-op jetpack runner, players tied together by a rope
author: Claude, a pedido do usuário (gênero de jetpack de um botão)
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
  action: 3
  emptyServer: 2
  comeBack: 1
  social: 2
  depthCost: 2
  spend: 2
  execution: 1
scoresV2:
  icon: 2
  shareable: 2
  market: 1
  firstMinutes: 2
  comeBack: 2
  friends: 3
  depth: 1
  repeatable: 3
  ceiling: 2
prediction:
  d1: 15-24%
  sessionMinutes: 12-20
  ccu14d: 10-60 com anúncio de teto baixo
---

# Rope Rockets

Runner de jetpack de um botão, visto de lado, em que 2 a 4 jogadores voam amarrados pela mesma corda: se um sobe e o outro desce, a corda puxa os dois.

## Gancho

Quatro avatares do Roblox de jetpack amarrados numa corda, voando em ziguezague por um corredor de lasers, um deles de cabeça para baixo arrastando os outros para um míssil. A promessa: um runner de jetpack em que você não controla só você.

## Ciclo principal

Uma corrida dura de 1 a 4 minutos:

1. O grupo (2 a 4) larga junto, amarrado por uma corda elástica. Cada um segura a tela para subir e solta para descer.
2. A corda tem comprimento fixo: se dois se afastam demais, ela puxa; se um bate num obstáculo, ele fica desmaiado por 3 s e vira peso morto que os outros arrastam.
3. O corredor gera obstáculos sem fim (lasers, mísseis, portas, pás giratórias) e acelera. Portas duplas pedem que o grupo se divida, um por cima e outro por baixo, com a corda passando pelo meio.
4. Moedas e engrenagens pelo caminho valem para o grupo inteiro. A corrida acaba quando todos desmaiam ao mesmo tempo.
5. Fim: distância do grupo, replay do pior momento ("quem puxou quem") e "de novo".

Sozinho: o jogador entra numa fila e é amarrado em até 15 s a outros que estão sozinhos; se ninguém aparece, voa com um balão-guia controlado pelo jogo.

## Motivo para voltar

- **Corredor do Dia** igual para todos, com ranking de distância por tamanho de grupo (dupla, trio, quarteto).
- Missões diárias de grupo ("passe 10 portas duplas").
- Engrenagens abrem peças de jetpack cosméticas e cordas diferentes (corrente, fita, linguiça de borracha).
- Sem cronômetro offline.

## Jogar com amigos

- O jogo é feito para grupo: com amigos em chamada, a coordenação é o jogo.
- Grupo de amigos ganha +25% de engrenagens; com desconhecidos, a fila funciona, mas o ranking separa grupos de amigos.
- Convite: o botão "chamar amigo para a corda" fica no fim da corrida; quem entrar ocupa a ponta livre da corda na próxima corrida.

## Momentos compartilháveis

- O amigo desmaiado sendo arrastado pelos outros três através de um labirinto de lasers.
- Todos indo para lados diferentes e a corda puxando o grupo direto num míssil.
- O replay de fim de corrida que mostra quem puxou quem.

## Monetização

Nada aleatório é vendido.

| Produto | Tipo | Preço (Robux) | Quando aparece |
|---|---|---|---|
| Reanimar o grupo | Produto | 15, depois 30 e 60 | Quando todos desmaiam: o grupo volta a voar do mesmo ponto |
| Dobrar engrenagens | Produto | 15 | No fim de cada corrida, para o grupo todo |
| Passe premium | Produto, por temporada | 299 | Cordas, jetpacks e rastros da temporada |

Cosméticos de compra direta: cordas (corrente de doce, arco-íris, mangueira), jetpacks, rastros, efeito de desmaio.

## Mercado

Jogos cooperativos em que os jogadores ficam presos uns aos outros ficaram populares depois de 2024 (Chained Together, no PC) e ganharam versões no Roblox; jetpack de um botão é formato conhecido de celular. O espaço: corda e jetpack num runner curto, com celular primeiro. Não temos dados atuais de quantos jogos de "amarrados" ainda crescem no Roblox; julgamento de memória.

## Arte e custo

Corredor 2D de lado com peças básicas e neon; corda com física de restrição do Roblox (RopeConstraint) ou simulada. Reaproveita `Telemetry`, `PlayerData`, `Monetization`, `Leaderboard` e o `Rng` determinístico. Viabilidade B: corda sincronizada entre 4 jogadores é o sistema caro.

Servidor manda: física da corda e colisões no servidor, cliente prevê só o próprio voo.

## Notas

### Critérios v3 (2026-11-19)

Nota 45,8 na régua v3 (era 68,3 na v2, que saiu de uso). Portões passam. Faixa: revisar. 1 avaliador às cegas. Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`rope-rockets.1.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 2 | 2 |
| Gênero e momento (portão ≥ 1) | 1 | 1 |
| Ação central (portão ≥ 2) | 3 | 3 |
| Servidor vazio (portão ≥ 2) | 2 | 2 |
| Motivo para voltar | 1 | 1 |
| Social | 2 | 2 |
| Profundidade por custo | 2 | 2 |
| Desejo de gasto | 2 | 2 |
| Risco de execução (portão ≥ 1) | 1 | 1 |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, primeira nota às cegas, de 2026-11-18 (agente novo, só com o conceito e as âncoras). Nota 68,3: aquisição 16,7 de 30, retenção 30,0 de 45, receita 21,7 de 25. Os três portões passam. Faixa de revisar, 1,7 abaixo do corte. O proponente não deu nota.

| Critério | Nota às cegas | Justificativa do avaliador |
|---|---|---|
| Promessa no ícone | 2 | Corda amarrando 4 avatares de jetpack é o diferencial visível num formato conhecido; sem prova de clique |
| Momentos compartilháveis | 2 | Amigo desmaiado arrastado, corda puxando todos para o míssil, replay de quem puxou quem: engraçados ocasionais; sem jogo de corda no Roblox que gere clipes sozinho |
| Momento do mercado | 1 | A onda dos "amarrados" é de 2024 e já envelheceu; runner infinito não é gênero aquecido no Roblox. Julgamento de memória |
| Primeiros 3 minutos | 2 | Um botão, fila de até 15 s, corrida curta; com desconhecidos a coordenação tende a falhar |
| Motivo para voltar | 2 | Um gancho, o diário (Corredor do Dia e missões); sem offline, estoque ou eventos |
| Jogar com amigos | 3 | Feito para grupo, +25% com amigos e "chamar amigo para a corda" no fim de cada corrida. Prova citada: 99 Nights in the Forest |
| Profundidade | 1 | Um corredor infinito com 4 tipos de obstáculo e só cosméticos |
| Compras repetíveis | 3 | Reanimar o grupo a cada queda total e dobrar engrenagens no fim de cada corrida. Prova citada: reviver pago do DOORS. Ressalva: o que a compra protege vale pouco |
| Teto de gasto | 2 | Cordas, jetpacks, rastros e efeito de desmaio visíveis; sem raridade disputada |

Ressalvas do avaliador:

- Aquisição frágil: a onda dos "amarrados" passou e o ícone é só um pouco diferente.
- Profundidade rasa (um corredor e só cosméticos) ameaça o tempo de jogo e esvazia as compras.
- Depende de coordenação: com desconhecidos e latência numa corda de 4, a primeira sessão pode frustrar quem chega sozinho.

Chained Together, versões no Roblox, 99 Nights in the Forest e DOORS citados de memória; não conferidos em fonte por nós.

## Riscos

- Corda entre 4 jogadores com latência pode ficar tremida e injusta.
- Com desconhecidos, a coordenação falha e a corrida frustra.
- Profundidade: só cosméticos para ganhar.

## Resultado

## Decisão

2026-11-18: proposta pelo `/idea-new` a pedido do usuário (gênero de jetpack de um botão, no estilo de Jetpack Joyride sem copiar nome, personagem, arte nem fases). Primeira nota às cegas: 68,3, faixa de revisar.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 45,8, faixa: revisar. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
