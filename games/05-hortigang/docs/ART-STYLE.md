# Estilo de arte dos heróis: "brinquedo de blocos"

Guia para remodelar os heróis no estilo da arte nova (anúncios em `assets/ads/final/*.png` e capas em `assets/store/thumb-*.png`).
Piloto feito em 2026-11-17 com **Cenoura Sniper** (`src/client/Models/carrot-sniper.luau`) e **Brócolis Tanque** (`src/client/Models/broccoli-tank.luau`) e as skins deles. Use os dois como exemplo vivo: tudo o que está aqui foi construído e conferido no Studio.

Os modelos continuam sendo código sobre o Scene3 (`src/client/Render/Scene3.luau`, um mini Three.js sobre Parts). Nada de malhas, texturas ou decals.

## 1. O que é o estilo

- Personagem de brinquedo feito de blocos: **cabeça grande com a forma do vegetal**, corpo curto e quadrado, braços e pernas grossos de caixa, mãos em cubo, botas pesadas.
- **Cores chapadas e saturadas**, em blocos grandes; duas ou três cores por personagem mais o couro/metal do equipamento.
- Rosto simples e expressivo: olhos de caixa com pupila preta e brilho, sobrancelhas grossas bravas, boca de sorriso de canto ou boca aberta.
- Equipamento grande e legível (arma, escudo, cinto, óculos), que identifica o herói de longe.
- A câmera do jogo é alta e longe (offset (0, 23, 14) × 3 studs, FOV 40: uns 59° de cima). **Silhueta e manchas de cor valem mais que detalhe.** Um detalhe menor que ~0,05 unidade some no jogo; não gaste Parts nele.

Formas: prefira `G.box`. Esfera só onde o vegetal é redondo de verdade (floretes do brócolis, tomate). Cilindro só para canos, lentes e coisas de máquina. Cone, toro e cilindro afunilado viram várias Parts (ver orçamento) e quase nunca são necessários.

## 2. Proporções

Unidades do modelo (o jogo desenha 1 unidade = 3 studs). Pés (sola) em y = 0, frente para +Z, centro do corpo em x = z = 0.

| Medida | Herói pequeno/médio (cenoura) | Tanque (brócolis) | Regra |
|---|---|---|---|
| Quadril (sola → pivô da perna) | 0,62 | 0,62 | 0,55–0,65 |
| Perna (largura × profundidade) | 0,24 | 0,36 | ~0,37–0,5 da largura do peito |
| Bota (L × A × C) | 0,30 × 0,22 × 0,40 | 0,44 × 0,26 × 0,56 | largura 1,2× a perna, comprimento 1,6×, ponta 12% para a frente |
| Tronco (L × A × P) | 0,64 × 0,52 × 0,44 | barriga 0,90 × 0,32 + peito 1,12 × 0,60 × 0,72 | curto: 0,5–0,9 de altura |
| Braço (espessura) | 0,16–0,17 (dois segmentos) | 0,30 | ~1/4 da largura do peito |
| Mão (cubo) | 0,17 | 0,42 | 1,05–1,4× a espessura do braço |
| Bloco da cabeça (L × A × P) | 0,80 × 0,88 (com queixo 0,66) | rosto 0,74 × 0,70 × 0,62 | mais larga que o peito no herói pequeno |
| Topo da cabeça (sem folhas) | 2,00 | ~2,35 (rosto) | — |
| Topo total (folhas / floretes) | ~2,6 | ~3,5 | igual ao modelo antigo ±0,2 |
| Largura total (sem arma/escudo) | ~1,1 | ~2,2 | parecida com o modelo antigo (raio da sim 0,55 e 0,8) |

- **Cabeça = 40–45% da altura até o topo da cabeça** (cenoura: 0,88 de 2,0 = 44%). Com o topo vegetal (folhas, floretes, caule), a cabeça passa de 50% da altura total; isso é desejado: é o que lê como "vegetal" de cima.
- Corpo baixo e largo: pernas ~30% da altura até o topo da cabeça, tronco ~25%.
- Altura total e raio ficam parecidos com o modelo antigo (o raio da sim não muda). Meça antes e depois (seção 8).

## 3. Kit de peças (`src/client/Models/parts.luau`)

Funções novas (as antigas — `P.eye`, `P.brow`, `P.teeth`, `P.limb`, `P.boot`, `P.leg`, `P.dizzyStars`, `P.coilGeometry` — continuam iguais para os modelos ainda não convertidos). Todas viram para +Z e saem no tamanho pedido; o modelo só posiciona e colore. `P` chega como segundo argumento da fábrica do herói e como terceiro do `extras` das skins.

