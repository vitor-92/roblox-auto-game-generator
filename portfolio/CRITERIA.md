# Critérios para projetos novos

Como uma ideia vira (ou não) um protótipo. Vale para ideias do usuário, do Claude e da plataforma. Dados de mercado em `portfolio/MARKET.md`; estratégia em `portfolio/PLAN.md`. A versão que a plataforma lê é `portfolio/criteria.json` (mantenha os dois iguais).

Versão 2, de 2026-11-17. A versão 1 foi reprovada numa calibração contra jogos reais: aprovava um clone tardio de horta (nota 80) e reprovava o Brookhaven (52,7), porque não media aquisição nem jogar com amigos, tratava retenção só como cronômetro offline e somava custo de construção à nota. Ver "Calibração".

## O que a nota tenta prever

Nesta ordem: (1) o jogo atrai e retém muitos jogadores no Roblox; (2) esses jogadores gastam Robux. Cada critério corresponde a um sinal que a documentação oficial de descoberta do Roblox diz usar: taxa de clique, abandono na primeira sessão, dias de jogo, tempo de jogo, dias de jogo em grupo, dias com gasto e Robux por usuário.

## Processo

As skills fazem o processo: `/idea-new` gera ideias e fichas, `/idea-review <id>` melhora uma ideia fraca; as duas dão a nota pelo procedimento de `portfolio/BLIND_SCORING.md`.

1. **Ideia** → um arquivo `portfolio/ideas/<id>.md` a partir de `portfolio/ideas/TEMPLATE.md`.
2. **Nota às cegas** → quem propõe a ideia não dá a nota final. Um agente novo recebe só a ficha e as âncoras deste arquivo e pontua. Se as duas notas de um critério diferem em 2 pontos ou mais, a ficha registra as duas e vale a menor até haver prova.
3. **Previsão** → a ficha registra, antes do protótipo, a faixa esperada de D1, sessão média e CCU em 14 dias.
4. **Decisão do usuário** → entre as ideias na faixa de protótipo, o usuário escolhe; o selo de viabilidade decide a ordem.
5. **Protótipo** → `games/<slot>/PLAN.md`, marcos enxutos, público 16+ com anúncio de teto baixo.
6. **Resultado** → com 14 dias no ar e 200 sessões ou mais, a ficha ganha o bloco "Resultado" e a lição entra em "Lições do próprio portfólio".

## Requisitos eliminatórios

Qualquer "não" bloqueia a ideia até ser resolvido.

| Requisito | Pergunta |
|---|---|
| Original | Não copia nome, personagens, arte ou fases de um jogo existente? |
| Todas as idades | Funciona com classificação Mínima ou Leve? |
| Não afasta 16+ | Tema e tom não afastam adolescentes mais velhos e adultos, o primeiro público de todo jogo novo? |
| Inglês, português e espanhol | Texto em inglês desde o protótipo, com português e espanhol antes do lançamento? |
| Celular primeiro | Jogável com toque, sem precisão de mouse? |
| Sem aleatório pago | Nada aleatório vendido por Robux? |
| Servidor manda | Moedas, itens e ranking decididos no servidor? |
| Arte viável | Arte do protótipo sai de formas simples, IA ou assets que já temos? |

## Nota: três pilares, nove critérios

Cada critério vale de 0 a 3. Nota = soma de peso × nota ÷ 3, de 0 a 100. A nota 3 exige prova: um jogo parecido que funciona hoje, ou um teste nosso.

| Pilar | Critério | Peso | Sinal que tenta prever |
|---|---|---|---|
| Aquisição (30) | Promessa no ícone | 10 | taxa de clique |
| | Momentos compartilháveis | 10 | entrada por redes e amigos |
| | Momento do mercado | 10 | concorrência pelo mesmo clique |
| Retenção (45) | Primeiros 3 minutos | 12 | abandono na primeira sessão |
| | Motivo para voltar | 13 | dias de jogo por usuário |
| | Jogar com amigos | 10 | dias de jogo em grupo |
| | Profundidade | 10 | tempo de jogo por usuário |
| Receita (25) | Compras repetíveis | 15 | dias com gasto |
| | Teto de gasto | 10 | Robux por usuário |

Retenção pesa mais porque o Roblox diz promover jogos com retenção forte de longo prazo, e três dos quatro sinais que ele chama de "mais importantes" são de retenção. Aquisição vem em segundo porque a taxa de clique é o primeiro sinal da lista. Receita pesa menos porque a própria documentação recomenda cuidar dela depois que a retenção estiver forte. Os pesos dentro de cada pilar são escolha nossa; o Roblox não publica os dele.

### Portões

Cada pilar precisa de pelo menos 40% dos seus pontos (12 de 30, 18 de 45, 10 de 25). Se um pilar falha, a ideia fica no máximo em "revisar", com o pilar apontado. Uma monetização ótima não salva um jogo que ninguém clica.

### Faixas

- **70 ou mais, com os três portões**: pode virar protótipo.
- **55 a 69, ou 70 ou mais com portão falhando**: revisar o conceito no ponto fraco.
- **Abaixo de 55**: descartar ou guardar como tema.

### Viabilidade (fora da nota)

Custo não prevê sucesso, então não entra na nota. Vira um selo que decide a ordem entre ideias aprovadas:

- **A**: barato. Protótipo em até 2 semanas, ou já construído.
- **B**: médio. De 2 a 4 semanas reaproveitando a base.
- **C**: caro. Mais de 4 semanas, muito sistema novo ou arte pesada.

## Âncoras de nota

