---
name: launch
description: Prepara e envia a página de um jogo do portfólio no Roblox - nome, descrição, traduções, ícone, miniaturas, produtos e questionário de maturidade - com os scripts do repositório, e deixa o jogo pronto para o usuário decidir abrir ao público. Use quando um jogo chegou ao marco de lançamento, quando o usuário pedir para montar ou atualizar a página, criar os produtos, responder o questionário ou lançar um jogo, ou via /launch <nn-nome>.
---

# Lançamento de um jogo

Monta a página do jogo e o que ela precisa para abrir. `$ARGUMENTS`: a pasta do jogo (`06-bait-buddy`) e, opcionalmente, a parte (`page`, `images`, `products`, `questionnaire`). Sem parte, faça todas na ordem abaixo, pulando as já prontas.

Tudo que vai para a página precisa ser verdade no jogo como ele está hoje. Página que promete o que o jogo não tem perde o jogador no primeiro minuto, e resposta errada no questionário pode tirar o jogo do ar.

## 1. Ler

1. `games/<nn-nome>/PLAN.md` e `STATE.md`, e o código que mostra o que o jogador faz e o que é vendido.
2. `games/<nn-nome>/page.json` e `products.json`, se já existem. Modelo pronto: `games/06-bait-buddy/`.
3. A memória `roblox-page-apis` (o que cada API aceita) e a seção "Commands" do `CLAUDE.md`.

## 2. Textos: `page.json`

- `name`: até 50 caracteres, com o gancho do ícone. Sem nome de outro jogo e sem lista de palavras-chave.
- `description`: até 1.000 caracteres. A primeira frase diz o que se faz no jogo; depois o que há de divertido, só o que existe no código. Sem links e sem pedir curtidas.
- `translations`: `pt` e `es` (e outras que o jogo tiver), com `name` e `description` nos mesmos limites, do jeito que um jogador daquela língua fala, não palavra por palavra.
- `icon` e `thumbnails`: arquivos em `games/<nn-nome>/assets/`, com `altText`.

## 3. Imagens

Ícone quadrado e miniaturas 16:9. Uma ideia clara por imagem: a ação central no ícone, legível a 150 px, sem texto. Sem pessoas reais, marcas ou personagens de terceiros. Mostre as imagens ao usuário antes de enviar: é a cara do jogo, e ele decide.

## 4. Produtos

`games/<nn-nome>/products.json` com o que o código vende (chave, nome, preço em Robux, descrição). `./scripts/create-products.ps1 <nn-nome>` cria pela Open Cloud, reaproveita os que já existem pelo nome e grava `products.ids.json`; copie os ids para a configuração de loja do jogo, rode build e testes, e publique versão salva.

## 5. Enviar a página

`./scripts/game-page.ps1 <nn-nome> [-SkipImages]` envia ícone e miniaturas pela Open Cloud e nome, descrição e traduções com o cookie. Sem `-Public`: a visibilidade é o último passo, e é do usuário.

## 6. Questionário de maturidade

1. `./scripts/questionnaire.ps1 <nn-nome> fetch` baixa as perguntas.
2. Responda pelo que o jogo contém hoje (violência, sustos, compras, sorteio pago, conversa livre). Na dúvida, a resposta mais cautelosa, e anote a dúvida para o usuário.
3. `preview` mostra a classificação que o Roblox daria. Confira se é a que o plano espera (todas as idades, Mínima ou Leve) antes de `submit`.

## 7. Conferir

- Lint, build e testes do jogo passam e a versão salva publicada é a que a página descreve.
- Abra a página do jogo e confira nome, descrição, imagens e traduções.
- `STATE.md` do jogo: o que foi enviado, com data, e o que falta. Commit.

## Limites

- Tornar o jogo público (`-Public`), publicar com `-VersionType published`, gastar Robux e anunciar são decisões do usuário, pedidas nesta conversa. Sem o pedido, pare antes e diga que está pronto.
- O cookie (`ROBLOX_COOKIE`) só é usado pelos scripts `game-page.ps1`, `questionnaire.ps1` e `create-universe.ps1`. Nunca imprima, registre ou use em outra coisa; produtos, imagens, publicação e métricas vão pela Open Cloud com `ROBLOX_API_KEY`.
- Não ler nem imprimir o `.env`.
- Erro 401 ou 403 da Open Cloud num universo novo: peça ao usuário para incluir o universo na chave. Erro 409 repetido ao publicar: o lugar está aberto no Studio.
- Jogos importados (04 e 05) seguem o `CLAUDE.md` da própria pasta.

## Relatório final

O que foi enviado e conferido, a classificação prevista, o que ficou sem conferir e o que falta o usuário decidir (imagens, abrir ao público, anúncios).
