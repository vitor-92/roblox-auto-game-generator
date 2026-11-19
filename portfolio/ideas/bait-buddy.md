---
id: bait-buddy
name: Bait Buddy
status: prototype
genre: two-role fishing (rod and bait), with a friend or a robot partner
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
  icon: 3
  genre: 2
  action: 4
  emptyServer: 2
  comeBack: 3
  social: 3
  depthCost: 2
  spend: 3
  execution: 1
scoresV2:
  icon: 2
  shareable: 2
  market: 1
  firstMinutes: 2
  comeBack: 3
  friends: 3
  depth: 2
  repeatable: 2
  ceiling: 2
prediction:
  d1: 18-28%
  sessionMinutes: 15-25
  ccu14d: 20-150 com anúncio de teto baixo
---

# Bait Buddy

Pescaria em dupla: um jogador segura a vara, e o outro é a isca, pendurado no anzol com boia e snorkel. A isca mergulha, provoca o peixe e o agarra; quem está na vara puxa os dois para fora antes que o peixe engula o amigo.

## Gancho

Um avatar do Roblox de boia e snorkel pendurado numa linha de pesca, a um palmo da boca aberta de um peixe do tamanho de um ônibus, e lá em cima, no píer, o amigo segurando a vara com cara de pânico. A promessa: seu amigo é a isca.

## Ação central

Testada em dois brinquedos em 2026-11-19 (ver "Teste de brinquedo"): sozinho com robô e em dupla pelo servidor. Dois papéis, cada um com uma ação de habilidade:

- **Isca:** nada com o polegar dentro do alcance da linha, para na frente de um peixe e toca em "agarrar" no instante em que ele abre a boca. Cedo demais, o peixe se assusta e foge; tarde demais, ele passa direto. Fisgada, empurra o polegar contra o lado para onde o peixe nada, o que alivia a vara. Engolida por um peixe grande, tem 5 s para tocar rápido (cócegas) até ele cuspir. Nos pontos mais fundos, foge de tubarões que cruzam a água e vão atrás dela; a superfície é sempre segura.
- **Vara:** segura e solta o molinete no ritmo dos puxões. Antes de cada arrancada o peixe se sacode; segurar durante a arrancada arrebenta a linha, soltar à toa deixa o peixe levar a linha para o fundo. Nos pontos difíceis o aviso é curto e algumas sacudidas são blefe.

O que varia de uma tentativa para outra: o ponto de pesca, o tamanho do peixe (quatro tamanhos; os maiores vivem mais fundo, puxam mais e podem engolir a isca), a força e a direção de cada arrancada, os blefes, o tubarão e o fôlego que sobra. O erro é sempre visível: a linha arrebentando, a isca sendo arrastada para o fundo, a isca dentro do peixe, o tubarão levando o peixe fisgado.

**A dificuldade vem do ponto de pesca, não do nível do jogador.** Medido com a dupla de robôs no lune (30 minutos por ponto):

| Ponto | O que muda | Grandes trazidos (robôs) | Enormes trazidos (robôs) |
|---|---|---|---|
| Píer | Aviso de arrancada nenhum, janela de fisgada 0,55 s, fôlego 30 s, sem tubarão | 95% | 13% |
| Recife | Mais peixes grandes, puxão 10% mais forte, tensão sobe mais rápido, aviso de 0,35 s com 25% de blefes, janela 0,42 s, fôlego 24 s, um tubarão | 83% | 19% |
| Abismo | Quase só grandes e enormes, puxão 20% mais forte, aviso de 0,22 s com 40% de blefes, janela 0,32 s, fôlego 20 s, tubarão mais rápido | 89% | 0% |

No abismo, o peixe enorme não sai com o robô na vara: é o lugar que pede um amigo.

## Ciclo principal

Uma pescaria dura de 30 s a 2 minutos:

