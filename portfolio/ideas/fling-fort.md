---
id: fling-fort
name: Fling Fort
status: candidate
genre: team slingshot physics PvP, build then fling
author: Claude, a pedido do usuário (gênero de estilingue com física)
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
  genre: 2
  action: 3
  emptyServer: 2
  comeBack: 1
  social: 2
  depthCost: 3
  spend: 2
  execution: 0
scoresV2:
  icon: 2
  shareable: 2
  market: 2
  firstMinutes: 1
  comeBack: 2
  friends: 3
  depth: 2
  repeatable: 2
  ceiling: 2
prediction:
  d1: 15-22%
  sessionMinutes: 12-18
  ccu14d: 10-60 com anúncio de teto baixo
---

# Fling Fort

Gênero de estilingue com física e torres que desabam, em times. A munição é o próprio avatar do jogador.

## Gancho

O avatar do Roblox de um jogador voando de cabeça, em boneco de pano, de um estilingue gigante direto num forte de blocos do time rival, com o forte desabando e a coroa dourada do topo caindo na água. A promessa: você é a munição.

## Ciclo principal

Partida de 3 minutos, 2 times de até 4 jogadores, cada time na sua ilha, frente a frente sobre a água:

1. **Construir (45 s):** cada time recebe uma pilha de blocos (madeira, pedra, vidro, molas) e monta um forte em volta da sua coroa, no alto de um pedestal. Arrastar e soltar no celular, com encaixe em grade; há três fortes prontos para quem não quer construir.
2. **Lançar (2 min):** cada jogador tem um estilingue gigante na beira da ilha. Puxar para trás e soltar lança o próprio avatar, que voa em boneco de pano e bate no forte rival com a física do Roblox. Depois de 4 s, ele volta ao estilingue. A linha de mira aparece só no começo do arco.
3. **Trajes de lançamento** escolhidos antes de cada tiro, todos ganhos jogando: Normal; Pedra (pesado, derruba paredes); Mola (quica e bate duas vezes); Trio (se divide em três miniaturas no ar); Balão (sobe e cai na vertical, bom para atingir o topo).
4. Derrubar a coroa rival do pedestal até a água vence na hora. Se o tempo acaba, vence quem destruiu mais blocos.
5. Fim: replay em câmera lenta da queda da coroa, com o nome de quem deu o golpe; recompensa (moedas, pontos do passe) e a próxima partida em 15 s, com os mesmos times.

Quem entra cai direto na próxima partida, no time com menos gente. Com menos de 4 pessoas no servidor, a partida vira 1 contra 1 ou 2 contra 2, com fortes menores.

## Motivo para voltar

- Missões diárias e semanais ("derrube 2 coroas", "lance 20 vezes de Mola") que dão pontos de passe.
- Passe de temporada de 4 semanas, 30 níveis, com trilha grátis e premium (trajes, rastros, coroas).
- Mapa novo a cada temporada (ilhas com vento, gelo que escorrega, ponte entre ilhas) e um bloco novo (borracha, ímã).
- Ranqueada por temporada, com prêmio de faixa no fim.
- Sem cronômetro offline: o motivo para voltar é a partida, as missões e o passe.

## Jogar com amigos

- O jogo é time contra time: grupo do Roblox entra junto no mesmo time.
- **Lançamento combinado:** dois do mesmo time que acertam o mesmo trecho do forte com menos de 1 s de diferença dão "dupla pancada", que dobra o dano. Combina melhor com quem está em chamada com você.
- Construir junto nos 45 s: um põe as paredes, outro as molas.
- Servidor privado com código, para jogar só entre amigos; o botão de convidar fica no fim da partida, ao lado de "jogar de novo".

## Momentos compartilháveis

- O avatar do amigo voando em boneco de pano e atravessando três paredes até a coroa.
- O tiro que erra tudo, quica numa mola e volta para o próprio forte, derrubando a própria coroa.
- O forte inteiro desabando em câmera lenta no replay.
- Fortes absurdos montados em 45 s (torre de vidro, labirinto de molas).

## Monetização

Nada comprado dá vantagem na partida: trajes de lançamento só se ganham jogando; nada aleatório é vendido.

| Produto | Tipo | Preço (Robux) | Quando aparece |
|---|---|---|---|
| Dobrar a recompensa da partida | Produto | 15 | No fim de cada partida, com os valores na tela |
| Nível do passe | Produto | 25 por nível | Pula um nível; o prêmio está visível |
| Festa de fogos | Produto | 99 | Pontos de passe em dobro para o servidor por 15 min, com anúncio de quem comprou |
| Passe premium | Produto, por temporada | 399 | Trilha premium com trajes, rastros e coroas |

Cosméticos de compra direta: aparência do avatar em voo (cometa, pato de borracha, astronauta), rastros no ar, efeito de impacto (confete, tinta), aparência da coroa do time, tema dos blocos do forte, emotes de vitória. Skins de temporada saem da loja e não voltam; um rastro lendário por temporada com estoque numerado ("#0231 de 5.000").

## Mercado

