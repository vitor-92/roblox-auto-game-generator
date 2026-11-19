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

- **Ação central primeiro:** o que as mãos do jogador fazem a cada 30 segundos, com habilidade ou escolha, variação e consequência visível. Se a resposta é "clicar e esperar" ou "andar e coletar", a ideia não está pronta.
- **Servidor vazio:** o ciclo precisa funcionar com um jogador (ou dois, ou um com bots descritos). Jogo novo nasce sem ninguém online.
- **Gênero:** escolha pela tabela "Gêneros" do `portfolio/MARKET.md` e diga a linha. Evite os gêneros marcados "evitar".
- **Escopo de dias:** o protótipo deve caber em 2 a 4 semanas com sistemas em que o Roblox é bom. Física com vários jogadores no servidor, corpos móveis e muito conteúdo à mão são risco.
- **Ícone:** uma frase de até 6 palavras, com verbo e um objeto inesperado.

Depois o resto: o que o jogador quer amanhã e por quê, como os outros jogadores mudam o resultado dele, que desejo o ciclo cria que uma compra atende.

Não recheie a ficha: loja que renova, evento de hora em hora, renda offline e compra na falha não pontuam sozinhos e só entram se o jogo precisar deles (ver "Regras contra texto pronto" em `portfolio/CRITERIA.md`).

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

Siga `portfolio/BLIND_SCORING.md` para cada ficha: primeira passada com um avaliador por ideia, em paralelo; mais dois para as que ficarem com 48 ou mais, e vale a mediana. Aplique as notas deles.

## 5. Fechar

1. Em `platform/`: `npm test`.
2. Registrar uma linha em "Decisões" no `portfolio/STATE.md` com as ideias e as notas.
3. Commit.

## Limites

- Não escreva código de jogo, não altere `portfolio/slots.json` e não mude o status de nenhuma ideia para `chosen`: escolher é decisão do usuário.
- Não ajuste uma ficha depois da nota para "passar"; para melhorar uma ideia, use `/idea-review`.

## Relatório final

Uma tabela com ideia, nota, faixa, viabilidade e o ponto fraco apontado pelo avaliador; quais (no máximo três) merecem o teste de brinquedo e por quê; e o que cada ideia fora da faixa precisaria mudar. A nota escolhe o que testar, não o que construir.
