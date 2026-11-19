# Bait Buddy — estado

## Foco atual

M1 pronto (2026-11-19). Universo privado 10777877918 (lugar 80068379150509) criado por `scripts/create-universe.ps1`; versões salvas 2 e 3 publicadas (3: brilhantes mais difíceis). Falta a versão ao vivo (`-VersionType published`), que o modo automático bloqueou para o Claude.

## Tarefas

- [x] Universo novo (privado) e ids em `portfolio/slots.json`.
- [x] Publicar o M1 como versão salva (versão 2).
- [ ] Publicar como versão ao vivo e jogar em dois celulares (dupla real, latência real).
- [x] Brilhantes mais difíceis (usuário, 2026-11-19): 4% dos peixes em vez de 8%, puxão 15% mais forte, 35% menos descanso entre arrancadas (`TUNING.shinyChance`, `shinyPull`, `shinyRest`); telemetria `fish_caught_shiny` e `fish_lost_shiny`. Com robôs, 30 minutos x 6 sementes: grande brilhante no Píer 0 de 7 (comum 100%), no Recife 70% (comum 78%). Versão salva 3. Não jogado por pessoa.
- [ ] M2: códex com forma comum, gigante e brilhante e raridade; pérolas por peixe pescado e por curtida; aquário de até 12 peixes com decoração, aberto a visitas (ficha de 2026-11-19); loja cosmética; placa do rei com o placar global; isca com a cabeça do avatar.
- [ ] Traduções PT e ES antes de abrir ao público.

## Bugs

Nenhum conhecido.

## Aguardando humano

- Publicar a versão ao vivo: `./scripts/publish.ps1 06-bait-buddy -VersionType published`.