1. A dupla escolhe um ponto de pesca aberto (píer, recife, abismo). Um pega a vara, o outro prende o cinto no anzol. Os papéis trocam a qualquer momento, menos com peixe na linha.
2. A isca mergulha, escolhe o peixe e o fisga (ver "Ação central").
3. Cabo de guerra até a linha voltar: o peixe sai da água e cai no balde, com espécie, tamanho e peso na tela. Se escapa, fica marcado (ver "Motivo para voltar").
4. O peixe pescado conta para os dois: entra no **códex** de cada um e rende **pérolas** pela raridade (peixe repetido também rende, então pescar de novo sempre vale).

**Códex:** cada espécie tem três registros, a forma comum, a **gigante** (os 5% mais pesados) e a **brilhante**, e um nível de raridade (comum, incomum, raro, épico, lendário) pelo tamanho e pelo ponto. Completar as espécies de um ponto dá uma peça de aquário que só sai ali.

**Aquário:** cada jogador tem um tanque onde escolhe até 12 peixes do códex para exibir, e eles nadam ali com o peso e a variação com que foram pescados. Um botão "Aquários" mostra os tanques de quem está no servidor; qualquer um pode entrar e ver as raridades de outro jogador e deixar uma curtida (uma por tanque por dia), que dá pérolas ao dono. Pérolas compram decoração do tanque (fundos, plantas, corais, baús) e tintas de peixe, ganhas jogando; o tanque tem uma nota de beleza pela raridade dos peixes e pela decoração, mostrada para quem visita.

**Progressão:** cada ponto tem 8 espécies (duas por tamanho). Pescar 5 espécies do píer abre o recife; 5 do recife abrem o abismo. O jogador escolhe quando subir de dificuldade e pode voltar ao píer a qualquer hora. Os equipamentos são ganhos jogando, nunca vendidos, e abrem lugares em vez de facilitar: linha longa para o abismo, roupa de mergulho com o fôlego daquele ponto.

**Servidor vazio:** quem joga sozinho pesca com um **parceiro-robô** no outro papel, com o ciclo completo e todos os peixes. O robô da vara erra de vez em quando, e no abismo não segura o enorme; o robô da isca nada, fisga, foge do tubarão e faz cócegas sozinho. Um amigo ou outro jogador sozinho do servidor pode tomar o lugar do robô a qualquer momento, com um toque.

**Primeiro minuto:** o jogador nasce no píer já como isca, com o robô na vara e um cardume de peixes pequenos logo embaixo. A primeira fisgada acontece em menos de 30 segundos.

24 espécies no lançamento (3 pontos × 8), todas montadas por tabela (corpo, cor, padrão), 72 registros no códex com as variações. Brilhantes são raros (4% dos peixes) e difíceis: pesam 1,5 vez mais, puxam 15% mais forte e arrancam com mais frequência.

## Motivo para voltar

- **O próximo ponto:** quem parou a 2 espécies do recife ou do abismo volta para abrir o ponto novo, que muda o jogo (tubarão, blefes).
- **O peixe que escapou:** todo peixe grande, enorme ou brilhante que arrebenta a linha, foge com a isca ou é levado pelo tubarão fica marcado no ponto onde escapou, com nome e peso, e é o primeiro a aparecer ali na próxima sessão. Quem volta amanhã quer revanche com aquele peixe específico.
- **Rei do ponto:** cada ponto tem uma placa com o maior peixe pescado ali, no servidor e no mundo, com o nome da dupla. Qualquer dupla pode tomar o título.
- **Códex:** os registros que faltam (72 no lançamento), com a peça de aquário de cada ponto completo.
- **Aquário:** a nota de beleza do tanque e as curtidas de quem visitou enquanto o jogador estava fora, que viram pérolas para a próxima decoração.

## Jogar com amigos

- O jogo é para dois: as melhores histórias são de quem estava na vara quando o amigo foi engolido, e o enorme do abismo só sai com duas pessoas atentas.
- Um amigo entra no lugar do robô com um toque; o convite aparece em toda tela: "chamar amigo para ser a isca" no píer e "revanche: agora você é a isca" no fim de cada pescaria. Um jogador que já abriu o abismo leva o amigo novato junto.
- A dupla de amigos aparece junta na placa do rei do ponto, e cada peixe pescado em dupla leva no códex o nome do parceiro.
- Visitar o aquário dos outros é o jeito de ver as raridades do servidor; o tanque mais curtido do dia aparece no píer.