| Critério | 0 | 1 | 2 | 3 |
|---|---|---|---|---|
| Promessa no ícone | não dá para mostrar numa imagem | promessa genérica do gênero (mais um simulador) | promessa clara e um pouco diferente (Fisch) | promessa que gera curiosidade na hora (Steal a Brainrot, Dress to Impress) |
| Momentos compartilháveis | nada digno de vídeo | conquista pessoal sem graça para quem assiste | momentos raros ou engraçados ocasionais | o ciclo gera clipes sozinho: roubo, drop raro, susto em grupo (Dead Rails, 99 Nights in the Forest) |
| Momento do mercado | gênero cheio de clones e sem novidade | gênero cheio, com diferencial pequeno | demanda viva, com espaço ou diferencial claro | onda começando e poucos concorrentes (Grow a Garden em março de 2025) |
| Primeiros 3 minutos | precisa de tutorial longo | recompensa só depois de 3 minutos | diversão em menos de 1 minuto, sozinho | diversão em menos de 1 minuto e junto com outros (Brookhaven, RIVALS) |
| Motivo para voltar | nada muda entre sessões | só progresso salvo | um gancho: diário, offline ou evento | vários ganchos com hora marcada (crescimento offline, estoque que renova e eventos) |
| Jogar com amigos | solo, os outros não importam | outros visíveis, sem interação | interação opcional: visita, troca, placar | melhor em grupo, o convite faz parte do ciclo (99 Nights in the Forest, Dress to Impress) |
| Profundidade | acaba em uma sessão | de 1 a 3 horas de conteúdo | semanas de progressão | meses: coleção, troca e metajogo (Fisch, RIVALS) |
| Compras repetíveis | só cosmético único | passes únicos | consumíveis ligados ao ciclo | um ponto de compra a cada ciclo: pular espera, renovar estoque |
| Teto de gasto | nada para exibir | vantagem pequena | coleção ou status visível aos outros | raridade exibida e disputada (pets mutados, skins) |

"Momento do mercado" envelhece rápido: refazer essa nota perto do lançamento.

## Calibração (2026-11-17)

Jogos reais pontuados pelo conceito no lançamento. As notas são julgamento do Claude, não dado medido.

| Jogo | Tipo | v1 | v2 | Observação |
|---|---|---|---|---|
| Grow a Garden | sucesso | 79,0 | 90,0 | |
| Steal a Brainrot | sucesso | 85,3 | 89,0 | |
| RIVALS | sucesso | 76,3 | 89,0 | |
| Dress to Impress | sucesso | 68,0 | 84,0 | |
| Fisch | sucesso | 69,3 | 77,7 | |
| 99 Nights in the Forest | sucesso | 70,3 | 77,3 | |
| Dead Rails | sucesso de público | 66,0 | 71,3 | portão de receita falha: muito jogador, pouca receita |
| Brookhaven | sucesso | 52,7 | 69,0 | v1 errava feio; v2 fica 1 ponto abaixo do corte |
| Clone tardio de horta | fracasso | 80,0 | 66,7 | v1 aprovava; v2 barra no portão de aquisição |
| Clone de simulador de pets | fracasso | 61,7 | 58,3 | portão de aquisição falha |
| Simulador de clique com tema brainrot | fracasso | 47,7 | 42,3 | |
| Meteor Rush (nosso) | fracasso | 47,3 | 42,3 | |
| Obby de história solo | fracasso | 28,3 | 26,3 | |
| Experiência de marca | fracasso | 20,0 | 14,0 | |

Limites desta calibração:

- **Fracassos mal documentados.** Quase ninguém publica postmortem. Quatro dos seis fracassos são arquétipos, não jogos específicos com dados. A separação é indício, não prova.
- **Um avaliador só.** O Claude pontuou todos os jogos; o processo de nota às cegas existe para corrigir isso daqui para frente.
- **Corte apertado.** O Brookhaven fica em 69; um ponto de julgamento muda a faixa.
- **Prevê pico e retenção inicial, não longevidade.** Sucessos gigantes de 2025 caíram rápido (ver `portfolio/MARKET.md`).

## Ciclo de aprendizado

Com 14 dias no ar e 200 sessões ou mais, registrar na ficha o bloco "Resultado": D1, D7, sessão média, abandono em 3 minutos, CCU médio e pico, taxa de pagantes, Robux por jogador. Comparar cada pilar com o seu resultado (aquisição com taxa de clique e visitas, retenção com D1 e sessão, receita com pagantes) e com a previsão da ficha. Erro grande num pilar vira lição abaixo. Os pesos só são revistos depois de 5 jogos lançados; antes disso a amostra não sustenta ajuste.

## Lições do próprio portfólio

- **2026-11-16, Meteor Rush (encerrado antes do lançamento):** simulador de mineração clássico. Em teste, o usuário achou raso: gênero saturado, só progresso salvo, sem interação entre jogadores. Na v2: momento do mercado 0, motivo para voltar 1, jogar com amigos 1; portão de aquisição em 22%.
- **2026-11-16, Star Garden:** crescimento offline, estoque que renova, evento coletivo e casa para exibir. Teste no Studio confirmou o ciclo. Resultado com jogadores pendente.
- **2026-11-16, testes no Studio:** a IA escreve muito código sem rodar; os primeiros testes do usuário acharam problemas óbvios de usabilidade. Todo protótipo precisa de teste humano no M1.
- **2026-11-17, primeira nota às cegas (Rocket Yard):** o avaliador independente baixou ícone e mercado de 2 para 1 e mostrou que o ponto fraco real era aquisição, não o que o proponente estava consertando. Quem propõe a ideia não enxerga o próprio gancho como genérico.
- **2026-11-17, critérios v1:** um sistema de nota escrito sem testar contra jogos reais aprovava clones e reprovava o maior jogo da plataforma. Toda mudança de critério passa pela tabela de calibração antes de valer.
