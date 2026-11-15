# Daily Tower — estado

Marco atual: M1 em andamento. Plano em `PLAN.md`.

## Tarefas

- [x] M1: `TowerGenerator` (semente do dia para lista de segmentos e tema). Catálogo em `SegmentCatalog` com 10 tipos e 6 temas; um ano de torres testado em Lune
- [x] M1: layouts puros dos 10 tipos de segmento (`SegmentLayouts`) com validação de alcance pela física padrão do personagem; 200 sementes por tipo e dificuldade testadas em Lune
- [x] M1: `SegmentBuilder` no servidor: layouts viram peças com tema; móvel e esteira por `AssemblyLinearVelocity`, plataforma que some ao toque, barra giratória e laser intermitente com tag `Hazard`, tudo num único Heartbeat
- [ ] M1: `TowerService` monta a torre do dia
- [ ] M1: checkpoints e cronômetro no servidor
- [ ] M1: HUD mínimo da corrida

## Experimentos

Nenhum.

## Métricas

Sem dados; jogo ainda não publicado ao vivo.

## Bugs

Nenhum registrado.

## Não verificado no Studio

- Alcance dos layouts é um modelo conservador (WalkSpeed 16, JumpHeight 7.2); falta confirmar no Studio que os saltos mais difíceis são justos.
- Spinner e lasers dependem de tempo, não cobertos pelo teste de alcance.
- `SegmentBuilder` nunca rodou: se o personagem acompanha plataforma móvel ancorada via `AssemblyLinearVelocity`, se a esteira empurra, se o toque na plataforma que some dispara.
