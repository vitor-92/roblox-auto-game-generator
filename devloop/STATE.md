# DevLoop — estado e tarefas

Plano do produto: `platform/DESKTOP.md` (arquitetura, segurança, preço, fases, decisões). Este arquivo é a lista viva de tarefas; a skill `/devloop` pega a próxima daqui. Uma tarefa = um ciclo, com critério de pronto que dá para conferir.

## Foco atual

Fase 1, núcleo Rust (desde 2026-11-20; fase 0 completa). Fase 0.5 (V1 a V3) anda em paralelo quando o usuário quiser. Código do produto fica em `devloop/` (`app/` Tauri, `core/` crates Rust, `server/` TypeScript, `site/`).

## Tarefas

### Preparação

- [x] P1 Instalar o Rust (rustup, toolchain estável) e os requisitos do Tauri 2 no Windows (WebView2, Build Tools do Visual C++). Pronto: `cargo --version` e `cargo tauri --version` respondem. Feito em 2026-11-19 com aval do usuário: rustup oficial (`win.rustup.rs`), toolchain `stable-x86_64-pc-windows-msvc`, cargo/rustc 1.100.0, `tauri-cli` 2.12.6 (`cargo install --locked`). Já estavam na máquina: Visual Studio Professional 2022 com C++ e WebView2 157. Terminais abertos antes da instalação precisam ser reabertos para ver `%USERPROFILE%\.cargo\bin` no PATH.
- [x] P2 Esqueleto do repositório em `devloop/`: workspace Cargo (`core/`), `app/` (Tauri 2 com React), `server/` (TypeScript), lint e teste de cada parte (`cargo fmt`, `cargo clippy`, `cargo test`, `tsc`, `vitest`). Pronto: os comandos de validação da skill passam num projeto vazio. Feito em 2026-11-19. Conferido: `cargo fmt --check`, `cargo clippy --workspace --all-targets -D warnings`, `cargo test --workspace` (2 testes), em `app/` e `server/` `tsc --noEmit` e `npm test` (3 e 2 testes), `npm run build` do app, e `cargo tauri dev` abriu a janela "DevLoop" mostrando "Core 0.1.0" vindo do Rust (captura conferida). Não conferido: `cargo tauri build` (instalador) e o servidor rodando de fato (`npm start`), só os testes dele.

### Fase 0 — protótipos (3 a 5 ciclos)

