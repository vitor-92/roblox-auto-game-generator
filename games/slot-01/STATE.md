# Meteor Rush — estado

Marco atual: M1 com código completo, aguardando validação no Studio (critério: o ciclo minerar, vender, melhorar se repete com diversão por 10 minutos). M2 em seguida. Plano em `PLAN.md`.

## Tarefas

- [x] M1: tabelas de configuração em `Config` (equipamentos com curva de valor e custo, meteoros por zona, mineração, ritmo de queda) e regras puras em `MeteorRules` (valor e custo por nível, recompensa cooperativa, mochila, venda, intervalo de queda), testadas em Lune. Primeira melhoria em 3 meteoros de rocha
- [x] M1: `MeteorService`: mapa básico (chão, base, spawn), meteoros caindo em anel ao redor da base com ritmo pelo número de jogadores (máx. 12), vida e dano por jogador (só a vida de fato removida conta), recompensa cooperativa ao quebrar (minério na mochila até a capacidade, aviso de mochila cheia), sumiço após 45 s. `Main` liga `PlayerData` e `Metrics`
- [x] M1: mineração, mochila, venda e melhorias (`MiningService` + `MineInput` no cliente): segurar clique ou toque no meteoro repete o golpe; servidor confere alcance (a partir da superfície), ritmo (80% do intervalo do cliente) e dano da picareta; pisar na base vende tudo; remote `Upgrade` compra nível de qualquer equipamento (regra pura `MeteorRules.upgrade`); botas mudam a velocidade; remote `Stats` mantém o cliente atualizado
- [x] M1: três níveis de picareta: coberto pelas 15 do `Config` e pelo remote `Upgrade`; falta só a interface de compra (entra com o HUD)
- [x] M1: HUD (`Hud`): moedas e mochila (com aviso de cheia) abaixo da barra do Roblox, janela de melhorias com nível, efeito e preço dos 4 equipamentos, círculo no chão onde o meteoro vai cair, barra de vida sobre o meteoro. Corrigido: só quem dava o golpe final recebia a atualização da mochila; agora todos os premiados recebem
- [ ] M2: cinco zonas com poder mínimo de picareta, relíquias e álbum, renascimento, simulação de economia (`tools/economy-sim`) validando 45-60 min até o primeiro renascimento

## Experimentos

Nenhum.

## Métricas

Sem dados; jogo ainda não publicado ao vivo.

## Bugs

Nenhum registrado.

## Não verificado no Studio

- Nada do Meteor Rush rodou no Roblox: queda, mapa, recompensa.
