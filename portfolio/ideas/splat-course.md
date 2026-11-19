---
id: splat-course
name: Splat Course
status: candidate
genre: slingshot party race, launch yourself through physics holes
author: Claude, a pedido do usuário (gênero de estilingue com física)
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
  emptyServer: 2
  comeBack: 2
  social: 2
  depthCost: 1
  spend: 1
  execution: 1
scoresV2:
  icon: 2
  shareable: 2
  market: 1
  firstMinutes: 3
  comeBack: 2
  friends: 2
  depth: 1
  repeatable: 2
  ceiling: 2
prediction:
  d1: 12-18%
  sessionMinutes: 8-14
  ccu14d: 5-30 com anúncio de teto baixo
---

# Splat Course

Gênero de estilingue com física, em festa: até 8 jogadores se lançam ao mesmo tempo por um percurso de buracos, como um minigolfe em que a bola é você.

## Gancho

Oito avatares do Roblox voando ao mesmo tempo de estilingues, em boneco de pano, por cima de um moinho e de torres de blocos, e um deles caindo de barriga bem no alvo, enquanto os outros se espatifam nas paredes. A promessa: minigolfe em que você é a bola.

## Ciclo principal

Uma partida tem 6 buracos, cerca de 40 s cada, com 8 jogadores no mesmo percurso ao mesmo tempo:

1. Todos começam no estilingue do buraco. Puxar e soltar lança o avatar em boneco de pano. Onde ele para, vira o ponto do próximo lançamento.
2. O objetivo é parar dentro do alvo (uma plataforma redonda) com o menor número de lançamentos. Quem acerta primeiro ganha bônus.
3. Obstáculos de física: moinhos, cogumelos que quicam, torres de blocos que desabam e mudam o caminho para quem vem atrás, ventiladores, gelo, buracos com água (voltar ao último ponto, +1 lançamento).
4. Os jogadores colidem no ar e no chão: dá para empurrar outro para fora da plataforma.
5. No fim dos 6 buracos: placar, o melhor lançamento da partida em replay, moedas e a próxima partida em 15 s.

Primeiro minuto: cai direto no primeiro buraco, que é curto e só ensina puxar e soltar.

## Motivo para voltar

- **Percurso do Dia:** 6 buracos sorteados por semente, iguais para todos no dia, com ranking diário.
- Missões diárias ("acerte um buraco em 1 lançamento").
- Pacote novo de buracos a cada duas semanas (praia, castelo, cozinha gigante).
- Sem cronômetro offline.

## Jogar com amigos

- A partida é sempre em grupo, no mesmo percurso; empurrar um amigo para a água é parte da graça.
- Servidor privado com código e percursos escolhidos pelo dono.
- Modo dupla: dois amigos alternam os lançamentos da mesma "bola".
- Botão de convidar no fim da partida.

## Momentos compartilháveis

- Acertar o alvo de primeira de um lançamento absurdo, por cima de tudo.
- Dois jogadores se chocando no ar e os dois caindo na água.
- A torre que um jogador derrubou caindo em cima do outro.

## Monetização

Nada aleatório é vendido e nada dá vantagem no percurso.

| Produto | Tipo | Preço (Robux) | Quando aparece |
|---|---|---|---|
| Dobrar moedas da partida | Produto | 15 | No fim de cada partida |
| Pacote de buracos para servidor privado | Passe | 149 | Na tela do servidor privado |
| Rastro de voo, efeito de pouso, pose de vitória | Cosmético | 50 a 250 | Loja |

Para exibir: rastros e efeitos de pouso vistos por todos no ar; selo de recorde do Percurso do Dia.

## Mercado

Minigolfe e corridas em festa existem no Roblox, e jogos de boneco de pano aparecem entre os populares, mas não há um grande de minigolfe em que o jogador se lança de estilingue com outros 7 no mesmo buraco. Gênero de festa tem muitos jogos pequenos; o diferencial aparece no ícone (oito avatares voando). Julgamento de memória.

## Arte e custo