- [x] F0.1 Tauri abre no Windows mostrando a interface atual de `platform/web` (somente leitura, dados de exemplo). Pronto: janela abre pelo `cargo tauri dev`; captura de tela registrada. Feito em 2026-11-19. Conferido: `tsc`, `npm test` (7 testes), `npm run build`, e no `cargo tauri dev` a visão geral, a página de um jogo (parte com gráficos carregada sob demanda) e a navegação pela barra lateral, em capturas; o usuário também viu o app rodando. Não conferido: a aba Métricas com o gráfico aberto, a página Ideias e o tema claro.
- [x] F0.2 Rojo e lune a partir do Rust: tentar como bibliotecas (`librojo`, crates do lune); se não der, chamar os binários embutidos. Pronto: um comando do núcleo constrói `games/06-bait-buddy` e roda `tests/run`; decisão biblioteca ou binário anotada aqui. Feito em 2026-11-19: crate `core/devloop-toolchain`. Conferido: `devloop-toolchain build games/06-bait-buddy` gerou o `.rbxl` (145 KB, exit 0), `devloop-toolchain run tests/run.luau --cwd <repo>` deu "125 passed, 0 failed" (exit 0), 6 testes novos (projeto mínimo, pasta sem projeto, script que passa com `require`, que falha, que sai com código 3, script inexistente), fmt, clippy e a suíte do workspace. Não conferido: selene e stylua (ficam para a F1.8) e o tempo de uma build limpa no Linux.
- [x] F0.3 Ferramenta remota: servidor TypeScript mínimo com WebSocket pede "ler arquivo" e "editar arquivo" e o núcleo Rust executa dentro de uma pasta de projeto, recusando caminhos de fora. Pronto: teste automático cobre leitura, edição e a recusa. Feito em 2026-11-20. Conferido: `server/src/bridge.test.ts` sobe o servidor, inicia o binário Rust `devloop-bridge` numa pasta temporária e confere leitura, edição gravada no disco, recusa de `../`, caminho absoluto e `.git`, e recusa de ferramenta fora da lista; mais 9 testes do núcleo (formas de caminho, arquivo binário, arquivo grande, edição ambígua) e o timeout do lune (script em laço morto em 2 s). Não conferido: link simbólico que sai da pasta no Windows (o teste só roda no Unix; entra na F0.5), conexão com TLS (`wss`) e autenticação do app (fase 2).
- [x] F0.4 Loop do agente de ponta a ponta com uma ferramenta: o servidor chama a API do Claude com as ferramentas remotas e completa uma tarefa pequena ("renomeie esta função") num projeto de teste. Pronto: a mudança aparece no arquivo e o custo em tokens é registrado. Precisa da chave de API da Anthropic do usuário no servidor (`ANTHROPIC_API_KEY`, nunca no app). Dividida em 2026-11-20:
  - [x] F0.4a Laço do agente (`server/src/agent.ts`) com modelo simulado e a ponte Rust de verdade. Conferido: um roteiro de modelo lê `src/Score.luau`, renomeia `addPoints` para `awardPoints` (a mudança aparece no arquivo), termina e soma tokens e custo; recusas do núcleo voltam ao modelo como erro; paradas por orçamento, limite de voltas, `max_tokens` e `refusal`; custo de turno servido por modelo de reserva cobrado pelo preço dele. 14 testes no servidor, `tsc` limpo.
  - [x] F0.4b Rodada real: `npm run agent -- <pasta> "Rename X to Y in <arquivo>" 0.5` em `server/`, com `ANTHROPIC_API_KEY` no ambiente. Pronto: arquivo mudado e uma linha em `server/runs.jsonl` com tokens e custo. Feito em 2026-11-20 (chave posta pelo usuário no `.env` da raiz; só essa variável carregada no processo). Conferido: tarefa "Rename addPoints to awardPoints in src/Score.luau, updating every call" num projeto temporário; 3 chamadas ao `claude-opus-5-5`, `read_file` e `edit_file` ok, definição e a chamada em `Score.bonus` renomeadas no arquivo, tokens entrada 8, saída 343, cache escrito 1191, cache lido 1791, custo US$ 0,0132, linha em `runs.jsonl`. O modelo avisou sozinho que não podia procurar outros usos no projeto: a fase 2 precisa de ferramenta de busca e de listar arquivos.
- [x] F0.5 Linux: `cargo tauri build` do F0.1 numa máquina ou contêiner Linux. Pronto: AppImage gerada e aberta (ou a limitação anotada, se só houver Windows para testar). Feito em 2026-11-20 (Docker escolhido pelo usuário). Conferido: `linux/Dockerfile` (Debian 12, Rust, Node 22, bibliotecas do Tauri) gerou `DevLoop_0.1.0_amd64.AppImage` (93,7 MB) e `.deb` (2,1 MB) em `build/devloop-linux`; `cargo test -p devloop-core` no Linux passou 10 testes, incluindo o de link simbólico que sai da pasta (só roda no Unix); o AppImage abriu no Ubuntu 26.04 do WSL (WSLg) mostrando a visão geral, "Core 0.1.0" e o tema claro (captura conferida). Não conferido: uma máquina Linux de verdade com GPU, outras distribuições e o `.deb` instalado.

### Fase 0.5 — validação (2 a 4 ciclos, em paralelo)

- [ ] V1 Medir o custo de um ciclo real com os dados de uso das sessões do Bait Buddy (tokens por ciclo, em dólar). Pronto: número em `platform/DESKTOP.md`, seção de preço.
- [ ] V2 Página de lista de espera em inglês, espanhol, português e mandarim (o que é, preço proposto, campo de e-mail). Pronto: página no ar no Railway ou hospedagem estática; publicar é decisão do usuário.
- [ ] V3 Conferir domínio e marca do nome DevLoop; conferir Paddle e Lemon Squeezy (pessoa física no Brasil, saldo pré-pago, taxas). Pronto: decisão anotada na seção 13 do plano.

### Fase 1 — núcleo Rust (8 a 12 ciclos)

