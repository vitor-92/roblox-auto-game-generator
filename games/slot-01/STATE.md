# Meteor Rush — estado

Marco atual: M1 com código completo, aguardando validação no Studio (critério: o ciclo minerar, vender, melhorar se repete com diversão por 10 minutos). M2 em seguida. Plano em `PLAN.md`.

## Tarefas

- [x] M1: tabelas de configuração em `Config` (equipamentos com curva de valor e custo, meteoros por zona, mineração, ritmo de queda) e regras puras em `MeteorRules` (valor e custo por nível, recompensa cooperativa, mochila, venda, intervalo de queda), testadas em Lune. Primeira melhoria em 3 meteoros de rocha
- [x] M1: `MeteorService`: mapa básico (chão, base, spawn), meteoros caindo em anel ao redor da base com ritmo pelo número de jogadores (máx. 12), vida e dano por jogador (só a vida de fato removida conta), recompensa cooperativa ao quebrar (minério na mochila até a capacidade, aviso de mochila cheia), sumiço após 45 s. `Main` liga `PlayerData` e `Metrics`
- [x] M1: mineração, mochila, venda e melhorias (`MiningService` + `MineInput` no cliente): segurar clique ou toque no meteoro repete o golpe; servidor confere alcance (a partir da superfície), ritmo (80% do intervalo do cliente) e dano da picareta; pisar na base vende tudo; remote `Upgrade` compra nível de qualquer equipamento (regra pura `MeteorRules.upgrade`); botas mudam a velocidade; remote `Stats` mantém o cliente atualizado
- [x] M1: três níveis de picareta: coberto pelas 15 do `Config` e pelo remote `Upgrade`; falta só a interface de compra (entra com o HUD)
- [x] M1: HUD (`Hud`): moedas e mochila (com aviso de cheia) abaixo da barra do Roblox, janela de melhorias com nível, efeito e preço dos 4 equipamentos, círculo no chão onde o meteoro vai cair, barra de vida sobre o meteoro. Corrigido: só quem dava o golpe final recebia a atualização da mochila; agora todos os premiados recebem
- [x] M2: simulação de economia (`EconomySim` + `lune run tools/economy-sim/meteorrush`). Primeira versão da curva dava renascimento em 9,6 min (meta 45-60); reajustada (custo das melhorias cresce 1,7-1,8x por nível, minério das zonas 2-5 a ~35% do preço original) para ~55 min, zonas abrindo aos ~3/15/39 min, primeira melhoria em ~30 s. Spec `MeteorRushEconomy` trava a meta
- [x] Primeiro teste no Studio (2026-11-16, usuário): meteoros caem, mas o jogador "não tem item nem como ganhar moeda" — mineração por clique era invisível. Corrigido: picareta (`Tool` via `StarterPack`), com ela um toque minera o meteoro mais próximo no alcance e segue para o próximo; clique no meteoro equipa a picareta; aviso do motivo quando não dá (longe, ainda caindo); balanço da picareta e flash no golpe; toast "+N ore"; placa "SELL ORE HERE" e base azul; linha de dica no HUD (regra pura `MeteorRules.hint`, testada)
- [x] Segundo teste no Studio (2026-11-16, usuário): moedas e melhorias funcionam; clicar no meteoro não minerava (só clicando no chão logo abaixo). Causa: `ViewportPointToRay` com coordenada de tela, raio deslocado pela barra do topo; trocado por `ScreenPointToRay`. Usuário não via a picareta: agora entra já equipada a cada spawn (sem `StarterPack`). Visual por nível (`Config.pickaxeLooks`: Stone, Copper, Iron, Gold, Crystal, Void, Nebula com brilho; cabeça cresce 6% por nível), aviso "New pickaxe" ao trocar de visual, nome do visual no card de melhoria
- [ ] M2: cinco zonas no mapa (anéis em `Config.zones`, meteoros por zona, picareta mínima para minerar em cada uma)
- [ ] M2: relíquias e álbum (60 relíquias, 5 raridades, bônus permanente pequeno, probabilidade visível)
- [ ] M2: renascimento (Poeira Estelar, multiplicador permanente) ao atingir picareta 12

## Experimentos

Nenhum.

## Métricas

Sem dados; jogo ainda não publicado ao vivo.

## Bugs

Nenhum registrado.

## Não verificado no Studio

- Queda dos meteoros confirmada no Studio. Ainda não vistos rodando: picareta na mão (Grip e solda da cabeça), mineração, recompensa, venda na base, melhorias, HUD e dicas.
- Publish saved de 2026-11-16 falhou com `409 Server is busy` (4 tentativas), provavelmente com o place aberto no Studio; repetir no próximo ciclo.
