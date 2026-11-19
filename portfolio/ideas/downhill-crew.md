---
id: downhill-crew
name: Downhill Crew
status: candidate
genre: build a junk cart, ride it downhill together, see how far it goes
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
  social: 2
  depthCost: 2
  spend: 2
  execution: 0
scoresV2:
  icon: 2
  shareable: 2
  market: 2
  firstMinutes: 2
  comeBack: 3
  friends: 3
  depth: 2
  repeatable: 3
  ceiling: 2
prediction:
  d1: 16-24%
  sessionMinutes: 14-20
  ccu14d: 15-100 com anúncio de teto baixo
---

# Downhill Crew

Construir um carrinho de sucata e descer uma montanha sem fim com a equipe inteira em cima dele. Não há motor nem volante: o carrinho vira para o lado em que os passageiros se inclinam, e vai perdendo peças pelo caminho.

## Gancho

Quatro avatares do Roblox espremidos numa banheira com rodas de carrinho de supermercado, voando de uma rampa numa montanha, todos inclinados para o mesmo lado, uma roda se soltando no ar. A promessa: até onde essa geringonça desce antes de desmontar?

## Ciclo principal

Uma descida dura de 1 a 4 minutos:

1. Na oficina, no topo da montanha, o jogador monta o carrinho numa grade pequena: base (banheira, sofá, porta, canoa), rodas, e peças extras (asa-delta, mola, freio de pé, foguete de garrafa, para-choque de colchão). Há um carrinho inicial pronto.
2. Até 4 jogadores sobem no mesmo carrinho. Na descida, cada um tem só um controle: inclinar para a esquerda ou para a direita (dois botões grandes). O carrinho vira conforme a soma dos pesos; todos inclinados juntos fazem curva fechada, cada um para um lado faz o carrinho ir reto para a árvore.
3. A montanha é gerada por trechos: pasto, floresta, vila, pedreira, lago congelado, abismo com rampas. Bater arranca peças do carrinho; sem rodas ou sem base, a descida acaba. Sementes iguais para todos os carrinhos que descem ao mesmo tempo, lado a lado.
4. Pelo caminho há parafusos (moeda) e **caixas de peças**, cada uma com a peça desenhada do lado de fora. Postos de conserto a cada trecho deixam trocar uma peça quebrada por outra que a equipe carrega.
5. No fim: distância, parafusos e peças recolhidas divididos pela equipe, replay da batida final e "descer de novo".

Sozinho, o jogador desce na hora com o carrinho inicial e pode pular no carrinho de qualquer equipe com lugar vago no topo; um boneco de lastro ocupa o lugar vazio e se inclina junto com ele.

## Motivo para voltar

- **Descida do dia:** uma montanha fixa por dia, igual para todos, com ranking de distância por equipe.
- **Ferro-velho:** loja de peças com estoque que renova a cada 5 minutos; peças raras aparecem pouco, com preço à vista.
- **Avalanche** de hora em hora, por 10 minutos: a montanha fica coberta de neve, com peças de trenó que só aparecem nesse evento.
- Mais de 80 peças em 5 raridades, que mudam de verdade como o carrinho anda; trechos novos abrem conforme a maior distância da equipe.
- Sem cronômetro offline.

## Jogar com amigos

- O carrinho é pilotado pelo grupo: sem combinar para que lado inclinar, não faz curva. Em chamada, vira gritaria de "esquerda, ESQUERDA!".
- Peças de 3 e 4 lugares (ônibus escolar cortado, barco viking) só rendem com equipe cheia, e são as que vão mais longe.
- Cada passageiro leva uma peça própria para o carrinho da equipe.
- No fim da descida, "chamar amigo para o lugar vago" aparece ao lado de "descer de novo".

## Momentos compartilháveis

- A equipe inteira inclinando para o lado errado e voando do penhasco em câmera lenta.
- O carrinho chegando ao recorde só com a base e uma roda.
- Um amigo caindo do carrinho e sendo pego de volta por outro na rampa seguinte.
- Geringonças absurdas: sofá com asa-delta e seis foguetes de garrafa.

## Monetização

Nada aleatório é vendido: toda caixa e toda peça mostra o que é antes.

| Produto | Tipo | Preço (Robux) | Quando aparece |
|---|---|---|---|
| Consertar e continuar | Produto | 15, depois 30 e 60 na mesma descida | Quando o carrinho desmonta: volta com as peças do último posto, para a equipe inteira |
| Renovar o ferro-velho | Produto | 19 | Ao lado do relógio da loja |
| Peça específica | Produto | 29 a 199 | No ferro-velho, comprar direto uma peça que não está no estoque |
| Dobrar parafusos da descida | Produto | 15 | No fim de cada descida, para a equipe |
| Chamar a avalanche | Produto | 149 | Abre o evento para o servidor por 10 min, com anúncio |

Para exibir: o carrinho montado, estacionado na vaga do jogador no topo; pinturas, buzinas e bandeiras da equipe; peças raras e de avalanche; placa de recorde de distância.

## Mercado

