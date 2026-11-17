# HortiGang (Roblox)

Vive em `games/05-hortigang/` do repositório autogaming desde 2026-11-17 (antes era um repositório próprio). Os comandos abaixo rodam a partir desta pasta. Regras do portfólio e estado: `CLAUDE.md` da raiz e `STATE.md` desta pasta. A chave `ROBLOX_API_KEY` é lida do `.env` desta pasta ou, se não houver, do `.env` da raiz. `rojo serve` usa a porta 34885.

Port para o Roblox do brawler 3v3 HortiGang (web/Android em `C:\Users\vitor\projects\mobish\repositories\mobishgames`).
Universo `10776791858`, place `80997526112918`. Plano e decisões: [docs/PLANO.md](docs/PLANO.md). Regras de port TS → Luau: [docs/PORTING.md](docs/PORTING.md).
O design do jogo continua sendo o `docs/game-design.md` do repositório original.

## Comandos

```bash
lune run tests/run [filtro]          # testes da sim (port dos testes Vitest)
lune run tests/server/scenarios      # servidor inteiro headless (mocks do Roblox): todos os modos, treino, tutorial, privada, ranqueada, API
lune run tests/server/metrics        # métricas do portfólio (coortes, funil de partida, compras) com serviços falsos
lune run tests/client/game [modo] [s] # cliente headless (@lune/roblox): Game+HUD+Controls+modelos+cenário renderizando partidas de bots
lune run tests/client/menu           # todas as telas do menu nas 3 línguas, clicando todos os botões
lune run tests/client/models         # monta todos os heróis, skins e unidades
lune run tests/syntax [pasta]        # compila todo o Luau (pega erro de sintaxe)
selene src                           # lint (erros reais; avisos de estilo podem ficar)
lune run tests/bench/modes           # partidas de bots por modo (duração e placar)
lune run tests/bench/step [modo]     # custo de um tick da sim (servidor)
lune run tests/client/perf [modo]    # Parts no workspace, Parts movidas por frame, sombras, Parts por herói
node scripts/cloud.mjs build         # rojo build -> build/hortigang.rbxl
node scripts/cloud.mjs publish saved|published   # build + envia o place (Open Cloud; ROBLOX_API_KEY no .env)
node scripts/cloud.mjs exec arquivo.luau         # roda Luau num servidor do place (precisa do escopo luau-execution na key)
```

Antes de publicar: `lune run tests/run`, `lune run tests/server/scenarios`, `lune run tests/server/metrics`, `lune run tests/syntax`, `selene src` sem erros. Não rode `stylua src`: o código importado não segue o formatador e o diff vira o jogo inteiro; formate só os arquivos novos.

## Arquitetura

```
src/shared/Sim/     simulação pura e determinística (port 1:1 de packages/sim); módulos `return function(S) ... end`, ordem em order.luau
src/shared/Net.luau remotes e codec de diffs dos heróis
src/server/         Room (sala autoritativa), Lobby (matchmaking), Profiles (DataStore), Ranking (OrderedDataStore), Products (Robux), Api (menus), Metrics (métricas do portfólio em `hortigang_metrics_v1`; só o init exige)
src/client/         App (sessão), Match (driver online + previsão), Game (render da partida), Controls (PC + toque), ShotPrediction, Sound
src/client/Render/  Scene3 (mini Three.js sobre Parts), Coords (1 unidade da sim = 3 studs), cenário, projéteis, zonas, efeitos
src/client/Models/  13 personagens, unidades, criaturas e skins (port dos modelos Three.js)
src/client/UI/      Kit (estilo), Hud, Chest, TutorialCard, Menu*
tests/              specs Lune da sim, harness do servidor, benches
```

Regras invioláveis (iguais ao original): toda lógica de jogo na sim; sim determinística (só `S.nextRandom`), 2D, estado serializável; servidor autoritativo (cliente manda só input).

## Convenções

- Código e ids em inglês; textos de interface e docs em português.
- Todo texto novo de interface passa por `Locale.t` (chave = texto em português), com en/es em `src/client/Locale/*.luau`; `tests/client/menu` falha se faltar tradução.
- Toda regra nova da sim ganha teste em `tests/sim/`.
- DataStores com prefixo `HortiGang_` e versão (`HortiGang_profiles_v1`).
- Nunca commitar a API key (`.env` está no .gitignore).
