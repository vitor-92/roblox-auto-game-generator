---
name: toy-test
description: Constrói o teste de brinquedo de uma ideia de jogo Roblox - só a ação de 30 segundos em formas cinzas, num projeto Rojo próprio em toys/, com as regras puras testadas no lune - e registra o resultado na ficha da ideia. Use quando uma ideia chegou a 50 ou mais com os portões e precisa provar que a ação é divertida antes de virar protótipo, quando o usuário pedir o brinquedo ou o teste de uma ideia, ou via /toy-test <id>.
---

# Teste de brinquedo

O passo entre a nota e o protótipo. A nota escolhe o que testar; o brinquedo decide o que construir. `$ARGUMENTS`: o id da ideia (`bait-buddy`). Sem id, use a candidata de maior nota que ainda não tem brinquedo, e no máximo três por rodada.

O brinquedo responde a uma pergunta só: a ação que as mãos repetem a cada 30 segundos é divertida sem recompensa nenhuma? Tudo que não ajuda a responder fica de fora, porque esconde a resposta e gasta os dois ou três dias que o teste pode custar.

## 1. Ler

1. `portfolio/CRITERIA.md`, seção "Teste de brinquedo" (o que entra e o que faz passar).
2. A ficha `portfolio/ideas/<id>.md` inteira: ação central, primeiro minuto, riscos e o que o avaliador apontou.
3. Um brinquedo pronto como modelo de estrutura: `toys/bait-buddy/` (regras puras em módulo, robôs, `run.spec.luau`).

A ideia precisa ter 50 ou mais com os portões. Abaixo disso, pare e sugira `/idea-review <id>`.

## 2. Construir

Projeto Rojo próprio em `toys/<id>/`, com `servePort` novo no `default.project.json` (o próximo livre depois dos listados no `CLAUDE.md`; registre lá).

- **Só a ação de 30 segundos.** Formas cinzas feitas no código. Sem loja, sem progressão, sem salvar, sem menu, sem monetização, sem arte.
- **Regras puras num módulo sem serviços do Roblox** (o que conta como acerto, pontos, tempos, física simplificada), com os números de ajuste numa tabela só. É o que o protótipo vai reaproveitar.
- **Funciona sozinho:** se a ação precisa de outro jogador, escreva um robô simples para o outro papel.
- **Celular primeiro:** toque, botões grandes; nada que dependa de teclado.
- **Rede de verdade quando a ação depende dela:** a simulação roda no servidor e o brinquedo mostra o ping e o que a compensação de atraso salvou. Nesse caso o teste vale com versão salva publicada, não só no Studio local.
- Reaproveite regras de outro brinquedo por `$path` em vez de copiar (como `bait-buddy-duo` faz com `Fishing` e `Bots`).

## 3. Medir antes de alguém jogar

`toys/<id>/run.spec.luau` roda as regras puras com robôs por alguns minutos simulados, em mais de uma semente, e confere o que a ficha promete: de quanto em quanto tempo sai um acerto, a taxa de sucesso por dificuldade, e que nada trava. Ação que nem o robô consegue completar, ou que ele completa sempre, precisa de ajuste antes de gastar o tempo do usuário.

## 4. Validar

1. `stylua toys` e `selene toys`
2. `rojo build toys/<id> -o build/toy-<id>.rbxl`
3. `lune run toys/<id>/run.spec`
4. Com um Studio aberto: `rojo serve toys/<id>` num Baseplate vazio e um Play pelo MCP `Roblox_Studio` para ler o Output. Reaproveite o Studio aberto.

## 5. Entregar ao usuário e registrar

Quem joga é o usuário: diga como abrir, o que fazer nos primeiros 30 segundos e o que observar. O brinquedo passa se (a) ele joga 20 minutos e quer continuar sem recompensa, (b) a ação funciona sozinho ou com robôs, (c) não há travamento de física com o número planejado de jogadores.

Na ficha, seção "Teste de brinquedo": data, o que foi construído, os números medidos e, depois que o usuário jogar, o resultado nas palavras dele. Passou: "ação central" vai a 4 (é a evidência que a nota pedia) e a ideia vira candidata a protótipo. Não passou: registre por quê; a próxima rodada muda a ação, não os sistemas em volta.

Depois: uma linha em "Decisões" no `portfolio/STATE.md` e commit.

## Limites

- Nada em `games/` nem em `portfolio/slots.json`: o brinquedo não é o protótipo, e escolher a ideia é decisão do usuário.
- Não marque o teste como passado sem o usuário ter jogado. Os números do robô dizem que a ação funciona, não que é divertida.
- Publicar o brinquedo como versão salva num slot só com o aval do usuário, e nunca ao vivo.
- Jogo original: nada de nome, personagens, arte ou fases de jogo existente.

## Relatório final

O que o brinquedo tem, os números medidos, como jogar, o que ficou sem conferir e a pergunta que o usuário precisa responder jogando.
