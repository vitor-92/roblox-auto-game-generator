---
id: heavy-lift
name: Heavy Lift Co.
status: candidate
genre: co-op physics moving company, carry big fragile things together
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
  market: 1
  firstMinutes: 2
  comeBack: 2
  friends: 3
  depth: 2
  repeatable: 2
  ceiling: 2
prediction:
  d1: 16-24%
  sessionMinutes: 14-22
  ccu14d: 15-80 com anúncio de teto baixo
---

# Heavy Lift Co.

Empresa de mudanças cooperativa: 2 a 4 jogadores carregam juntos objetos enormes e frágeis (piano de cauda, aquário cheio, estátua, bolo de casamento de cinco andares) por caminhos absurdos até o caminhão. Cada batida tira valor da carga.

## Gancho

Quatro avatares do Roblox suando para carregar um piano de cauda por uma ponte de corda sobre um desfiladeiro, o piano inclinando para um lado e um dos quatro pendurado nele. A promessa: carregar junto uma coisa que não cabe, por um lugar onde ela não passa.

## Ciclo principal

Uma entrega dura de 2 a 4 minutos:

1. A equipe (2 a 4) pega um contrato no quadro do galpão: a carga, o lugar e o pagamento estão na tela. Quem está sozinho entra numa equipe aberta em até 10 s; se não houver, um ajudante-robô segura a outra ponta e segue o jogador.
2. Cada um segura a carga por um ponto de pega (botão único no celular: segurar e andar). O peso se divide por quem segura: carga pesada com pouca gente anda devagar e tomba.
3. O caminho tem portas estreitas, escadas em caracol, pontes de corda, esteiras, piso encerado, ventiladores, sprinklers. A carga tem física de verdade: bate, gira, escorrega. Cada batida tira parte do valor, mostrado numa barra em cima dela; cair no vazio perde a carga.
4. Colocar a carga no caminhão fecha a entrega: pagamento conforme o valor que sobrou e o tempo, dividido igualmente, com bônus de equipe cheia.
5. O dinheiro compra equipamentos que mudam o jeito de carregar (cintas, carrinho de mão, guincho, balões de hélio, almofadas de quina) e abre lugares novos: casa de três andares, museu, navio em tempestade, estação espacial sem gravidade.

Primeiro minuto: o jogador nasce no galpão já com um contrato curto na mão (um sofá por um corredor em L), com outra pessoa ou o robô na outra ponta.

## Motivo para voltar

- **Contratos do dia:** 3 contratos especiais iguais para todos, com ranking de valor entregue por equipe.
- **Quadro de contratos** que renova a cada 10 minutos, com um contrato raro de pagamento alto por vez.
- **Carga lendária da semana** (um dinossauro de museu, um iate): só equipe de 4 leva, e quem entrega ganha a miniatura para a estante.
- Estante de miniaturas das cargas entregues perfeitas (mais de 60 cargas), visível no canto de cada jogador no galpão.
- Sem cronômetro offline.

## Jogar com amigos

- O ciclo é carregar junto: sem a outra ponta, a carga não sai do lugar direito. Em chamada, a entrega vira gritaria de "vira, vira, para!".
- Equipe de amigos mantém a mesma equipe entre contratos e sobe o **nível da empresa**, que abre contratos maiores; cargas de 4 pegas só saem com 4 pessoas.
- No fim de cada entrega, ao lado de "próximo contrato", aparece "chamar amigo para a vaga" com a carga que a equipe poderia pegar com mais um.

## Momentos compartilháveis

- O aquário escorregando da mão na escada e a equipe inteira rolando atrás dele.
- Passar um piano por uma janela, com um jogador em cima dele.
- A carga a um metro do caminhão caindo no rio.
- Entrega perfeita de uma carga lendária com 4 amigos.

## Monetização

Nada aleatório é vendido. Equipamentos que mudam o carregamento só se compram com dinheiro do jogo.

| Produto | Tipo | Preço (Robux) | Quando aparece |
|---|---|---|---|
| Seguro da carga | Produto | 15, depois 30 e 60 no mesmo contrato | Quando a carga cai no vazio ou quebra: ela volta ao último ponto seguro com o valor que tinha |
| Renovar o quadro de contratos | Produto | 19 | Ao lado do relógio do quadro |
| Dobrar o pagamento da entrega | Produto | 15 | No fim de cada entrega, com o valor na tela, para a equipe inteira |
| Dia de bônus | Produto | 99 | Pagamento em dobro para o servidor por 15 min, com anúncio de quem comprou |
| Passe premium | Produto, por temporada de 4 semanas | 349 | Uniformes, caminhões e adesivos da temporada |

Para exibir: uniforme e caminhão da empresa (pintura, buzina, logotipo), estante de miniaturas das cargas lendárias, placa com o nível da empresa. Miniaturas lendárias de semanas passadas não voltam.

## Mercado

