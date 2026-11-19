# Avaliação às cegas: Stack Stampede (`stampede-valley`)

## 1. Notas

| Critério | Nota | Justificativa (âncora) |
|---|---|---|
| icon | 2 | Âncora 2, "promessa clara e diferente": porquinho com torre bamba dez vezes maior que ele e a pergunta "até onde dá para empilhar?". Não dou 3 porque a torre alta e fina, com patinhos e ovelha no topo, depende de detalhe que some em miniatura, e "Stack Stampede" sozinho não diz o objeto inesperado; na dúvida, o nível de baixo. |
| genre | 1 | Âncora 1, "sem dado". Runner de 3 faixas não tem linha na tabela. A linha mais próxima, 'Incremental "+1" e "correr, pegar, voltar"', cobre só o arriscar ou guardar, e a outra metade do jogo cai em "Horta e fazenda" (veredito "Evitar", onda encerrada). Entre 1 e 2, fico com 1. |
| action | 3 | Âncora 3: a cada 30 segundos as mãos deslizam para trocar de faixa, pular e abaixar várias vezes, e a cada ~40 s decidem entrar ou não na porteira. Habilidade, variação (estrada gerada) e consequência visível (queda parcial ou total da torre). |
| emptyServer | 3 | Âncora 3: o ciclo precisa de 1 pessoa; o jogador cai direto na corrida e a primeira porteira fecha coletar, arriscar e guardar em ~40 s. Não há bots descritos nem são necessários; o modo solo é o padrão. |
| comeBack | 2 | Âncora 2: há meta escolhida pelo jogador que pede outra sessão (a casa peça por peça, a coleção de filhotes). Flores, produção offline, loja diária e visitante da semana não pontuam sozinhos; o ranking da Corrida do Dia é o único elemento que muda por ação de outros, e a meta da casa está descrita de forma genérica demais para sustentar o 3. |
| social | 2 | Âncora 2, "outros mudam o meu resultado": multiplicador, resgate de peças e levantar quem caiu. Não dou 3 porque com desconhecidos o texto só descreve "correm ao lado" (multiplicador e resgate são escritos para amigos), ou seja, com estranhos fica em "outros visíveis". |
| depthCost | 2 | Âncora 2, "conteúdo por tabela, com variações": segmentos de estrada, 30+ espécies com variações de cor, peças de casa, flores. A habilidade do runner ajuda, mas a fazenda, as skins e os itens de loja pedem modelos novos; não chega a "conteúdo vem de combinação ou de habilidade". |
| spend | 2 | Âncora 2: desejo real com compra repetível (salvar a torre no momento da queda) e status visível (skins na manada, itens na fazenda visitada). Não chega a 3 porque "Salvar a torre e continuar" e "Largada turbo" pulam justamente a habilidade e o risco que são o jogo. |
| execution | 1 | Âncora 1, "um dos dois": o escopo passa de 4 semanas (controle de runner por toque, torre com queda parcial e total, porteiras, manada sincronizada, resgate, fazenda com flores, currais, casa em blocos, visitas, ranking diário, loja). Os pontos fracos do Roblox estão mitigados no texto (balanço no cliente, servidor só valida a lista de peças pela semente), então não dou 0. |

## 2. Frases obrigatórias

comeBack: Amanhã o jogador quer trazer as tábuas e pedras que faltam para a próxima peça da casa que ele decidiu construir e tentar uma torre maior na Corrida do Dia, porque a estrada do dia é nova e o ranking mostra a torre dos outros na mesma semente.

spend: O ciclo cria o desejo de não perder a torre enorme que o jogador decidiu não guardar na porteira, e "Salvar a torre e continuar" responde a esse desejo no instante da queda; essa compra, porém, desfaz o risco que é a habilidade do jogo.

## 3. Maiores fraquezas

O gênero não tem dado: runner de 3 faixas não aparece na tabela, e a metade de fazenda cai numa linha com veredito "Evitar", de modo que a tese de mercado se apoia em analogia com "correr, pegar, voltar", que não vale como prova. O escopo é de dois jogos (um runner sincronizado para 4 e uma fazenda com casa, currais, visitas e loja), muito acima das "dias, não semanas" da classe de referência, e o sistema mais difícil (manada sincronizada com resgate sob latência, no celular) é também o que sustenta o social. O tom infantil conflita com o primeiro público, que é 16+ com idade checada e precisa ser retido para o jogo sair do período de teste; além disso, a compra mais desejável é a que anula a decisão de arriscar ou guardar.

## 4. Afirmações em que me apoiei

- Runner de 3 faixas não tem linha própria na tabela de gêneros: li nos dados.
- A linha 'Incremental "+1" e "correr, pegar, voltar"' tem entrantes novos no top 100 todo mês, rotatividade alta e vida curta: li nos dados.
- "Horta e fazenda" tem veredito "Evitar", com onda encerrada e clone grande fracassado: li nos dados.
- Simulation perdeu 3,8 pontos de participação no top 100 no mês: li nos dados.
- Jogo novo aparece primeiro só para usuários 16+ com idade checada e precisa de 250 jogadas de jogadores altamente engajados: li nos dados.
- Na classe de referência (equipes de 1 a 3 pessoas), os casos que deram certo foram feitos em dias: li nos dados.
- A primeira porteira aparece em ~40 s e o jogador entra direto na corrida, sem lobby: li no conceito.
- O balanço da torre é animado no cliente e o servidor só guarda a lista de peças e valida pela semente: li no conceito.
- Multiplicador e resgate valem só entre amigos; desconhecidos apenas correm ao lado: li no conceito (o resgate entre estranhos não é descrito; suponho que não exista).
- A torre alta com detalhes pequenos perde legibilidade em miniatura: suponho.
- O conjunto de sistemas passa de 4 semanas para uma pessoa com IA, mesmo reaproveitando a base: suponho.
- Sincronizar 4 jogadores na mesma estrada com peças espalhadas é difícil no Roblox sob latência de celular: suponho (o conceito lista o mesmo risco).

SCORES: {"icon":2,"genre":1,"action":3,"emptyServer":3,"comeBack":2,"social":2,"depthCost":2,"spend":2,"execution":1}
