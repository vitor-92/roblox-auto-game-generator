# Star Garden — estado

Fase: **ideias com o usuário**. Não escrever código até ele fechar o plano (`PLAN.md`). Ideias novas entram direto no `PLAN.md`.

## Histórico do slot

- Até 2026-11-16 o slot-01 era o Meteor Rush (simulador de mineração). Dois testes do usuário no Studio: meteoros caem, moedas e melhorias funcionam; corrigidos o clique no meteoro (`ScreenPointToRay`) e a picareta visível por nível. O usuário achou o jogo raso e o conceito foi trocado.
- O código do Meteor Rush continua em `src/` (meteoros, mineração, picareta, HUD, `EconomySim`) até o M1 do Star Garden substituí-lo. Reaproveitar: queda de meteoro com marcador de pouso (`MeteorService`), `UIKit`, `PlayerData`, `Telemetry`. O resto sai no M1.

## Tarefas

- [ ] Fechar as ideias com o usuário
- [ ] M1: terrenos, plantar, crescer, colher, vender, Loja de Sementes com renovação, chuva de meteoros com mutações (primeiro: regras puras e simulação de economia, testadas em Lune)

## Experimentos

Nenhum.

## Métricas

Sem dados.

## Bugs

Nenhum registrado.