- [x] F1.1 Projetos: criar, abrir e listar projetos de jogo numa pasta do usuário; git local embutido (iniciar, commit, histórico, diferenças, reverter um commit). Feito em 2026-11-20: crate `core/devloop-projects`. Conferido: 7 testes de integração e 3 unitários (criar a partir do modelo com primeiro commit; nome inválido, pasta existente e pai inexistente; commit de arquivo novo, mudado e apagado, sem commit vazio e sem os `.rbxl` ignorados; histórico; diferenças com contagem de linhas, texto do patch e renomeação; ids ruins recusados; reverter um ciclo mantendo o seguinte; recusa com pasta suja; conflito desfeito sem mudar nada; primeiro commit não se reverte; abrir projeto sem git cria o repositório; projeto dentro de outro repositório recusado sem criar nada; lista de projetos ida e volta, arquivo inválido e versão futura) e o modelo novo construído pelo rojo embutido (teste no `devloop-toolchain`). Não conferido: build do libgit2 no Linux, repositórios grandes (desempenho do histórico e do status) e as telas (F1.9).
- [x] F1.2 Cofre: guardar e ler a chave Open Cloud no cofre do sistema (Credential Manager, Secret Service); nunca em arquivo ou log. Feito em 2026-11-20: crate `core/devloop-roblox`, módulo `vault`. Conferido: 4 testes (formato da chave aceito e recusado; a chave não aparece no `Debug` nem dentro de `Option`; salvar, ler, trocar e esquecer; erro do cofre não carrega o conteúdo lido) e, rodado à mão com `--ignored`, o teste no Credential Manager do Windows de verdade com um serviço descartável: gravou, outra instância leu, apagou, nada sobrou. Não conferido: Secret Service no Linux (o contêiner não tem cofre; testar numa máquina Linux com GNOME ou KDE) e Keychain no macOS (fora do escopo, seção 3).
- [x] F1.3 Checagem da chave: testar os escopos necessários e dizer o que falta, em linguagem simples. Feito em 2026-11-20: `devloop-roblox::keycheck` (introspecção `POST apis.roblox.com/api-keys/v1/introspect` com `{"apiKey"}`) e `http` (transporte trocável, `ureq` 3.5 com rustls). Conferido: 4 testes da comparação de escopos (chave completa; operações faltando, com o texto do que adicionar no Creator Hub; desligada e vencida bloqueiam tudo; código estável no JSON para a interface) e do mapeamento das respostas (200, 401 vira "chave não reconhecida", 503, resposta ilegível, erro de rede sem a chave no texto); e, com rede, a API real do Roblox recusou uma chave inventada (`live_roblox`, `--ignored`). Não conferido: a resposta para uma chave verdadeira (nomes exatos dos escopos e dos campos); a chave do portfólio foi barrada pelo classificador de permissões, e o teste `report_on_a_real_key` espera a chave em `DEVLOOP_TEST_OPEN_CLOUD_KEY`.
- [x] F1.4 Publicar lugar (versão salva e ao vivo, com confirmação) — porta de `scripts/publish.ps1`. Feito em 2026-11-20: `devloop-roblox::publish`. Conferido: 6 testes com Roblox simulado (versão salva manda o arquivo com o tipo certo e lê `versionNumber`; ao vivo exige a confirmação da mesma place e não manda nada sem ela; 503 e 429 repetidos com as esperas; 409 quatro vezes vira "feche a place no Studio"; 401, 403, 404 e 400 falham na hora com texto simples e sem a chave; arquivo com extensão errada ou ausente) e, com rede, a API real recusou uma publicação feita com chave inventada. Não conferido: publicação de verdade (fica para a F1.10, com chave real) e place grande (tempo limite de 300 s).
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

- 2026-11-19, esqueleto (P2):
  - Workspace Cargo na raiz de `devloop/` com `core/devloop-core` (biblioteca do núcleo) e `app/src-tauri` (`devloop-app`); `target/` único em `devloop/target`. Perfil de release e lints ficam na raiz: `unsafe_code` proibido, `unwrap_used` e `dbg_macro` negados fora de teste (`clippy.toml`).
  - App gerado pelo `create-tauri-app` (React 19, Vite 8, TypeScript 6), sem o plugin `opener`: a janela só tem `core:default`. CSP restrita em `tauri.conf.json` (só `self`, `ipc:` e `asset:`); comandos novos entram por `invoke_handler` e cada plugin novo pede permissão explícita em `capabilities/default.json`.
  - Tradução própria e pequena em `app/src/i18n.ts` (en base, es, pt, zh); o teste falha se uma língua tiver chave a mais, a menos ou vazia. Trocar por biblioteca só se o texto crescer muito.
  - Servidor em `server/` com Node puro (`node:http`, `/health`, porta de `PORT` ou 4410), `tsx` e `vitest`; Anthropic SDK e WebSocket entram na F0.3 e F0.4.
  - Ordem de validação a partir de `devloop/`: `cargo fmt --all --check`, `cargo clippy --workspace --all-targets -- -D warnings`, `cargo test --workspace`; em `app/` e `server/`: `npx tsc --noEmit` e `npm test`. O `tauri::generate_context!` exige `app/dist`, então rode `npm run build` em `app/` antes do clippy num clone novo.
  - O npm 11 bloqueia o `postinstall` do esbuild no servidor (`allow-scripts`); `tsx` e `vitest` funcionam mesmo assim pelo pacote binário opcional.