## Momentos compartilháveis

- O amigo sendo engolido inteiro e cuspido longe.
- O tubarão passando a um palmo da isca, ou levando o enorme fisgado a dois metros do píer.
- A linha arrebentando num blefe com um peixe brilhante.
- A revanche: o mesmo peixe que escapou ontem, pescado hoje.
- O aquário cheio de lendários e brilhantes, para mostrar.

## Monetização

Nada aleatório é vendido, peixes e equipamentos nunca são vendidos, e nenhuma compra muda a tensão, o fôlego, a fisgada ou o tubarão: a habilidade é o jogo. Tudo à venda é opcional.

O desejo que o ciclo cria é o do peixe que escapou e o de ser visto na água e na placa; as compras respondem a isso sem pular a habilidade:

| Produto | Tipo | Preço (Robux) | Quando aparece |
|---|---|---|---|
| Revanche agora | Produto | 15 | Logo depois de um peixe raro escapar: ele volta ao ponto em 30 segundos, em vez de na próxima sessão. A dupla ainda precisa fisgá-lo e trazê-lo de novo |
| Traje de isca | Compra direta | 49 a 199 | Trajes cosméticos (tubarão de pelúcia, donut, minhoca gigante), vistos por todos na água |
| Cor de linha e boia | Compra direta | 25 a 49 | Visto pelo parceiro em toda pescaria |
| Decoração premium do aquário | Compra direta | 49 a 199 | Fundos animados, castelo, navio afundado; vistos por quem visita |
| Tinta de peixe | Compra direta | 29 a 99 | Galáxia, ouro, neon, aplicada num peixe exibido; vista por quem visita |
| Moldura da placa do rei | Compra direta | 25 a 99 | Cosmético da placa do ponto |
| Passe de temporada premium | Produto, a cada 4 semanas | 349 | Trajes, linhas e boias da temporada |

Pérolas não são vendidas: o que elas compram também existe em versão premium à venda, sem atalho na habilidade. Para exibir: o aquário com raridades, decoração e tintas, aberto a visitas; o nome na placa do rei do ponto; trajes de isca e cor da linha na água.

## Mercado

Pescaria com coleção por raridade é um dos gêneros com demanda mais viva do Roblox (Fisch em 2024 e 2025, e outros jogos de pesca que cresceram depois dele), quase sempre solo: um jogador, uma vara, um minijogo de barra. O espaço: a mesma coleção e os mesmos peixes raros, com a pescaria feita por duas pessoas em papéis diferentes, e a piada inteira no ícone. Julgamento de memória; o gênero tem muitos concorrentes e não temos dados atuais de CCU.

## Arte e custo

As regras da pescaria já existem e foram testadas: `toys/bait-buddy/` tem a simulação pura (nado, fisgada, peixes, cabo de guerra, engolir e cuspir, pontos de pesca, tubarão) e os dois robôs, com testes no lune; `toys/bait-buddy-duo/` roda essa simulação no servidor, uma sessão por dupla, com compensação de atraso no agarrão e na vara. O protótipo parte do brinquedo de dupla. A isca é um modelo com a cabeça do avatar do jogador, não o personagem com física.

Peixes e tubarão são corpos simples com cor, tamanho e material variando, montados por tabela. Reaproveita `PlayerData`, `Monetization`, `Leaderboard` e `Telemetry`. O aquário é uma cena vista de lado, como a pescaria: os peixes exibidos nadam num tanque, e visitar é abrir o tanque de outro jogador do servidor (dados salvos dele, sem andar com avatar). Sistema novo: códex com variações, pérolas, aquário com decoração e visitas, placa do rei do ponto, peixe que escapou salvo por jogador. Fora do lançamento: batalha entre peixes, troca de peixes entre jogadores, torneio, peixe-monstro de várias duplas, marés.

