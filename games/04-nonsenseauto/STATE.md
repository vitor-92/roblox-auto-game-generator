# Nonsenseauto — estado

Status no portfólio: protótipo em construção (`building`), por decisão do usuário em 2026-11-17, até a revisão do conceito. Marco atual: **pré-lançamento** (fases 0 a 2 feitas, monetização em código, lançamento pendente). Plano em `docs/PLANO.md`; notas de desenvolvimento em `CLAUDE.md` desta pasta.

Trazido do repositório `nonsenseauto` em 2026-11-17 (o histórico git ficou no repositório original). Este jogo não usa a base compartilhada (`shared/`): tem `Net`, `PlayerData` e monetização próprios, e as próprias configurações de lint e formatação.

## Tarefas

- [x] Fase 0 e 1: mapa, 8 bases, esteira, cofre, vender, ganho offline, rebirth
- [x] Fase 2: 40 personagens originais, mutações, fusão, Índice, presentes, diário, missões, eventos, tutorial, PT e EN, placares
- [x] Fase 3 em código: passes, produtos, ProcessReceipt idempotente, pacote inicial, códigos, bônus de amigos, Premium e grupo
- [x] Chaves de DataStore de produção (`PlayerData_live1`, `TopEarned_live1`, `TopRebirths_live1`)
- [ ] Confirmar com o usuário o estado real do lançamento: está público? Os passes e produtos já foram criados e os ids colados em `Config/Monetization.luau`?
- [ ] Fase 4: música, ícone e miniaturas (há versões em `assets/thumbnails`), questionário de maturidade, publicar
- [ ] Tradução para espanhol (regra do portfólio: inglês, português e espanhol antes do lançamento); hoje só PT e EN em `src/shared/Locale.luau`
- [x] Métricas do portfólio (2026-11-17): `src/server/Metrics.luau` grava em `nonsenseauto_metrics_v1` no mesmo formato da base compartilhada (usa o `Core` de `shared/src/Metrics`, montado em `ServerStorage.MetricsCore`): sessões, segundos de sessão, jogadores do dia, novos, retorno D1 e D7, pico de simultâneos, Robux e compras (produtos pelo `CurrencySpent` do recibo, passes pelo preço do catálogo, mais um contador por item), erros de script. Campos novos no save: `firstDay` e `metricsDay`. Quem já tinha save entra como "legado": conta como jogador do dia, mas não como novo nem em D1 e D7. Nada é gravado a partir do Studio. `gameKey` definido; `./scripts/metrics.ps1 04-nonsenseauto` lê o store (vazio até o código ser publicado)
- [x] Código com as métricas no ar (2026-11-17, versão 23, publicada com autorização do usuário). Produção já tinha os commits de 16/11; a única mudança foi o código das métricas. Antes, a versão salva passou num teste em servidor real na nuvem (módulo `Metrics` carregado e `init` sem erro; `Monetization` carregado)
- Como publicar este jogo: **não** usar `scripts/publish.ps1` direto. O place de produção tem itens fora do Rojo (céu e efeitos de luz em `Lighting`, `SpawnLocation`, textura do Baseplate, configurações do `TextChatService`, `AvatarSettings`) que um build só do Rojo apagaria; não há `Assets.Characters`. Caminho: baixar o place de produção pelo Open Cloud (`asset-delivery-api/v1/assetId/<placeId>`, escopo `legacy-asset:manage`), `rojo build games/04-nonsenseauto -o build/04-nonsenseauto.rbxl`, `lune run games/04-nonsenseauto/tools/merge-prod.luau <prod.rbxl> build/04-nonsenseauto.rbxl <saída.rbxl>` (lista os scripts que mudam), publicar a saída como `saved`, testar, e só então `published` com o ok do usuário
- [ ] Conceito revisado em 2026-11-17 (`portfolio/ideas/nonsenseauto.md`), ainda só no papel: Máquina de Fusão que gera híbridos de duas criaturas diferentes (visual e nome misturados), Livro de Fusões, registro da primeira fusão do mundo, máquina de fusão em dupla no centro do mapa, sem o nível Colossal; na segunda revisão, Show de Aberrações com votação, produto de esfriar a máquina, Receitas do Dia e Grande Show. Nota às cegas 72,7 (protótipo). Construir só depois de o usuário decidir; começar por um protótipo da montagem dos híbridos, que é o maior risco
- [ ] Fase 5: live-ops (atualização semanal, eventos ao vivo)

## Experimentos

Nenhum.

## Métricas

Sem dados ainda: código das métricas no ar desde 2026-11-17 (versão 23). Conferir com `./scripts/metrics.ps1 04-nonsenseauto` depois das primeiras sessões.

## Bugs

- O servidor do jogo não inicia num arquivo local não publicado (como `04-nonsenseauto.rbxl` aberto no Studio): `src/server/PlayerData.luau` chama `DataStoreService:GetDataStore` no carregamento do módulo, que falha com "You must publish this place to the web to access DataStore."; `init.server.luau` para no segundo `require` e nada é montado (sem mapa, esteira, remotes). Correção possível (mudança de código do jogo, numa execução própria): abrir o store com `pcall` e, no Studio sem acesso, usar dados em memória sem salvar. Visto em 2026-12-04 pelo estudo de clipes.

## Clipes do TikTok (PilotBlox)

2026-12-04: cenas escritas em `pilotblox/showcase.luau` e `pilotblox/stage.server.luau` (versão 2, fora do Rojo). Nenhuma foi provada: o jogo não carrega no arquivo local aberto no Studio (ver Bugs), então todas as tomadas terminaram sem marcador. Provar de novo depois que o servidor iniciar no Studio.

- `secreto` (peso 3): o Absurdo Absoluto (Secreto, 0,1%) sai da esteira ao lado do jogador, que compra com E. Rolagem do próprio `Conveyor.debugSpawn` com os pesos de raridade na resposta "Secreto"; moedas como o handler `debug` do Studio.
- `colossal` (peso 3): dois Absurdos Gigantes nos pedestais 4 e 6, F funde em Colossal (`Plots` fuse, tamanho que o jogo tem em `Config/Mutations`).
- `fusao` (peso 2): dois Rei Bigorna normais, F funde em Gigante.
- `cosmica` (peso 2): `Events.start("CosmicStorm")` e um Lendário com mutação Cósmica (só existe durante a tempestade) na esteira, comprado com E.
- `cofre` (peso 1): base com 7 Lendários e Míticos, cofre com 600 s da renda dela, o jogador anda até o cofre e coleta.
- Fora: rebirth (o altar só abre um painel; o botão é clique, e o painel cobriria a cena); corrida de compra com outro jogador (o teste tem um jogador só).

## Não verificado no Studio

- Nada foi rodado a partir deste repositório ainda. No repositório original o jogo era testado pelo MCP do Studio.
- O Studio usa os mesmos DataStores do jogo publicado: testes gravam no save real.