- 2026-11-19, interface no Tauri (F0.1):
  - A interface de `platform/web` foi copiada para `app/src` (cópia, não link: o produto vai divergir da ferramenta interna). Roda com React 19, Recharts 2.15, lucide-react 1.x, Tailwind 3.4 por PostCSS e Vite 8 sem mudar os componentes. Conclusão: o visual atual serve no Tauri; não precisa de Dioxus ou Slint.
  - `app/src/api.ts` troca a API local por dados inventados e só leitura. A página "Critérios e mercado" saiu: é exatamente o conteúdo que não pode ir ao cliente. Um teste (`api.test.ts`) falha se o código do app citar nossas skills, critérios ou dados de mercado, ou se um texto de prompt real aparecer nos dados.
  - A CSP proíbe script inline, então o tema escuro é aplicado em `main.tsx`, antes do primeiro desenho.
  - Ficou para a F1.9 (telas de verdade): os textos copiados ainda estão em português fixo, fora do `i18n.ts`, e as caixas "Prompt para o Claude Code" e "Marcar feito" ainda aparecem, embora o produto não tenha modo manual (seção 12 do plano). As duas coisas saem quando as telas forem refeitas.
- 2026-11-19, rojo e lune (F0.2): **bibliotecas, não binários de terceiros.**
  - `rojo = "=7.7.1"` (lib `librojo`, `cli::BuildCommand { project, output, plugin, watch }.run()`) e `lune = "=0.11.1"` (`lune::Runtime::new()?.run_file(path)`, dentro de `async_io::block_on`), as mesmas versões do `rokit.toml` do repositório. Versões fixadas com `=` porque a API do `librojo` não é estável ("TODO: Work out what we should expose publicly").
  - O rojo roda no próprio processo (0,4 s para o Bait Buddy). O lune roda num processo filho, o binário `devloop-toolchain` (`build <projeto> <saída>`, `run <script> [--cwd <pasta>]`), porque o script é código do criador: pode travar, entrar em laço ou mudar a pasta atual, e não pode derrubar o app. Saída capturada por `run_luau_isolated`, que é o caminho para a saída estruturada da F1.8. Falta timeout (entra junto com a F0.3).
  - Custo: build limpa de release com rojo e lune leva cerca de 4,5 min; o binário com os dois tem 22,7 MB. Ambos são MPL-2.0: o instalador da fase 5 precisa levar os avisos de licença.
  - Distribuição: o `devloop-toolchain` vai junto do app como sidecar do Tauri (`externalBin`), a configurar na fase 5.
  - Timeout: `run_luau_isolated(exe, script, cwd, timeout)` mata o processo filho ao passar do limite (`TimedOut`); as saídas são lidas em threads para o filho não travar com o pipe cheio.
- 2026-11-20, ferramentas remotas (F0.3):
  - Protocolo JSON por WebSocket, uma mensagem de texto por chamada. Servidor para app: `{"id","tool","input"}`. App para servidor: `{"id","ok":true,"output"}` ou `{"id","ok":false,"error":{"code","message"}}`. Códigos: `bad_request`, `unknown_tool`, `invalid_path`, `outside_project`, `not_found`, `too_large`, `not_text`, `no_match`, `ambiguous_match`, `io`.
  - Lista fixa no Rust (`devloop-core::tools::ToolCall`, `deny_unknown_fields`): por ora `read_file` e `edit_file` (troca de texto exata e única, ou `replace_all`; gravação em arquivo temporário e `rename`). Arquivos de até 1 MB e só UTF-8.
  - Caminhos (`devloop-core::project`): só relativos, sem `..`, sem raiz nem unidade (`C:`), sem `:` e sem `.git`; depois `canonicalize` e conferência de que o caminho real está dentro da pasta, o que barra link simbólico para fora.
  - Ponte no Rust: crate `core/devloop-bridge` com `tungstenite` síncrono, sem TLS por enquanto. O app vai usar o mesmo `serve`.
  - Servidor: `server/src/bridge.ts` (`ws`), `ToolBridge.call` com id, timeout e falha das chamadas pendentes quando o app cai; `parseToolResult` valida cada resposta, e o que sai do protocolo é descartado. Sem autenticação ainda: na fase 2 o upgrade só acontece com token de sessão.
  - O teste ponta a ponta do servidor precisa do binário: `cargo build --workspace` antes de `npm test` em `server/`.
