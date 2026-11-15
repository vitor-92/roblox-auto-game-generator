# Daily Tower — estado

Marco atual: M1 com código completo, aguardando validação no Studio (critério: subir a torre do começo ao fim). M2 em andamento. Plano em `PLAN.md`.

## Tarefas

- [x] M1: `TowerGenerator` (semente do dia para lista de segmentos e tema). Catálogo em `SegmentCatalog` com 10 tipos e 6 temas; um ano de torres testado em Lune
- [x] M1: layouts puros dos 10 tipos de segmento (`SegmentLayouts`) com validação de alcance pela física padrão do personagem; 200 sementes por tipo e dificuldade testadas em Lune
- [x] M1: `SegmentBuilder` no servidor: layouts viram peças com tema; móvel e esteira por `AssemblyLinearVelocity`, plataforma que some ao toque, barra giratória e laser intermitente com tag `Hazard`, tudo num único Heartbeat
- [x] M1: `TowerService` monta lobby com spawn, plataforma de largada, os 25 segmentos em escada (+Z e +X alternados, sem sobreposição em 60 dias testados), checkpoints com tag `Checkpoint`, topo com tag `Finish`, iluminação do tema; reconstrói à meia-noite UTC. `Main` liga `PlayerData` e `Metrics`
- [x] M1: checkpoints e cronômetro no servidor (`RaceService` + regras puras em `RaceRules`): largada na plataforma, checkpoints em ordem, chegada, volta ao checkpoint ao cair no vazio ou tocar perigo, melhor tempo do dia no perfil, corrida suspeita (velocidade impossível) não grava recorde. Estado enviado ao cliente pelo remote `RaceState`
- [x] M1: HUD mínimo da corrida: cronômetro local sincronizado pelo horário do servidor, checkpoint atual, melhor tempo do dia, avisos do servidor
- [x] M2: moedas (regras puras em `Rewards`, valores em `Config.coins`): 2 por segmento, pago uma vez por dia para não dar para farmar reiniciando; 25 por chegada, +50 na primeira do dia; contador no HUD pelo remote `Coins`. Bônus de sequência já previsto na regra, ainda com sequência 0
- [x] M2: ranking diário de tempo (`RankService`, board `dailytower_time_v1`, zera 00:00 UTC), só corridas limpas, placa no lobby com top 10 e tempo até a próxima torre
- [x] M2: `bestTime` podado para os últimos 14 dias a cada recorde (`RaceRules.pruneDays`)
- [x] M2: sequência de dias com torre concluída (regras do `DailyReward.Core`, estado em `towerStreak`), bônus de moedas até o dia 7, aviso e sequência no HUD. Corrigido: corrida suspeita não grava `bestTime`, e a próxima corrida limpa recebia de novo o bônus de primeira chegada; agora quem marca o dia é a sequência
- [ ] M2: mais 20 tipos de segmento (meta do plano: 30), cada um com layout validado em Lune. Lote 1 de 4 feito (15 tipos): `pillars`, `spiral`, `elevator`, `crumble`, `dropdown`, só com tipos de peça já existentes

## Experimentos

Nenhum.

## Métricas

Sem dados; jogo ainda não publicado ao vivo.

## Bugs

- Plataformas móveis, elevadores e barras giratórias são peças ancoradas com CFrame trocado no servidor a cada Heartbeat. O personagem é simulado no cliente e esse movimento replica em degraus: provável tremor, jogador escorregando ou sendo lançado em elevador descendo (o que também pode acionar a checagem de velocidade). Correção: animar em cada cliente a partir de `Workspace:GetServerTimeNow()` (servidor passa a usar o mesmo relógio) ou usar peças soltas com `AlignPosition`/`PrismaticConstraint`. Achado da revisão de 2026-11-15, não confirmado no Studio.
- Baixo: zerar `AssemblyLinearVelocity` no servidor ao teleportar não afeta o personagem, que é simulado no cliente; o jogador mantém a velocidade da queda. Aceitável por ora.

## Não verificado no Studio

- Alcance dos layouts é um modelo conservador (WalkSpeed 16, JumpHeight 7.2); falta confirmar no Studio que os saltos mais difíceis são justos.
- Spinner e lasers dependem de tempo, não cobertos pelo teste de alcance.
- `SegmentBuilder` nunca rodou: se o personagem acompanha plataforma móvel ancorada via `AssemblyLinearVelocity`, se a esteira empurra, se o toque na plataforma que some dispara.
- Elevador (`moving` vertical) depende de o personagem subir junto com plataforma ancorada; com dois elevadores seguidos, as fases são independentes e o jogador pode ter de esperar.
