---
id: colossus-climb
name: Colossus Climb
status: candidate
genre: co-op boss climb, a whole server scales a walking giant
author: Claude
date: 2026-11-18
viability: C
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
  comeBack: 2
  social: 3
  depthCost: 1
  spend: 2
  execution: 0
scoresV2:
  icon: 2
  shareable: 2
  market: 2
  firstMinutes: 2
  comeBack: 2
  friends: 3
  depth: 2
  repeatable: 2
  ceiling: 2
prediction:
  d1: 15-24%
  sessionMinutes: 14-22
  ccu14d: 15-100 com anúncio de teto baixo
---

# Colossus Climb

Um robô de brinquedo do tamanho de uma montanha anda pelo mapa, e os 12 jogadores do servidor escalam o corpo dele juntos para arrancar os parafusos gigantes que o mantêm de pé, enquanto ele se sacode, coça as costas e tenta derrubá-los.

## Gancho

Avatares do Roblox minúsculos pendurados no braço de um robô de lata colossal que anda acima das nuvens, um deles segurando a mão de outro que escorregou, e um parafuso dourado brilhando no ombro do gigante. A promessa: o chefão é a fase.

## Ciclo principal

Uma escalada dura de 3 a 5 minutos:

1. O colosso anda em círculo pelo mapa. Os jogadores pulam nele pelos pés quando ele pisa perto da vila, ou por plataformas de lançamento.
2. **Escalar:** o corpo dele é um percurso que se mexe: placas, escadas de rebite, cabos, engrenagens girando. Segurar o botão de agarrar gruda o avatar numa superfície; uma barra de fôlego cai enquanto ele está pendurado e enche quando está de pé.
3. **O colosso reage:** de tempos em tempos ele avisa (apito e luz) e se sacode, passa a mão nas costas, solta vapor, inclina o corpo. Quem não estiver agarrado ou abrigado cai, de paraquedas, e precisa subir de novo.
4. **Parafusos:** há 6 parafusos gigantes pelo corpo (joelho, costas, ombro, cabeça). Arrancar um pede que 2 ou mais jogadores girem a chave ao mesmo tempo, por 10 s, enquanto os outros os seguram contra as sacudidas. Cada parafuso dá peças fixas e conhecidas a todos os que estavam no colosso.
5. Com os 6 fora, o colosso senta e desliga, todos descem pelo escorregador do braço e recebem a recompensa final. Outro colosso entra em 30 s.

Peças viram equipamento que muda a escalada: luvas de ímã, gancho com corda, botas de mola, mochila-planador. Cada colosso (são 5: o robô de lata, o caranguejo de ferro-velho, o golem de blocos, o polvo de mangueiras, o dragão de papelão) dá peças diferentes, e tem três níveis de dificuldade.

Quem entra no meio nasce numa plataforma de lançamento e chega ao colosso em 15 s. Com poucos jogadores, os parafusos pedem menos gente e ajudantes-robôs seguram a chave.

## Motivo para voltar

- **Colosso da hora:** de hora em hora, por 15 minutos, entra uma versão dourada com peças que só ela dá.
- **Contratos do dia:** 3 metas diárias ("arranque 4 parafusos de ombro") com peças raras.
- **Titã da semana:** um colosso especial no fim de semana, que pede servidor cheio.
- Árvore de equipamento com mais de 60 itens, 3 níveis por colosso e placa de recordes de tempo por equipe.
- Sem cronômetro offline.

## Jogar com amigos

- O jogo é cooperativo o tempo todo: parafuso pede duas pessoas na chave, e segurar a mão de quem escorregou o salva da queda.
- Grupo de amigos forma uma **equipe de escalada**, ligada por uma corda: se um cai, fica pendurado nos outros em vez de cair.
- Recordes de tempo por equipe, e peças em dobro no primeiro colosso do dia em grupo.
- "Chamar amigo para a corda" aparece no fim de cada colosso, ao lado de "próximo colosso".

## Momentos compartilháveis

- A sacudida que derruba oito jogadores de uma vez, e dois se salvando pela mão.
- O último parafuso saindo e o gigante sentando com todos em cima.
- Um amigo pendurado na corda balançando por baixo do braço do colosso.
- A vista do alto da cabeça dele, com o servidor todo lá.

## Monetização

Nada aleatório é vendido: cada parafuso dá peças fixas, mostradas antes.

| Produto | Tipo | Preço (Robux) | Quando aparece |
|---|---|---|---|
| Voltar para onde caiu | Produto | 15, depois 30 e 60 no mesmo colosso | Ao cair: um jato leva o jogador de volta ao ponto da queda |
| Dobrar as peças do colosso | Produto | 19 | Na recompensa final, com as peças na tela |
| Fôlego extra (30 min) | Produto | 39 | A barra de fôlego cai 25% mais devagar |
| Chamar o colosso dourado | Produto | 149 | Abre o Colosso da hora para o servidor, com anúncio de quem comprou |
| Passe de temporada premium | Produto, a cada 4 semanas | 349 | Aparências de equipamento, cordas e paraquedas da temporada |

Para exibir: equipamento raro no avatar (luvas douradas, planador de dragão), corda e paraquedas da equipe, peças do Titã da semana que não voltam, placa de recorde.

## Mercado

