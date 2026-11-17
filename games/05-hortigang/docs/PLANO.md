# HortiGang no Roblox — plano de conversão

Origem: `C:\Users\vitor\projects\mobish\repositories\mobishgames` (web/Android: TypeScript, Three.js, Node).
Destino: este repositório (Luau, Rojo). Universo `10776791858`, place inicial `80997526112918`.

## Objetivo

O mesmo jogo no Roblox: brawler 3v3 com os 13 personagens e kits, os 7 modos com mapas próprios, bots,
eventos de caos, progressão (tokens por personagem, níveis 1–30, Sementes Mágicas, caixotes), skins e loja,
ranqueada com temporadas e ranking geral, tutorial, emotes, controles de PC e celular.

## Arquitetura

```
src/shared/Sim/      simulação pura (port 1:1 de packages/sim): determinística, 2D, sem APIs do Roblox
src/server/          salas autoritativas (port de room.ts/lobby.ts), perfis no DataStore, loja, ranqueada, caixotes
src/client/          render (Scene3 = mini Three.js sobre Parts), modelos, cenário, efeitos, HUD, menus, input
tests/               testes da sim no Lune (port dos testes Vitest) + benches de bots
scripts/cloud.mjs    build (rojo) + publicação e execução de Luau na nuvem (Open Cloud)
```

- **Mesmo modelo do original:** o servidor roda a sim a 30 ticks/s; o cliente manda só input (30/s) e recebe
  snapshots (15/s) com eventos e diffs dos heróis; desenha os outros interpolando e prevê o próprio movimento
  (`predict`). Os personagens padrão do Roblox ficam desligados (`CharacterAutoLoads = false`); a câmera é a
  top-down inclinada do original.
- **Sim em namespace:** cada módulo é `return function(S) ... end` e chama os outros por `S.` — resolve os
  imports circulares do TS e roda igual no Roblox e no Lune. Regras em [PORTING.md](PORTING.md).
- **Escala:** 1 unidade da sim = 3 studs (`Render/Coords.luau`).
- **Modelos:** montados em código como no original. `Scene3` imita a API do Three.js (grupos, posição,
  rotação Euler XYZ, escala, `part(geometria, cor)`), então os 13 modelos, unidades, criaturas e 39 skins
  são portados quase linha a linha. Cone/tronco/toro viram pilhas e anéis de cilindros.

## O que muda por ser Roblox

| Web/Android | Roblox |
|---|---|
| Login Firebase (Google/e-mail) e nome único | Conta Roblox; o nome na partida é o DisplayName (já moderado pelo Roblox) |
| Postgres (perfis, partidas) | DataStore `HortiGang_profiles_v1` (UpdateAsync atômico), partidas no log |
| Ranking geral (SQL) | OrderedDataStore por temporada |
| Stripe / Play Billing (Sementes Mágicas) | Developer Products em Robux (ProcessReceipt idempotente) |
| Salas por WebSocket, código de 5 letras, link de convite | Salas dentro do servidor Roblox; código de sala no mesmo servidor + convite de amigos do Roblox |
| Treino rodando no navegador | Treino roda no servidor (sala só com bots); mesmo código das salas online |
| Áudio sintetizado com Web Audio | Sons do Roblox (fase 6) |
| Atualização do app/PWA | Publicação do place (versões do Roblox) |

## Fases

1. **Fundação** ✅ — Rojo, Lune, publicação via Open Cloud, core da sim (RNG idêntico ao TS), harness de testes, Scene3.
2. **Sim** ✅ — todos os módulos e testes portados (271 testes no Lune). Bots com paridade bit a bit com o TS
   (usando a mesma trigonometria); benches por modo com durações iguais às do original.
3. **Servidor** ✅ — salas, bots, reconexão, troca de time, emotes, reinício, matchmaking por modo/nível, partida
   rápida, salas privadas, treino e tutorial no servidor, ranqueada (espera, pontos, temporada), caixotes, perfis
   no DataStore, loja, níveis, skins, ranking (OrderedDataStore), pacotes em Robux. Testado headless
   (`tests/server/scenarios`): os 7 modos até o fim, mensagens válidas para remotes do Roblox.
4. **Cliente: partida** ✅ — render, 13 modelos + unidades + criaturas + 39 skins, cenário dos 7 mapas, projéteis,
   zonas, efeitos, objetivos, caos, câmera e tremor, PC e toque, previsão de movimento e de tiro, HUD, emotes,
   pausa, fim de partida, caixote, tutorial. Testado headless (`tests/client/game`): os 7 modos até o fim.
5. **Cliente: menus** ✅ — Início, Modos, Personagens, Loja, Ranking, Jogar com amigos, Configurações
   (`tests/client/menu` abre todas as telas e clica todos os botões).
6. **Polimento** — sons e músicas renderizados do original (`tools/audio`), falta subir (escopo da API key);
   Developer Products a criar; ícone e thumbnails; conferir visual e desempenho no Studio/celular.
7. **Publicação** — versão publicada no place (universo ainda privado).

## Pendências que dependem do dono

- API key sem os escopos `asset:write` (subir os sons: `node tools/audio/upload.mjs`),
  `universe.place.luau-execution-session:write` (testes na nuvem), `developer-product:write` e `universe:write`
  (produtos em Robux, descrição). Ou criar os 4 Developer Products à mão no Creator Hub (Monetização > Produtos
  de desenvolvedor) com o número de sementes no nome — `100 Sementes Mágicas` (80 Robux), `500 Sementes Mágicas`
  (400), `1000 Sementes Mágicas` (800), `2000 Sementes Mágicas` (1600). O servidor acha os produtos pelo nome e usa
  o preço de lá, sem republicar (`src/server/Products.luau`).
- Abrir o jogo no Roblox (PC e celular) e conferir o visual: nada foi visto renderizado ainda (sem Studio aqui).
- Deixar o universo público quando estiver bom.

## Verificação

- `lune run tests/run` — testes da sim; `lune run tests/syntax` — compila todo o Luau; `selene src`.
- `node scripts/cloud.mjs publish saved` — build e envio do place.
- `node scripts/cloud.mjs exec <arquivo.luau>` — roda Luau num servidor do place na nuvem (precisa do escopo
  `universe.place.luau-execution-session:write` na API key).