Jogos cooperativos de física em que um grupo carrega coisas valiosas e frágeis tiveram demanda grande em 2025 fora e dentro do Roblox (R.E.P.O., no PC, e as versões inspiradas nele no Roblox), quase sempre com tema de terror. Cooperativos melhores com amigos seguem entre os maiores da plataforma (99 Nights in the Forest). O espaço: o mesmo carregar junto, sem terror, com tema de mudança, para todas as idades e com o caos visível no ícone. Não temos dados atuais de CCU desses jogos; julgamento de memória.

## Arte e custo

Cargas e cenários em formas simples; cargas isoladas são fáceis de gerar por IA. Os avatares dos jogadores são os personagens. Reaproveita `PlayerData`, `Monetization`, `Leaderboard`, `Telemetry` e, do Star Garden, a loja que renova. Sistema novo: carregar em grupo com física (pegas com restrições, peso dividido), barra de valor, ajudante-robô, lugares montados à mão (5 no lançamento).

Servidor manda: a carga pertence ao servidor (posse de rede no servidor), que calcula batidas, valor e entrega.

## Notas

### Critérios v3 (2026-11-19)

Nota 45,8 na régua v3 (era 66,7 na v2, que saiu de uso). Portão falhando: Risco de execução. Faixa: revisar. 1 avaliador às cegas. Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`heavy-lift.1.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 2 | 2 |
| Gênero e momento (portão ≥ 1) | 1 | 1 |
| Ação central (portão ≥ 2) | 3 | 3 |
| Servidor vazio (portão ≥ 2) | 2 | 2 |
| Motivo para voltar | 2 | 2 |
| Social | 3 | 3 |
| Profundidade por custo | 1 | 1 |
| Desejo de gasto | 2 | 2 |
| Risco de execução (portão ≥ 1) | 0 | 0 |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, primeira nota às cegas, de 2026-11-18 (agente novo, só com o conceito e as âncoras). Nota 66,7: aquisição 16,7 de 30, retenção 33,3 de 45, receita 16,7 de 25. Os três portões passam. Faixa de revisar, 3,3 abaixo do corte. O proponente não deu nota.

| Critério | Nota às cegas | Justificativa do avaliador |
|---|---|---|
| Promessa no ícone | 2 | Quatro avatares com um piano numa ponte de corda se lê numa imagem; sem prova de que o tema de mudança gere curiosidade imediata |
| Momentos compartilháveis | 2 | A física gera tombos e quedas, humor leve; sem jogo de carregar sem terror no Roblox que prove clipes saindo do ciclo |
| Momento do mercado | 1 | A demanda provada é a do cooperativo de carregar com terror; tirar o terror tira a tensão dos comparáveis; a onda inspirada em R.E.P.O. é de 2025. Entre 1 e 2, o menor. Julgamento de memória |
| Primeiros 3 minutos | 2 | O texto descreve o nível 3 (contrato na mão, com pessoa ou robô), mas falta prova e depende de física fluida no celular; com o robô, vale como diversão sozinho |
| Motivo para voltar | 2 | Contratos do dia, quadro de 10 minutos e carga da semana, mas só o diário puxa de verdade; nada persistente crescendo |
| Jogar com amigos | 3 | A carga exige a outra ponta, cargas de 4 pegas só com 4, "chamar amigo para a vaga" a cada entrega. Prova citada: 99 Nights in the Forest |
| Profundidade | 2 | Semanas, no limite: equipamentos, nível da empresa, mais de 60 cargas; só 5 lugares feitos à mão, sem troca nem metajogo |
| Compras repetíveis | 2 | Seguro, dobrar pagamento e renovar quadro têm forma de nível 3, mas falta prova de conversão; o dinheiro do jogo tem pouco destino |
| Teto de gasto | 2 | Uniforme, caminhão, estante e placa visíveis; miniaturas lendárias são ganhas, não disputadas |

Ressalvas do avaliador:

- Aquisição: a demanda comprovada é carregar junto com terror; a ficha não mostra que a versão de mudança disputa o mesmo clique.
- Tudo depende de física de carga no servidor funcionando bem no celular e de coordenação entre desconhecidos sem voz.
- Retenção longa e receita se apoiam em 5 lugares feitos à mão e num dinheiro do jogo com pouco destino.

R.E.P.O., suas versões no Roblox e 99 Nights in the Forest citados de memória; não conferidos em fonte por nós.

## Riscos

- Carregar em grupo com física no servidor e latência pode ficar duro ou tremido no celular; é o primeiro protótipo a fazer.
- Com desconhecidos sem voz, a coordenação pode frustrar; o robô e as cargas de 2 pegas amenizam.
- Lugares feitos à mão custam conteúdo: 5 no lançamento podem cansar em poucas semanas.

## Resultado

## Decisão

2026-11-18: proposta pelo `/idea-new` (tema livre). Primeira nota às cegas: 66,7, faixa de revisar.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 45,8, faixa: revisar; portão: Risco de execução. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
