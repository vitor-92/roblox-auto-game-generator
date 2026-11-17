# Nonsenseauto — estado

Marco atual: **pré-lançamento** (fases 0 a 2 feitas, monetização em código, lançamento pendente). Plano em `docs/PLANO.md`; notas de desenvolvimento em `CLAUDE.md` desta pasta.

Trazido do repositório `nonsenseauto` em 2026-11-17 (o histórico git ficou no repositório original). Este jogo não usa a base compartilhada (`shared/`): tem `Net`, `PlayerData` e monetização próprios, e as próprias configurações de lint e formatação.

## Tarefas

- [x] Fase 0 e 1: mapa, 8 bases, esteira, cofre, vender, ganho offline, rebirth
- [x] Fase 2: 40 personagens originais, mutações, fusão, Índice, presentes, diário, missões, eventos, tutorial, PT e EN, placares
- [x] Fase 3 em código: passes, produtos, ProcessReceipt idempotente, pacote inicial, códigos, bônus de amigos, Premium e grupo
- [x] Chaves de DataStore de produção (`PlayerData_live1`, `TopEarned_live1`, `TopRebirths_live1`)
- [ ] Confirmar com o usuário o estado real do lançamento: está público? Os passes e produtos já foram criados e os ids colados em `Config/Monetization.luau`?
- [ ] Fase 4: música, ícone e miniaturas (há versões em `assets/thumbnails`), questionário de maturidade, publicar
- [ ] Tradução para espanhol (regra do portfólio: inglês, português e espanhol antes do lançamento); hoje só PT e EN em `src/shared/Locale.luau`
- [ ] Métricas do portfólio: o jogo não grava em `<gameKey>_metrics_v1`, então a plataforma não mostra jogadores, retenção nem Robux. Ligar o módulo `Metrics` da base compartilhada (ou um equivalente) e definir `gameKey` em `portfolio/slots.json`
- [ ] Fase 5: live-ops (atualização semanal, eventos ao vivo)

## Experimentos

Nenhum.

## Métricas

Sem dados na plataforma (ver tarefa de métricas).

## Bugs

Nenhum registrado.

## Não verificado no Studio

- Nada foi rodado a partir deste repositório ainda. No repositório original o jogo era testado pelo MCP do Studio.
- O Studio usa os mesmos DataStores do jogo publicado: testes gravam no save real.