Servidor manda: peixes, fisgada, tensão, tubarão, captura e recordes decididos no servidor.

## Notas

### Critérios v3, terceira revisão: códex e aquário (2026-11-19)

Nota **65,8** (igual). A ideia do usuário de códex, aquário visitável, skins e pontos subiu o motivo para voltar e baixou o risco de execução. Três avaliadores às cegas e o adversário; ação central em 4 pelos testes. Relatórios: `portfolio/scores/2026-11-19-review3/`.

| Critério | Antes | Agora | Notas dos avaliadores | O que mudou |
|---|---|---|---|---|
| Motivo para voltar | 2 | 3 | 3 / 3 / 3 | Códex com variações e o aquário com curtidas dão o que querer amanhã |
| Risco de execução | 2 | 1 | 2 / 2 / 2 (adv. 1) | O adversário: tempo de rede sensível mais o escopo do aquário, decoração e visitas passam de 4 semanas para uma pessoa |
| Os outros sete | - | iguais | - | Ícone 3, gênero 2, ação 4, servidor vazio 2, social 3, profundidade 2, gasto 3 |

Avaliado e deixado de fora: batalha entre peixes (outro jogo, sistema grande, não usa a habilidade da vara e da isca).


### Critérios v3, segunda revisão (2026-11-19)

Nota **65,8** (era 65,3). Portões passam. Mudança no conceito: dificuldade por ponto de pesca (recife e abismo com blefes, aviso curto, janela de fisgada menor, menos fôlego, tubarão), progressão por álbum que abre os pontos, equipamentos ganhos que abrem lugares, 24 espécies. Três avaliadores às cegas e o adversário; ação central fica em 4 pelos testes de brinquedo (no papel, 3). Relatórios: `portfolio/scores/2026-11-19-review2/`.

| Critério | Antes | Agora | Notas dos avaliadores | O que mudou |
|---|---|---|---|---|
| Ícone e título | 3 | 3 | 2 / 3 / 3 | - |
| Gênero e momento | 1 | 2 | 2 / 2 / 2 | Os avaliadores acharam a linha de pesca na tabela de gêneros |
| Ação central | 4 | 4 | 3 / 3 / 3 (adv. 3) | Pelos testes de brinquedo |
| Servidor vazio | 2 | 2 | 3 / 3 / 3 (adv. 2) | Vale a do adversário |
| Motivo para voltar | 3 | 2 | 3 / 2 / 2 | Dois avaliadores: a revanche se resolve saindo e entrando, e o recorde mundial fica inalcançável |
| Social | 3 | 3 | 3 / 3 / 3 | - |
| Profundidade por custo | 2 | 2 | 2 / 2 / 2 | 24 espécies e 3 pontos é pouco perto dos veteranos do gênero |
| Desejo de gasto | 3 | 3 | 3 / 2 / 3 | - |
| Risco de execução | 2 | 2 | 2 / 2 / 2 (adv. 2) | - |

Ponto fraco apontado pelos três: a dupla de verdade no celular ainda não foi jogada por duas pessoas, o papel de isca precisa divertir tanto quanto a vara, e o conteúdo de lançamento é fino para um gênero com veteranos fortes.

### Critérios v3, primeira revisão (2026-11-19)

Nota **65,3** (era 52,0). Portões passam. Faixa: teste de brinquedo, que já passou; candidata a protótipo, decisão do usuário. Sem o 4 de ação central, que vem do teste, seria 61,5. Três avaliadores às cegas, mediana por critério, mais o adversário (vale a menor em ação, servidor vazio e execução). Relatórios: `portfolio/scores/2026-11-19-review/`.

