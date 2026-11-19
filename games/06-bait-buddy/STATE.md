# Bait Buddy — estado

## Foco atual

M1 pronto (2026-11-19). Universo privado 10777877918 (lugar 80068379150509) criado por `scripts/create-universe.ps1`; versões salvas 2 a 4 publicadas (3: brilhantes mais difíceis; 4: códex e pérolas). Falta a versão ao vivo (`-VersionType published`), que o modo automático bloqueou para o Claude.

## Tarefas

- [x] Universo novo (privado) e ids em `portfolio/slots.json`.
- [x] Publicar o M1 como versão salva (versão 2).
- [ ] Publicar como versão ao vivo e jogar em dois celulares (dupla real, latência real).
- [x] Brilhantes mais difíceis (usuário, 2026-11-19): 4% dos peixes em vez de 8%, puxão 15% mais forte, 35% menos descanso entre arrancadas (`TUNING.shinyChance`, `shinyPull`, `shinyRest`); telemetria `fish_caught_shiny` e `fish_lost_shiny`. Com robôs, 30 minutos x 6 sementes: grande brilhante no Píer 0 de 7 (comum 100%), no Recife 70% (comum 78%). Versão salva 3. Não jogado por pessoa.
- [x] M2.1 códex e pérolas (2026-11-19): 72 registros (comum, gigante nos 5% mais pesados, brilhante), raridade de comum a lendário, pérolas por peixe pescado (1 a 15 pela raridade, +10 por registro novo), botão CODEX, peixe gigante 30% maior na água; telemetria `pearls_earned`, `codex_new_giant`, `codex_new_shiny`. Versão salva 4. Não verificado no Studio (sem Studio conectado) nem jogado.
- [ ] M2.2 aquário: até 12 peixes expostos, botão "Aquariums" para ver o tanque de quem está no servidor, curtida diária que dá pérolas, nota de beleza.
- [ ] M2.3 decoração com pérolas e peça exclusiva por ponto completo.
- [ ] M2.4 loja cosmética (produtos criados pelo usuário).
- [ ] M2.5 placa do rei com o placar global, isca com a cabeça do avatar, convites.
- [ ] Traduções PT e ES antes de abrir ao público.

## Bugs

Nenhum conhecido.

## Aguardando humano

- Publicar a versão ao vivo: `./scripts/publish.ps1 06-bait-buddy -VersionType published`.
