---
id: rocket-yard
name: Rocket Yard
status: candidate
slot: slot-03
genre: space program tycoon
author: Claude
date: 2026-11-17
viability: C
requirements:
  original: yes
  allAges: yes
  audience16: yes
  languages: yes
  mobileFirst: yes
  noPaidRandom: yes
  serverAuthority: yes
  artFeasible: yes
scores:
  icon: 2
  shareable: 2
  market: 2
  firstMinutes: 2
  comeBack: 2
  friends: 1
  depth: 2
  repeatable: 3
  ceiling: 1
prediction:
  d1: sem previsão
  sessionMinutes: sem previsão
  ccu14d: sem previsão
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

Critérios v2 (2026-11-17). Nota 65,0: aquisição 20 de 30, retenção 26,7 de 45, receita 18,3 de 25. Faixa de revisar.

- Promessa no ícone 2: foguete subindo é claro.
- Momentos compartilháveis 2: lançamento que explode ou bate recorde rende clipe ocasional.
- Momento do mercado 2: tycoon tem demanda; foguete não está cheio de clones.
- Primeiros 3 minutos 2: primeiro lançamento em 45 s, sozinho.
- Motivo para voltar 2: expedições offline, janelas e contratos; o ciclo principal é ativo.
- Jogar com amigos 1: os outros veem o lançamento, sem interação.
- Profundidade 2: marcos, peças, fábrica, renascimento.
- Compras repetíveis 3: terminar expedição, combustível, prolongar janela.
- Teto de gasto 1: pouco para exibir além do recorde.

Ponto fraco: jogar com amigos e teto de gasto. Viabilidade C: maior escopo do portfólio.

## Riscos

- **Escopo:** subiu com expedições e contratos. Mitigação: M1 só com lançamento e peças; expedições no M2 (o que segura o jogador), contratos no M3.
- **Voo repetitivo:** se lançar cansar, as expedições viram o jogo e o foguete vira só a porta de entrada. Medir lançamentos por sessão e abandono no voo.
- **Concorrência com o Star Garden:** os dois jogos agora usam cronômetro offline como gancho. Bom para reaproveitar código, mas o portfólio fica menos diverso; se o Star Garden provar o gancho, o Rocket Yard herda a lição.

## Decisão

2026-11-17: conceito revisado pelo Claude (71,3 na v1). Pelos critérios v2 a nota é 65,0, faixa de revisar: não construir sem uma mecânica de grupo (lançamento cooperativo ou missão do servidor). Se um dia aprovado, atualizar `games/slot-03/PLAN.md` com expedições, janelas, contratos e os produtos novos antes do M1.