Jogos de construir um veículo de peças e ver até onde ele vai têm demanda antiga e viva no Roblox (Build a Boat for Treasure há anos; em 2025, jogos de construir avião e ir o mais longe possível cresceram rápido). Quase todos são solo ou com cada um no seu veículo. O espaço: todos no mesmo carrinho, pilotado pelo peso do grupo, numa descida, com a geringonça desmontando no ícone. Julgamento de memória; não temos dados atuais de CCU desses jogos.

## Arte e custo

Peças de sucata são objetos comuns em formas simples (banheira, sofá, porta), fáceis de montar ou gerar. Montanha por trechos feitos de terreno simples e obstáculos básicos. Reaproveita `PlayerData`, `Monetization`, `Leaderboard`, `Telemetry`, a loja que renova e o evento com hora marcada do Star Garden, e o `Rng` determinístico para a montanha do dia. Sistema novo: física do carrinho com peças que se soltam, direção pela soma das inclinações, construção em grade, geração da montanha.

Servidor manda: o carrinho pertence ao servidor, que soma as inclinações, calcula batidas, distância e recompensa.

## Notas

### Critérios v3 (2026-11-19)

Nota 45,8 na régua v3 (era 79,3 na v2, que saiu de uso). Portão falhando: Risco de execução. Faixa: revisar. 1 avaliador às cegas. Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`downhill-crew.1.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 2 | 2 |
| Gênero e momento (portão ≥ 1) | 1 | 1 |
| Ação central (portão ≥ 2) | 3 | 3 |
| Servidor vazio (portão ≥ 2) | 2 | 2 |
| Motivo para voltar | 2 | 2 |
| Social | 2 | 2 |
| Profundidade por custo | 2 | 2 |
| Desejo de gasto | 2 | 2 |
| Risco de execução (portão ≥ 1) | 0 | 0 |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, primeira nota às cegas, de 2026-11-18 (agente novo, só com o conceito e as âncoras). Nota 79,3: aquisição 20,0 de 30, retenção 37,7 de 45, receita 21,7 de 25. Os três portões passam. Faixa de protótipo, 9,3 acima do corte. O proponente não deu nota.

| Critério | Nota às cegas | Justificativa do avaliador |
|---|---|---|
| Promessa no ícone | 2 | Banheira com rodas, quatro avatares, roda soltando no ar: clara e um pouco diferente; "veículo de sucata que vai longe" já é imagem conhecida no Roblox |
| Momentos compartilháveis | 2 | Queda do penhasco e replay da batida são engraçados ocasionais; dependem de uma física ainda não construída |
| Momento do mercado | 2 | Demanda viva (construir veículo e ir longe) com diferencial claro (todos no mesmo carrinho); a onda é de 2025 e já tem clones. Julgamento de memória |
| Primeiros 3 minutos | 2 | Diversão em menos de 1 minuto sozinho, com carrinho inicial; o "junto" depende de vaga em carrinho alheio |
| Motivo para voltar | 3 | Descida do dia, ferro-velho a cada 5 minutos e avalanche de hora em hora. Prova citada: Grow a Garden. Ressalva: sem crescimento offline, só a descida do dia puxa retorno entre dias |
| Jogar com amigos | 3 | Direção coletiva, peças de 3 e 4 lugares, "chamar amigo para o lugar vago" no fim da descida. Prova citada: 99 Nights in the Forest e Dead Rails |
| Profundidade | 2 | Semanas: mais de 80 peças em 5 raridades e trechos que abrem por distância; sem troca nem metajogo |
| Compras repetíveis | 3 | Consertar e continuar na batida, dobrar parafusos no fim, renovar o ferro-velho. Prova citada: estoque pago do Grow a Garden e reviver pago do 99 Nights in the Forest |
| Teto de gasto | 2 | Carrinho estacionado na vaga, pinturas, peças raras e placa de recorde; sem troca nem escassez entre jogadores |

Ressalvas do avaliador:

- Tudo depende de um sistema novo e arriscado: física de veículo com quatro passageiros no servidor, peças que se soltam e direção por soma de inclinações, com latência no celular.
- Aquisição só mediana: gênero já explorado, e pilotar junto é difícil de mostrar numa imagem parada.
- Vender peça específica que muda o desempenho encosta em vantagem paga num jogo com ranking diário; teto limitado, nada é disputado nem trocado.

As provas citadas (Grow a Garden, 99 Nights in the Forest, Dead Rails) e a onda de construir e ir longe de 2025 são julgamento de memória, não conferidos em fonte por nós.

## Riscos

- Física de veículo com 4 passageiros no servidor e latência: a direção pode responder com atraso no celular.
- Peça específica por Robux fica perto de vantagem paga, já que as peças mudam o desempenho.
- Com desconhecidos, inclinar junto pode frustrar; o boneco de lastro e o carrinho solo amenizam.

## Resultado

## Decisão

2026-11-18: proposta pelo `/idea-new` (tema livre). Primeira nota às cegas: 79,3, faixa de protótipo.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 45,8, faixa: revisar; portão: Risco de execução. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