Percursos em blocos e formas simples; o avatar é a bola. Reaproveita da base `Telemetry`, `PlayerData`, `Monetization`, `Leaderboard`, e a semente diária usa o `Rng` determinístico de `shared/client`, como no Daily Tower. Barato: o lançamento é o único sistema novo de verdade, e é o mesmo do Fling Fort. Viabilidade A.

Servidor manda: lançamento validado no servidor; posição final e acertos conferidos lá.

## Notas

### Critérios v3 (2026-11-19)

Nota 45,0 na régua v3 (era 64,0 na v2, que saiu de uso). Portões passam. Faixa: revisar. 1 avaliador às cegas. Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`splat-course.1.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 2 | 2 |
| Gênero e momento (portão ≥ 1) | 2 | 2 |
| Ação central (portão ≥ 2) | 3 | 3 |
| Servidor vazio (portão ≥ 2) | 2 | 2 |
| Motivo para voltar | 2 | 2 |
| Social | 2 | 2 |
| Profundidade por custo | 1 | 1 |
| Desejo de gasto | 1 | 1 |
| Risco de execução (portão ≥ 1) | 1 | 1 |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, primeira nota às cegas, de 2026-11-18 (agente novo, só com o conceito e as âncoras). Nota 64,0: aquisição 16,7 de 30, retenção 30,7 de 45, receita 16,7 de 25. Os três portões passam. Faixa de revisar, 6,0 abaixo do corte. O proponente não deu nota.

| Critério | Nota às cegas | Justificativa do avaliador |
|---|---|---|
| Promessa no ícone | 2 | "Minigolfe em que você é a bola" com oito avatares voando se lê numa imagem; arremessar boneco de pano já é imagem comum no Roblox |
| Momentos compartilháveis | 2 | Choques no ar, empurrões para a água e torres caindo rendem clipes, mas como acidentes de física, não ciclo que gera clipes sozinho |
| Momento do mercado | 1 | Já existem minigolfe multijogador (Super Golf!), jogos de ragdoll e arremesso (Fling Things and People) e muitos jogos de festa: diferencial pequeno. Julgamento de memória |
| Primeiros 3 minutos | 3 | Cai direto num buraco curto, só puxa e solta, com até 7 pessoas. Prova citada: Super Golf! e RIVALS. Ressalva: depende de servidor cheio e de entrar sem esperar a partida acabar |
| Motivo para voltar | 2 | Um gancho: Percurso do Dia e missões diárias; sem offline, estoque ou eventos; pacotes quinzenais são conteúdo futuro |
| Jogar com amigos | 2 | Colisão obrigatória, modo dupla, servidor privado e convite, mas funciona igual com desconhecidos |
| Profundidade | 1 | 6 buracos, sem coleção, progressão ou metajogo; moedas só compram cosmético |
| Compras repetíveis | 2 | Dobrar moedas no fim da partida; baixo valor porque as moedas só compram cosmético |
| Teto de gasto | 2 | Rastros, efeitos de pouso e selo de recorde visíveis; sem raridade disputada |

Ressalvas do avaliador:

- Profundidade quase nula: seis buracos e moedas que só compram cosmético esgotam a sessão rápido.
- Aquisição depende de diferencial pequeno num mercado com minigolfe e ragdoll estabelecidos.
- Receita rasa, e a física com 8 jogadores e latência ameaça o ponto mais forte, os primeiros minutos juntos.

Super Golf!, Fling Things and People e RIVALS foram citados pelo avaliador de memória; não conferidos em fonte por nós.

## Riscos

- Profundidade baixa: sem coleção nem progressão forte, a sessão pode acabar cedo.
- Física de boneco de pano com 8 jogadores e colisão pode parecer injusta com latência.
- Receita fraca: só cosmético e dobrar moedas.

## Resultado

## Decisão

2026-11-18: proposta pelo `/idea-new` a pedido do usuário (gênero de estilingue com física, no estilo de Angry Birds sem copiar nome, personagens, arte nem fases). Primeira nota às cegas: 64,0, faixa de revisar.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 45,0, faixa: revisar. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
