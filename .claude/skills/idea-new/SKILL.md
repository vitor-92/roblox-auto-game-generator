---
name: idea-new
description: Gera ideias novas de jogos Roblox para o portfólio, escreve a ficha de cada uma em portfolio/ideas e dá nota às cegas com um agente independente. Use quando o usuário pedir ideias novas, conceitos para um slot vazio ou encerrado, "o que construir depois", ou via /idea-new.
---

# Ideias novas

Gera conceitos de jogo, uma ficha por conceito, com nota dada por um avaliador independente. Argumentos opcionais em `$ARGUMENTS`: quantidade (padrão 3) e um tema, gênero ou restrição ("2 ideias de terror cooperativo").

O objetivo é de negócio: achar um jogo que chegue a 500 a 1.000 jogadores simultâneos e fature. Uma ideia só vale se alguém clicaria no ícone, voltaria amanhã, chamaria um amigo e gastaria Robux.

## 1. Ler antes de propor

1. `portfolio/CRITERIA.md`: requisitos eliminatórios, os nove critérios, as âncoras, a tabela de calibração e as lições do portfólio.
2. `portfolio/MARKET.md`: público, sinais de recomendação do Roblox, concentração dos sucessos. Se `updated:` tiver mais de 30 dias, pesquise na web o que está em alta agora (jogos que mais cresceram no último mês, gêneros cheios) e atualize o arquivo, com fonte, data e confiança, antes de continuar.
3. Todas as fichas em `portfolio/ideas/` (menos `TEMPLATE.md`): para não repetir ideia já avaliada e para aprender com as notas e os motivos de descarte.
4. `portfolio/slots.json`: slots livres (`empty` ou `dead`). Falta de slot não barra uma ideia: escolhida, ela recicla um slot `dead` ou ganha um universo novo (regra no `CLAUDE.md`).

## 2. Propor

Para cada ideia, pense primeiro na aquisição, que é onde nossas ideias costumam falhar:

- **Ícone:** descreva em uma frase a imagem que geraria curiosidade. Se a frase serve para dez jogos que já existem, a ideia ainda não está pronta.
- **Mercado:** nomeie os jogos parecidos hoje e diga por que há espaço. Gênero cheio pede um diferencial que apareça no ícone, não só nos sistemas.
- **Amigos:** o convite precisa fazer parte do ciclo, não ser um bônus.

Depois o resto: ciclo de 1 a 5 minutos, motivo para voltar, o que vira vídeo, compras repetíveis, o que há para exibir.

Regras:

- Jogo original: gênero pode, copiar nome, personagens, arte ou fases de um jogo existente não.
- Nada aleatório vendido por Robux; servidor com autoridade; celular primeiro; inglês como base, com português e espanhol.
- Arte viável sem artista (formas simples, IA, assets que já temos).
- Varie as ideias entre si: gêneros e ganchos diferentes, e pelo menos uma que não use cronômetro offline (o portfólio já tem duas assim).
- Reaproveitar a base (`shared/`, sistemas do Star Garden) conta a favor na viabilidade.

## 3. Escrever as fichas

Copie `portfolio/ideas/TEMPLATE.md` para `portfolio/ideas/<id>.md` (id em minúsculas com hífen). Preencha todas as seções do conceito, os requisitos, `viability` (A, B ou C) e `prediction` (faixa de D1, sessão média e CCU em 14 dias; é um palpite seu, e é para ser conferido depois). Deixe `scores` em 0 e a seção "Notas" vazia: a nota não é sua.

Se uma ideia falha num requisito eliminatório e você não consegue resolver no conceito, não escreva a ficha; cite a ideia no relatório como descartada na origem.

## 4. Nota às cegas

Siga `portfolio/BLIND_SCORING.md` para cada ficha. Lance os avaliadores em paralelo, um por ideia. Aplique as notas deles.

## 5. Fechar

1. Em `platform/`: `npm test`.
2. Registrar uma linha em "Decisões" no `portfolio/STATE.md` com as ideias e as notas.
3. Commit.

## Limites

- Não escreva código de jogo, não altere `portfolio/slots.json` e não mude o status de nenhuma ideia para `chosen`: escolher é decisão do usuário.
- Não ajuste uma ficha depois da nota para "passar"; para melhorar uma ideia, use `/idea-review`.

## Relatório final

Uma tabela com ideia, nota, faixa, viabilidade e o ponto fraco apontado pelo avaliador; qual você recomenda e por quê; e o que cada ideia fora da faixa de protótipo precisaria mudar.
