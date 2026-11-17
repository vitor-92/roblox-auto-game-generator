---
id: rocket-yard
name: Rocket Yard
status: candidate
slot: 03-rocket-yard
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
  icon: 1
  shareable: 2
  market: 1
  firstMinutes: 2
  comeBack: 3
  friends: 2
  depth: 2
  repeatable: 3
  ceiling: 2
prediction:
  d1: sem previsão
  sessionMinutes: sem previsão
  ccu14d: sem previsão
---

# Rocket Yard

Plano detalhado em `games/03-rocket-yard/PLAN.md`, escrito antes destes critérios. Revisado duas vezes em 2026-11-17: primeiro em motivo para voltar e compras repetíveis, depois em jogar com amigos e teto de gasto; se a ideia for escolhida, o `PLAN.md` precisa ser atualizado com elas antes de construir.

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
| Encher o megafoguete | Produto | 79 | Completa o que falta para o servidor inteiro, com anúncio do comprador |
| Itens da Galeria Exclusiva | Produto | 25 a 299 | Acabamentos e plataformas com preço fixo |

Sem itens aleatórios pagos: a chance de planta rara vem só da expedição jogada, mostrada antes de partir; o Robux só encurta o tempo. O placar de altitude continua separando lançamentos com combustível premium.

## Jogar com amigos

Mudanças propostas em 2026-11-17 (segunda revisão), para o jogo ser melhor em grupo:

1. **Lançamento em tripulação.** De 2 a 4 jogadores sobem na mesma plataforma e montam um foguete só: cada um contribui com a peça de um encaixe (motor de um, tanque de outro). Na subida, todos precisam acertar a separação de estágio ao mesmo tempo; a sincronia dá bônus de altitude. Todos recebem a recompensa inteira, mais 25% por tripulante. Um botão "Chamar tripulação" manda o convite do Roblox para os amigos.
2. **Megafoguete do servidor.** Na praça central há um foguete gigante que o servidor inteiro abastece doando combustível e ciência. Quando enche, sai um lançamento que todos assistem juntos, com contagem regressiva, e todos os que doaram ganham recompensa e chance de planta rara.
3. **Emprestar peça.** Visitando a base de um amigo, dá para emprestar uma peça por um lançamento. Quem empresta ganha parte da ciência.
4. **Contratos de dupla.** Um dos três contratos diários só se completa em tripulação.

Os outros jogadores continuam vendo cada lançamento e o placar de recordes; as janelas globais concentram lançamentos no mesmo momento.

## O que há para exibir (teto de gasto)

Mudanças propostas em 2026-11-17 (segunda revisão), para existir status visível e disputado:

1. **Acabamentos de foguete com raridade.** As expedições trazem pinturas, chamas coloridas e rastros em cinco raridades. O acabamento aparece no foguete, na plataforma e no céu durante o lançamento, com a etiqueta de raridade visível para o servidor.
2. **Hangar de exibição.** Cada base tem um hangar aberto a visitantes, com os foguetes-troféu do jogador (um por destino alcançado) e os acabamentos raros expostos.
3. **Placar semanal por destino** com o nome que o jogador deu ao foguete.
4. **Galeria Exclusiva (Robux).** Pinturas, rastros e plataformas temáticas que só existem por compra direta, com preço fixo e nome visíveis (25 a 299 Robux), e itens de temporada que não voltam. Nada sorteado.
5. **Trocas de acabamentos** entre jogadores, depois do lançamento, com proteção contra golpes.

## Público

Tema espacial e engenharia agradam a 16+ e adultos; visual de foguete e explosões leves continua liberado para todas as idades.

## Arte e custo

Foguetes, plataformas, hangar e sondas de formas simples; acabamentos são cor, material e partículas; cenário por camadas com céu e partículas. Expedições e contratos são telas e tabelas, sem modelos novos. Reaproveita da base: `PlayerData`, `DailyReward`, `Leaderboard`, `Monetization`, `UIKit`; do Star Garden, a lógica de tempo real, janela global e "terminar agora".


## Notas

Critérios v2, nota às cegas de 2026-11-17: um agente novo recebeu só o conceito e as âncoras, sem notas nem histórico. Nota 69,3: aquisição 13,3 de 30 (passa o portão de 12 por pouco), retenção 34,3 de 45, receita 21,7 de 25. Faixa de revisar, a 0,7 do corte de protótipo.

| Critério | Proponente (antes da revisão) | Às cegas (vale) | Justificativa do avaliador |
|---|---|---|---|
| Promessa no ícone | 2 | 1 | "Monte, lance, distância vira dinheiro" já é a promessa de jogos de construir e lançar; genérica do gênero |
| Momentos compartilháveis | 2 | 2 | Megafoguete, separação sincronizada e planta rara rendem clipe de vez em quando |
| Momento do mercado | 2 | 1 | Tycoon cheio e a onda de "construa e lance" já passou do pico; o diferencial é de sistema, não de clique |
| Primeiros 3 minutos | 2 | 2 | Lançar cabe em 1 minuto, mas sozinho |
| Motivo para voltar | 2 | 3 | Expedições offline, janela a cada 2 h e contratos com sequência; prova: Grow a Garden |
| Jogar com amigos | 1 | 2 | Tripulação, empréstimo e megafoguete são opcionais; o ciclo base é solo |
| Profundidade | 2 | 2 | Semanas de progressão; trocas só depois, sem metajogo |
| Compras repetíveis | 3 | 3 | Terminar expedição a cada ciclo; prova: Grow a Garden |
| Teto de gasto | 1 | 2 | Raridade exibida no foguete e no hangar, mas não disputada sem trocas |

Nenhum critério difere em 2 pontos ou mais. A revisão subiu jogar com amigos e teto de gasto de 1 para 2, como pretendido. O avaliador cita Build a Plane como jogo que já usa a mesma promessa; não confirmamos isso em fonte.

Ponto fraco real, segundo o avaliador: aquisição. O que diferencia o conceito (expedições, janelas, tripulação) não aparece no ícone nem no primeiro minuto. Para passar de 70, o ícone precisa prometer algo próprio (por exemplo, o lançamento em tripulação ou o megafoguete do servidor como imagem principal) e a tripulação precisa fazer parte do ciclo, não ser bônus. Viabilidade C.

## Riscos

- **Escopo:** subiu com expedições e contratos. Mitigação: M1 só com lançamento e peças; expedições no M2 (o que segura o jogador), contratos no M3.
- **Voo repetitivo:** se lançar cansar, as expedições viram o jogo e o foguete vira só a porta de entrada. Medir lançamentos por sessão e abandono no voo.
- **Concorrência com o Star Garden:** os dois jogos agora usam cronômetro offline como gancho. Bom para reaproveitar código, mas o portfólio fica menos diverso; se o Star Garden provar o gancho, o Rocket Yard herda a lição.

## Decisão

2026-11-17: segunda revisão do conceito (jogar com amigos e teto de gasto) e primeira nota às cegas: 69,3, faixa de revisar. Não construir ainda. Próximo passo, se o usuário quiser insistir na ideia: refazer o gancho para a aquisição (ícone e primeiro minuto em torno da tripulação ou do megafoguete) e pedir nova nota às cegas. Se aprovado um dia, atualizar `games/03-rocket-yard/PLAN.md` antes do M1.
