# Stack Stampede: nota às cegas (avaliador 2)

## 1. Notas

| Critério | Nota | Justificativa (âncora) |
|---|---|---|
| icon | 3 | "Stack Stampede" e um porquinho com uma torre dez vezes mais alta que ele, bamba, diante da porteira: promessa curta, com verbo (empilhar) e objeto inesperado, legível em miniatura (nível 3). |
| genre | 1 | Runner de 3 faixas não tem linha na tabela de gêneros; a linha mais próxima, "Incremental '+1' e 'correr, pegar, voltar'" (entrantes novos todo mês, líder -43%), daria 2, mas o encaixe vem por analogia com Escape Tsunami, que é outro formato; na dúvida, o menor: "sem dado" (nível 1). |
| action | 3 | A cada 30 s o polegar desliza para trocar de faixa, pular e abaixar numa estrada que acelera, segurando uma torre que balança, e decide na porteira entre guardar ou arriscar: habilidade, variação e consequência visível a cada tentativa (nível 3; o 4 do teste não é dado no papel). |
| emptyServer | 3 | Mínimo de 1 pessoa; a corrida é solo por desenho (cada um na própria pista) e o ciclo pegar-guardar fecha na primeira porteira, cerca de 40 s; não precisa de bots (nível 3). |
| comeBack | 3 | Meta escolhida pelo jogador (o filhote raro que caiu, a coleção de 24 espécies, a próxima construção) mais a Corrida do Dia, semente diária automática com ranking que muda pela ação de outros, de custo semanal quase nulo (nível 3). |
| social | 3 | Melhor com amigos (multiplicador de 1,5x a 2,5x e porteira da manada), funciona com estranhos (correm lado a lado, disputam o primeiro lugar do servidor na Corrida do Dia) e sozinho (nível 3). |
| depthCost | 2 | A estrada sai de pedaços combinados por semente e a profundidade da corrida vem da habilidade, mas o que segura a progressão (24 filhotes, construções da planta, peças de loja) pede um modelo por item; o conjunto fica em conteúdo por tabela com variações (nível 2, na dúvida entre 2 e 3). |
| spend | 2 | Desejo real e repetível (não perder a torre alta) e status visível (skins na manada, quintal nas visitas), mas a compra principal, "salvar a torre e continuar", desfaz o erro da habilidade que é o jogo, o que impede o 3 (nível 2). |
| execution | 2 | O mais difícil é a validação no servidor da corrida a partir da semente (peças, tempo, porteiras) com a torre só visual no cliente; nada disso é ponto fraco do Roblox, mas o escopo de lançamento (corrida validada, manada, quintal por etapas, 24 filhotes, Corrida do Dia, visitas, loja) passa de 2 semanas mesmo reaproveitando a base (nível 2). |

## 2. Frases obrigatórias

comeBack: Amanhã o jogador quer levar até a porteira o filhote raro que despencou da torre ontem e agora o espera no mesmo trecho, e guardar a maior torre na Corrida do Dia, cuja estrada e cujo ranking são novos a cada dia.

spend: A torre alta que o jogador não quer perder cria o desejo de salvá-la ao tropeçar (compra repetível, mas que pula a consequência do erro de habilidade), e ser visto na manada e no quintal cria o desejo de skins e peças de fazenda exclusivas da loja.

## 3. Maiores fraquezas

O gênero não tem dado: runner de 3 faixas não aparece na tabela, e a demanda citada vem de um ciclo de outro formato (andar até o saque e voltar à base), o que é prova por analogia. A compra que mais deve render, salvar a torre depois de tropeçar, compra de volta exatamente o erro de habilidade que dá sentido à corrida e pode esvaziar a decisão de guardar ou arriscar. O tom infantil choca com o primeiro público de 16+ que o jogo precisa reter para sair do período de teste, e o quintal de planta fixa tende a ser raso para quem vem pela fazenda.

## 4. Fatos usados

- Runner de 3 faixas, porteira a cada ~40 s, corrida de 1 a 3 minutos, torre que balança e cai em partes: li nos dados (conceito).
- O ciclo fecha em menos de 60 s com uma pessoa, sem bots: li nos dados (conceito), com a conta da primeira porteira suposta a ~40 s.
- "Runner de 3 faixas" não tem linha na tabela de gêneros do MARKET.md: li nos dados.
- Linha "correr, pegar, voltar": entrantes novos no top 100 todo mês, +1 Speed Keyboard Escape -43% no mês: li nos dados.
- Que Escape Tsunami For Brainrots é outro formato de ciclo que o deste runner: suponho (a partir da descrição do próprio conceito).
- Multiplicador de amigos 1,5x a 2,5x, estranhos sem multiplicador, primeiro do servidor na Corrida do Dia ganha peça: li nos dados (conceito).
- 24 espécies de filhotes no lançamento, com variações de cor: li nos dados (conceito).
- Torre só visual no cliente, servidor guarda lista de peças e valida pela semente, sem física entre jogadores: li nos dados (conceito).
- Escopo de lançamento passa de 2 semanas: suponho.
- Primeiro público de jogo novo é 16+ com idade checada, e o jogo precisa reter esse público: li nos dados (MARKET.md).
- "Salvar a torre e continuar" esvazia a decisão de guardar ou arriscar: suponho.
- O teste de brinquedo passou: li nos dados, mas não conta para nota acima de 3 por regra da tarefa.

SCORES: {"icon":3,"genre":1,"action":3,"emptyServer":3,"comeBack":3,"social":3,"depthCost":2,"spend":2,"execution":2}
