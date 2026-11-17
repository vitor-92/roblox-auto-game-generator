# nonsenseauto

Vive em `games/04-nonsenseauto/` do repositório autogaming desde 2026-11-17 (antes era um repositório próprio). Os comandos abaixo rodam a partir desta pasta. Regras do portfólio e estado: `CLAUDE.md` da raiz e `STATE.md` desta pasta.

Jogo Roblox idle de coleção estilo "brainrot" com personagens **originais** (nunca usar memes/personagens de terceiros — risco de takedown). Plano completo e decisões em [docs/PLANO.md](docs/PLANO.md).

## Stack
- Luau + Rojo 7.7 (sync VS Code -> Studio). Ferramentas via Rokit (`rokit.toml`): rojo, StyLua, selene.
- Formatar `stylua src`, lint `selene src` (0 warnings antes de commitar).
- Sufixos: `.server.luau` Script, `.client.luau` LocalScript, `.luau` ModuleScript; `init.*.luau` vira o container.
- Strings de jogador em PT-BR e EN via `src/shared/Locale.luau` (nunca hardcode texto visível; servidor manda chaves, cliente traduz). Código em inglês.

## Arquitetura
- `src/shared` (ReplicatedStorage.Shared): `Config/*` (Characters, Rarities, Mutations, Economy, Conveyor, Events, Retention, Monetization, Codes, Sounds), `Pricing`, `Format`, `Locale`, `Layout` (coordenadas do mapa), `CharacterBuilder` (monta modelo a partir da receita; usa `ReplicatedStorage.Assets.Characters.<id>` se existir).
- `src/server` (ordem de init em `init.server.luau` importa): Net (remotes + rate limit), PlayerData (DataStore v2 com session lock), World (constrói mapa em runtime), Passes, Social, Economy (multiplicadores, renda, cofre, estado, recompensas), Plots (bases, pedestais, vender/fundir/comprar pedestal), Events, Conveyor (esteira), Retention (diário, presentes, missões, códigos, offline, tutorial), Rebirth, Monetization (ProcessReceipt idempotente), Leaderboards, Metrics (métricas diárias do portfólio em `nonsenseauto_metrics_v1`; `Metrics.add(nome)` conta um evento; não grava no Studio).
- `src/client`: Store (estado + `request`), Lang, Ui, Sound, Juice, Notify, Panels (+ `panels/*`), Hud, WorldFx (etiquetas, animação, prompts, placas, eventos), Effects (reage a remotes), Tutorial.
- Cliente fala com servidor só por `Remotes.Request(action, payload)`; handlers registrados com `Net.handle(action, cooldown, fn)`.
- Servidor → cliente: `State` (completo), `Update` (por segundo), `Notify` (chave de Locale), `Announce`, `Effect`, `EventState`.

## Regras
- Servidor autoritativo: validar tipo/range/rate de todo payload; cliente nunca decide valores.
- Balanceamento só em `src/shared/Config`.
- Sem compra com Robux que dê prêmio aleatório (loot box). Sorteio da esteira é grátis.
- Monetization: `id = 0` = item ainda não criado (loja esconde).

## Fluxo de trabalho
- `rojo serve` nesta pasta (porta 34884, definida em `default.project.json`; o plugin precisa usar a mesma porta) + plugin Rojo conectado (plugin instalado manualmente em `%LOCALAPPDATA%\Roblox\Plugins\Rojo.rbxm`; `rojo plugin install` falha nesta versão do Studio).
- MCP do Studio em `.mcp.json` na raiz do repositório (`Roblox_Studio`): Play/Stop, Output, árvore, `execute_luau` (Edit/Server/Client), screenshot, mouse. Testar mudanças assim antes de entregar.
- `require` via `execute_luau` cria instância separada do módulo: testar por remotes/leaderstats/DataStore. Handler `debug` (só em Studio) dá moedas/personagens: `Remotes.Request:InvokeServer("debug", {coins=..., character=id, mutation=..., size=...})`.
- Lugar publicado: "Local de varefarra" (placeId 113719741107278, universe 10776776463). DataStore só funciona nele.
- PowerShell 5.1 grava UTF-8 com BOM: editar arquivos com Write/Edit, não `Set-Content`.

## Notas
- Studio dispara `PlayerRemoving` antes de `BindToClose`; `BindToClose` espera o contador `activeSaves`.
- Emojis novos (🪙) não renderizam; usar antigos (💰, 🔒).
- `Workspace.StreamingEnabled = false` (no project.json). Se ligar, WorldFx já reage a partes que chegam depois.
- Studio usa os MESMOS DataStores do jogo publicado. Chaves atuais de produção: `PlayerData_live1`, `TopEarned_live1`, `TopRebirths_live1` (trocadas no lançamento para descartar saves de teste). Testes no Studio gravam no save real do dev.
- Servidor com 8 vagas (uma base por jogador): `serverSize` do place via Open Cloud (`PATCH /cloud/v2/universes/{u}/places/{p}?updateMask=serverSize`). Nome/descrição do jogo também via place PATCH.
- Open Cloud pelo MCP (`open_cloud_invoke`): passes/produtos (multipart exige arquivo; ícones em `assets/icons`, pasta aprovada para upload). Gênero, thumbnails e questionário de maturidade só pelo painel.
