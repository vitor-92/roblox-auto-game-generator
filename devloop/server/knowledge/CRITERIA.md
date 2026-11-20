# Critérios para projetos novos

Como uma ideia vira (ou não) um jogo. Vale para ideias do usuário, do Claude e da plataforma. Dados de mercado em `portfolio/MARKET.md`; estratégia em `portfolio/PLAN.md`. A versão que a plataforma lê é `portfolio/criteria.json` (mantenha os dois iguais).

Versão 3, de 2026-11-19. A versão 2 foi reprovada por uma auditoria independente (`portfolio/audits/2026-11-19-scoring-audit.md`): 26 de 28 ideias ficavam entre 56,7 e 79,3, metade era aprovada, dois critérios decidiam a faixa e subiam com texto copiado de ficha em ficha (estoque que renova, compra a cada ciclo), e a nota não media o que o jogador faz. Ver "Histórico das versões".

## O que a nota faz, e o que não faz

Nenhuma nota de conceito prevê sucesso no Roblox: cerca de 0,016% das experiências chegam a 1.000 jogadores simultâneos, e os maiores sucessos deram certo por coisas que o papel não vê (momento, vídeo, equipe que escalou). A nota serve para três coisas:

1. eliminar clone tardio, jogo que uma pessoa não constrói e jogo que não roda com servidor vazio;
2. ordenar o resto;
3. escolher quais ideias ganham um **teste de brinquedo** de 2 a 3 dias.

Quem decide o protótipo é o teste de brinquedo, não a nota.

## Processo

As skills fazem o processo: `/idea-new` gera ideias e fichas, `/idea-review <id>` melhora uma ideia fraca; as duas dão a nota pelo procedimento de `portfolio/BLIND_SCORING.md`.

1. **Ideia** → um arquivo `portfolio/ideas/<id>.md` a partir de `portfolio/ideas/TEMPLATE.md`.
2. **Nota às cegas** → quem propõe a ideia não dá a nota. Agentes novos recebem a ficha sem notas nem preços, as âncoras deste arquivo e os dados de `portfolio/MARKET.md`. Vale a mediana por critério.
3. **Previsão** → a ficha registra a faixa esperada de D1, sessão média e CCU em 14 dias.
4. **Teste de brinquedo** → as três maiores notas da rodada, com 50 ou mais e os portões, ganham um teste (ver abaixo). No máximo três por rodada.
5. **Decisão do usuário** → entre as que passaram no teste, o usuário escolhe; o selo de viabilidade decide a ordem.
6. **Protótipo** → `games/<slot>/PLAN.md`, marcos enxutos, público 16+.
7. **Resultado** → com 14 dias no ar e 200 sessões ou mais, a ficha ganha o bloco "Resultado" e a lição entra em "Lições do próprio portfólio".

## Requisitos eliminatórios

Qualquer "não" bloqueia a ideia até ser resolvido.

| Requisito | Pergunta |
|---|---|
| Original | Não copia nome, personagens, arte ou fases de um jogo existente, nem a combinação que é a marca de um jogo? |
| Todas as idades | Funciona com classificação Mínima ou Leve? |
| Segura 16 a 25 | O primeiro minuto e o tema seguram um jogador de 16 a 25 anos que já gasta na plataforma, o público que decide a saída do período de teste? |
| Funciona sem chat livre | O ciclo funciona sem conversa por texto nem criação livre de conteúdo, restritas por idade? |
| Inglês, português e espanhol | Texto em inglês desde o protótipo, com português e espanhol antes do lançamento? |
| Celular primeiro | Jogável com toque, sem precisão de mouse? |
| Sem aleatório pago | Nada aleatório vendido por Robux? |
| Servidor manda | Moedas, itens e ranking decididos no servidor? |
| Arte viável | Arte do protótipo sai de formas simples, IA ou assets que já temos? |

## Nota: nove critérios

Cada critério vale de 0 a 4. Nota = soma de peso × nota ÷ 4, de 0 a 100.

**No papel o máximo é 3.** O 4 só existe com evidência: um teste nosso (teste de brinquedo, miniatura, métrica de um jogo nosso) ou um jogo comparável nomeado com dado da tabela de gêneros do `MARKET.md`.