| Critério | Antes | Agora | Notas dos avaliadores | Justificativa |
|---|---|---|---|---|
| Ícone e título | 3 | 3 | 2 / 3 / 3 | "Seu amigo é a isca" numa imagem |
| Gênero e momento (portão ≥ 1) | 2 | 1 | 1 / 2 / 1 | A tabela não data a entrada do Fish It nem mostra participação subindo; na dúvida, o nível de baixo. O conceito não mudou aqui: faltou o dado |
| Ação central (portão ≥ 2) | 2 | **4** | 3 / 3 / 3 (adversário: 3) | 3 no papel; 4 porque passou no teste de brinquedo (regra de `CRITERIA.md`) |
| Servidor vazio (portão ≥ 2) | 2 | 2 | 2 / 3 / 3 (adversário: 2) | Dois avaliadores deram 3 (robô nos dois papéis, ciclo completo); o adversário e um avaliador leram "1 com bots" como nível 2. Vale a menor |
| Motivo para voltar | 2 | 3 | 3 / 3 / 3 | Peixe que escapou volta para a revanche; rei do ponto muda pela ação de outras duplas |
| Social | 3 | 3 | 3 / 3 / 3 | Melhor com amigo, funciona com robô e com estranhos |
| Profundidade por custo | 2 | 2 | 2 / 2 / 2 | 40 peixes por tabela; álbum finito |
| Desejo de gasto | 2 | 3 | 3 / 3 / 3 | Revanche agora responde ao peixe que escapou sem pular a habilidade; trajes e placa são status |
| Risco de execução (portão ≥ 1) | 1 | 2 | 2 / 2 / 2 (adversário: 2) | Regras e robôs já existem; falta levar para o servidor com dois clientes, 2 a 4 semanas |

Frases obrigatórias (avaliador 2): amanhã o jogador quer a revanche com o peixe raro que escapou, que voltou ao ponto com o anzol da dupla na boca, e tomar a placa do rei do ponto; o desejo que a compra atende é o de ter esse peixe de volta já, sem esperar a próxima sessão.

Maior fraqueza apontada: o modo de dupla com duas pessoas, com o servidor no meio e latência real em ações de tempo justo (agarrar no instante, segurar e soltar nas arrancadas), nunca foi testado; se a latência estragar o tempo, o jogo vira o modo solo com robô. O papel de isca ainda não provou ser tão divertido quanto o de vara, e 40 peixes é pouco conteúdo diante dos líderes do gênero.

### Critérios v3 (2026-11-19)

Nota 52,0 na régua v3 (era 71,0 na v2, que saiu de uso). Portões passam. Faixa: teste de brinquedo. 3 avaliadores às cegas, mediana por critério, mais o avaliador adversário (vale a menor em ação, servidor vazio e execução). Justificativas, as duas frases obrigatórias e as suposições de cada avaliador: `portfolio/scores/2026-11-19/` (`bait-buddy.1.md`, `bait-buddy.2.md`, `bait-buddy.3.md`, `bait-buddy.adv.md`).

| Critério | Nota | Notas dos avaliadores |
|---|---|---|
| Ícone e título | 3 | 3 / 3 / 3 |
| Gênero e momento (portão ≥ 1) | 2 | 2 / 2 / 2 |
| Ação central (portão ≥ 2) | 2 | 2 / 3 / 3 (adversário: 2) |
| Servidor vazio (portão ≥ 2) | 2 | 2 / 2 / 2 (adversário: 2) |
| Motivo para voltar | 2 | 2 / 2 / 2 |
| Social | 3 | 3 / 3 / 3 |
| Profundidade por custo | 2 | 2 / 2 / 2 |
| Desejo de gasto | 2 | 2 / 2 / 2 |
| Risco de execução (portão ≥ 1) | 1 | 1 / 1 / 1 (adversário: 1) |

As notas da régua v2 seguem abaixo como histórico; não valem mais para decidir.

Critérios v2, primeira nota às cegas, de 2026-11-18 (agente novo, só com o conceito e as âncoras). Nota 71,0: aquisição 16,7 de 30, retenção 37,7 de 45, receita 16,7 de 25. Os três portões passam. Faixa de protótipo, 1,0 acima do corte. O proponente não deu nota.

