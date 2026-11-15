# Meteor Rush — estado

Marco atual: M1 em andamento. Plano em `PLAN.md`.

## Tarefas

- [x] M1: tabelas de configuração em `Config` (equipamentos com curva de valor e custo, meteoros por zona, mineração, ritmo de queda) e regras puras em `MeteorRules` (valor e custo por nível, recompensa cooperativa, mochila, venda, intervalo de queda), testadas em Lune. Primeira melhoria em 3 meteoros de rocha
- [x] M1: `MeteorService`: mapa básico (chão, base, spawn), meteoros caindo em anel ao redor da base com ritmo pelo número de jogadores (máx. 12), vida e dano por jogador (só a vida de fato removida conta), recompensa cooperativa ao quebrar (minério na mochila até a capacidade, aviso de mochila cheia), sumiço após 45 s. `Main` liga `PlayerData` e `Metrics`
- [ ] M1: mineração, mochila e venda
- [ ] M1: três níveis de picareta
- [ ] M1: HUD mínimo e marcador de meteoro

## Experimentos

Nenhum.

## Métricas

Sem dados; jogo ainda não publicado ao vivo.

## Bugs

Nenhum registrado.

## Não verificado no Studio

- Nada do Meteor Rush rodou no Roblox: queda, mapa, recompensa.
