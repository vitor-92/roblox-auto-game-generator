---
name: cycle
description: Roda um ciclo de trabalho autônomo no portfólio de jogos Roblox - escolhe a tarefa mais importante (build quebrado, bug, análise de métricas, experimento, próximo item do plano), executa, valida, publica versão salva e registra o estado. Use quando o usuário pedir para rodar um ciclo, continuar o desenvolvimento, evoluir os jogos, ou via /loop /cycle.
---

# Ciclo do portfólio

Um ciclo = uma unidade de trabalho concluída e validada. Argumentos opcionais: `$ARGUMENTS` pode conter um slot (`02-daily-tower`) e/ou um modo (`build`, `bugs`, `data`, `review`). Sem argumentos, escolha sozinho.

## 1. Ler o estado

Leia, nesta ordem:

1. `portfolio/slots.json`
2. `portfolio/STATE.md` (foco atual, base compartilhada, pendências humanas)
3. `games/<nn-nome>/STATE.md` e `games/<nn-nome>/PLAN.md` do jogo em foco
4. `portfolio/PLAN.md` se ainda não estiver no contexto

## 2. Escolher uma tarefa

Pegue a primeira condição verdadeira:

1. **Build ou lint quebrado** em qualquer slot: consertar.
2. **Bug aberto** em algum `STATE.md`: consertar o mais grave.
3. **Experimento vencido** (data de avaliação passou): ler métricas, decidir manter ou reverter, registrar o resultado.
4. **Jogo `live` sem análise há 3 dias ou mais**: rodar o modo `data` (seção 5).
5. **Próxima tarefa** da lista do foco atual: base compartilhada primeiro, depois o jogo em foco, na ordem dos marcos do plano.

Se o foco atual terminou um marco, atualize `portfolio/STATE.md` para o próximo foco segundo a ordem de execução do plano.

Uma tarefa por ciclo. Se ela for grande demais para terminar validada, divida e registre o resto no `STATE.md`.

## 3. Executar

- Código comum a dois ou mais jogos vai em `shared/src`.
- Balanceamento em tabelas de configuração, nunca espalhado na lógica.
- Servidor com autoridade: nada que vale dinheiro, moeda ou ranking confia no cliente.
- Toda mecânica nova emite eventos de `Telemetry` previstos no plano do jogo.
- Mudança que testa uma hipótese fica atrás de `Flags` e vira entrada em "Experimentos" com métrica-alvo e data de avaliação.

## 4. Validar e entregar

1. `stylua games shared tests`
2. `selene games shared` sem erros
3. `rojo build games/<nn-nome> -o build/<nn-nome>.rbxl` para todo slot afetado (mudança em `shared/` afeta os jogos 01 a 03; os jogos importados, 04 e 05, não usam `shared/` e seguem o `CLAUDE.md` da própria pasta)
4. `lune run tests/run`; lógica pura nova ganha spec em `tests/`
5. `./scripts/publish.ps1 <nn-nome> -VersionType saved` para os slots afetados
6. Atualizar `STATE.md`: marcar o que foi feito, anotar o que não pôde ser verificado fora do Studio
7. Commit com mensagem descrevendo a mudança

Se a validação falhar e não houver conserto no mesmo ciclo, desfaça a mudança e registre o problema como bug.

## 5. Modo `data`

1. Coletar métricas do jogo com `./scripts/metrics.ps1 <nn-nome>` (se o script ainda não existir, a tarefa do ciclo é construí-lo, conforme `portfolio/STATE.md`).
2. Anexar um resumo datado em "Métricas" no `STATE.md` do jogo.
3. Comparar com a tabela de critérios de `portfolio/PLAN.md`.
4. Achar o maior gargalo: etapa do funil com maior perda, erro mais frequente ou oferta que ninguém compra. No Daily Tower, a seção `segments` lista os tipos de segmento com mais desistência; o ajuste é baixar a dificuldade máxima ou o peso do tipo em `SegmentCatalog`, ou afrouxar o layout, sempre atrás de `Flags` quando for experimento.
5. Registrar uma hipótese e uma tarefa correspondente. Erros recorrentes viram bugs.
6. Jogo abaixo do mínimo depois de três rodadas de ajuste: recomendar ao usuário a troca do conceito. Não trocar sozinho.

## Limites

- Nunca publicar com `-VersionType published`, gastar Robux, criar universe ou alterar a chave de API. Isso é decisão do usuário.
- O que depender de ação manual (criar game pass, trocar ícone, questionário de maturidade, teste no Studio) vai para "Aguardando humano" em `portfolio/STATE.md`, e o ciclo segue com outra tarefa.
- Não ler nem imprimir o conteúdo de `.env`.
- Jogos originais: nada de copiar nome, personagens, arte ou fases de jogo existente.
- Conceito novo (slot vazio, encerrado ou ideia pedida): usar a skill `/idea-new`; para melhorar uma ideia fraca, `/idea-review <id>`. Nada de código de jogo antes de o usuário escolher a ideia.
- Lição nova com jogo real (o que funcionou ou falhou e por quê) entra em "Lições do próprio portfólio" no `portfolio/CRITERIA.md`.
- Texto de jogo sempre em inglês (idioma base); traduções para português e espanhol antes do lançamento.

## Relatório final

Feche o ciclo com: tarefa feita, slots publicados, o que ficou sem verificação, novas pendências humanas e a próxima tarefa prevista.
