---
id: last-jet-flying
name: Last Jet Flying
status: candidate
genre: one-button jetpack runner, 12-player elimination rounds
author: Claude, a pedido do usuário (gênero de jetpack de um botão)
date: 2026-11-18
viability: A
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
  genre: 2
  action: 3
  emptyServer: 1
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
  friends: 2
  depth: 1
  repeatable: 2
  ceiling: 2
prediction:
  d1: 14-20%
  sessionMinutes: 10-16
  ccu14d: 10-50 com anúncio de teto baixo
---

# Last Jet Flying

Runner de jetpack de um botão, visto de lado, em que os 12 jogadores do servidor voam ao mesmo tempo no mesmo corredor e só o último no ar vence.

## Gancho

Doze avatares do Roblox de jetpack voando juntos por um corredor de lasers, um empurrando o outro contra a parede elétrica, com o placar "3 restantes" no topo. A promessa: um runner de jetpack em que os outros jogadores são o obstáculo.

## Ciclo principal

Rodada de 1 a 3 minutos, até 12 jogadores:

1. Todos largam juntos num corredor visto de lado. Segurar a tela liga o jetpack e sobe; soltar desce. Mais nada.
2. O corredor gera obstáculos sem fim (lasers fixos e giratórios, mísseis com aviso, portas que fecham, faixas de vento) e acelera aos poucos. A semente é a mesma para todos na rodada.
3. Os jogadores se chocam: encostar em outro empurra os dois; dá para jogar alguém num laser.
4. Pelo caminho há moedas e **caixas de poder** em posições fixas (escudo de um toque, ímã, impulso para frente, onda que empurra todos em volta). Quem pegar primeiro usa.
5. Bateu num obstáculo, caiu: vira espectador e escolhe em quem torcer (ganha um bônus se essa pessoa vencer). O último no ar vence; a rodada seguinte começa em 10 s.

Quem entra no meio de uma rodada assiste no máximo 1 minuto, já com a opção de torcer.

## Motivo para voltar