| Critério | Nota às cegas | Justificativa do avaliador |
|---|---|---|
| Promessa no ícone | 2 | "Seu amigo é a isca" cabe numa imagem; ainda enquadrado como mais um jogo de pesca, sem comparável que prove o clique |
| Momentos compartilháveis | 2 | Ser engolido e cuspido só acontece com os peixes maiores; o ciclo comum não gera clipe sozinho |
| Momento do mercado | 1 | Gênero de pesca cheio depois de Fisch e Fish It!; diferencial real (dupla em papéis diferentes), mas sem dados de demanda viva no fim de 2026. Na dúvida, o menor |
| Primeiros 3 minutos | 2 | Boneco-isca e cardume embaixo: menos de 1 minuto, sozinho; a dupla depende de a fila de 10 s ter gente |
| Motivo para voltar | 3 | Aquário offline de 8 h, maré a cada 30 min, peixe-monstro de hora em hora, torneio de fim de semana. Prova citada: Grow a Garden |
| Jogar com amigos | 3 | Papéis assimétricos, laço da dupla, "revanche: agora você é a isca". Prova citada: 99 Nights in the Forest, Dress to Impress e obbies de dupla |
| Profundidade | 2 | Semanas: contam os 60 peixes e 3 pontos do lançamento; sem metajogo além de coleção e troca |
| Compras repetíveis | 2 | Linha reserva, coleta instantânea, tanque de ar; a linha só arrebenta às vezes, não é um ponto de compra por ciclo |
| Teto de gasto | 2 | Aquário, troféu às costas, trajes; a raridade disputada (peixes) não é vendida, o gasto alto não tem alvo |

Ressalvas do avaliador:

- Depende de formar dupla exatamente quando há menos gente (lançamento); a alternativa solo é a versão fraca, e pode ser a primeira sessão da maioria.
- Aquisição é o pilar mais fraco: gênero de pesca cheio, e o melhor momento de vídeo só aparece nos peixes grandes.
- O que os jogadores disputam não se compra, e o tanque de ar pago fica perto de vantagem paga.

Fisch, Fish It!, Grow a Garden, 99 Nights in the Forest e Dress to Impress citados de memória; não conferidos em fonte por nós.

## Teste de brinquedo

2026-11-19: construído em `toys/bait-buddy/`, jogado pelo usuário no mesmo dia (resultado abaixo). O que existe: pescaria vista de lado, em formas cinzas; você joga sozinho com um robô no outro papel e troca de papel quando quiser.

- **Como isca (padrão):** nada com o polegar esquerdo (ou WASD), para na frente de um peixe e toca em GRAB quando ele abre a boca. Fisgado, empurra o polegar contra o lado para onde o peixe nada, o que diminui o puxão. Peixes grandes e enormes podem engolir a isca: TICKLE rápido (14 ou 20 toques em 5 s) faz o peixe cuspir. Fôlego de 30 s embaixo d'água. O robô segura a vara.
- **Como vara:** segura REEL (ou Espaço) para recolher a linha e solta antes de a tensão chegar à zona preta; soltar demais deixa o peixe levar a linha para o fundo. O robô é a isca.
- Quatro tamanhos de peixe (pequeno, médio, grande, enorme; os maiores vivem mais fundo), 8% brilhantes. Contador de pescados, perdidos e maior peixe.
- Sem dupla com outra pessoa, sem aquário, sem loja, sem salvar.

Equilíbrio medido com robô na isca e robô na vara, 30 minutos simulados em três sementes (`lune run toys/bait-buddy/run.spec`): pequenos e médios saem em 100%, grandes em 80 a 95%, enormes em 4 a 13%; um peixe a cada 18 a 22 s. Os números ficam em `Fishing.TUNING` e `Fishing.SIZES`.

O que foi conferido: compila (`rojo build`), passa no lint, e as regras passam no lune (fisgar, errar, fôlego, linha arrebentando, linha levada ao fundo, engolir e cuspir, simulação de robôs). No Studio, o usuário jogou sem nenhum erro.

