# Bait Buddy — estado

## Foco atual

M1 pronto (2026-11-19). Universo privado 10777877918 (lugar 80068379150509) criado por `scripts/create-universe.ps1`; versões salvas 2 a 7 publicadas (3: brilhantes mais difíceis; 4: códex e pérolas; 5: traduções PT e ES; 6: aquário; 7: decoração). Falta a versão ao vivo (`-VersionType published`), que o modo automático bloqueou para o Claude.

## Tarefas

- [x] Universo novo (privado) e ids em `portfolio/slots.json`.
- [x] Publicar o M1 como versão salva (versão 2).
- [ ] Publicar como versão ao vivo e jogar em dois celulares (dupla real, latência real).
- [x] Brilhantes mais difíceis (usuário, 2026-11-19): 4% dos peixes em vez de 8%, puxão 15% mais forte, 35% menos descanso entre arrancadas (`TUNING.shinyChance`, `shinyPull`, `shinyRest`); telemetria `fish_caught_shiny` e `fish_lost_shiny`. Com robôs, 30 minutos x 6 sementes: grande brilhante no Píer 0 de 7 (comum 100%), no Recife 70% (comum 78%). Versão salva 3. Não jogado por pessoa.
- [x] M2.1 códex e pérolas (2026-11-19): 72 registros (comum, gigante nos 5% mais pesados, brilhante), raridade de comum a lendário, pérolas por peixe pescado (1 a 15 pela raridade, +10 por registro novo), botão CODEX, peixe gigante 30% maior na água; telemetria `pearls_earned`, `codex_new_giant`, `codex_new_shiny`. Versão salva 4. Conferido no Studio depois (brilhante raro deu +14 pérolas e contou no códex); não jogado por pessoa.
- [x] M2.2 aquário (2026-11-19): `src/shared/Aquarium.luau` (puro, testado): até 12 registros expostos, cada registro novo entra sozinho enquanto há espaço e mostra a melhor variação; tocar numa espécie do códex põe ou tira; nota de beleza pela raridade; curtida uma vez por visitante por tanque por dia, +5 pérolas ao dono. Botão AQUARIUMS lista quem está no servidor e abre o tanque em 2D com os peixes nadando. Telemetria `aquarium_display`, `aquarium_visit`, `aquarium_like`. Conferido no Studio (tanque com 2 peixes, nota e curtidas); bug achado e corrigido: ids de usuário acima de 1 milhão eram recusados. Versão salva 6. Não conferido: curtida entre dois jogadores de verdade.
- [x] M2.3 decoração (2026-11-19): `src/shared/Decor.luau` (puro, testado): 3 fundos (60 a 150 pérolas) e 6 enfeites (25 a 250), até 6 à mostra, comprados uma vez e usados ou escondidos; peças exclusivas (Âncora Dourada, Coroa de Coral, Lanterna do Abismo) para quem tem as 8 espécies de um ponto; decoração soma na beleza. Botão DECOR no próprio tanque abre o catálogo. Telemetria `decor_buy` (com preço) e `decor_exclusive_<id>`. Conferido no Studio (compra recusada sem pérolas, alga comprada e desenhada, beleza +1). Versão salva 7.
- [ ] M2.3b tintas de peixe: escolher um peixe exposto e aplicar uma tinta (galáxia, ouro, neon), ganha com pérolas ou vendida na loja.
- [ ] M2.4 loja cosmética (produtos criados pelo usuário).
- [ ] M2.5 placa do rei com o placar global, isca com a cabeça do avatar, convites.
- [x] Traduções PT e ES (2026-11-19): todo texto do cliente vem de `src/shared/Strings.luau` (inglês, português, espanhol) pelo `CommonClient.Text`, com o idioma do `LocaleId`; nomes das espécies ficam em inglês. Conferido no Studio (inglês na tela, sem chave crua; português e espanhol formatados no Roblox). Versão salva 5. Não conferido: um jogador com o Roblox em português ou espanhol vendo a tela inteira, e o tamanho dos botões com texto mais longo.

## Bugs

Nenhum conhecido.

## Aguardando humano

- Publicar a versão ao vivo: `./scripts/publish.ps1 06-bait-buddy -VersionType published`.