- 2026-11-20, laço do agente (F0.4a):
  - Laço manual na Messages API, não o tool runner do SDK nem Managed Agents: o agente roda no nosso servidor (decisão das seções 12 e 13), as ferramentas executam na máquina do cliente pela ponte, e cada volta precisa passar pelo corte de orçamento da carteira. A chamada ao modelo é injetada (`CreateMessage`), o que deixa testar sem chave.
  - Pedido: `claude-opus-5-5`, `max_tokens` 16000, esforço explícito `medium` (o padrão desse modelo; subir só medindo), thinking omitido (adaptativo, não dá para desligar), `cache_control` automático no topo para cachear o prefixo que cresce, ferramentas com `strict: true` e `additionalProperties: false`, resultados de todas as ferramentas de um turno numa só mensagem, conteúdo do assistente devolvido inteiro (blocos de thinking incluídos).
  - Reserva em recusa: `betas: ["server-side-fallback-2026-07-01"]` com `fallbacks: "default"` (a API refaz o turno num modelo de reserva que ela escolhe). Por isso o custo usa `response.model` e uma tabela de preços (`PRICES`); modelo sem preço gera erro em vez de custo zero.
  - Paradas: `end_turn` (pronto), `max_tokens`, `refusal`, limite de voltas (20) e orçamento (US$ 1 por padrão, conferido antes de cada chamada, então pode passar do limite em no máximo uma volta).
  - Ferramenta com nome fora da lista não chega ao app; erro da ponte ou do núcleo volta ao modelo como `is_error`.
  - SDK `@anthropic-ai/sdk` 1.11.0 só no `server/`.
- 2026-11-20, Linux (F0.5):
  - Build em contêiner: `docker build -f linux/Dockerfile -t devloop-linux .` e `docker run --rm -v "<saída>:/out" devloop-linux` a partir de `devloop/` (cerca de 4 min de compilação de release; imagem de 3,7 GB). O `linuxdeploy` precisa de `APPIMAGE_EXTRACT_AND_RUN=1` porque o contêiner não tem FUSE.
  - O AppImage não leva tudo: no Ubuntu mínimo do WSL faltou `libasound.so.2` (ALSA). Para o lançamento, ou o pacote passa a incluir a biblioteca, ou a página de download lista as dependências (`libasound2`, `libwebkit2gtk-4.1`); decidir na fase 5. Para testar sem sudo: `apt-get download libasound2t64`, `dpkg -x` numa pasta do usuário e `LD_LIBRARY_PATH`.
  - Sem GPU (WSL), o WebKitGTK abre a janela em branco; com `WEBKIT_DISABLE_DMABUF_RENDERER=1` e `WEBKIT_DISABLE_COMPOSITING_MODE=1` a interface aparece. O app deve tentar isso sozinho quando o WebKit não conseguir criar a tela por GPU (anotar para a fase 5; muitos usuários de Linux em VM têm o mesmo problema).
  - Os dados de exemplo e a CSP funcionaram iguais no Linux, sem mudança de código.
- 2026-11-20, projetos e git (F1.1):
  - `git2` 0.21 com `vendored-libgit2` e sem os recursos `https` e `ssh`: o libgit2 vai compilado dentro do app, o criador não precisa de git instalado, e não há remoto ainda (backup no GitHub do cliente fica para depois e vai pedir `https`). Escolhido em vez do `gix` porque reverter e o índice completo estão maduros no libgit2.
  - Projeto = pasta com `default.project.json` e repositório git próprio. A lista de projetos é um JSON (`Registry`, versão 1) na pasta de dados do app, só com nome, caminho e data; gravação por arquivo temporário e `rename`.
  - Criar usa um modelo mínimo do rojo (servidor, cliente, `Shared`, `.gitignore` com `*.rbxl`, `build/` e `.env`) e faz o commit "Create project". Abrir projeto sem git cria o repositório e faz o commit "Start tracking with DevLoop".
  - Projeto dentro de outro repositório (como `games/06-bait-buddy` dentro deste repositório) é recusado: o histórico pertence ao repositório de fora, e um repositório aninhado bagunçaria o dele. A F1.10 precisa resolver isso para o Bait Buddy (copiar para uma pasta própria, levando o `shared/` de que ele depende, ou abrir no modo "subpasta de repositório").
  - Repositórios criados pelo app fixam `core.autocrlf=false` e `core.eol=lf` na configuração local: com o `core.autocrlf=true` global do usuário, o libgit2 trocava LF por CRLF ao reverter (achado pelo teste). Repositórios que já existiam não são mexidos.
  - Reverter só com a pasta limpa; conflito volta tudo ao estado anterior (`reset --hard` no HEAD e limpeza do estado) e devolve os arquivos em conflito. Commit de merge e o primeiro commit não se revertem. O autor do commit é a identidade git do criador, se houver; senão "DevLoop".
  - Diferenças por arquivo cortadas em 64 KB (`MAX_PATCH_BYTES`), com aviso de corte; binários só com o tipo de mudança.
