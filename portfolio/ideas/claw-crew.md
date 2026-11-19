---
id: claw-crew
name: Claw Crew
status: candidate
genre: giant claw machine, skill grabbing, plush collection and trading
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
  action: 2
  emptyServer: 2
  comeBack: 2
  social: 2
  depthCost: 1
  spend: 2
  execution: 0
scoresV2:
  icon: 2
  shareable: 2
  market: 2
  firstMinutes: 2
  comeBack: 3
  friends: 2
  depth: 2
  repeatable: 3
  ceiling: 2
prediction:
  d1: 18-28%
  sessionMinutes: 15-25
  ccu14d: 20-120 com anúncio de teto baixo
---

# Claw Crew

Um fliperama com máquinas de garra do tamanho de um prédio. O jogador não aperta o botão: ele é a garra, pendurado num cabo, e desce para agarrar pelúcias gigantes com as próprias mãos enquanto um amigo opera o guindaste.

## Gancho

Um avatar do Roblox pendurado de cabeça para baixo numa garra gigante, abraçando uma pelúcia do tamanho de um carro que está escorregando, com um mar de pelúcias coloridas embaixo e outro jogador no painel gritando. A promessa: você dentro da máquina de garra.

## Ciclo principal

Uma tentativa dura cerca de 1 minuto:

1. O fliperama tem 6 máquinas gigantes abertas para os 12 jogadores do servidor. Cada máquina mostra na vitrine todas as pelúcias que estão dentro dela agora, com a raridade de cada uma.
2. Entrar numa máquina custa fichas (moeda do jogo, ganha jogando). O jogador é preso ao cabo: move a garra sobre o monte (joystick), desce e **agarra segurando o botão**. Uma barra de força cai enquanto ele segura; pelúcias maiores e mais raras pesam mais e escorregam.
3. Subir com a pelúcia e soltá-la na calha de saída a entrega. Se escorregar, ela cai de volta no monte, em outra posição. Tudo é habilidade: não há sorteio de resultado, e o que está na máquina está à vista.
4. **Em dupla:** um opera o guindaste do painel (move e sobe) e o outro, na garra, usa as duas mãos só para segurar: a barra de força dura o dobro, o que alcança as pelúcias pesadas do fundo.
5. Pelúcias vão para o quarto do jogador (prateleiras à vista de quem visita) e rendem fichas por minuto. Pelúcias repetidas podem ser trocadas com outros jogadores ou fundidas em versões maiores.

Primeiro minuto: o jogador nasce em frente à máquina de iniciante com 5 fichas e uma pelúcia comum bem em cima do monte.

## Motivo para voltar

- **Reposição:** as máquinas recebem pelúcias novas a cada 5 minutos, com o que vai entrar anunciado no letreiro 1 minuto antes.
- **Máquina dourada** de hora em hora, por 10 minutos, com pelúcias que só existem nela.
- As prateleiras rendem fichas enquanto o jogador está fora (até 8 horas).
- **Coleção da semana:** um conjunto de 6 pelúcias temáticas; quem completa ganha a pelúcia gigante do conjunto, que não volta.
- Mais de 120 pelúcias em 6 raridades, com variações (dourada, de vidro, arco-íris).

## Jogar com amigos

- A dupla garra e painel faz parte do ciclo: as pelúcias pesadas só saem com dois. Sozinho, o jogador pega as de cima.
- **Troca** direta entre jogadores, com confirmação dos dois lados e tela que mostra exatamente o que cada um dá.
- Visitar o quarto do amigo e ver a coleção; presentear uma pelúcia.
- Quando a máquina dourada abre, o jogo sugere chamar um amigo para operar o painel.

## Momentos compartilháveis

- A pelúcia rara escorregando a um palmo da calha.
- O amigo no painel derrubando você no monte de pelúcias.
- Tirar uma arco-íris da máquina dourada com a plateia do servidor em volta do vidro.
- O quarto lotado de pelúcias gigantes.

## Monetização

Nada aleatório é vendido: toda máquina mostra o que tem dentro, e o resultado depende só da habilidade. Robux nunca compra uma tentativa com resultado sorteado.

| Produto | Tipo | Preço (Robux) | Quando aparece |
|---|---|---|---|
| Segunda chance | Produto | 15, depois 30 | Quando a pelúcia escorrega: volta à garra na altura em que caiu, uma vez por descida |
| Repor a máquina agora | Produto | 19 | No letreiro da máquina, mostrando o que vai entrar |
| Pacote de fichas | Produto | 49 / 199 / 499 | Loja e na porta da máquina |
| Luvas de aderência (30 min) | Produto | 39 | A barra de força cai 25% mais devagar |
| Chamar a máquina dourada | Produto | 149 | Abre a máquina dourada para o servidor por 10 min, com anúncio de quem comprou |

Para exibir e disputar: pelúcias raras e variações no quarto e nas costas do avatar (uma pelúcia de companhia), trocadas entre jogadores; pelúcias gigantes de coleções semanais que não voltam; cabos e garras cosméticos.