Jogos de destruição e física em time são antigos no Roblox (Doomspire Brickbattle, de destruir torres rivais, é um dos clássicos) e jogos de boneco de pano e de arremessar jogadores aparecem com frequência entre os populares. Jogos de estilingue com torres de blocos são conhecidos de celular, mas no Roblox não há um grande que una estilingue, forte montado pelo time e o avatar como munição. Não temos dados atuais de CCU desses jogos; julgamento de memória.

## Arte e custo

Blocos são peças básicas do Roblox; o avatar é a munição, então não há personagem para desenhar. Ilhas, estilingue e coroa em formas simples. Reaproveita da base `Telemetry`, `PlayerData`, `Monetization` e `Leaderboard`; o passe pode partir do sistema do HortiGang.

Servidor manda: lançamento validado no servidor (força e ângulo dentro do limite) e física dos blocos rodando no servidor; o dano e a coroa são decididos lá. Sistema novo: construção em grade com tempo, física de destruição com limite de peças para não pesar no celular, replay.

## Notas

### Critérios v3 (2026-11-19)

Nota 48,8 na régua v3 (era 66,0 na v2, que saiu de uso). Portão falhando: Risco de execução. Faixa: revisar. 3 avaliadores às cegas, mediana por critério. Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`fling-fort.1.md`, `fling-fort.2.md`, `fling-fort.3.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 2 | 3 / 2 / 2 |
| Gênero e momento (portão ≥ 1) | 2 | 2 / 2 / 2 |
| Ação central (portão ≥ 2) | 3 | 3 / 3 / 3 |
| Servidor vazio (portão ≥ 2) | 2 | 2 / 2 / 2 |
| Motivo para voltar | 1 | 1 / 1 / 2 |
| Social | 2 | 2 / 2 / 2 |
| Profundidade por custo | 3 | 3 / 3 / 3 |
| Desejo de gasto | 2 | 2 / 2 / 2 |
| Risco de execução (portão ≥ 1) | 0 | 0 / 0 / 0 |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, primeira nota às cegas, de 2026-11-18 (agente novo, só com o conceito e as âncoras). Nota 66,0: aquisição 20,0 de 30, retenção 29,3 de 45, receita 16,7 de 25. Os três portões passam. Faixa de revisar, 4,0 abaixo do corte. O proponente não deu nota.

| Critério | Nota às cegas | Justificativa do avaliador |
|---|---|---|
| Promessa no ícone | 2 | Avatar em boneco de pano voando contra um forte que desaba: promessa clara e um pouco diferente; jogos de ragdoll e arremesso são comuns no Roblox |
| Momentos compartilháveis | 2 | Tiro que volta e derruba a própria coroa, forte desabando no replay: engraçado com frequência, mas acaso da física, não situação social que o ciclo produz |
| Momento do mercado | 2 | Demanda por destruição em time (Doomspire Brickbattle) e por ragdoll; estilingue + forte do time + avatar como munição é diferencial claro. Sem onda começando; julgamento de memória |
| Primeiros 3 minutos | 1 | Quem entra espera a partida atual, 15 s de intervalo e 45 s de construção antes do primeiro lançamento; mínimo de 2 pessoas e sem bots |
| Motivo para voltar | 2 | Só missões diárias e semanais têm hora marcada; passe, mapa de temporada e ranqueada são de ritmo mensal |
| Jogar com amigos | 3 | Time contra time, grupo no mesmo time, construir junto, dano dobrado em lançamento sincronizado, convite no fim de cada partida. Prova citada: RIVALS |
| Profundidade | 2 | Semanas: 5 trajes, passe de 30 níveis, ranqueada; sem coleção grande, troca ou metajogo |
| Compras repetíveis | 2 | Dobrar recompensa a cada partida, nível do passe, festa de fogos; mas as moedas dobradas não têm uso claro (trajes só jogando) |
| Teto de gasto | 2 | Aparência em voo, rastros, coroa e tema do forte visíveis; rastro numerado aponta para 3, mas sem troca a raridade é pouco disputada |

Ressalvas do avaliador:

- Primeiros minutos: rodada com fase de construção, sem bots e com mínimo de 2 jogadores deixa o novato esperando antes do primeiro lançamento.
- A promessa depende de física de boneco de pano e blocos soltos no servidor, que pode travar celular fraco e parecer injusta com latência.
- Receita apoiada num dobrador de moedas sem uso claro e em cosméticos sem troca.

RIVALS como prova de times de amigos em partidas curtas não foi conferido em fonte por nós; Doomspire Brickbattle é citado de memória.

## Riscos

- Física com muitas peças soltas pode travar celulares fracos e dar diferença entre o que cada jogador vê; precisa de limite de blocos e teste em celular cedo.
- Lançar com boneco de pano depende da posse de rede do personagem; acertos podem parecer injustos com latência.
- Precisa de pelo menos 2 pessoas para ter graça; sem bots no conceito.
- Construir em 45 s no celular pode ser difícil; os fortes prontos são a saída.

## Resultado

## Decisão

2026-11-18: proposta pelo `/idea-new` a pedido do usuário (gênero de estilingue com física, no estilo de Angry Birds sem copiar nome, personagens, arte nem fases). Primeira nota às cegas: 66,0, faixa de revisar.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 48,8, faixa: revisar; portão: Risco de execução. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