| Função | O que faz | Origem | Parts |
|---|---|---|---|
| `P.blockLimb(from, to, width, depth, color[, options])` | Caixa de um ponto a outro: braço em dois segmentos, alça diagonal no peito, hastes. `width` em X e `depth` em Z antes de girar, então uma alça desenhada no plano XY fica deitada no peito. | meio do segmento | 1 |
| `P.blockHand(size, color)` | Punho/luva em cubo. | centro | 1 |
| `P.blockBoot(w, h, len, color[, soleColor])` | Bota com sola em y = 0 e bico para +Z; `soleColor` põe uma faixa de sola mais escura. | sola | 1–2 |
| `P.blockLeg(hipHeight, width, color, bootColor[, opts])` | Grupo da perna com pivô no quadril; a sola cai em y = −hipHeight. `opts`: `name`, `depth`, `bootWidth`, `bootHeight`, `bootLength`, `soleColor`, `cuffColor` (joelheira). | quadril | 2–4 |
| `P.blockArm(length, thickness, color, handColor, handSize[, opts])` | Braço pendurado em −Y com punho em cubo; `opts.cuffColor` põe manopla/punho de luva. Devolve `group, hand`. Para o animate, gire o grupo (pivô no ombro). | ombro | 2–3 |
| `P.blockLeaf(width, length, color[, thickness])` | Folha de bloco afunilada apontando para +Y (tufo de folhas, cabinho, pena). | base | 2 |
| `P.faceKit(opts)` | Rosto para uma face plana: olhos de caixa com pupila e brilho, sobrancelhas, boca. `opts`: `width` (distância entre olhos, 0,34), `eye` (largura do olho, 0,17), `mood` (`"angry"` padrão ou `"happy"`), `mouth` (`"smirk"`, `"grin"`, `"open"`, `"none"`), `mouthY` (−0,22), `browTilt` (0,35), `look` (pupila puxada para o centro, 0,2). Nós com nome: `eye-left` (−X), `eye-right` (+X), `brow-left`, `brow` (a direita), `mouth`. | centro do rosto, na superfície (z = 0) | 8–11 |
| `P.goggles(opts)` | Faixa em volta de uma cabeça de caixa + óculos de aviador na testa. `opts`: `width`, `depth` (da cabeça), `band` (0,13), `lens` (0,22), `spacing` (0,36), `strapColor`, `frameColor`, `lensColor`, `tilt` (0,3). Devolve `headband, goggles` (nós `"headband"` e `"goggles"`) para as skins esconderem os óculos e manterem/recolorirem a faixa. | centro da cabeça na altura da faixa | 1 + 7 |
| `P.belt(width, depth, height, color[, opts])` | Cinto em volta de um corpo de caixa, com fivela e bolsinhas na frente. `opts`: `buckleColor`, `pouchColor`, `flapColor`, `pouches` (lista de x), `pouchSize` (0,16). | centro do cinto | 1 + 1 + 2 por bolsa |
| `P.shieldBadge(size, color, rimColor, emblemColor)` | Brasão de escudo (borda, preenchimento pontudo, folhinha). | centro | 6 |
| `P.leafShield(height, color, rimColor, veinColor)` | Escudo-folha grande: oval em degraus com borda escura e nervuras claras; largura 0,62 × altura. Nó `"shield"`. | centro | 16 |

Coisas de um herói só (floretes do brócolis, tufo da cenoura, arma) ficam no arquivo do herói. Se a mesma peça aparecer em dois heróis, mova para `parts.luau` como função nova; nunca mude o comportamento de uma função que outro modelo já usa.

## 4. Paleta e materiais

- Material: o padrão do Scene3 (SmoothPlastic). `{ neon = true }` só para brilho de efeito (luz, energia), nunca para cor de corpo. `{ glass = true }` deixa transparente e some de longe: lente de óculos é cor sólida clara.
- A luz do jogo escurece bastante as cores (o laranja `0xff8a1f` aparece quase marrom de lado). **Escolha cores mais claras e saturadas do que parecem certas no código.** No piloto o corpo da cenoura subiu de `0xd96a0a` para `0xf07818`, as folhas para `0x5cbf3a`/`0x93e04a` e os floretes para `0x4fa83a`/`0x3a8a2c`.
- Duas tonalidades por material: cor principal + uma mais escura para corpo/pernas ou partes de trás. Contraste forte entre corpo e equipamento (laranja × couro marrom × arma lima/azul; verde × placa azul × metal cinza).
- **Cada papel tem sua constante hex, com valor único no modelo.** As skins recolorem por valor (`G.recolor` troca toda Part daquela cor), então duas partes com o mesmo hex sempre mudam juntas. Exemplo: a luva da cenoura (`GLOVE 0x8d5a3b`) e as bolsinhas (`POUCH 0x9c6b43`) têm valores diferentes porque o agente secreto deixa as luvas brancas e as bolsas pretas.