| Pilar | Critério | Peso | Portão | Sinal que tenta prever |
|---|---|---|---|---|
| Aquisição (20) | Ícone e título | 8 | | taxa de clique |
| | Gênero e momento | 12 | ≥ 1 | concorrência pelo mesmo clique |
| Jogo e retenção (55) | Ação central | 15 | ≥ 2 | abandono na primeira sessão, tempo de jogo |
| | Servidor vazio | 10 | ≥ 2 | abandono no lançamento |
| | Motivo para voltar | 10 | | dias de jogo por usuário |
| | Social | 10 | | dias de jogo em grupo |
| | Profundidade por custo | 10 | | tempo de jogo sem equipe |
| Receita (15) | Desejo de gasto | 15 | | dias com gasto, Robux por usuário |
| Execução (10) | Risco de execução | 10 | ≥ 1 | se o jogo chega a existir |

Retenção pesa mais porque abandono inicial, dias de jogo e tempo de jogo estão entre os sinais que o Roblox chama de "mais importantes". Receita pesa menos que na versão 2 porque monetização no papel é o que mais se infla e menos prevê. Execução entrou na nota porque, na classe de referência (equipes de 1 a 3 pessoas), os casos que deram certo foram feitos em dias.

### Portões

Valem por critério, não por pilar: gênero ≥ 1, ação central ≥ 2, servidor vazio ≥ 2, execução ≥ 1. Com um portão falhando, a ideia fica no máximo em "revisar", com o critério apontado. O portão de ação barra jogos idle de propósito: um idle vive de operação semanal de eventos que uma pessoa não sustenta.

### Faixas

- **50 ou mais, com os portões**: ganha um teste de brinquedo (as três maiores da rodada).
- **40 a 49,9, ou 50 ou mais com portão falhando**: revisar o ponto indicado.
- **Abaixo de 40**: descartar ou guardar como tema.

O corte importa menos que antes porque o passo seguinte custa 3 dias, não 4 semanas.

### Viabilidade (selo)

Continua na ficha como informação e decide a ordem entre ideias que passaram no teste: **A** barato (até 2 semanas, ou já construído), **B** médio (2 a 4 semanas reaproveitando a base), **C** caro (mais de 4 semanas). O custo agora também entra na nota, em "Risco de execução".

## Âncoras de nota

| Critério | 0 | 1 | 2 | 3 (máximo no papel) | 4 (só com evidência) |
|---|---|---|---|---|---|
| Ícone e título | não cabe numa imagem | promessa do gênero (mais um simulador) | promessa clara e diferente | promessa em até 6 palavras, com verbo e um objeto inesperado, legível em miniatura | teste nosso de miniatura com clique acima da média do gênero |
| Gênero e momento | líder caiu mais de 80% e clones recentes fracassaram | cheio, com entrantes só de rede de estúdios; ou sem dado | estável, com entrante novo no top 100 nos últimos 3 meses | participação subindo e entrante novo de equipe pequena | o mesmo, com jogo comparável de equipe pequena nomeado na tabela |
| Ação central | clicar e esperar | andar até algo e coletar | habilidade ou escolha, com resultado previsível | habilidade, variação e consequência visível a cada tentativa | passou no nosso teste de brinquedo |
| Servidor vazio | o ciclo precisa de 4 ou mais pessoas | 3 pessoas | 2 pessoas, ou 1 com bots descritos | 1 pessoa, com ciclo completo em menos de 60 segundos | medido: primeira sessão solo com abandono baixo |
| Motivo para voltar | nada | progresso salvo, ou relógios e diários presos a moeda que só compra cosmético | uma meta que o próprio jogador escolheu e que pede outra sessão | essa meta, mais algo que muda por ação de outros jogadores ou por rodízio que custe menos de 1 dia de trabalho por semana | medido: D1 acima do mínimo num jogo nosso com o mesmo ciclo |
| Social | solo | outros visíveis | outros mudam o meu resultado, sem exigir amigo | melhor com amigos e funciona com estranhos e sozinho | medido: sessões em grupo acima da média |
| Profundidade por custo | fases feitas à mão, consumidas uma vez | cada item pede um modelo novo | conteúdo por tabela, com variações | conteúdo vem dos jogadores, de combinação ou de habilidade | medido: tempo de jogo acima do mínimo sem conteúdo novo por 2 semanas |
| Desejo de gasto | nada desejado | lista de produtos sobre moeda que só compra cosmético | um desejo real com compra repetível, ou status visível aos outros | os dois, sem a compra pular a habilidade que é o jogo | medido: taxa de pagantes acima do mínimo |
| Risco de execução | sistema em que o Roblox é ruim e mais de 4 semanas | um dos dois | sistemas conhecidos, 2 a 4 semanas | até 2 semanas reaproveitando a base | já construído |

