---
id: spook-sweepers
name: Spook Sweepers
status: candidate
genre: ghost catching with vacuums, creature collection, trade, haunted house display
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
  social: 3
  depthCost: 2
  spend: 2
  execution: 0
scoresV2:
  icon: 2
  shareable: 2
  market: 1
  firstMinutes: 2
  comeBack: 3
  friends: 2
  depth: 3
  repeatable: 3
  ceiling: 3
prediction:
  d1: 18-28%
  sessionMinutes: 15-25
  ccu14d: 20-120 com anúncio de teto baixo
---

# Spook Sweepers

Caça a fantasmas bobos com aspirador de pó: o jogador laça o fantasma com o jato do aspirador e é arrastado pela mansão enquanto puxa. Fantasmas capturados vão morar na casa mal-assombrada do jogador, à vista de todos, e podem ser trocados.

## Gancho

Um avatar do Roblox sendo arrastado de barriga pelo chão de uma mansão, agarrado à mangueira de um aspirador que prendeu um fantasma gordo e risonho do tamanho de um sofá, com um amigo puxando do outro lado. A promessa: pescaria de fantasmas, e o fantasma puxa de volta.

## Ciclo principal

Uma captura dura de 30 s a 2 minutos:

1. A mansão compartilhada (12 jogadores) tem alas: cozinha, biblioteca, salão de baile, porão, sótão. Fantasmas aparecem nelas conforme a hora e a ala; um radar no aspirador apita mais rápido perto de um.
2. Apontar o aspirador e segurar o botão prende o fantasma no jato. Começa o cabo de guerra: o fantasma foge e arrasta o jogador; o jogador puxa o joystick para o lado contrário ao que o fantasma vai, para encher a barra de captura. Bater em móveis solta o jato.
3. Fantasmas maiores e mais raros puxam mais forte. Os **chefões** de cada ala só são capturados com 2 ou 3 jatos ao mesmo tempo.
4. Fantasma capturado vai para o frasco e depois para a **casa mal-assombrada** do jogador (um terreno ao lado da mansão), onde flutua, assusta visitas e rende ectoplasma (moeda) por minuto.
5. Ectoplasma compra aspiradores mais fortes, iscas (bolo, disco velho, livro) que atraem tipos específicos, e cômodos novos para a casa.

Mais de 100 fantasmas originais em 6 raridades, com variações (brilhante, de gelo, dourado). Tom de desenho animado: fantasmas bobos, nada de susto de verdade.

Primeiro minuto: o jogador nasce no saguão com um fantasminha comum bem na frente dele e uma seta para o botão.

## Motivo para voltar

- A casa rende ectoplasma enquanto o jogador está fora (até 8 horas).
- **Loja de iscas** com estoque que renova a cada 5 minutos; a isca rara aparece pouco, com preço à vista.
- **Meia-noite na mansão:** de hora em hora, por 10 minutos, as luzes apagam e aparecem fantasmas que só existem nesse evento, incluindo um chefão para o servidor inteiro.
- **Fantasma da semana:** um fantasma temático por semana que depois não aparece mais.
- Álbum de coleção por ala, com prêmio ao completar.

## Jogar com amigos

- Chefões e fantasmas grandes pedem dois ou três jatos: com amigos, a captura conta para todos que seguraram (cada um ganha uma cópia).
- **Troca** direta de fantasmas, com confirmação dos dois lados e tela clara do que cada um dá.
- Visitar a casa mal-assombrada do amigo; fantasmas de casas vizinhas se visitam.
- Na Meia-noite, o jogo sugere chamar amigos para o chefão; quem entra pelo convite nasce ao lado de quem chamou.

## Momentos compartilháveis

- Três jogadores sendo arrastados em fila por um chefão que atravessa a parede.
- O fantasma raro escapando com a barra em 95%.
- Achar um dourado na Meia-noite com o servidor todo correndo atrás.
- A casa lotada de fantasmas raros.

## Monetização

Nada aleatório é vendido: fantasmas nunca são vendidos nem sorteados por Robux; iscas mostram o tipo que atraem, não garantem raridade.

| Produto | Tipo | Preço (Robux) | Quando aparece |
|---|---|---|---|
| Segurar o jato | Produto | 15, depois 30 | Quando o fantasma está para escapar: a barra para de cair por 5 s, uma vez por captura |
| Renovar a loja de iscas | Produto | 19 | Ao lado do relógio da loja |
| Coleta instantânea | Produto | 19 | Pega na hora o ectoplasma acumulado da casa |
| Radar turbo (30 min) | Produto | 39 | O radar mostra a direção, não só a distância |
| Chamar a Meia-noite | Produto | 149 | Abre o evento para o servidor por 10 min, com anúncio de quem comprou |

Para exibir e disputar: fantasmas raros e variações na casa e como companhia flutuando atrás do avatar, trocados entre jogadores; fantasmas de semanas passadas, que não voltam; aspiradores e casas cosméticos.

## Mercado

Jogos de coleção com raridade, estoque que renova e troca estão entre os maiores do Roblox (Grow a Garden, Adopt Me), e os de captura por habilidade com cabo de guerra têm o exemplo do Fisch. Jogos de caçar fantasmas na plataforma são, na maioria, de terror em equipe. O espaço: coleção e troca com captura ativa e cooperativa, tema de fantasmas engraçados para todas as idades, com o jogador sendo arrastado no ícone. Julgamento de memória; sem dados atuais.

## Arte e custo

