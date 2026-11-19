---
id: poster-stars
name: Poster Stars
status: candidate
genre: timed creative contest with voting, movie posters starring avatars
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
  action: 2
  emptyServer: 1
  comeBack: 2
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
  friends: 3
  depth: 2
  repeatable: 2
  ceiling: 2
prediction:
  d1: 16-24%
  sessionMinutes: 14-22
  ccu14d: 15-100 com anúncio de teto baixo
---

# Poster Stars

Concurso de criação com votação: a cada rodada sai um tema de filme, e cada jogador (ou dupla) tem 2 minutos para montar o cartaz desse filme estrelando o próprio avatar. Depois, os cartazes passam num telão de cinema e o servidor vota.

## Gancho

Um cartaz de cinema exagerado com dois avatares do Roblox em pose dramática na frente de uma explosão, um deles segurando um frango de borracha, com o título "THE LAST SANDWICH" e cinco estrelas em cima. A promessa: seu avatar é a estrela do pior filme do mundo, e todo mundo vai dar nota.

## Ciclo principal

Rodada de cerca de 4 minutos, até 12 jogadores:

1. **Tema (10 s):** o servidor mostra o tema, montado de duas partes sorteadas ("terror" + "na praia", "romance" + "com robôs").
2. **Estúdio (2 min):** cada jogador entra no próprio estúdio verde. Escolhe o fundo (cidade em chamas, espaço, praia), a pose do avatar (mais de 60), até 3 adereços que o avatar segura ou que ficam em cena, um efeito (chuva, fogo, purpurina), e monta o título com **blocos de palavras** prontas (sem texto livre). Tudo com toque: listas grandes, arrastar para posicionar.
3. **Em dupla:** dois jogadores podem dividir o mesmo estúdio; os dois avatares saem no cartaz, com poses combinadas (um carregando o outro, de costas um para o outro).
4. **Estreia (1 min):** os cartazes passam um por um no telão do cinema, com fanfarra. Todos dão de 1 a 5 estrelas; ninguém vota no próprio.
5. **Pódio:** os três mais votados sobem ao palco com o cartaz gigante atrás; todos ganham bilheteria (moeda) conforme as estrelas, e pontos de fama.

Quem entra no meio cai direto num estúdio com o tempo que resta ou, se já for a estreia, vota e ganha bilheteria por votar.

## Motivo para voltar

- **Tema do dia:** um tema fixo por dia com galeria mundial; os 10 cartazes mais votados do dia ficam expostos no saguão de todos os servidores no dia seguinte, com o nome dos autores.
- **Festival da semana** (sábado e domingo): rodadas com categoria especial e troféu de temporada.
- **Loja do estúdio** com 6 adereços e poses que trocam a cada 4 horas.
- Fama por nível (figurante a lenda), que abre fundos, poses e blocos de palavras.
- Sem cronômetro offline.

## Jogar com amigos

- Dupla no mesmo cartaz, com poses que só existem para dois ou três avatares; cartaz em dupla divide a bilheteria sem desconto e ganha bônus de elenco.
- O cartaz pronto pode ser salvo na parede do camarim do jogador, com os amigos que estrelaram.
- Botão "chamar coestrela" no pódio, ao lado de "próxima rodada".

## Momentos compartilháveis

- O próprio cartaz é a imagem para compartilhar: cada rodada produz um, com o avatar do jogador e do amigo.
- A estreia: o servidor inteiro reagindo ao cartaz mais absurdo.
- Entrar na galeria mundial do dia.

## Monetização

Nada aleatório é vendido; voto não se compra.

| Produto | Tipo | Preço (Robux) | Quando aparece |
|---|---|---|---|
| Renovar a loja do estúdio | Produto | 19 | Ao lado do relógio da loja |
| Pacote de adereços ou de poses | Produto | 49 a 199 | Loja; o conteúdo todo está à vista |
| Dobrar a bilheteria da rodada | Produto | 15 | No pódio |
| Moldura e efeito de estreia | Produto | 25 a 99 | Cosmético do cartaz na estreia (moldura dourada, fogos) |
| Passe de temporada premium | Produto, a cada 4 semanas | 349 | Fundos, poses e adereços da temporada |
| Estúdio VIP | Passe | 399 | Fundos exclusivos e espaço para 5 adereços no camarim (não no cartaz) |

Para exibir: adereços e poses de temporada que saem da loja, troféus de festival, selo de galeria mundial, camarim com os melhores cartazes.

## Mercado

