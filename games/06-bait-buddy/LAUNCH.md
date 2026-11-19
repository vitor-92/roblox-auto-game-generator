# Bait Buddy — material de lançamento

Preparado em 2026-11-19 (M3.1). O que está aqui serve para a página do jogo no Creator Hub; subir e publicar é com o usuário.

## Título

- Inglês (base): **Bait Buddy 🎣 Your Friend Is the Bait!**
- Português: **Bait Buddy 🎣 Seu Amigo É a Isca!**
- Espanhol: **Bait Buddy 🎣 ¡Tu Amigo Es la Carnada!**

## Descrição

**Inglês**

> One of you is the BAIT. The other holds the ROD.
> 🐟 Swim in front of a fish and grab it the moment it opens its mouth.
> 🎣 Reel in rhythm: hold too long and the line snaps!
> 🦈 Dodge sharks on the Reef and in the Abyss, and tickle your way out if a giant swallows you.
> 📖 Fill a codex of 72 entries (giant and shiny fish included) and earn pearls.
> 🐠 Show off your best catches in your aquarium, decorate it and collect likes.
> 👑 Land the biggest fish of the week and become King of the spot!
> No friend online? A robot buddy fishes with you until someone joins.

**Português**

> Um de vocês é a ISCA. O outro segura a VARA.
> 🐟 Nade na frente de um peixe e agarre no instante em que ele abre a boca.
> 🎣 Recolha no ritmo: segurar demais arrebenta a linha!
> 🦈 Fuja dos tubarões no Recife e no Abismo, e faça cócegas para sair se um gigante te engolir.
> 📖 Complete um códex de 72 registros (com peixes gigantes e brilhantes) e ganhe pérolas.
> 🐠 Exiba suas melhores pescas no seu aquário, decore e ganhe curtidas.
> 👑 Pesque o maior peixe da semana e vire o Rei do ponto!
> Sem amigo online? Um robô pesca com você até alguém entrar.

**Espanhol**

> Uno de ustedes es la CARNADA. El otro sostiene la CAÑA.
> 🐟 Nada frente a un pez y agárralo justo cuando abre la boca.
> 🎣 Recoge con ritmo: ¡si aguantas demasiado, la línea se rompe!
> 🦈 Esquiva tiburones en el Arrecife y el Abismo, y haz cosquillas para salir si un gigante te traga.
> 📖 Completa un códice de 72 registros (con peces gigantes y brillantes) y gana perlas.
> 🐠 Muestra tus mejores capturas en tu acuario, decóralo y recibe likes.
> 👑 ¡Pesca el pez más grande de la semana y conviértete en el Rey del lugar!
> ¿Sin amigos en línea? Un robot pesca contigo hasta que alguien entre.

## Ícone (proposta; 512 x 512)

A promessa da ficha em uma imagem: um avatar Roblox de boia vermelha e snorkel pendurado numa linha, a um palmo da boca aberta de um peixe de blocos do tamanho de um ônibus (com dentes), e no alto, no píer, o amigo segurando a vara com cara de pânico. Fundo azul de água, texto curto opcional "BE THE BAIT!". O estilo do jogo (blocos de plástico, peixes com olho quadrado) deve aparecer no ícone. Não temos ferramenta de arte no repositório: precisa ser montado no Studio (posando dois avatares e um peixe XL) ou feito por um artista ou por IA a partir desta descrição.

## Miniaturas (capturas do Studio, 1690 x 720)

Em `assets/thumbnails/`:

1. `1-island.jpg`: a ilha e o píer com os três pontos e as placas do rei.
2. `2-fishing.jpg`: a pescaria vista de lado, com o avatar segurando a vara e os peixes de blocos.
3. `3-aquarium-hall.jpg`: o prédio dos aquários com um peixe brilhante no tanque.
4. `4-shop.jpg`: a loja com trajes, linhas e molduras.

O Roblox recomenda 1920 x 1080; estas servem para o teste. Para o anúncio, refazer no tamanho certo e com dois jogadores reais na dupla.

## Lista de lançamento (usuário)

1. ~~Criar os 15 produtos de desenvolvedor~~: feito em 2026-11-19 pela Open Cloud (`scripts/create-products.ps1`).
2. ~~Subir ícone e miniaturas, título e descrição nas três línguas~~: feito em 2026-11-19 (`scripts/game-page.ps1`, artes em `assets/art/`).
3. Preencher o questionário de maturidade (o jogo não tem violência, sangue, nem conversa por voz).
4. ~~Publicar ao vivo~~ (versão 23, 2026-11-19). Deixar público depois do questionário: `./scripts/game-page.ps1 06-bait-buddy -Public -SkipImages` ou o botão no Creator Hub.
5. Jogar em dois celulares (dupla real): conferir o botão de entrar na dupla, a câmera, o tamanho dos botões e a latência.
6. Anúncio de teto baixo com aprovação (gasta Robux; decisão do usuário).
7. Depois de 14 dias e 200 sessões: rodar `/cycle 06-bait-buddy data` para comparar com a tabela de critérios do `portfolio/PLAN.md`.