Fantasmas são formas arredondadas e translúcidas com rosto, fáceis de montar em código ou gerar por IA, com variações por cor e material. Mansão em peças básicas. Reaproveita `PlayerData`, `Monetization`, `Leaderboard`, `Telemetry` e, do Star Garden, renda offline, loja que renova, evento com hora marcada e o terreno próprio. Sistemas novos e caros: captura com cabo de guerra, IA de fuga dos fantasmas, captura em grupo, troca segura, 100 fantasmas. Viabilidade C.

Servidor manda: aparição, barra de captura, posse e trocas decididas no servidor.

## Notas

### Critérios v3 (2026-11-19)

Nota 44,5 na régua v3 (era 79,3 na v2, que saiu de uso). Portão falhando: Risco de execução. Faixa: revisar. 3 avaliadores às cegas, mediana por critério. Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`spook-sweepers.1.md`, `spook-sweepers.2.md`, `spook-sweepers.3.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 2 | 2 / 2 / 2 |
| Gênero e momento (portão ≥ 1) | 1 | 1 / 1 / 1 |
| Ação central (portão ≥ 2) | 2 | 3 / 2 / 2 |
| Servidor vazio (portão ≥ 2) | 2 | 2 / 2 / 2 |
| Motivo para voltar | 2 | 2 / 2 / 2 |
| Social | 3 | 3 / 3 / 3 |
| Profundidade por custo | 2 | 2 / 2 / 2 |
| Desejo de gasto | 2 | 2 / 2 / 2 |
| Risco de execução (portão ≥ 1) | 0 | 0 / 0 / 1 |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, primeira nota às cegas, de 2026-11-18 (agente novo, só com o conceito e as âncoras). Nota 79,3: aquisição 16,7 de 30, retenção 37,7 de 45, receita 25,0 de 25. Os três portões passam. Faixa de protótipo, 9,3 acima do corte. O proponente não deu nota.

| Critério | Nota às cegas | Justificativa do avaliador |
|---|---|---|
| Promessa no ícone | 2 | Avatar arrastado de barriga por um fantasma gordo preso à mangueira se lê numa imagem; não é curiosidade imediata |
| Momentos compartilháveis | 2 | Fila de jogadores arrastada pelo chefão e a fuga com 95% dão clipe; a captura comum, sozinho, não |
| Momento do mercado | 1 | O esqueleto é coleção com raridade, loja que renova, renda offline e troca, espaço lotado; diferencial é tema mais captura no estilo Fisch. Entre 1 e 2, a menor. Julgamento de memória |
| Primeiros 3 minutos | 2 | Fantasma na frente do jogador e seta para o botão: diversão em menos de 1 minuto, sozinho |
| Motivo para voltar | 3 | Renda offline de 8 h, loja de iscas a cada 5 min, Meia-noite de hora em hora e fantasma da semana. Prova citada: Grow a Garden |
| Jogar com amigos | 2 | Chefões pedem 2 ou 3 jatos e há convite na Meia-noite, mas a captura comum é solo; entre 2 e 3, a menor |
| Profundidade | 3 | Mais de 100 fantasmas em 6 raridades com variações, álbum por ala, iscas por tipo e troca. Prova citada: Fisch e Adopt Me. Vale só se o conteúdo sair como escrito |
| Compras repetíveis | 3 | "Segurar o jato" em toda captura, renovar a loja e coleta instantânea. Prova citada: renovação de estoque paga do Grow a Garden |
| Teto de gasto | 3 | Variações brilhante, de gelo e dourada na casa e atrás do avatar, trocadas, mais fantasmas semanais que não voltam. Prova citada: pets mutados do Grow a Garden e pets do Adopt Me |

Ressalvas do avaliador:

- Aquisição: tirando a captura com arrasto, é a fórmula de coleção num espaço cheio, e tudo depende de o cabo de guerra ser gostoso no celular.
- Escopo muito grande sem artista (100 fantasmas, 5 alas, IA de fuga, captura em grupo, troca segura); as notas 3 de profundidade e teto só valem se o conteúdo sair inteiro.
- "Segurar o jato" e "radar turbo" são vantagem paga num jogo com troca. Aspirar fantasmas numa mansão lembra muito Luigi's Mansion: o requisito "Original" merece checagem.

Alerta de originalidade: o avaliador apontou a semelhança com Luigi's Mansion (aspirar fantasmas numa mansão). A ficha marca `original: yes` porque nome, personagens, arte e fases são próprios, mas a combinação aspirador + mansão é a marca daquele jogo; antes de escolher, trocar a ferramenta ou o cenário (ver "Decisão"). As provas citadas (Grow a Garden, Fisch, Adopt Me) são padrões conhecidos, não conferidos em fonte por nós.

## Riscos

- Mais de 100 fantasmas e 5 alas são muito conteúdo.
- Troca atrai golpes e exige limites e moderação.
- Coleção com raridade é espaço cheio; o diferencial depende de a captura ser gostosa no celular.
- Radar turbo e segurar o jato ficam perto de vantagem paga.

## Resultado

## Decisão

2026-11-18: proposta pelo `/idea-new` (tema livre). Primeira nota às cegas: 79,3, faixa de protótipo. Pendência antes de qualquer escolha: o avaliador apontou semelhança com Luigi's Mansion (aspirar fantasmas numa mansão). Resolver com `/idea-review spook-sweepers` trocando a ferramenta de captura ou o cenário, e pedir nova nota.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 44,5, faixa: revisar; portão: Risco de execução. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.