**Limite importante:** o gancho do conceito é jogar em dupla com um amigo, e o brinquedo testa só com robô. Se a ação passar, o próximo passo é um brinquedo de dupla de verdade (com o servidor no meio e a latência real), antes de qualquer protótipo.

Para passar: o usuário joga 20 minutos no celular e quer continuar sem recompensa; o polegar e o GRAB respondem bem; pelo menos um dos papéis (isca ou vara) diverte sozinho.

**Resultado (2026-11-19): passou.** O usuário jogou no Studio: "controle responde bem, achei divertido a dificuldade de trazer o peixe", nenhum erro, e pediu para desenvolver a ideia. Pela regra de `portfolio/CRITERIA.md`, ação central vai a 4. Não registrado: quanto tempo jogou, se testou no emulador de celular e se o papel de isca divertiu tanto quanto o de vara.

### Brinquedo de dupla (2026-11-19)

Construído em `toys/bait-buddy-duo/` e jogado pelo usuário no Studio no mesmo dia (resultado no fim desta seção). A mesma pescaria do brinquedo solo (mesmas regras, sem cópia: `Fishing` e `Bots` vêm de `toys/bait-buddy/`), agora rodando no servidor como números, do jeito que o protótipo faria:

- Cada jogador entra pescando sozinho com o robô. Outro jogador toca em JOIN e toma o lugar do robô; LEAVE volta a pescar sozinho; SWAP troca os papéis (com o parceiro ou com o robô), menos com peixe na linha.
- Os clientes mandam só o polegar, os toques e o botão de recolher; o servidor manda 20 fotos por segundo (cerca de 160 bytes cada), que o cliente desenha 0,1 s atrasado para os peixes andarem suaves. Só o nado da própria isca é previsto no celular, para o polegar responder na hora.
- **Compensação de atraso.** Agarrar: o servidor aceita um GRAB se o peixe estava ao alcance em algum momento dos últimos décimos de segundo (até 0,35 s). Vara: a tolerância antes de a linha arrebentar cresce pelo atraso medido de quem segura a vara (até 0,3 s).
- **Atraso falso.** Botão FAKE LAG soma 0, 100, 200 ou 300 ms de ida e volta, para sentir uma conexão ruim sem publicar.
- O HUD mostra ping, agarrões salvos pela compensação e vazios, e o placar em dupla. A cada minuto e ao fim de cada sessão o servidor escreve no Output uma linha `[duo-toy]` com esses números.

Medido antes de qualquer pessoa jogar (`lune run toys/bait-buddy-duo/run.spec`, robô na vara vendo a tensão atrasada, 30 minutos por linha):

| Atraso falso | Sem compensação (G / E) | Com compensação (G / E) |
|---|---|---|
| +0 ms (celular bom, ~40 ms) | 72% / 0% | 90% / 20% |
| +100 ms | 14% / 0% | 93% / 28% |
| +200 ms | 7% / 0% | 90% / 10% |
| +300 ms | 1% / 0% | 71% / 5% |

G = peixes grandes trazidos, E = enormes; pequenos e médios saem 100% em todos os casos. No brinquedo solo, sem rede: G 80 a 95%, E 4 a 13%. **Achado:** sem compensação, o cabo de guerra quebra com qualquer atraso real, porque a margem antes de arrebentar (0,35 s) é do tamanho do atraso de um celular. Com a compensação, aguenta até +200 ms. Isso vira requisito do protótipo.

Conferido: compila, passa no lint e nos testes; no Studio (Play), o servidor roda a sessão, a vara humana trouxe 6 peixes em 45 s pela rede, SWAP e FAKE LAG funcionam e não houve erro no Output. Não conferido: duas pessoas de verdade.

Como jogar: Studio > aba Test > Clients and Servers > 2 jogadores (ou com outra pessoa num servidor publicado). Para passar: as duas pessoas jogam 20 minutos e querem continuar; o agarrão e a vara parecem justos com +100 ms; e a isca diverte tanto quanto a vara.