"Sistema em que o Roblox é ruim" para uma pessoa com IA: física com vários jogadores decidida no servidor, avatares sobre corpos que se movem, muitos objetos soltos no celular, e muito conteúdo feito à mão.

### Regras contra texto pronto

- Gancho com hora marcada, estoque que renova, renda offline e botão de convite **não pontuam sozinhos**. Em "motivo para voltar", o avaliador escreve em uma frase o que o jogador quer amanhã e por quê; sem essa frase, a nota é no máximo 1.
- Produto listado sem um desejo que o ciclo crie vale no máximo 1 em "desejo de gasto". O avaliador escreve qual é o desejo.
- "Gênero e momento" sai da tabela de gêneros, nunca de memória. Sem dado para o gênero: nota 1 e a marca "sem dado", que obriga pesquisa antes de qualquer decisão.
- Prova por analogia entre gêneros não vale: uma loja rotativa que funciona num jogo de horta não prova nada num jogo de corrida.

## Teste de brinquedo

O passo entre a nota e o protótipo. Dois a três dias de trabalho:

- só a ação de 30 segundos, em formas cinzas, sem loja, sem progressão, sem salvar;
- no celular, com a latência real de um servidor (versão salva publicada) quando a ação depende de rede;
- em `toys/<id>/`, um projeto Rojo próprio.

Passa se: (a) o usuário joga 20 minutos e quer continuar sem recompensa; (b) a ação funciona sozinho ou com bots; (c) não há travamento de física com o número planejado de jogadores. Quem passa recebe 4 em "ação central" e vira candidata a protótipo. O resultado, passando ou não, é registrado na ficha.

## Calibração (2026-11-19)

Jogos reais pontuados na data de lançamento, só com o que era conhecível. Notas do auditor: um avaliador só, não cego e sabendo o resultado. Servem para mostrar o efeito da mudança, não como prova.

| Jogo | Resultado real | v2 publicada | v2 na data de lançamento | v3 |
|---|---|---|---|---|
| Steal a Brainrot | pico de 25,4 mi; 159 mil hoje | 89,0 | 73,3 | 65,0 |
| RIVALS | 162 mil, estável | 89,0 | 77,3 | 63,8 |
| Escape Tsunami For Brainrots | pico alto; fora do top 40 em 10 meses | | 75,0 | 61,5 |
| Fisch | 78 mil, dois anos | 77,7 | 66,7 | 59,3 |
| 99 Nights in the Forest | 194 mil | 77,3 | 69,0 | 59,3 |
| Dress to Impress | 69 mil; caiu 70% | 84,0 | 60,7 | 50,0 (portão: servidor vazio) |
| Grow a Garden | 21,6 mi; 20 mil hoje | 90,0 | 60,0 | 49,3 (portão: ação) |
| Spinner Dye (solo) | ~1.500 de média | | 59,7 | 48,8 (portão: servidor vazio) |
| Dead Rails | 1 mi; 17,7 mil; pouca receita | 71,3 | 59,0 | 45,0 |
| Brookhaven | 362 mil, seis anos | 69,0 | 54,7 | 42,5 |
| Incremental Piece (solo com IA) | pico de 100 CCU | | 50,0 | 41,3 (portão: ação) |
| Garden Horizons (clone de horta) | mais de 1 mi; ~23 mil em 2 semanas | 66,7 (arquétipo) | 76,0 | 39,5 (portões: gênero e ação) |
| Meteor Rush (nosso) | encerrado em teste | 42,3 | 42,3 | 32,0 |
| Walmart Land (marca) | centenas de CCU | 14,0 (arquétipo) | 32,3 | 15,8 |

