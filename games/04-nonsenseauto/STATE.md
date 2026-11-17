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
- [ ] Publicar o código com as métricas. Não usar `scripts/publish.ps1` sem conferir antes: o jogo era sincronizado por `rojo serve` para dentro do place, e um place construído pelo Rojo substitui o place inteiro, apagando o que só existe lá (por exemplo modelos em `ReplicatedStorage.Assets.Characters`)
- [ ] Conceito revisado em 2026-11-17 (`portfolio/ideas/nonsenseauto.md`), ainda só no papel: Máquina de Fusão que gera híbridos de duas criaturas diferentes (visual e nome misturados), Livro de Fusões, registro da primeira fusão do mundo, máquina de fusão em dupla no centro do mapa, sem o nível Colossal; na segunda revisão, Show de Aberrações com votação, produto de esfriar a máquina, Receitas do Dia e Grande Show. Nota às cegas 72,7 (protótipo). Construir só depois de o usuário decidir; começar por um protótipo da montagem dos híbridos, que é o maior risco
- [ ] Fase 5: live-ops (atualização semanal, eventos ao vivo)

## Experimentos

Nenhum.

## Métricas

Sem dados ainda: as métricas começam a gravar quando o código de 2026-11-17 for publicado.

## Bugs

Nenhum registrado.

## Não verificado no Studio

- Nada foi rodado a partir deste repositório ainda. No repositório original o jogo era testado pelo MCP do Studio.
- O Studio usa os mesmos DataStores do jogo publicado: testes gravam no save real.