**Resultado do brinquedo de dupla (2026-11-19): passou, com uma ressalva.** O usuário: "tá legal, mas tá muito fácil". Resposta no conceito: a dificuldade passou a vir do ponto de pesca (recife e abismo, com blefes, aviso curto, janela de fisgada menor, menos fôlego e tubarão), aberto por progressão de álbum, com equipamentos ganhos que abrem lugares em vez de facilitar. Os pontos estão em `Fishing.SPOTS` (os brinquedos seguem no píer) e no protótipo `games/06-bait-buddy/`, com botão de ponto.

## Riscos

- Cabo de guerra com latência real: no simulador, sem compensação ele quebra com qualquer atraso; com a compensação (tolerância maior pelo ping de quem segura a vara) aguenta até +200 ms. Falta duas pessoas jogarem `toys/bait-buddy-duo/`.
- Ser a isca precisa ser tão divertido quanto segurar a vara; no brinquedo, o usuário destacou a dificuldade de trazer o peixe (a vara).
- Gênero de pesca cheio de concorrentes.
- Com pouca gente online, quase todo mundo vai jogar com o robô; o robô precisa ser bom parceiro sem tirar o desafio.

## Resultado

## Decisão

2026-11-18: proposta pelo `/idea-new` (tema livre, com o ícone como ponto de partida). Primeira nota às cegas: 71,0, faixa de protótipo.

2026-11-19: critérios v3 (auditoria da v2 em `portfolio/audits/2026-11-19-scoring-audit.md`). Nova nota às cegas: 52,0, faixa: teste de brinquedo. A nota agora escolhe quem ganha teste de brinquedo, não protótipo.

2026-11-19: teste de brinquedo construído em `toys/bait-buddy/` (sozinho com robô, nos dois papéis), aguardando o usuário jogar.

2026-11-19, primeira revisão (pedido do usuário, depois do teste de brinquedo aprovado): o parceiro-robô vira o modo solo completo, com todos os peixes; motivo para voltar com o peixe que escapou e o rei do ponto; loja sem compras que pulam a habilidade (saem linha reserva e tanque de ar, entra "revanche agora"); pescaria levada ao servidor como números, isca como modelo com a cabeça do avatar; escopo cortado (sem troca, torneio, peixe-monstro e renda do aquário; 40 peixes e 2 pontos). Nota de 52,0 para 65,3: motivo para voltar, desejo de gasto e execução sobem de um ponto, ação central vai a 4 pelo teste; gênero caiu de 2 para 1 por falta da data do Fish It na tabela de mercado. Maior nota do portfólio na v3.

Próximo passo: decisão do usuário. Antes de um protótipo completo, o teste que falta é o da dupla com duas pessoas e latência real (um segundo brinquedo, de 2 a 3 dias, com a simulação no servidor). Vale também conferir a data de lançamento do Fish It e atualizar `portfolio/MARKET.md`.

2026-11-19: brinquedo de dupla aprovado com ressalva ("tá legal, mas tá muito fácil"). Conceito revisto (dificuldade por ponto de pesca, progressão por álbum, equipamentos ganhos que abrem lugares, venda só cosmética e opcional): nota 65,3 para 65,8. **Escolhida pelo usuário** para protótipo, com universo novo: `games/06-bait-buddy/` (M1 no código: dupla no servidor, 3 pontos, 24 espécies, álbum salvo, revanche, recordes, telemetria).

2026-11-19: ideia do usuário avaliada: códex tipo coleção (comum, gigante, brilhante, raridade), pérolas por peixe pescado e por curtida, aquário de até 12 peixes com decoração e tintas, aberto a visitas; brilhantes mais raros e mais fortes (pedido do usuário). Batalha entre peixes ficou de fora. Nota igual (65,8): motivo para voltar 2 para 3, execução 2 para 1 pelo escopo. Próximo passo: entra no M2 do protótipo se o usuário confirmar, construído enxuto (aquário como cena lateral, sem andar com avatar) para não estourar o escopo.
