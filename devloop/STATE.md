# DevLoop — estado e tarefas

Plano do produto: `platform/DESKTOP.md` (arquitetura, segurança, preço, fases, decisões). Este arquivo é a lista viva de tarefas; a skill `/devloop` pega a próxima daqui. Uma tarefa = um ciclo, com critério de pronto que dá para conferir.

## Foco atual

Fase 0, protótipos. Nada construído ainda. Código do produto fica em `devloop/` (`app/` Tauri, `core/` crates Rust, `server/` TypeScript, `site/`).

## Tarefas

### Preparação

- [x] P1 Instalar o Rust (rustup, toolchain estável) e os requisitos do Tauri 2 no Windows (WebView2, Build Tools do Visual C++). Pronto: `cargo --version` e `cargo tauri --version` respondem. Feito em 2026-11-19 com aval do usuário: rustup oficial (`win.rustup.rs`), toolchain `stable-x86_64-pc-windows-msvc`, cargo/rustc 1.100.0, `tauri-cli` 2.12.6 (`cargo install --locked`). Já estavam na máquina: Visual Studio Professional 2022 com C++ e WebView2 157. Terminais abertos antes da instalação precisam ser reabertos para ver `%USERPROFILE%\.cargo\bin` no PATH.
- [ ] P2 Esqueleto do repositório em `devloop/`: workspace Cargo (`core/`), `app/` (Tauri 2 com React), `server/` (TypeScript), lint e teste de cada parte (`cargo fmt`, `cargo clippy`, `cargo test`, `tsc`, `vitest`). Pronto: os comandos de validação da skill passam num projeto vazio.

### Fase 0 — protótipos (3 a 5 ciclos)

- [ ] F0.1 Tauri abre no Windows mostrando a interface atual de `platform/web` (somente leitura, dados de exemplo). Pronto: janela abre pelo `cargo tauri dev`; captura de tela registrada.
- [ ] F0.2 Rojo e lune a partir do Rust: tentar como bibliotecas (`librojo`, crates do lune); se não der, chamar os binários embutidos. Pronto: um comando do núcleo constrói `games/06-bait-buddy` e roda `tests/run`; decisão biblioteca ou binário anotada aqui.
- [ ] F0.3 Ferramenta remota: servidor TypeScript mínimo com WebSocket pede "ler arquivo" e "editar arquivo" e o núcleo Rust executa dentro de uma pasta de projeto, recusando caminhos de fora. Pronto: teste automático cobre leitura, edição e a recusa.
- [ ] F0.4 Loop do agente de ponta a ponta com uma ferramenta: o servidor chama a API do Claude com as ferramentas remotas e completa uma tarefa pequena ("renomeie esta função") num projeto de teste. Pronto: a mudança aparece no arquivo e o custo em tokens é registrado. Precisa da chave de API da Anthropic do usuário no servidor (`ANTHROPIC_API_KEY`, nunca no app).
- [ ] F0.5 Linux: `cargo tauri build` do F0.1 numa máquina ou contêiner Linux. Pronto: AppImage gerada e aberta (ou a limitação anotada, se só houver Windows para testar).

### Fase 0.5 — validação (2 a 4 ciclos, em paralelo)

- [ ] V1 Medir o custo de um ciclo real com os dados de uso das sessões do Bait Buddy (tokens por ciclo, em dólar). Pronto: número em `platform/DESKTOP.md`, seção de preço.
- [ ] V2 Página de lista de espera em inglês, espanhol, português e mandarim (o que é, preço proposto, campo de e-mail). Pronto: página no ar no Railway ou hospedagem estática; publicar é decisão do usuário.
- [ ] V3 Conferir domínio e marca do nome DevLoop; conferir Paddle e Lemon Squeezy (pessoa física no Brasil, saldo pré-pago, taxas). Pronto: decisão anotada na seção 13 do plano.

### Fase 1 — núcleo Rust (8 a 12 ciclos)

- [ ] F1.1 Projetos: criar, abrir e listar projetos de jogo numa pasta do usuário; git local embutido (iniciar, commit, histórico, diferenças, reverter um commit).
- [ ] F1.2 Cofre: guardar e ler a chave Open Cloud no cofre do sistema (Credential Manager, Secret Service); nunca em arquivo ou log.
- [ ] F1.3 Checagem da chave: testar os escopos necessários e dizer o que falta, em linguagem simples.
- [ ] F1.4 Publicar lugar (versão salva e ao vivo, com confirmação) — porta de `scripts/publish.ps1`.
- [ ] F1.5 Produtos de desenvolvedor — porta de `scripts/create-products.ps1`.
- [ ] F1.6 Página do jogo pela Open Cloud: ícone e miniaturas (imagens Open Use, operação assíncrona) — a parte sem cookie de `scripts/game-page.ps1`.
- [ ] F1.7 Kit de copiar e colar: nome, descrição, traduções, respostas do questionário e link certo do Creator Hub para o que não tem API.
- [ ] F1.8 Build, lint, formatação e testes de um projeto pelo núcleo (rojo, selene, stylua, lune), com saída estruturada para a interface.
- [ ] F1.9 Telas: lista de projetos, projeto (histórico git, ações), configuração da chave.
- [ ] F1.10 Critério da fase: Bait Buddy publicado como versão salva só pelo app.

### Fases seguintes (detalhar ao chegar)

- [ ] Fase 2 — servidor do agente: contas, sessões retomáveis, ferramentas remotas completas, skills no servidor, defesas contra extração de prompt, modos sob demanda, agendado e autônomo com limites (12 a 18).
- [ ] Fase 3 — métricas no servidor: recepção de telemetria, painéis, alertas, vigia com volta de versão, avisos (6 a 9).
- [ ] Fase 4 — assinatura e carteira: revendedor oficial, planos, plano grátis de ideias, carteira de créditos, licença, site, termos (7 a 10).
- [ ] Fase 5 — lançamento: instaladores assinados, atualização automática, anúncios, artes pelo Codex, ponte com o Studio, quatro línguas (10 a 14).
- [ ] Fase 6 — beta fechado.

## Decisões técnicas

(Preencher conforme os protótipos: biblioteca ou binário para rojo e lune, formato das mensagens do WebSocket, modelo do banco.)

## Bugs

Nenhum.

## Aguardando humano

- Chave de API da Anthropic para o servidor de testes (F0.4), com limite de gasto.
- Conferir domínio e marca de "DevLoop" (V3 levanta os dados; registrar é com o usuário).