Leitura:

- **A v2 não separava.** Na data de lançamento, o clone que desabou (76,0) ficava acima de quase todos os sucessos. A separação publicada vinha de notas 3 dadas em retrospecto.
- **A v3 conserta o clone e o jogo sem ação**, e mantém no topo os que tinham ação forte.
- **A v3 erra Grow a Garden, Brookhaven e Dress to Impress** (idle, faz de conta sem meta, jogo que precisa de servidor cheio). É um erro aceito: os três deram certo com momento, vídeo e equipe, que um solo não tem.
- **A v3 também barraria o Spinner Dye**, o melhor caso solo que conhecemos, no portão de servidor vazio. Confiança baixa nessa linha (só se conhece o que o desenvolvedor contou), mas é um aviso: o portão de servidor vazio pode ser duro demais para jogos de rodada com bots.

Limites: um avaliador só; o "fracasso" que importa aqui (nunca passar de 50 de CCU) é o destino de quase todas as experiências e não tem postmortem público; a v3 nunca foi comparada com resultado nosso.

## Ciclo de aprendizado

Com 14 dias no ar e 200 sessões ou mais, registrar na ficha o bloco "Resultado": D1, D7, sessão média, abandono em 3 minutos, CCU médio e pico, taxa de pagantes, Robux por jogador. Comparar com a previsão e com a nota. As fichas guardam a nota da versão 2 em `scoresV2`, para comparar as duas réguas com os resultados. Com 5 jogos lançados, calcular a correlação de postos entre cada régua e D1, sessão e abandono; antes disso, não mexer nos pesos.

## Lições do próprio portfólio

- **2026-11-16, Meteor Rush (encerrado antes do lançamento):** simulador de mineração clássico. Em teste, o usuário achou raso: gênero saturado, só progresso salvo, sem interação entre jogadores. Nenhuma âncora da v2 media isso; virou o critério "ação central".
- **2026-11-16, Star Garden:** crescimento offline, estoque que renova, evento coletivo e casa para exibir. Teste no Studio confirmou o ciclo. Resultado com jogadores pendente.
- **2026-11-16, testes no Studio:** a IA escreve muito código sem rodar; os primeiros testes do usuário acharam problemas óbvios de usabilidade. Todo protótipo precisa de teste humano no M1.
- **2026-11-17, primeira nota às cegas (Rocket Yard):** o avaliador independente baixou ícone e mercado de 2 para 1 e mostrou que o ponto fraco real era aquisição. Quem propõe a ideia não enxerga o próprio gancho como genérico.
- **2026-11-17, critérios v1:** um sistema de nota escrito sem testar contra jogos reais aprovava clones e reprovava o maior jogo da plataforma. Toda mudança de critério passa pela tabela de calibração antes de valer.
- **2026-11-18, a régua vira receita:** depois de 20 fichas, o proponente (Claude) já sabia o que os avaliadores premiavam e passou a incluir o mesmo bloco em toda ideia: loja que renova a cada 5 minutos, evento de hora em hora, compra na falha. As seis ideias com o bloco completo foram aprovadas. Âncora que descreve um mecanismo ("estoque que renova") é copiada; âncora que pede uma razão ("o que o jogador quer amanhã") é mais difícil de rechear.
- **2026-11-19, auditoria da v2:** concordância alta entre avaliadores (41 de 45 células unânimes) não provava validade: vinha de critérios que nunca variavam. Medir se a nota separa as ideias antes de confiar nela.

## Histórico das versões

- **v1 (2026-11-16):** reprovada na calibração: aprovava um clone tardio de horta (80) e reprovava o Brookhaven (52,7).
- **v2 (2026-11-17):** três pilares (aquisição 30, retenção 45, receita 25), nove critérios de 0 a 3, portão de 40% por pilar, corte em 70. Reprovada na auditoria de 2026-11-19. As notas v2 ficam nas fichas em `scoresV2` e nas seções "Notas".
- **v3 (2026-11-19):** esta. Escala de 0 a 4 com máximo 3 no papel; saem "momentos compartilháveis" e "teto de gasto"; entram ação central, servidor vazio, profundidade por custo e risco de execução; portões por critério; corte em 50; a nota escolhe testes de brinquedo.
