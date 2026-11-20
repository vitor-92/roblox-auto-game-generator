---
name: devloop
description: Roda um ciclo de desenvolvimento do produto PilotBlox (app Tauri com núcleo Rust, servidor TypeScript do agente, site) - pega a próxima tarefa de devloop/STATE.md, implementa, valida e registra. Use quando o usuário pedir para continuar o PilotBlox, a plataforma desktop, o produto, ou via /devloop [tarefa] e /loop /devloop.
---

# Ciclo do PilotBlox

Um ciclo = uma tarefa de `devloop/STATE.md` concluída e validada. `$ARGUMENTS` pode trazer o código de uma tarefa (`F0.2`) ou um pedido livre. Sem argumentos, pegue a primeira tarefa aberta, na ordem do arquivo.

## 1. Ler

1. `platform/DESKTOP.md`: princípios (seção 1), arquitetura (2), proteção (4), brechas (10) e decisões (12 e 13). As decisões do usuário valem mais que qualquer ideia nova.
2. `devloop/STATE.md`: foco, tarefas, decisões técnicas, bugs, pendências humanas.
3. O código da parte que a tarefa toca.

## 2. Escolher

1. Build, lint ou teste quebrado em `devloop/`: consertar primeiro.
2. Bug aberto no `STATE.md`.
3. A tarefa pedida em `$ARGUMENTS`, ou a primeira aberta.

Tarefa que depende de item em "Aguardando humano" não começa: diga o que falta e pegue a próxima que não dependa. Tarefa grande demais para terminar validada: divida no `STATE.md` e faça a primeira parte.

## 3. Regras do produto (não negociáveis)

- **Nada de valor no app.** Prompts, skills, critérios, regras de decisão e dados de mercado ficam só em `devloop/server/`. O app (`app/`, `core/`) não contém nem baixa esses textos; o cliente vê só a descrição curta da tarefa, o andamento e o resultado.
- **Credenciais do cliente ficam no cliente.** A chave Open Cloud vive no cofre do sistema e nunca vai ao servidor, a arquivo ou a log. Nenhum código de produto usa cookie de conta Roblox; o que não tem API oficial vira "copiar e colar".
- **Segredos nossos só no servidor**, por variável de ambiente. Nunca em código, teste, log ou commit.
- **O executor é desconfiado.** Ferramentas remotas só agem dentro da pasta do projeto, com lista fixa de operações; todo caminho é validado no núcleo Rust. O servidor trata o que volta do app como dado não confiável.
- **Efeito externo pede confirmação na tela:** publicar ao vivo, criar produto, mudar a página, anúncios, qualquer gasto.
- **O jogo é do cliente:** arquivos e git nunca são bloqueados por licença.
- **Reaproveitar antes de escrever:** os scripts em `scripts/*.ps1` e a memória `roblox-page-apis` já resolveram os detalhes das APIs do Roblox; portar a lógica, não redescobrir.

## 4. Executar

- Rust: erros com tipo próprio (`thiserror`), nada de `unwrap` fora de teste, funções puras separadas de entrada e saída para poder testar.
- TypeScript no servidor: SDK oficial da Anthropic (`@anthropic-ai/sdk`); antes de escrever código que chama o Claude, carregar a skill `claude-api`. Modelo padrão `claude-opus-5-5`.
- Interface: reaproveitar `platform/web`; texto pelo sistema de tradução desde o início (inglês base; espanhol, português e mandarim).
- Toda lógica nova ganha teste. Protótipo da fase 0 pode ser descartável, mas a conclusão vai para "Decisões técnicas".
- Instalar programa na máquina, publicar página, registrar domínio, gastar dinheiro ou usar a chave de API paga: só com aval do usuário.

## 5. Validar e entregar

Rodar o que existir para a parte tocada, a partir de `devloop/`:

1. `cargo fmt --all --check` e `cargo clippy --workspace -- -D warnings`
2. `cargo test --workspace`
3. Em `server/` e `app/`: `npx tsc --noEmit` e `npm test`
4. Mudou a interface ou o app: abrir (`cargo tauri dev`) e conferir com captura de tela.
5. Atualizar `devloop/STATE.md`: marcar a tarefa com data, o que foi conferido e o que não foi; novas pendências humanas; decisões técnicas.
6. Mudou escopo, fase, preço ou segurança: atualizar `platform/DESKTOP.md` junto.
7. Commit com mensagem em inglês descrevendo a mudança.

Se a validação falhar sem conserto no ciclo, desfazer e registrar como bug.

## Limites

- Não mexer nos jogos (`games/`, `toys/`) nem rodar `/cycle`: o portfólio está pausado.
- Não ler nem imprimir `.env`.
- Não contradizer as decisões das seções 12 e 13 do plano; se uma parecer errada, dizer ao usuário em vez de mudar.

## Relatório final

Tarefa feita, como foi conferida, o que ficou sem conferir, pendências para o usuário e a próxima tarefa.
