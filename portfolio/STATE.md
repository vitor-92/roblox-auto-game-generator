# Estado do portfólio

## Foco atual

Base compartilhada. Em seguida: Daily Tower (slot-02) até M3, Meteor Rush (slot-01), Rocket Yard (slot-03).

## Base compartilhada

- [x] `Telemetry`
- [x] `Net`: remotes com validação de argumentos e limite de taxa (não exercitado no Studio; primeiro uso real será no Daily Tower)
- [x] `PlayerData`: perfil com trava de sessão, salvamento periódico e ao sair. Lógica pura (`PlayerData/Core`) testada em Lune; carregamento, trava e salvamento reais não exercitados no Studio
- [x] `PlayerData`: recibos de compra no perfil (`hasReceipt`, `addReceipt`, limite de 200) e `isPersistent`
- [x] `Monetization`: `ProcessReceipt` único e idempotente, cache de game passes, ofertas com contexto na telemetria. Produtos e passes com `id = 0` ficam como "não criados" até o humano criar no Creator Hub. Compras reais e de teste não exercitadas no Studio
- [x] `Flags`: grupos A/B por hash FNV-1a do `UserId`, pesos, `winner` e `active`, evento de exposição na telemetria, atributo `Flag_<nome>` para o cliente
- [ ] `Metrics`: agrega por dia, em DataStore, sessões, etapas de funil, compras e erros de script
- [ ] `scripts/metrics.ps1`: lê os agregados de um slot pelo Open Cloud
- [ ] `UIKit`: botões, janelas, loja e notificações para toque
- [ ] `DailyReward`
- [ ] `Leaderboard`
- [x] Testes em Lune: `lune run tests/run` (novos specs entram na lista de `tests/run.luau`)

## Aguardando humano

Nada no momento.


## Bugs

Nenhum registrado.

## Decisões

- 2026-11-14: três slots, orquestração pelo Claude Code no VSCode, sem backend externo. Métricas próprias agregadas em DataStore e lidas pelo Open Cloud.