- Missões diárias ("sobreviva 60 s em 3 rodadas") e semanais.
- Passe de temporada de 4 semanas com jetpacks, rastros e efeitos de explosão de fumaça colorida.
- Corredor novo a cada temporada (fábrica, vulcão, espaço, embaixo d'água).
- Ranking diário de vitórias por servidor e geral.
- Sem cronômetro offline.

## Jogar com amigos

- Todo mundo voa no mesmo corredor; empurrar o amigo no laser é a piada da rodada.
- **Esquadrão:** grupo de amigos que entra junto vira esquadrão de até 3; se qualquer um do esquadrão vence, todos ganham a recompensa de vitória. Os do esquadrão não se empurram e podem dar um impulso um no outro (encostar por trás dá um tranco para frente).
- Servidor privado com código. Convite no fim da rodada, ao lado de "jogar de novo".

## Momentos compartilháveis

- O empurrão no último segundo que tira o penúltimo jogador.
- Dois sobreviventes se esquivando do mesmo míssil por 30 segundos.
- O esquadrão inteiro chegando aos 3 últimos.

## Monetização

Nada aleatório é vendido e nada comprado dá vantagem na rodada.

| Produto | Tipo | Preço (Robux) | Quando aparece |
|---|---|---|---|
| Dobrar moedas da rodada | Produto | 15 | No fim de cada rodada |
| Nível do passe | Produto | 25 por nível | Pula um nível; prêmio visível |
| Passe premium | Produto, por temporada | 299 | Trilha premium |
| Rodada de festa | Produto | 99 | Moedas em dobro para todo o servidor por 15 min, com anúncio |

Cosméticos de compra direta, com moedas ou Robux: jetpacks (barril, foguete de garrafa PET, dragão de papel), rastros, efeito de queda, pose de vitória. Skins de temporada saem da loja e não voltam.

## Mercado

Runners de jetpack de um botão são um formato conhecido de celular e de jogos de navegador; no Roblox há jogos de jetpack, mas pequenos e quase sempre solo. Rodadas de eliminação com todos juntos funcionam no Roblox (Blade Ball, jogos de "último de pé"). O espaço: o runner de jetpack virado rodada de eliminação com empurrão. Julgamento de memória; não temos dados atuais de jogos de jetpack no Roblox.

## Arte e custo

Corredor 2D de lado montado com peças básicas, lasers com neon, avatar do jogador com uma mochila simples. Reaproveita da base `Telemetry`, `PlayerData`, `Monetization`, `Leaderboard`; a semente do corredor usa o `Rng` determinístico de `shared/client`. Viabilidade A: um controle, um gerador de corredor, rodadas.

Servidor manda: posições verificadas no servidor, colisões e eliminações decididas lá; o cliente só prevê o voo.

## Notas

### Critérios v3 (2026-11-19)

Nota 46,3 na régua v3 (era 60,0 na v2, que saiu de uso). Portão falhando: Servidor vazio. Faixa: revisar. 1 avaliador às cegas. Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`last-jet-flying.1.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 2 | 2 |
| Gênero e momento (portão ≥ 1) | 2 | 2 |
| Ação central (portão ≥ 2) | 3 | 3 |
| Servidor vazio (portão ≥ 2) | 1 | 1 |
| Motivo para voltar | 1 | 1 |
| Social | 2 | 2 |
| Profundidade por custo | 2 | 2 |
| Desejo de gasto | 2 | 2 |
| Risco de execução (portão ≥ 1) | 1 | 1 |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, primeira nota às cegas, de 2026-11-18 (agente novo, só com o conceito e as âncoras). Nota 60,0: aquisição 16,7 de 30, retenção 26,7 de 45, receita 16,7 de 25. Os três portões passam. Faixa de revisar, 10,0 abaixo do corte. O proponente não deu nota.

| Critério | Nota às cegas | Justificativa do avaliador |
|---|---|---|
| Promessa no ícone | 2 | Jetpacks se empurrando contra lasers, "3 restantes": promessa clara e um pouco diferente; lembra runner ou minigame conhecido |
| Momentos compartilháveis | 2 | Empurrão no último segundo e duelo contra o míssil aparecem de vez em quando; sem prova de que gere clipes em todo ciclo |
| Momento do mercado | 1 | Rodadas de "último de pé" são gênero cheio (Blade Ball e clones); sem demanda provada por runner de jetpack no Roblox; câmera 2D de lado é incomum. Julgamento de memória |
| Primeiros 3 minutos | 2 | Um botão, diversão em menos de 1 minuto; mas quem entra no meio espera até 1 min, quem cai cedo assiste, e sem bots o servidor vazio não tem graça |
| Motivo para voltar | 2 | Missões diárias e semanais, ranking diário e passe; sem vários ganchos com hora marcada; corredores por temporada são conteúdo futuro |
| Jogar com amigos | 2 | Empurrar é obrigatório e o esquadrão divide a vitória, mas funciona bem sozinho contra desconhecidos |
| Profundidade | 1 | Um corredor procedural com 4 poderes, progressão só cosmética |
| Compras repetíveis | 2 | Dobrar moedas a cada rodada, festa e níveis do passe; moedas só compram cosmético e nada pula espera |
| Teto de gasto | 2 | Jetpacks, rastros e skins de temporada visíveis; sem troca nem raridade disputada |

Ressalvas do avaliador:

- Depende de servidor cheio (12, sem bots), e jogo novo começa com poucos jogadores.
- Quem cai cedo ou entra no meio fica esperando, justamente nos primeiros minutos.
- Profundidade rasa e mercado sem demanda provada para runner de jetpack; empurrão com latência pode parecer injusto no momento mais compartilhável.

Blade Ball citado de memória; não conferido em fonte por nós.

## Riscos

- Empurrão entre 12 jogadores com latência pode parecer injusto; o voo precisa ser previsto no cliente e corrigido de leve.
- Profundidade: sem coleção grande, a sessão depende do prazer da rodada.
- Com poucos jogadores no servidor, a rodada perde graça; sem bots no conceito.

## Resultado

## Decisão

2026-11-18: proposta pelo `/idea-new` a pedido do usuário (gênero de jetpack de um botão, no estilo de Jetpack Joyride sem copiar nome, personagem, arte nem fases). Primeira nota às cegas: 60,0, faixa de revisar.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 46,3, faixa: revisar; portão: Servidor vazio. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
