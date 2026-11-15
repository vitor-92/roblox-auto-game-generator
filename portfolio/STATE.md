# Estado do portfólio

## Foco atual

Base compartilhada. Em seguida: Daily Tower (slot-02) até M3, Meteor Rush (slot-01), Rocket Yard (slot-03).

## Base compartilhada

- [x] `Telemetry`
- [x] `Net`: remotes com validação de argumentos e limite de taxa (não exercitado no Studio; primeiro uso real será no Daily Tower)
- [ ] `PlayerData`: perfil com trava de sessão, salvamento periódico e ao sair
- [ ] `Monetization`: `ProcessReceipt` único e idempotente, cache de game passes
- [ ] `Flags`: grupos A/B por hash do `UserId`
- [ ] `Metrics`: agrega por dia, em DataStore, sessões, etapas de funil, compras e erros de script
- [ ] `scripts/metrics.ps1`: lê os agregados de um slot pelo Open Cloud
- [ ] `UIKit`: botões, janelas, loja e notificações para toque
- [ ] `DailyReward`
- [ ] `Leaderboard`
- [ ] Testes em Lune para os módulos sem dependência do Roblox

## Aguardando humano

- Adicionar à chave de API a permissão de leitura de DataStore nos três universes (necessária para `scripts/metrics.ps1`).
- Confiar e instalar Lune para rodar testes fora do Roblox: `rokit add lune-org/lune`.

## Bugs

Nenhum registrado.

## Decisões

- 2026-11-14: três slots, orquestração pelo Claude Code no VSCode, sem backend externo. Métricas próprias agregadas em DataStore e lidas pelo Open Cloud.
