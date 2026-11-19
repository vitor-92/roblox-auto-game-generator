---
id: big-buddy
name: Big Buddy
status: candidate
genre: whole-server creature raising, feed a giant and discover its evolutions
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
  genre: 0
  action: 2
  emptyServer: 2
  comeBack: 2
  social: 3
  depthCost: 1
  spend: 2
  execution: 1
scoresV2:
  icon: 2
  shareable: 2
  market: 1
  firstMinutes: 2
  comeBack: 3
  friends: 2
  depth: 2
  repeatable: 3
  ceiling: 2
prediction:
  d1: 16-26%
  sessionMinutes: 14-22
  ccu14d: 15-100 com anúncio de teto baixo
---

# Big Buddy

O servidor inteiro cria junto um único monstro fofo e gigante. Cada jogador cultiva e cozinha comida e a arremessa de catapulta na boca dele; o que o servidor dá de comer decide no que o monstro vira quando evolui, a cada 20 minutos.

## Gancho

Um monstro redondo e sorridente do tamanho de um prédio, de boca aberta, e uma fila de avatares do Roblox minúsculos arremessando melancias e pizzas gigantes de catapulta lá dentro, com uma barra "EVOLUI EM 0:30" no alto. A promessa: no que esse bicho vai virar?

## Ciclo principal

Um ciclo de comida dura de 1 a 3 minutos; uma evolução, 20 minutos:

1. O monstro (o Buddy) fica sentado no meio do mapa, visível de qualquer lugar. Em volta dele, cada um dos 12 jogadores tem um canteiro e um fogão.
2. O jogador planta (crescimento de 20 a 90 s), colhe e, se quiser, cozinha num minijogo de um toque (acertar o ponto na barra) para transformar ingredientes em pratos, que valem mais.
3. Leva a comida até uma catapulta, mira e arremessa na boca do Buddy, que se mexe e boceja. Acertar dá **migalhas** (moeda) e pontos de contribuição; errar faz a comida cair no chão, onde outro jogador pode pegar.
4. Cada comida tem um sabor (picante, doce, gelado, verde, estranho). A mistura de sabores que o servidor deu nos 20 minutos decide a **evolução**: muito picante vira dragão de pimenta, doce e gelado vira iéti de sorvete, e combinações precisas dão formas raras. A regra é fixa, não sorteada; um medidor mostra a mistura atual, mas as receitas das formas raras precisam ser descobertas.
5. Na evolução, o Buddy se transforma na frente de todos, e cada jogador que contribuiu ganha a **miniatura** daquela forma, que o segue como companhia e vai para o álbum. Quem mais contribuiu ganha a versão brilhante. Depois o Buddy volta a ser um ovo e o ciclo recomeça.

Migalhas compram sementes, receitas, catapultas melhores e canteiros. Mais de 70 formas no álbum, das comuns às secretas.

Primeiro minuto: o jogador nasce ao lado de uma catapulta carregada com uma melancia, com o Buddy de boca aberta na frente.

## Motivo para voltar

- **Evolução a cada 20 minutos**, com relógio à vista: quem sai antes perde a miniatura daquela rodada.
- **Loja de sementes** com estoque que renova a cada 5 minutos; sementes de sabor raro aparecem pouco, com preço à vista.
- O canteiro cresce enquanto o jogador está fora.
- **Buddy da semana:** uma forma secreta nova por semana; o primeiro servidor do mundo a descobri-la entra no mural do saguão.
- Álbum de formas com prêmio por página completa.

## Jogar com amigos

- O Buddy é de todos: formas raras pedem mistura combinada (alguém precisa plantar gelado enquanto o outro cozinha picante), e o medidor de mistura aparece para o servidor inteiro.
- Amigos em grupo dividem um canteiro grande e um fogão de dois lugares, que faz pratos duplos que só saem com duas pessoas.
- Troca de miniaturas entre jogadores, com confirmação dos dois lados.
- Quando faltam 5 minutos para a evolução e a mistura está perto de uma forma rara, o jogo sugere chamar amigos para fechar a receita.

## Momentos compartilháveis

- A transformação do Buddy na frente do servidor inteiro, sem ninguém saber no que vai dar.
- O servidor descobrindo uma forma secreta e todo mundo ganhando a miniatura ao mesmo tempo.
- Um jogador sabotando a mistura com vinte pimentas no último minuto.
- Errar a boca e acertar a comida na cabeça de outro jogador.

## Monetização

Nada aleatório é vendido: as evoluções seguem regra fixa, e Robux não compra miniatura nem forma.

| Produto | Tipo | Preço (Robux) | Quando aparece |
|---|---|---|---|
| Renovar a loja de sementes | Produto | 19 | Ao lado do relógio da loja |
| Colheita instantânea | Produto | 15 | No canteiro, termina o crescimento na hora |
| Semente específica | Produto | 29 a 149 | Na loja, comprar direto uma semente que não está no estoque |
| Banquete | Produto | 99 | Dobra as migalhas de todo o servidor por 15 min, com anúncio de quem comprou |
| Segunda evolução | Produto | 149 | Encurta a próxima evolução do servidor para 5 min, com anúncio |

