---
id: rocket-yard
name: Rocket Yard
status: candidate
slot: slot-03
genre: space program tycoon
author: Claude
date: 2026-11-17
requirements:
  original: yes
  allAges: yes
  englishFirst: yes
  mobileFirst: yes
  firstMinute: yes
  noPaidRandom: yes
  serverAuthority: yes
  artFeasible: yes
scores:
  retention: 2
  monetization: 3
  coreLoop: 2
  social: 2
  audience16: 2
  demand: 2
  sessionDepth: 2
  differentiation: 2
  buildCost: 1
  liveOps: 3
---

# Rocket Yard

Plano detalhado em `games/slot-03/PLAN.md`, escrito antes destes critérios. Primeira avaliação (2026-11-17): nota 59, faixa de revisar, fraca em motivo para voltar e compras repetíveis. Esta versão propõe mudanças no conceito para esses dois pontos; se a ideia for escolhida, o `PLAN.md` precisa ser atualizado com elas antes de construir.

## Gancho

Monte um foguete, lance e veja ele subir para o servidor inteiro; a altitude vira dinheiro, e cada órbita alcançada abre expedições que trazem peças raras enquanto você está fora.

## Ciclo principal

1. Montar o foguete (motor, tanque, ponta, propulsores).
2. Lançar; acertar a separação de estágios para ganhar altitude.
3. Receber dinheiro e ciência; comprar peças e máquinas.
4. Ao alcançar órbita ou mais, mandar uma sonda numa expedição com tempo real.
5. Voltar quando a expedição termina: ciência, peças raras e plantas de peças que não se compram.

## Mudanças propostas (2026-11-17)

### Para o motivo para voltar

1. **Expedições com tempo real.** Cada destino alcançado libera expedições de sonda (30 min, 2 h, 8 h) que correm com o jogador fora do jogo. Voltam com ciência, combustível especial e, com chance mostrada antes de partir, plantas de peças raras que não existem na loja. Começa com 1 espaço de sonda; mais espaços vêm de marcos e de passe. É o mesmo gancho do crescimento offline do Star Garden, que reaproveita o código de tempo (`os.time`, prontidão, coleta).
2. **Janelas de lançamento globais.** A cada 2 horas, uma janela de 15 minutos para um destino (Lua, Marte...) igual em todos os servidores, calculada pelo relógio como o estoque do Star Garden. Lançamentos nessa janela rendem o dobro de ciência para aquele destino. Cria hora marcada e servidor cheio de lançamentos ao mesmo tempo.
3. **Contratos diários.** Três contratos por dia, iguais para todos ("chegue a 80 km com só dois estágios", "5 separações perfeitas seguidas"), que pagam ciência e plantas de peças. Sequência de dias com bônus crescente (`DailyReward` já existe na base).

A fábrica continua como renda de base, com o teto de ausência de 4 horas.

### Para compras repetíveis

| Produto | Tipo | Preço (Robux) | Por que é repetível |
|---|---|---|---|
| Terminar expedição agora | Produto | 19 a 49 | Escalado ao tempo restante; aparece a cada expedição |
| Espaço extra de sonda | Game pass | 199 | Duas sondas ao mesmo tempo |
| Combustível premium | Produto | 39 | Próximos cinco lançamentos com 50% a mais de altitude (já no plano) |
| Prolongar janela | Produto | 49 | Mais 10 minutos de janela para o servidor inteiro, com anúncio do comprador |
| Pular contrato | Produto | 19 | Troca um contrato do dia pelo próximo da lista fixa (nada sorteado) |
| Impulso do servidor | Produto | 129 | Já no plano |
| Pacote de dinheiro | Produto | 49 / 149 / 399 | Escalado à renda atual (já no plano) |

Sem itens aleatórios pagos: a chance de planta rara vem só da expedição jogada, mostrada antes de partir; o Robux só encurta o tempo. O placar de altitude continua separando lançamentos com combustível premium.

## Social

Todo o servidor vê os lançamentos e o placar de recordes; as janelas globais concentram lançamentos no mesmo momento. Ideia para depois: missão coletiva semanal (soma da altitude de todos do servidor até Marte).

## Público

Tema espacial e engenharia agradam a 16+ e adultos; visual de foguete e explosões leves continua liberado para todas as idades.

## Arte e custo

Foguetes, plataformas e sondas de formas simples; cenário por camadas com céu e partículas. Expedições e contratos são telas e tabelas, sem modelos novos. Reaproveita da base: `PlayerData`, `DailyReward`, `Leaderboard`, `Monetization`, `UIKit`; do Star Garden, a lógica de tempo real, janela global e "terminar agora".

## Notas

- **Motivo para voltar 2** (era 1): expedições offline, janelas com hora marcada e contratos diários dão três motivos para abrir o jogo amanhã. Não é 3 porque o ciclo principal (lançar) é ativo e o offline é secundário; no Star Garden o próprio ciclo é offline. Sem prova com jogadores.
- **Compras repetíveis 3** (era 2): "terminar agora" escalado ao tempo, combustível consumível e compras para o servidor são a categoria que mais rende em jogos com cronômetro; agora existe um ponto de compra a cada expedição. Prova: o padrão é o mesmo dos maiores jogos de horta e criação com tempo real; ainda não medido por nós.
- **Ciclo principal 2:** lançar com a separação de estágios como habilidade é bom no papel; não testado.
- **Social 2:** placar, lançamentos visíveis e janelas globais; nada para trocar nem cooperar ainda.
- **Público 16+ 2:** tema espacial e engenharia.
- **Demanda 2:** tycoon e simulador com tempo real são grandes; foguete não é tendência agora.
- **Profundidade 2:** marcos de altitude, peças, fábrica, expedições e renascimento sustentam semanas; sessões de 12 min ou mais dependem do voo não cansar.
- **Diferencial 2:** foguete subindo à vista do servidor; expedições são comuns no gênero.
- **Custo para construir 1:** continua o maior escopo do portfólio (voo, peças com visual, fábrica, expedições, contratos), mesmo reaproveitando a lógica de tempo do Star Garden.
- **Conteúdo barato 3** (era 2): contratos, expedições, destinos e peças são tabelas; um destino novo pede só uma camada de cenário.

Nota nova: 71,3 (era 59). Faixa de protótipo.

## Riscos

- **Escopo:** subiu com expedições e contratos. Mitigação: M1 só com lançamento e peças; expedições no M2 (o que segura o jogador), contratos no M3.
- **Voo repetitivo:** se lançar cansar, as expedições viram o jogo e o foguete vira só a porta de entrada. Medir lançamentos por sessão e abandono no voo.
- **Concorrência com o Star Garden:** os dois jogos agora usam cronômetro offline como gancho. Bom para reaproveitar código, mas o portfólio fica menos diverso; se o Star Garden provar o gancho, o Rocket Yard herda a lição.

## Decisão

2026-11-17: conceito revisado pelo Claude, nota 71,3. Aguardando escolha do usuário. Se aprovado, atualizar `games/slot-03/PLAN.md` com expedições, janelas, contratos e os produtos novos antes do M1.
