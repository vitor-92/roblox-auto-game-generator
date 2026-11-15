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
- [x] `Metrics`: agregados diários em `<game>_metrics_v1`, chave `<dia>/<shard>` (8 shards): sessões, minutos, DAU, novos, retorno D1/D7, pico de jogadores, Robux, contagem de cada evento de `Telemetry`, erros de script. Nada gravado a partir do Studio
- [x] `scripts/metrics.ps1 <slot> [-Days N]`: lê e soma os shards, calcula sessão média, D1, D7, Robux por jogador. Testado só com store vazio; leitura de dados reais ainda não exercitada
- [x] `UIKit` (em `shared/client`, `ReplicatedStorage.CommonClient`): tela com escala pelo tamanho do viewport, botão com alvo de toque mínimo, janela, card de loja, notificação e remote `Notify`. Aparência e toque não verificados no Studio nem em celular
- [x] `DailyReward`: recompensa automática ao carregar o perfil, sequência de dias, recorde, sequência perdida restaurável só no dia do retorno (produto "salvar sequência"), aviso pelo remote `Notify`
- [ ] `Leaderboard`
- [x] Testes em Lune: `lune run tests/run` (novos specs entram na lista de `tests/run.luau`)

## Aguardando humano

Nada no momento.


## Bugs

- `scripts/publish.ps1` falha de vez quando o Roblox responde `http 409: Save failed. Server is busy` (visto em 2026-11-15 nos 3 slots; segunda tentativa manual funcionou). Deve tentar de novo sozinho, com espera, antes de desistir.

## Decisões

- 2026-11-14: três slots, orquestração pelo Claude Code no VSCode, sem backend externo. Métricas próprias agregadas em DataStore e lidas pelo Open Cloud.