Cores usadas no piloto (reaproveite para manter o elenco coerente):

| Papel | Hex |
|---|---|
| Contorno/pupila/sobrancelha | `0x1a1a1a` (`PALETTE.outline`) |
| Branco dos olhos, dentes | `0xffffff` |
| Língua | `0xe5737a` |
| Folha clara / folha | `0x93e04a` / `0x5cbf3a` |
| Couro: correia / faixa escura / bolsa | `0x6b4423` / `0x4a2f1f` / `0x9c6b43` |
| Luva / bota / sola | `0x8d5a3b` / `0x5d4037` / `0x3e2a22` |
| Metal claro (ombreira, manopla) / armação | `0xa3afbf` / `0x9aa5b1` |
| Metal escuro (cabo, mira) | `0x3a3f45` |
| Placa azul / brasão / borda prata | `0x4a6cd4` / `0x2f4fb5` / `0xdfe6f0` |
| Arma: corpo lima / cano azul / bocal laranja | `0x8bd13a` / `0x3d8bff` (`PALETTE.teamBlue`) / `0xf57c00` |
| Lente | `0x4fc3f7` |
| Dourado (fivela) | `0xd9a441` |

Atualize também `DEBRIS` em `src/client/Models/init.luau` (cores dos pedaços quando o herói apanha) com as cores novas.

## 5. Rostos

- O rosto fica numa **face plana da cabeça** virada para +Z: `P.faceKit` posicionado em `(0, y, frente da cabeça)`.
- Olho com ~22–25% da largura da cabeça (0,17–0,20) e olhos a 0,34–0,36 um do outro. Sobrancelha bravas (`mood = "angry"`) é o padrão do elenco; `"happy"` para curandeiros/simpáticos.
- Boca: `"smirk"` (sniper, ninja), `"open"` (tanque, bruto, gritando), `"grin"` (dentes).
- **O rosto tem que aparecer da câmera do jogo.** Ela olha de cima (~59°): qualquer coisa acima e à frente do rosto o cobre. Regra: a partir dos olhos, a linha que sobe 1,64 unidade para cada unidade à frente tem que ficar livre. No brócolis a copa foi recuada (`crown` em z = −0,22) e o bloco do rosto avançado (z = +0,12) por isso. Chapéus, franjas e topetes vão para cima e para trás.
- Skins que tapam um olho escondem `eye-right`/`brow` (o tapa-olho do pirata) em vez de pintar por cima.

## 6. Equipamento

- Grande e de bloco: a arma da cenoura tem corpo 0,20 × 0,26 × 0,56, cano de raio 0,085 e vai até z ≈ 1,67 (a antiga ia até 1,92; o cano comprido é parte da identidade do sniper, então ficou longo).
- Arma em um grupo `"weapon"` dentro do `"torso"`, na altura do peito (~0,8–1,0), do lado +X, apontando para +Z; as mãos ficam nas empunhaduras (`P.blockLimb` do ombro ao cotovelo e do cotovelo à mão). O tiro não sai do modelo (`ProjectileRenderer` usa altura fixa 0,8), então o cano é só visual, mas deve apontar para a frente.
- Escudo no braço que não ataca (o brócolis arremessa com o direito; o escudo vai no `arm-left`), virado para a frente e um pouco para fora, para aparecer de cima.
- Arnês/cinto/alças do herói ganham nomes quando uma skin pode querer escondê-los (`"bandolier"` some no agente secreto).

## 7. O que não pode mudar (contrato do rig)

1. **Nome da raiz = id do herói** (`G.group("carrot-sniper")`): `applySkin` em `init.luau` só aplica a skin se `model.root.name == def.character`.
2. **Nós com nome**: todo nó usado pelo `animate`, pelas skins (`rig.node(...)`, listas `hide`) e por qualquer código fora do modelo continua existindo com o mesmo sentido. Liste-os no cabeçalho do arquivo do herói. Pode **acrescentar** nós (a cenoura ganhou `head`, `goggles`, `headband`, `bandolier`, `leaves`; o brócolis ganhou `shield`). Hoje nenhum código fora de `Models/` procura nós por nome (conferido com `grep getObjectByName`).
3. **Constantes de cor**: as skins recolorem pelo valor. Se mudar o valor de uma constante ou criar uma nova, atualize as constantes no topo de `Skins/<herói>.luau` **na mesma mudança** e confira cada skin no Studio.
4. **Animação**: o `animate(state)` continua com o mesmo comportamento (pulo, passo, coice da arma, arremesso). Ele mexe em `body`, `torso`, pernas, braços e grupos de detalhe; escale o `torso` a partir da origem dele.
5. **Pegada**: pés em y = 0, frente +Z, altura e largura parecidas com o antigo (seção 2).
6. Skins: o cabeçalho de `Skins/<herói>.luau` descreve a geometria que os `extras` usam (onde fica a frente da cabeça, a altura do rosto, etc.). Ao mudar a geometria, refaça os `extras` no estilo novo (caixas em vez de esferas e toros sempre que possível) e atualize esse cabeçalho.