## Mercado

Jogos de coleção com raridade, estoque que renova e troca estão entre os maiores do Roblox (Grow a Garden, Adopt Me, Fisch). Máquinas de garra existem na plataforma como minijogos pequenos, de apertar botão. O espaço: a coleção com raridade e troca, com a captura feita por habilidade e com o corpo do jogador dentro da máquina, o que aparece no ícone. Julgamento de memória; não temos dados atuais de jogos de garra no Roblox.

## Arte e custo

Pelúcias são o conteúdo: formas simples e arredondadas, geradas por IA ou montadas em código, com variações por cor e material. Fliperama e máquinas em peças básicas com neon. Reaproveita `PlayerData`, `Monetization`, `Leaderboard`, `Telemetry` e, do Star Garden, estoque que renova, renda offline e o espaço próprio para exibir. Sistemas novos e caros: garra com física e barra de força, montes de pelúcias com física no servidor, troca segura, fusão. Viabilidade C.

Servidor manda: posição das pelúcias, força, entrega e trocas decididas no servidor.

## Notas

### Critérios v3 (2026-11-19)

Nota 39,5 na régua v3 (era 76,0 na v2, que saiu de uso). Portão falhando: Risco de execução. Faixa: descartar. 1 avaliador às cegas. Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`claw-crew.1.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 2 | 2 |
| Gênero e momento (portão ≥ 1) | 1 | 1 |
| Ação central (portão ≥ 2) | 2 | 2 |
| Servidor vazio (portão ≥ 2) | 2 | 2 |
| Motivo para voltar | 2 | 2 |
| Social | 2 | 2 |
| Profundidade por custo | 1 | 1 |
| Desejo de gasto | 2 | 2 |
| Risco de execução (portão ≥ 1) | 0 | 0 |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, primeira nota às cegas, de 2026-11-18 (agente novo, só com o conceito e as âncoras). Nota 76,0: aquisição 20,0 de 30, retenção 34,3 de 45, receita 21,7 de 25. Os três portões passam. Faixa de protótipo, 6,0 acima do corte. O proponente não deu nota.

| Critério | Nota às cegas | Justificativa do avaliador |
|---|---|---|
| Promessa no ícone | 2 | Avatar pendurado numa garra gigante abraçando uma pelúcia do tamanho de um carro: clara e um pouco diferente; sem comparável que prove clique na hora |
| Momentos compartilháveis | 2 | Pelúcia escorregando perto da calha, amigo derrubando você: ocasionais; o ciclo normal de 1 minuto não gera clipe sozinho |
| Momento do mercado | 2 | Demanda viva por coleção com raridade e troca, com diferencial claro (habilidade, corpo na máquina). Nota incerta: gênero de coleção cheio e sem dados de jogos de garra |
| Primeiros 3 minutos | 2 | Nasce em frente à máquina de iniciante com 5 fichas e pelúcia no topo: diversão em menos de 1 minuto, sozinho |
| Motivo para voltar | 3 | Reposição a cada 5 min com anúncio, máquina dourada de hora em hora, renda offline e coleção semanal. Prova citada: Grow a Garden |
| Jogar com amigos | 2 | A dupla garra e painel abre as pelúcias pesadas, mas o jogo funciona solo; a ficha não diz o que o operador do painel ganha |
| Profundidade | 2 | Semanas: mais de 120 pelúcias, 6 raridades, troca e fusão; mas uma mecânica só, num fliperama de 6 máquinas, sem progressão da garra |
| Compras repetíveis | 3 | Segunda chance a cada escorregão, repor a máquina, fichas na porta. Prova citada: renovação de estoque paga do Grow a Garden |
| Teto de gasto | 2 | Quarto, pelúcia de companhia e gigantes semanais visíveis e trocados; a disputa de valor depende de economia de troca não provada |

Ressalvas do avaliador:

- Nenhum critério de aquisição passa de 2: a demanda por máquina de garra como jogo principal é suposição sem dados.
- Cara e arriscada (viabilidade C): uma mecânica só, mais de 120 pelúcias sem artista, física de montes no servidor e troca segura.
- A dupla está mal definida (o que o operador do painel ganha?), e luvas pagas e segunda chance encostam em vantagem paga num tema que lembra jogo de azar.

Grow a Garden como prova de estoque que renova e renovação paga é padrão conhecido, não conferido em fonte por nós.

## Riscos

- Máquina de garra lembra jogo de azar; o conceito depende de ser e parecer habilidade pura, com tudo à vista. Luvas pagas ficam perto de vantagem paga.
- Montes de pelúcias com física em 6 máquinas pesam no servidor e no celular.
- Troca entre jogadores atrai golpes e exige moderação e limites.
- 120 pelúcias são muito conteúdo para fazer sem artista.

## Resultado

## Decisão

2026-11-18: proposta pelo `/idea-new` (tema livre). Primeira nota às cegas: 76,0, faixa de protótipo.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 39,5, faixa: descartar; portão: Risco de execução. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