Cooperativos melhores com amigos estão entre os maiores do Roblox (99 Nights in the Forest), jogos de escalada em grupo cresceram em 2025 depois do sucesso de PEAK no PC, e chefões enfrentados pelo servidor inteiro são comuns em jogos de luta e de anime, sempre como arena. O espaço: o chefão como percurso, escalado por todos ao mesmo tempo, sem combate, com a escala do gigante no ícone. Julgamento de memória; não temos dados atuais de CCU desses jogos.

## Arte e custo

Os colossos são montados de peças básicas grandes (lata, blocos, mangueiras), sem malha; os avatares são os personagens. Reaproveita `PlayerData`, `Monetization`, `Leaderboard`, `Telemetry` e o evento com hora marcada do Star Garden. Sistemas novos e caros: um corpo gigante animado em que os jogadores andam e se agarram (personagens sobre peças móveis no Roblox escorregam e tremem com latência), agarrar com fôlego, reações do colosso, corda de equipe, 5 colossos feitos à mão. Viabilidade C.

Servidor manda: posição do colosso, quedas, parafusos e recompensa decididos no servidor.

## Notas

### Critérios v3 (2026-11-19)

Nota 45,8 na régua v3 (era 70,0 na v2, que saiu de uso). Portão falhando: Risco de execução. Faixa: revisar. 3 avaliadores às cegas, mediana por critério. Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`colossus-climb.1.md`, `colossus-climb.2.md`, `colossus-climb.3.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 2 | 2 / 2 / 2 |
| Gênero e momento (portão ≥ 1) | 1 | 2 / 1 / 1 |
| Ação central (portão ≥ 2) | 3 | 3 / 3 / 3 |
| Servidor vazio (portão ≥ 2) | 2 | 2 / 2 / 2 |
| Motivo para voltar | 2 | 2 / 2 / 2 |
| Social | 3 | 3 / 3 / 3 |
| Profundidade por custo | 1 | 1 / 1 / 1 |
| Desejo de gasto | 2 | 2 / 2 / 2 |
| Risco de execução (portão ≥ 1) | 0 | 0 / 0 / 0 |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, primeira nota às cegas, de 2026-11-18 (agente novo, só com o conceito e as âncoras). Nota 70,0: aquisição 20,0 de 30, retenção 33,3 de 45, receita 16,7 de 25. Os três portões passam. Faixa de protótipo, exatamente no corte. O proponente não deu nota.

| Critério | Nota às cegas | Justificativa do avaliador |
|---|---|---|
| Promessa no ícone | 2 | Avatares minúsculos num robô do tamanho de uma montanha: clara e um pouco diferente; sem jogo parecido no Roblox que prove clique |
| Momentos compartilháveis | 2 | A sacudida que derruba oito e o salvamento pela mão; depende de a física funcionar, sem comparável |
| Momento do mercado | 2 | Demanda viva por cooperativo e escalada em grupo, com diferencial claro (chefão como percurso, sem combate); a escalada pós-PEAK já tem vários jogos. Julgamento de memória |
| Primeiros 3 minutos | 2 | Chega ao colosso em 15 s e já escala; a cooperação real vem depois, e agarrar com fôlego no celular precisa ser aprendido |
| Motivo para voltar | 2 | Colosso da hora, contratos do dia e titã da semana encostam no 3, mas são todos do mesmo tipo, sem offline nem estoque; titã depende de servidor cheio |
| Jogar com amigos | 3 | Parafuso pede duas pessoas, corda de equipe, "chamar amigo para a corda" ao fim de cada colosso. Prova citada: 99 Nights in the Forest |
| Profundidade | 2 | Semanas: 5 colossos com 3 níveis, mais de 60 itens, recordes; sem troca nem metajogo, peças fixas |
| Compras repetíveis | 2 | Voltar para onde caiu, dobrar peças, fôlego extra; cair custa pouco, sem prova de que essa compra converte |
| Teto de gasto | 2 | Equipamento raro no avatar, peças do titã que não voltam, passe; drop fixo e sem troca, raridade não disputada |

Ressalvas do avaliador:

- Risco técnico contamina três notas: avatares sobre um corpo gigante em movimento, com 12 jogadores no celular, podem escorregar e tremer.
- Conteúdo caro e finito: cinco colossos feitos à mão sustentam semanas, não meses.
- Receita frágil: a queda é barata demais para vender o retorno, o fôlego extra beira vantagem paga e nada é raro o bastante para ser disputado.

99 Nights in the Forest e os jogos de escalada pós-PEAK foram citados de memória; não conferidos em fonte por nós. A nota fica exatamente no corte: qualquer critério que caia um ponto tira a ideia da faixa.

## Riscos

- Tecnicamente o mais difícil do portfólio: avatares sobre um corpo gigante em movimento, com 12 jogadores e celular.
- Conteúdo caro: cada colosso é uma fase animada feita à mão.
- Fôlego extra pago fica perto de vantagem paga.
- Sem prova de que escalada cooperativa sem combate segura jogadores por semanas.

## Resultado

## Decisão

2026-11-18: proposta pelo `/idea-new` (tema livre). Primeira nota às cegas: 70,0, faixa de protótipo.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 45,8, faixa: revisar; portão: Risco de execução. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