Concursos de criação com tema, tempo e votação estão entre os maiores formatos do Roblox (Dress to Impress e os jogos que seguem o molde, de roupa, maquiagem e decoração). O espaço: o mesmo molde aplicado a cartazes de filme com pose, cena e título, com humor e sem depender de moda, o que amplia o público além do de roupa, e com a dupla no mesmo cartaz. Julgamento de memória; não temos dados atuais de quantos jogos desse molde ainda crescem.

## Arte e custo

Fundos são imagens ou cenas simples (geradas por IA); adereços são objetos isolados (formas simples ou IA); poses são animações de um quadro, que o MCP do Studio ajuda a gerar. O avatar do jogador é a estrela. Reaproveita `PlayerData`, `Monetization`, `Leaderboard`, `Telemetry` e a loja que renova do Star Garden. Sistema novo: editor de cena no celular, captura do cartaz como cena em ViewportFrame (guardada como dados, não como imagem), votação, galeria mundial.

Servidor manda: tema, tempo, votos e recompensa no servidor; o cartaz é uma lista de escolhas validada lá. Títulos só com blocos de palavras aprovadas, sem texto livre.

## Notas

### Critérios v3 (2026-11-19)

Nota 42,0 na régua v3 (era 66,7 na v2, que saiu de uso). Portão falhando: Servidor vazio. Faixa: revisar. 1 avaliador às cegas. Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`poster-stars.1.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 2 | 2 |
| Gênero e momento (portão ≥ 1) | 1 | 1 |
| Ação central (portão ≥ 2) | 2 | 2 |
| Servidor vazio (portão ≥ 2) | 1 | 1 |
| Motivo para voltar | 2 | 2 |
| Social | 2 | 2 |
| Profundidade por custo | 2 | 2 |
| Desejo de gasto | 2 | 2 |
| Risco de execução (portão ≥ 1) | 1 | 1 |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, primeira nota às cegas, de 2026-11-18 (agente novo, só com o conceito e as âncoras). Nota 66,7: aquisição 16,7 de 30, retenção 33,3 de 45, receita 16,7 de 25. Os três portões passam. Faixa de revisar, 3,3 abaixo do corte. O proponente não deu nota.

| Critério | Nota às cegas | Justificativa do avaliador |
|---|---|---|
| Promessa no ícone | 2 | Seu avatar no cartaz do pior filme do mundo: clara e um pouco diferente; cartaz parado com título pode não ler no tamanho de ícone |
| Momentos compartilháveis | 2 | Cada rodada gera uma imagem, mas estática e dependente de combinações de blocos prontos; não é clipe que nasce do ciclo |
| Momento do mercado | 1 | O molde tema + tempo + votação já tem muitos seguidores do Dress to Impress; trocar roupa por cartaz é diferencial de tema, não de formato. Julgamento de memória |
| Primeiros 3 minutos | 2 | Cai direto no estúdio e monta a cena, sozinho; a parte coletiva só chega depois de cerca de 2 minutos; editor no celular é risco |
| Motivo para voltar | 2 | Tema do dia, loja de 4 horas e festival de fim de semana, mas a loja vende cosmético de cena, não algo que o ciclo exige; entre 2 e 3, a menor |
| Jogar com amigos | 3 | Dupla no mesmo cartaz, poses só para dois ou três, bônus de elenco, "chamar coestrela" no pódio. Prova citada: Dress to Impress |
| Profundidade | 2 | Semanas: níveis de fama, passe, 60 poses e dezenas de fundos; sem troca nem metajogo |
| Compras repetíveis | 2 | Dobrar bilheteria no pódio e renovar a loja; a moeda só compra adereços e poses, sem prova de que converte |
| Teto de gasto | 2 | Moldura e efeito na estreia, adereços de temporada, troféus e selo de galeria; sem raridade disputada |

Ressalvas do avaliador:

- Aquisição: molde de concurso com votação muito copiado; "cartaz de filme" pode ser lido como mais um clone com tema novo.
- Receita depende de uma moeda que só compra cosméticos de cena.
- A diversão depende de um editor de cena no celular que caiba em 2 minutos e de votação entre desconhecidos; títulos só com blocos de palavras limitam o humor, a promessa central.

Dress to Impress como prova de jogar com amigos é julgamento do avaliador, não conferido em fonte por nós.

## Riscos

- Votação entre desconhecidos tende a voto baixo de propósito; precisa de regra (descartar extremos, recompensa por votar perto da média).
- Volume de conteúdo: 60 poses, dezenas de fundos e adereços no lançamento.
- Molde conhecido: pode ser lido como mais um jogo de votação.
- Editor de cena no celular precisa ser muito simples para caber em 2 minutos.

## Resultado

## Decisão

2026-11-18: proposta pelo `/idea-new` (tema livre). Primeira nota às cegas: 66,7, faixa de revisar.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 42,0, faixa: revisar; portão: Servidor vazio. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
