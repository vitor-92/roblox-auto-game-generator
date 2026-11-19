# Stack Stampede (stampede-valley) — leitura adversária

Conceito lido sem ganchos de retenção nem monetização. Notas de 0 a 3, pelas âncoras de `portfolio/CRITERIA.md`.

## Ação central: 3

- Mãos a cada 30 segundos: deslizar para trocar de faixa, pular e abaixar várias vezes contra obstáculos gerados, e perto dos 40 segundos decidir se entra na faixa da porteira (guardar) ou desvia dela (arriscar).
- Justificativa: há habilidade (reflexo de runner), variação (estrada gerada, obstáculos diferentes) e consequência visível a cada tentativa (queda parcial no galho baixo, desabamento total na cerca). Ressalva: o balanço da torre é animação no cliente; o texto não diz que a altura muda o controle, só que expõe mais peças a galhos e pulos ruins. Se a altura não pesar de verdade na jogada, isto é um runner de 3 faixas comum com enfeite nas costas, e a nota cairia para 2.

## Servidor vazio: 3

- Mínimo de pessoas para o ciclo: 1. Manada, resgate e visita são acréscimos; nada do ciclo depende deles.
- Justificativa: o jogador cai direto na corrida e o ciclo pegar, empilhar e guardar na porteira fecha em cerca de 40 segundos, sozinho. Ressalva: a corrida inteira dura de 1 a 3 minutos e a fazenda só aparece depois dela; conto como ciclo completo a primeira porteira.

## Risco de execução: 1

- Sistema mais difícil: a corrida em manada sincronizada com resgate (peças de uma torre caída espalhadas nas faixas vizinhas, disputadas e devolvidas pela metade, e levantar o amigo), com o servidor conferindo tudo contra a semente da estrada. Logo atrás vem o controle de deslizar no celular, que o próprio conceito manda prototipar antes de tudo.
- Justificativa: o escopo passa de 4 semanas para uma pessoa com folga: runner, torre com queda parcial e total, porteiras, manada, resgate, mais de 30 espécies e uma fazenda com três subsistemas (flores em tempo real, animais que produzem, casa em blocos), mesmo com o reaproveitamento do Star Garden e do Daily Tower. Não dei 0 porque runner de faixas e geração por segmentos são viáveis no Roblox com movimento no cliente; a dúvida é a interação em tempo real entre jogadores sob latência, que fica perto de "sistema em que o Roblox é ruim". Nota entre 0 e 1; cortar manada e resgate da primeira versão é o que a segura em 1.

## Eu jogaria 20 minutos sem recompensa?

Uns 10 minutos, sim: desviar da porteira com a torre alta e perder tudo um trecho depois é uma tensão real, e a queda é engraçada de ver. Depois disso vira um runner de 3 faixas igual aos outros, porque sem a fazenda a torre não muda o que as mãos fazem e nada no texto renova a corrida além da velocidade.

SCORES: {"action":3,"emptyServer":3,"execution":1}