## 8. Orçamento de Parts (mobile)

- **Até ~220 Parts por modelo base e por skin.** O alvo do estilo é bem menos: o piloto ficou em cenoura 66 (skins 66–84) e brócolis 65 (skins 75–99); antes eram 59 (59–84) e 43 (53–81).
- Cada peça de geometria é uma Part: caixa e esfera = 1, cilindro reto = 1, cilindro afunilado = 2–3, cone = 2–3, toro = 4–9, `G.merge` = soma das peças. Nós escondidos por skin continuam contando (são criados e estacionados).
- `lune run tests/client/models` imprime as Parts de cada herói e skin; `lune run tests/client/perf` mede no jogo.

## 9. Ciclo de preview no Studio

O Studio precisa estar aberto em modo Edit com `build/05-hortigang.rbxl` (feito por `rojo build`), conectado ao MCP `Roblox_Studio`. **Nunca salve o place, nunca aperte Play, nunca publique.**

1. Sirva `src/` por HTTP local: na pasta `games/05-hortigang/src`, `python -m http.server 34990 --bind 127.0.0.1`.
2. Copie os arquivos alterados para o Studio com `execute_luau` (datamodel `Edit`), um `ModuleScript.Source = HttpService:GetAsync("http://127.0.0.1:34990/client/Models/<arquivo>.luau?t=" .. os.clock())` para cada um (a cópia do Studio é um retrato do build; sem isso o preview mostra o código velho).
3. Monte o preview clonando a pasta `StarterPlayer.StarterPlayerScripts.Client` inteira para `ServerStorage.PreviewCode` (o `require` guarda cache por ModuleScript; o clone força módulos novos), `require` de `PreviewCode.Models` e `PreviewCode.Render.Scene3`, e para cada herói/skin: `Models.create(id, "blue", skin)`, `G.mount(model.root, workspace.HeroPreview, id)`, `model.animate(estado)`, `G.render(model.root, CFrame.new(x, 200, 0) * CFrame.Angles(0, math.pi, 0), 3)` (escala 3 = escala do jogo; girar π faz o herói olhar para −Z). Teste também um estado andando + atacando (`moving = true, attackAge = 0.1`).
4. Traga o Studio para a frente (ele só renderiza com a janela em primeiro plano), via PowerShell: `SetForegroundWindow` na janela `RobloxStudioBeta` cujo título contém `05-hortigang`.
5. `screen_capture` **passando `camera_position` e `look_at_position`** (mudar `workspace.CurrentCamera` por script não afeta a captura). Ângulos úteis, com o herói em (x, 200, 0):
   - frente, perto: câmera `(x, 207, -21)`, olhando `(x, 204.2, 0)`;
   - perfil: gire o herói `math.pi / 2` e use a mesma câmera;
   - câmera do jogo: com um chão marrom em y = 199,5, câmera `(0, 269, -42)` olhando `(0, 200, 0)` com `FieldOfView = 40` (metade da distância para ver de perto).
6. Limpe ao terminar: destrua `workspace.HeroPreview` e `ServerStorage.PreviewCode`.

Antes de fechar: `lune run tests/client/models`, `lune run tests/client/menu`, `lune run tests/client/game food-fight 20`, `lune run tests/syntax` e `selene src` sem falhas nem erros. Não rode `stylua src`; formate só arquivos que você criou.

## 10. Roteiro para converter um herói

1. Abra a arte do herói (anúncios e capas) e o modelo atual no preview; anote altura, largura, nós com nome usados pelo `animate` e pelas skins, e as cores que as skins recolorem.
2. Reescreva o modelo com o kit: pernas `P.blockLeg`, tronco de caixa, cabeça com a forma do vegetal em blocos, `P.faceKit`, braços `P.blockArm`/`P.blockLimb`, equipamento grande. Comente no topo o contrato do rig.
3. Ajuste as cores (mais claras do que parecem), uma constante por papel.
4. Refaça as skins: constantes, `recolor`, `hide`, `extras` na geometria nova; atualize o cabeçalho.
5. Preview de frente, perfil, andando/atacando e da câmera do jogo; confira se o rosto aparece de cima.
6. Valide (seção 9) e anote as Parts antes/depois.
