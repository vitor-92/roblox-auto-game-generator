# Avaliação às cegas: Stack Stampede (`stampede-valley`)

## 1. Notas

| Critério | Nota | Justificativa (âncora) |
|---|---|---|
| icon | 2 | Âncora 2, "promessa clara e diferente": o porquinho com uma torre bamba dez vezes maior que ele se lê em miniatura, mas "Stack Stampede" não traz o objeto inesperado no título e a promessa em até 6 palavras com verbo não está escrita; na dúvida entre 2 e 3, fica 2. |
| genre | 2 | Linha usada: "Incremental '+1' e 'correr, pegar, voltar'". Âncora 2, "estável, com entrante novo no top 100 nos últimos 3 meses": há entrantes novos todo mês, mas com rotatividade alta, líder em -43% no mês e Simulation perdendo 3,8 pontos, então não é "participação subindo" (3). A fazenda de destino cai na linha "Horta e fazenda" (Evitar) e o runner de 3 faixas não tem linha própria. |
| action | 3 | A cada 30 segundos as mãos deslizam para trocar de faixa, pulam e abaixam para desviar de obstáculos enquanto pegam peças, e decidem se entram ou desviam da porteira. Âncora 3: habilidade, variação (estrada gerada) e consequência visível a cada tentativa (queda parcial ou total da torre). |
| emptyServer | 3 | Mínimo de 1 pessoa: o jogador cai direto numa corrida solo, sem depender de ninguém; não há bots descritos nem são necessários. O ciclo pegar e guardar fecha na porteira em cerca de 40 segundos. Âncora 3, "1 pessoa, com ciclo completo em menos de 60 segundos". |
| comeBack | 2 | Âncora 2, "meta que o próprio jogador escolheu e que pede outra sessão" (terminar a casa, completar a coleção de filhotes). A Corrida do Dia com ranking daria o 3, mas a meta de fazenda é pouco escolhida pelo jogador e flores, produção offline, loja diária e visitante semanal não pontuam sozinhos; na dúvida, 2. |
| social | 2 | Âncora 2, "outros mudam o meu resultado, sem exigir amigo" (ranking diário, peças espalhadas nas faixas vizinhas). Não chega a 3: o multiplicador e o resgate são descritos só para amigos, e estranhos "correm ao lado, mas não contam". |
| depthCost | 2 | Âncora 2, "conteúdo por tabela, com variações": segmentos de estrada gerados, espécies e cores, decorações. A habilidade dá alguma profundidade, mas 30+ espécies, skins e itens de fazenda pedem modelos, mesmo simples. |
| spend | 2 | Âncora 2, "um desejo real com compra repetível, ou status visível aos outros": há os dois (salvar a torre; skins vistas na manada), mas "Salvar a torre e continuar" e a "Largada turbo" pulam a habilidade que é o jogo (não cair, arriscar ou guardar), o que impede o 3. |
| execution | 1 | Âncora 1, "um dos dois": o escopo (runner com toque, torre, porteiras, manada sincronizada de 4, resgate, fazenda com crescimento, currais, casa em blocos, visitas, quadro de curtidas, 30+ espécies, loja) passa de 4 semanas para uma pessoa. A torre animada no cliente evita a física no servidor, então não chega ao 0. |

## 2. Frases obrigatórias

comeBack: Amanhã o jogador quer voltar para trazer as tábuas e pedras que faltam para a próxima peça da casa e tentar achar um filhote que ainda não tem, porque a fazenda mostra o que ele já trouxe e o que falta; a Corrida do Dia dá um segundo motivo, mas só para quem liga para ranking.

spend: O ciclo cria o desejo de não perder a torre alta que o jogador acabou de arriscar ao desviar da porteira, e "Salvar a torre e continuar" responde exatamente a isso no momento da queda; o problema é que essa compra anula o risco que é o próprio jogo.

## 3. Maiores fraquezas

O conceito é dois jogos (um runner com multijogador sincronizado e uma fazenda com crescimento, criação e construção), o que estoura o escopo de uma pessoa e empurra a execução para a nota mais baixa acima de zero; a classe de referência de equipes pequenas acertou com escopo de dias. A metade "fazenda" cai num gênero marcado como "Evitar" e o gênero do ciclo principal tem vida curta e rotatividade alta, enquanto o tom infantil bate contra o primeiro público obrigatório de 16+ com idade checada. A compra principal (reviver a torre) desfaz a decisão de arriscar ou guardar, e o lado social só rende de verdade com amigos combinados.

## 4. Afirmações de fato usadas

- Gênero "correr, pegar, voltar": +1 Speed Keyboard Escape 114 mil (-43% no mês), entrantes novos no top 100 todo mês, rotatividade alta, duração de semanas a poucos meses, custo baixo. — li nos dados
- Simulation com 37,1% do top 100, -3,8 pontos no mês. — li nos dados
- "Horta e fazenda": onda encerrada, clone grande fracassou, veredito "Evitar". — li nos dados
- Não existe linha de endless runner de 3 faixas na tabela de gêneros. — li nos dados
- Jogo novo aparece primeiro só para usuários de 16+ com idade checada e precisa reter esse público para sair do teste. — li nos dados
- Casos solo que deram certo foram feitos em dias; lição "escopo de dias, não de semanas". — li nos dados
- Fraquezas conhecidas do Roblox para solo: física com vários jogadores no servidor, avatares sobre corpos em movimento, muitos objetos soltos no celular, muito conteúdo à mão. — li nos dados
- A torre é animada no cliente e o servidor guarda só a lista de peças; a estrada sai de uma semente conferida pelo servidor. — li nos dados (conceito)
- Porteira a cada cerca de 40 segundos; corrida de 1 a 3 minutos; mais de 30 espécies. — li nos dados (conceito)
- O resgate de peças e o levantar funcionam só entre amigos, não com estranhos. — suponho (o texto fala em "amigo" e não descreve estranhos)
- O conjunto de sistemas leva mais de 4 semanas para uma pessoa com IA, mesmo reaproveitando a fazenda do Star Garden. — suponho
- Os números de Escape Tsunami citados no conceito (87 mil) não estão na tabela de gêneros e não foram usados na nota. — li nos dados (ausência na tabela)
- O controle por deslizar com latência pode ficar impreciso no celular. — suponho (o conceito lista como risco, sem teste)

SCORES: {"icon":2,"genre":2,"action":3,"emptyServer":3,"comeBack":2,"social":2,"depthCost":2,"spend":2,"execution":1}
