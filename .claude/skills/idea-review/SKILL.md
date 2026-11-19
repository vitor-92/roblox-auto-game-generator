---
name: idea-review
description: Revisa uma ideia de jogo que não está boa - melhora o conceito nos critérios mais fracos, pede nova nota às cegas a um agente independente e atualiza a ficha em portfolio/ideas. Use quando uma ideia está na faixa de revisar, falha num requisito ou num portão de pilar, quando o usuário pedir para melhorar ou reavaliar uma ideia, ou via /idea-review <id>.
---

# Revisar uma ideia

Melhora o conceito de uma ficha e mede o efeito com uma nota independente. `$ARGUMENTS`: o id da ideia (`rocket-yard`) e, opcionalmente, o foco ("aquisição", "jogar com amigos"). Sem id, use a ideia candidata com a maior nota abaixo da faixa de protótipo.

## 1. Diagnóstico

1. Leia `portfolio/CRITERIA.md` (critérios, âncoras, portões, calibração), `portfolio/MARKET.md` e a ficha `portfolio/ideas/<id>.md` inteira, com as justificativas do avaliador e as revisões anteriores.
2. Ache o que mais pesa para subir de faixa, nesta ordem:
   - requisito eliminatório falhando;
   - critério abaixo do seu portão (gênero, ação central, servidor vazio, execução);
   - critérios com a maior perda de pontos (peso × distância até 3), a menos que o usuário tenha dado um foco.
3. Para cada ponto fraco, leia na tabela de âncoras o que o nível seguinte exige. A mudança precisa alcançar esse nível no conceito escrito, não na intenção.

## 2. Mudar o conceito

- Mude o jogo, não o texto. Trocar adjetivos na ficha não sobe a nota; o avaliador pontua o que o jogador faz.
- Fraqueza de aquisição pede mexer no gancho: o que aparece no ícone e no primeiro minuto. Sistemas novos de fim de jogo não resolvem.
- Fraqueza em jogar com amigos pede colocar o grupo dentro do ciclo principal. Recurso opcional fica em 2.
- O que fica para "depois do lançamento" não conta para a nota.
- Corte o que a mudança tornou desnecessário: revisões só somam escopo e pioram a viabilidade. Reavalie `viability`.
- Mantenha as regras: original, sem aleatório pago, servidor com autoridade, celular primeiro, arte viável.

Reescreva as seções do conceito na ficha como o estado atual do jogo, sem marcas de "mudança proposta" (o histórico fica na seção "Decisão"). Se a ideia tem `games/<nn-nome>/PLAN.md`, não mexa nele agora.

## 3. Nova nota às cegas

Siga `portfolio/BLIND_SCORING.md`. Na tabela de "Notas", a coluna do proponente leva as notas da avaliação anterior, para mostrar o que mudou.

## 4. Decidir o próximo passo

- **50 ou mais com os portões:** candidata ao teste de brinquedo. Não mude o status.
- **Subiu, mas ainda em revisar:** registre o que falta. Uma segunda rodada na mesma sessão só se o usuário pedir.
- **Não subiu, ou é a terceira revisão sem chegar a 50:** recomende descartar (`status: rejected`, com o motivo) e diga o que vale guardar como tema. Insistir numa ideia que não sobe custa mais que propor outra com `/idea-new`. Descartar é decisão do usuário, a menos que ele já tenha pedido.

## 5. Fechar

1. Em "Decisão" na ficha: data, o que mudou, nota antes e depois, próximo passo.
2. Em `platform/`: `npm test`.
3. Uma linha em "Decisões" no `portfolio/STATE.md`.
4. Commit.

## Limites

- A nota final é sempre a do avaliador às cegas. Não altere notas à mão nem refaça a avaliação até sair o número desejado; uma nova avaliação só depois de uma nova mudança de conceito.
- Não escreva código de jogo nem altere `portfolio/slots.json`.

## Relatório final

Tabela com as notas antes e depois por critério, a nota total e a faixa; o que mudou no conceito; o ponto fraco que o avaliador apontou; e a recomendação (escolher, revisar de novo no ponto X, ou descartar).