- 2026-11-20, cofre (F1.2):
  - `keyring` 3.6 sem os recursos padrão, com `windows-native`, `apple-native` e Secret Service pelo `zbus` (`async-secret-service`, `async-io`, `crypto-rust`): tudo Rust no Linux, sem `libdbus` para compilar. A versão 4 (keyring-core) mudou a API; trocar só se a 3 der problema.
  - Entrada `DevLoop` / `roblox-open-cloud-key`. A chave anda num `OpenCloudKey` (`Zeroizing<String>`, sem `Display` nem `Serialize`, `Debug` escondido, `hint()` com os 4 últimos caracteres para a tela). Formato aceito: 20 a 4096 caracteres ASCII visíveis, sem espaço; se funciona é a F1.3.
  - Erros do `keyring` são traduzidos sem o conteúdo (o `BadEncoding` traz os bytes lidos e seria vazamento).
  - Uma chave por instalação por enquanto; chave por projeto só se aparecer criador com várias contas.
- 2026-11-20, checagem da chave (F1.3):
  - Ações e escopos: publicar lugar `universe-places` (write); produtos `developer-product` (read, write); ícone e miniaturas `asset` (read, write). A métrica não entra: vem pelo nosso servidor (seção 2).
  - A introspecção não diz para quais universos a chave vale; se a chave não cobrir o jogo, a primeira ação dele devolve 403 e a F1.4 traduz isso para "adicione este jogo à chave".
  - Toda chamada ao Roblox passa por `http::Transport` (sem status como erro, tempo limite de 60 s, `User-Agent: DevLoop/<versão>`); a chave só vai no cabeçalho `x-api-key` ou, na introspecção, no corpo que esse endpoint exige.
- 2026-11-20, publicar (F1.4):
  - `POST apis.roblox.com/universes/v1/{universo}/places/{place}/versions?versionType=Saved|Published`, corpo com o arquivo (`application/octet-stream` para `.rbxl`, `application/xml` para `.rbxlx`), resposta `{"versionNumber"}`; o mesmo que o `rbxcloud` fazia, sem precisar dele.
  - Ao vivo só com `LiveConfirmation::confirmed_for(place)`, criada pela tela de confirmação; confirmação de outra place é recusada antes de qualquer envio.
  - 409, 429 e 5xx são repetidos após 15, 45 e 90 s (esperas injetadas para teste); 409 que persiste vira o aviso de place aberta no Studio (memória `publish-409-place-open`). 401, 403, 404 e outros 4xx falham na hora.
  - `http::Body` passou a aceitar bytes; `http::error_message` lê `message` ou `errors[0].message` das respostas do Roblox, cortado em 300 caracteres. Tempo limite do transporte subiu para 300 s por causa de places grandes.
- 2026-11-20, disco: a pasta `target` com debug completo de rojo, lune e tauri chegou a 13,5 GB e encheu o C:. O perfil `dev` agora usa `debug = "line-tables-only"` nos nossos crates e nenhuma informação de debug nas dependências: a mesma build ficou com 3 GB.

## Bugs

Nenhum.

## Aguardando humano

- (resolvido 2026-11-20) Chave de API da Anthropic: está em `ANTHROPIC_API_KEY` no `.env` da raiz, fora do git.
- Rodar a checagem com uma chave Open Cloud verdadeira (F1.3): em `devloop/`, `$env:DEVLOOP_TEST_OPEN_CLOUD_KEY = "<chave>"; cargo test -p devloop-roblox --test live_roblox -- --ignored --nocapture`. Mostra nome, validade e o que falta, nunca a chave. Ou autorizar o Claude a usar a `ROBLOX_API_KEY` do `.env` para isso.
- Conferir domínio e marca de "DevLoop" (V3 levanta os dados; registrar é com o usuário).
