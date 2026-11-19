# Avaliação às cegas: Stack Stampede (`stampede-valley`)

## 1. Notas

| Critério | Nota | Justificativa (nível da âncora) |
|---|---|---|
| icon | 2 | Nível 2, "promessa clara e diferente": porquinho com torre bamba dez vezes maior que ele é legível e incomum; não chega ao 3 porque o título "Stack Stampede" não traz o objeto inesperado e uma torre fina e alta perde detalhe em miniatura. |
| genre | 1 | Nível 1, "sem dado": não há linha para runner de 3 faixas. A linha mais próxima, "Incremental '+1' e 'correr, pegar, voltar'" (entrantes novos todo mês, vida curta, líder -43% no mês), cobre só o arriscar ou guardar; a metade de fazenda cai em "Horta e fazenda" (onda encerrada, "Evitar"). Na dúvida entre 1 e 2, fica o menor. |
| action | 3 | Nível 3, "habilidade, variação e consequência visível a cada tentativa": a cada 30 segundos as mãos deslizam para trocar de faixa, pular e abaixar várias vezes, e decidem uma vez entrar ou desviar da porteira; a estrada é gerada e a torre cai à vista. |
| emptyServer | 3 | Nível 3, "1 pessoa, com ciclo completo em menos de 60 segundos": o ciclo precisa de 1 pessoa; não há bots nem são necessários, o modo solo é o padrão (cai direto na corrida) e a porteira fecha o ciclo pegar, arriscar, guardar a cada ~40 segundos. |
| comeBack | 2 | Nível 2, "uma meta que o próprio jogador escolheu e que pede outra sessão": a casa montada peça por peça e a coleção de filhotes. O ranking da Corrida do Dia muda por ação de outros, mas premia só os primeiros; loja diária, renda offline e visitante da semana não pontuam sozinhos. Na dúvida, o menor. |
| social | 2 | Nível 2: o multiplicador e o resgate valem só para amigos; desconhecidos correm ao lado e são, na prática, só visíveis. O resgate muda o resultado dentro do ciclo, mas exige amigo, então não fecha o nível 3 ("funciona com estranhos"). |
| depthCost | 2 | Nível 2, "conteúdo por tabela, com variações": estrada por segmentos e semente, peças e flores em tabela, filhotes com variações de cor. Mais de 30 espécies e itens de fazenda pedem modelos, ainda que de blocos; a habilidade (altura da torre) dá alguma profundidade, sem chegar ao 3. |
| spend | 2 | Nível 2, "um desejo real com compra repetível, ou status visível": o desejo existe (não perder a torre) e há status visível (skins na manada, fazenda no quadro), mas "salvar a torre e continuar" e a "largada turbo" pulam a habilidade do jogo, o que impede o 3. |
| execution | 1 | Nível 1, "um dos dois": o escopo (runner com toque, torre com queda parcial, porteiras, manada sincronizada de 4, resgate, fazenda com três sistemas, visitas, ranking diário) passa de 4 semanas mesmo com reaproveitamento. A torre animada no cliente evita o pior da física, por isso não é 0. |

## 2. Frases obrigatórias

comeBack: Amanhã o jogador quer trazer as tábuas e pedras que faltam para terminar a parte da casa que ele mesmo escolheu construir e tentar guardar uma torre maior na Corrida do Dia, porque a fazenda mostra peça por peça o que ainda falta e o ranking zera todo dia.

spend: O ciclo cria o desejo de não perder a torre alta que o jogador acabou de arriscar ao desviar da porteira, e a compra "salvar a torre e continuar" responde a ele no instante da queda; só que essa compra anula justamente o risco que é o jogo.

## 3. Maiores fraquezas

O conceito são dois jogos colados: um runner de habilidade e uma fazenda com flores, currais, casa em blocos e visitas, e a metade de fazenda pertence a um gênero que a tabela marca como onda encerrada, além de inflar o escopo para muito além das duas semanas que a classe de referência sugere. O gênero do núcleo (runner de 3 faixas) não tem dado na tabela, e o próprio conceito admite que os runners no Roblox são pequenos; o controle de deslizar com latência e a manada sincronizada são riscos sem protótipo. A parte social depende de amigo combinado (estranhos não contam para o multiplicador), a compra principal apaga a consequência do arriscar ou guardar, e o tom infantil bate de frente com o primeiro público de 16+ que o jogo precisa reter para sair do período de teste.

## 4. Afirmações factuais usadas

- Linha "Incremental '+1' e 'correr, pegar, voltar'": entrantes novos no top 100 todo mês, rotatividade alta, vida de semanas a poucos meses, líder -43% no mês. — li nos dados
- Linha "Horta e fazenda": onda encerrada, clone grande fracassou, veredito "Evitar". — li nos dados
- Não existe linha de runner de 3 faixas na tabela de gêneros. — li nos dados
- Simulation perdeu 3,8 pontos de participação no top 100 no mês. — li nos dados
- Jogo novo aparece primeiro só para usuários de 16+ com idade checada; precisa reter adolescentes mais velhos e adultos pagantes. — li nos dados
- Casos solo que deram certo foram feitos em dias, não semanas. — li nos dados
- Runners de 3 faixas no Roblox são pequenos e quase sempre solo. — suponho (afirmação do próprio conceito, sem fonte na tabela)
- Números do Escape Tsunami For Brainrots citados no conceito (87 mil simultâneos). — suponho (o conceito diz que não foram confirmados; a calibração só registra "pico alto; fora do top 40 em 10 meses")
- O escopo completo passa de 4 semanas para uma pessoa com IA, mesmo reaproveitando Star Garden, Daily Tower e o `Rng`. — suponho
- Desconhecidos não conseguem resgatar nem levantar quem caiu (o texto só fala em "amigo"). — suponho
- A torre animada no cliente, com o servidor guardando só a lista de peças, evita física de vários jogadores decidida no servidor. — suponho (descrito no conceito, não testado)

SCORES: {"icon":2,"genre":1,"action":3,"emptyServer":3,"comeBack":2,"social":2,"depthCost":2,"spend":2,"execution":1}