Para exibir e disputar: miniaturas raras, brilhantes e secretas seguindo o avatar, trocadas entre jogadores; miniaturas do Buddy da semana, que não voltam; catapultas e chapéus de cozinheiro cosméticos; nome no mural de descobertas.

## Mercado

Jogos de plantar com estoque que renova e de coleção com troca estão entre os maiores do Roblox (Grow a Garden, Adopt Me), e esse espaço está cheio de cópias em que cada jogador cuida do próprio canteiro. O espaço: o mesmo plantar e colecionar, virado para um objetivo único do servidor, com um monstro gigante que evolui em hora marcada e receitas a descobrir em conjunto, o que aparece no ícone. Julgamento de memória; não temos dados atuais de CCU.

## Arte e custo

O Buddy e suas formas são corpos arredondados com rosto, montados em código ou gerados por IA; as miniaturas são o mesmo modelo em escala pequena, então cada forma é feita uma vez só. Comidas em formas simples. Reaproveita quase tudo do Star Garden: canteiro, crescimento offline, loja que renova, evento com hora marcada; mais `PlayerData`, `Monetization`, `Leaderboard`, `Telemetry`. Sistema novo: catapulta com mira, mistura de sabores e tabela de evolução, transformação, troca, mural mundial. 30 formas no lançamento.

Servidor manda: acertos, mistura, evolução, entrega de miniaturas e trocas decididos no servidor.

## Notas

### Critérios v3 (2026-11-19)

Nota 41,5 na régua v3 (era 72,7 na v2, que saiu de uso). Portão falhando: Gênero e momento. Faixa: revisar. 1 avaliador às cegas. Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`big-buddy.1.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 2 | 2 |
| Gênero e momento (portão ≥ 1) | 0 | 0 |
| Ação central (portão ≥ 2) | 2 | 2 |
| Servidor vazio (portão ≥ 2) | 2 | 2 |
| Motivo para voltar | 2 | 2 |
| Social | 3 | 3 |
| Profundidade por custo | 1 | 1 |
| Desejo de gasto | 2 | 2 |
| Risco de execução (portão ≥ 1) | 1 | 1 |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, primeira nota às cegas, de 2026-11-18 (agente novo, só com o conceito e as âncoras). Nota 72,7: aquisição 16,7 de 30, retenção 34,3 de 45, receita 21,7 de 25. Os três portões passam. Faixa de protótipo, 2,7 acima do corte. O proponente não deu nota.

| Critério | Nota às cegas | Justificativa do avaliador |
|---|---|---|
| Promessa no ícone | 2 | Monstro gigante de boca aberta, avatares minúsculos na catapulta, "EVOLUI EM 0:30": clara e um pouco diferente; sem comparável que prove clique |
| Momentos compartilháveis | 2 | Transformação a cada 20 min, sabotagem, comida na cabeça de outro: ocasionais; o ciclo de plantar e arremessar não gera clipe sozinho |
| Momento do mercado | 1 | O esqueleto é horta com estoque que renova, espaço lotado de cópias; o objetivo único do servidor é diferencial real, mas a demanda por horta no fim de 2026 é incerta. Julgamento de memória |
| Primeiros 3 minutos | 2 | Nasce ao lado de catapulta carregada: diversão em menos de 1 minuto, sozinho; o primeiro arremesso não depende de ninguém |
| Motivo para voltar | 3 | Crescimento offline, loja a cada 5 min, evolução a cada 20 min e Buddy da semana. Prova citada: Grow a Garden |
| Jogar com amigos | 2 | Fogão de dois lugares, canteiro dividido, troca e sugestão de convite; mas a mistura funciona igual com 12 desconhecidos |
| Profundidade | 2 | Semanas: contam as 30 formas do lançamento, não as 70; receitas de regra fixa vão parar numa wiki |
| Compras repetíveis | 3 | Renovar a loja, colheita instantânea, Banquete e Segunda evolução. Prova citada: Grow a Garden |
| Teto de gasto | 2 | Miniaturas brilhantes e secretas seguindo o avatar; Robux não compra forma nem miniatura, gasto indireto e preços baixos |

Ressalvas do avaliador:

- Aquisição: por baixo do monstro é mais uma horta com loja que renova, e o clipe forte só acontece a cada 20 minutos.
- O resultado coletivo depende de 12 desconhecidos: sabotador ou servidor vazio estraga a rodada, e a miniatura exige ficar até o fim dos 20 minutos.
- Teto baixo porque nada raro é comprável; semente específica e Segunda evolução ficam perto de vantagem paga.

Grow a Garden como prova é padrão conhecido, não conferido em fonte por nós.

## Riscos

- Parecido demais com o Star Garden no esqueleto (canteiro, loja, evento); o Buddy precisa ser o centro, não um enfeite.
- Sabotagem da mistura por um jogador pode frustrar o servidor.
- 70 formas prometidas, 30 no lançamento: conteúdo pesado mesmo com modelo reaproveitado.
- Semente específica por Robux e encurtar a evolução ficam perto de vantagem paga.

## Resultado

## Decisão

2026-11-18: proposta pelo `/idea-new` (tema livre). Primeira nota às cegas: 72,7, faixa de protótipo.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 41,5, faixa: revisar; portão: Gênero e momento. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
