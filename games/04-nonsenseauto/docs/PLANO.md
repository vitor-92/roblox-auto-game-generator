# Plano do jogo — nonsenseauto (nome provisório)

Status: **aprovado; todas as decisões seguiram a recomendação** (esteira grátis como aquisição principal, sem roubo no lançamento, PT-BR + EN, sem "sorte" paga, arte procedural com troca futura por IA, 8 jogadores, monetização só depois de provar retenção).

## Andamento (2026-11-14)

| Fase | Status |
|---|---|
| 0 Fundação | Feito |
| 1 MVP jogável | Feito: mapa, 8 bases, esteira, cofre, vender, offline, rebirth, juice, schema v2 |
| 2 Conteúdo e retenção | Feito: 40 personagens (modelos procedurais), mutações, fusão, Índice, presentes, diário, missões, eventos, tutorial, PT/EN, placares |
| 3 Monetização | Código pronto (passes, produtos, ProcessReceipt idempotente, pacote inicial, códigos, bônus amigos/Premium/grupo). **Falta criar os passes/produtos no Roblox e colar os ids em `Config/Monetization.luau`** |
| 4 Lançamento | Pendente: trocar chaves de DataStore (descartar saves de teste), MaxPlayers = 8, música, ícone/thumbnails, questionário de maturidade, publicar, clipes |
| 5 Live-ops | Pendente |

Fora do lançamento por decisão: roubo, troca, anúncios recompensados (verificar elegibilidade antes), presentear passes.

---

## 1. Visão

Idle de coleção para Roblox com personagens absurdos e originais. O jogador monta uma base cheia de criaturas sem sentido que geram dinheiro sozinhas, disputa as raras que passam numa esteira no meio do mapa e reinicia (rebirth) para ficar mais forte.

**Pilares** (toda feature tem que servir pelo menos um):

1. **Dopamina constante.** Algo bom acontece a cada poucos segundos: número subindo, compra, personagem novo, evento.
2. **Sessões curtas, motivos para voltar.** De 3 a 15 minutos jogando ativamente, com ganho offline, presentes por tempo e recompensa diária.
3. **Clipável.** Momentos absurdos de 5 a 10 segundos que funcionam no TikTok e no Shorts: lendário aparecendo, fusão gigante, evento caótico.
4. **Monetização justa.** Nada de compra com prêmio aleatório. O jogador sempre sabe o que está comprando.
5. **Servidor manda.** Toda economia validada no servidor; o cliente só exibe.

**Público:** 8 a 16 anos, mobile primeiro (a maior parte do tráfego do Roblox), Brasil e mundo.

---

## 2. Loop principal

**A cada 10 segundos:** dinheiro sobe na base, o jogador coleta, compra algo e vê o número pular.

**A cada 1 a 3 minutos:** passa um personagem melhor na esteira. O jogador compra, ele anda até a base e ocupa um pedestal. A renda sobe.

**A cada 10 a 15 minutos:** evento de servidor (chuva dourada, hora do caos) e presente de tempo jogado.

**A cada sessão:** completar personagens no Índice, fundir 2 iguais num Gigante, chegar no próximo rebirth.

**A cada dia:** recompensa de login em sequência, missões diárias, coletar o ganho offline.

**A cada semana:** atualização com personagens novos, evento especial e códigos promocionais nas redes.

---

## 3. Mapa

- **Esteira do Caos (centro):** passarela onde os personagens surgem e andam devagar de uma ponta à outra. Quem comprar primeiro leva.
- **8 bases (em volta):** uma por jogador no servidor (servidor de 8 vagas). Cada base tem pedestais, um cofre de coleta e uma placa com o nome do dono.
- **Praça (spawn):** placares globais, loja, painel de códigos e o NPC do rebirth.
- Visual: cores saturadas, chão limpo e legível no celular, céu chamativo.

---

## 4. Sistemas

### 4.1 Personagens

- **Lançamento com cerca de 40 personagens originais:**

  | Raridade | Quantidade |
  |---|---|
  | Comum | 12 |
  | Raro | 10 |
  | Épico | 8 |
  | Lendário | 6 |
  | Mítico | 3 |
  | Secreto | 1 |

- **Cada personagem tem:** id, nome em PT e EN, raridade, preço base, renda por segundo, modelo 3D, animação idle e som característico.
- **Na base, cada um mostra:** nome, raridade (cor), renda por segundo e mutação, em um BillboardGui.
- **Os 12 atuais** (Pombo Contador, Capivara Turbo, Sofá Mafioso e outros) entram nessa lista e são rebalanceados.

### 4.2 Esteira (aquisição principal) **[DECISÃO 1]**

- Um personagem surge a cada 4 a 8 segundos, sorteado por peso de raridade. O sorteio é **gratuito**; o jogador paga com moeda do jogo só o personagem que está vendo.
- Ele anda pela esteira por cerca de 20 segundos. Para comprar, basta segurar o botão do ProximityPrompt. Se ninguém comprar, ele some no fim.
- **Lendário ou superior:** anúncio para o servidor inteiro ("UM LENDÁRIO APARECEU!"), som, luz e câmera tremendo. É o principal momento de clipe.
- A tabela de pesos depende do nível de rebirth: rebirths mais altos liberam raridades melhores na esteira.
- **Proteção contra frustração:** se a pessoa ficar muito tempo sem ver um Épico, o próximo sorteio favorece um Épico.
- **Recomendação:** a esteira vira o jeito principal de conseguir personagens. A loja em lista que existe hoje fica só no tutorial (os 3 primeiros comuns garantidos) e depois sai.

### 4.3 Base e pedestais

- Começa com 8 pedestais. Mais pedestais se compram com moeda do jogo (preço crescente) até 20, mais 5 por game pass e mais 1 por rebirth.
- Cada pedestal acumula dinheiro. O **cofre** na entrada da base coleta tudo de uma vez quando o jogador pisa nele: número grande, moedas voando e som.
- Para vender um personagem, basta segurar o prompt; o jogador recebe 50% do preço. Isso abre espaço para trocar por coisa melhor.
- Os personagens fazem uma animação idle por código (pulinho, girar, balançar): custa pouco e dá vida.

### 4.4 Mutações

Aplicadas no surgimento da esteira, com chance baixa, ou durante eventos:

| Mutação | Renda | Visual |
|---|---|---|
| Dourado | x2 | brilho dourado |
| Diamante | x3 | cristal azul |
| Arco-íris | x5 | cor ciclando e partículas |
| Cósmico | x10 | só em evento; aura de galáxia |

Mutações acumulam com a fusão (seção 4.5).

### 4.5 Fusão

- 2 cópias iguais com a mesma mutação viram 1 **Gigante**: tamanho x1.7, renda x3 e animação de fusão (explosão, flash, câmera tremendo). Feita pelo NPC Fusionador ou por um botão no pedestal.
- 2 Gigantes viram 1 **Colossal**: tamanho x2.5, renda x9. (Mudado de 3 para 2 cópias em 2026-11-16: 3 era lento e ocupava pedestais demais.)
- É determinística (sem sorte envolvida) e muito clipável.

### 4.6 Índice (coleção)

- Painel com todos os personagens e mutações. Os ainda não descobertos aparecem como silhueta "???".
- **Recompensas:** completar todos os Comuns dá +5% de renda permanente, e assim por diante por raridade; completar uma mutação inteira dá um título.
- O Índice não reseta no rebirth.

### 4.7 Rebirth (prestígio)

- **Requisito:** juntar X de dinheiro e ter pelo menos 1 personagem de uma raridade mínima (sobe a cada rebirth).
- **Reseta:** dinheiro, personagens e pedestais comprados.
- **Mantém:** Índice, game passes, títulos e estatísticas.
- **Ganha:** +50% de multiplicador de renda permanente, +1 pedestal, raridades melhores na esteira e uma cor de base nova.
- **Cada rebirth vira um evento visual:** a base explode e é reconstruída.

### 4.8 Ganho offline

- Ao voltar: "Você ganhou X enquanto estava fora!".
- Limite de 8 horas (12 horas para VIP), a 50% da renda normal.
- Botão para dobrar via produto (ou anúncio recompensado, se elegível; ver seção 5.3).

### 4.9 Retenção

| Sistema | Detalhe |
|---|---|
| Presentes por tempo jogado | Aos 5, 10, 20, 30, 45 e 60 minutos na sessão. Prêmio grátis (dinheiro, boost ou personagem comum com mutação). |
| Login diário | Sequência de 7 dias; o dia 7 dá um personagem Épico garantido. |
| Missões diárias | 3 por dia ("compre 10 personagens", "funda 1", "colete 1M"). |
| Bônus de amigos | +10% de renda por amigo no mesmo servidor, até +50%. Puxa convites. |
| Grupo do Roblox | Entrar no grupo dá +10% de renda permanente. |
| Códigos | Painel para resgatar códigos divulgados nas redes ("POMBO100"). |
| Placares | Globais, com OrderedDataStore: mais dinheiro ganho, mais rebirths, mais tempo jogado. Ficam físicos na praça. |

### 4.10 Eventos de servidor

A cada cerca de 15 minutos sorteia um evento de 2 a 3 minutos, com aviso e contagem regressiva:

| Evento | Efeito |
|---|---|
| Chuva Dourada | Chance de mutação Dourado x5 na esteira. |
| Hora do Caos | A esteira surge 2x mais rápido. |
| Apagão | Mapa escuro, personagens brilham, raros +50%. |
| Tempestade Cósmica | Raro; única chance de mutação Cósmica. |

Os eventos ao vivo semanais (anunciados nas redes, com hora marcada) seguram o pico de jogadores simultâneos depois das atualizações.

### 4.11 Roubo / PvP **[DECISÃO 2]**

Roubar personagens de outros jogadores é o que mais engaja nesse gênero, mas gera frustração e reclamação, principalmente em público infantil.

**Recomendação:** não entra no lançamento. Avaliar depois como modo limitado, por exemplo um evento de "pegadinha" com escudo, onde o roubo é temporário e o personagem volta.

### 4.12 Troca entre jogadores

Fica fora do lançamento: atrai golpes e duplicação de itens. Reavaliar depois que a economia estiver estável.

---

## 5. Monetização

**Regra fixa:** nenhuma compra com Robux dá prêmio aleatório. O ECA Digital (Lei 15.211/2025) proíbe loot box em jogos acessados por menores no Brasil, e o Roblox exige divulgar as chances de qualquer item pago aleatório. É preciso confirmar o texto final da lei antes de abrir a loja.

### 5.1 Game passes (compra única)

Os preços são iniciais; o Roblox tem uma ferramenta de otimização de preço para testar.

| Pass | Efeito | Preço sugerido |
|---|---|---|
| VIP | Renda x2, ganho offline de 12h, tag de chat e cor VIP | 399 R$ |
| Auto-Coletar | Cofre coleta sozinho | 149 R$ |
| +5 Pedestais | Mais espaço na base | 199 R$ |
| Esteira Rápida | Compra com toque, sem segurar | 99 R$ |
| Fusão Instantânea | Funde de qualquer lugar | 149 R$ |

Todos os passes podem ser dados de presente a amigos.

### 5.2 Produtos (consumíveis)

| Produto | Efeito |
|---|---|
| Pacotes de dinheiro | Valor proporcional à renda atual do jogador, para nunca perder o sentido. |
| Boost x2 por 15 minutos | |
| Dobrar ganho offline | |
| Pacote Inicial | Oferta única nas primeiras sessões: dinheiro, boost e um Raro **específico**, mostrado antes da compra. |
| Comprar personagem da esteira na hora | Compra o que está passando, sem precisar alcançar. |

### 5.3 Outras fontes

- **Anúncios recompensados do Roblox (AdService):** dobrar o offline e boosts. Verificar elegibilidade da experiência e idade mínima dos usuários antes de desenhar em volta disso.
- **Creator Rewards:** o Roblox paga por engajamento. Bônus de +10% para assinantes Premium incentiva esse público a jogar.
- Servidores privados pagos.

### 5.4 O que não fazer

- Caixa ou ovo pago com prêmio aleatório.
- "Sorte" paga que aumente chance de sorteio **[DECISÃO 5]**. Recomendação: não. É sorteio pago disfarçado.
- Paywall cedo ou anúncio forçado.
- Recompensar like ou favorito: é zona cinzenta nas regras do Roblox; evitar.

---

## 6. "Juice" (sensação)

**Números:** contador rolando até o valor novo, "+X" flutuando ao coletar e cores por tamanho do ganho.

**Câmera:** tremida curta em compra rara, fusão e rebirth, com intensidade proporcional à raridade.

**Partículas:** moedas no cofre, confete em personagem novo, aura nas mutações.

**Som:** cada personagem tem seu som; compra, coleta, erro e anúncio de lendário têm sons exagerados; música animada em loop.

**Interface:** botões com pulinho, cards que tremem no erro, banner "NOVO!" e notificações empilhadas.

**Performance no celular:** limite de partículas e efeitos e opção de "modo leve" nas configurações.

---

## 7. Arte e áudio

- **Personagens:** gerados com a IA de malha 3D do Roblox (dá para disparar daqui via MCP) mais ajustes no Studio. Alternativa: low-poly feito com peças ou modelos do Creator Store com licença livre. **[DECISÃO 6]**
- Todo personagem passa por checagem de originalidade: nada parecido com memes ou personagens conhecidos.
- **Animação:** idle por código (tween) no lançamento; animações reais só para Lendário ou superior.
- **Som:** biblioteca de áudio do Roblox (Creator Store) com uso liberado.
- **Ícone e thumbnails:** precisam de capricho, porque é o que decide o clique na descoberta. Fazer 3 variações para teste A/B.

---

## 8. Interface (mobile primeiro)

- **HUD:** dinheiro, renda/s, multiplicadores ativos e o próximo presente de tempo.
- **Botões laterais:** Índice, Loja (Robux), Missões, Rebirth, Configurações e Códigos.
- **Popups:** ganho offline, login diário, personagem novo e rebirth.
- **Tutorial:** guiado nos primeiros 2 minutos, com uma seta. Comprar 3 comuns, coletar, ver a esteira e comprar 1 nela.
- **Tamanhos:** botões grandes (mínimo de 44 px reais), testados no Device Emulator do Studio (celular pequeno, tablet, PC).
- **Idiomas [DECISÃO 4]:** recomendo PT-BR e EN desde o início, com LocalizationTable. O público global é muitas vezes maior e o custo de fazer isso agora é baixo.

---

## 9. Arquitetura técnica

### 9.1 Estrutura

```
src/shared/
  Config/        Characters, Rarities, Mutations, Economy, Events, Passes, Products, Codes
  Pricing, Format, Types, Localization
src/server/
  PlayerData     (já existe; vira schema v2 + migração)
  Economy        (renda, coleta, compra)
  Conveyor       (sorteio, spawn, compra concorrente)
  Plots          (atribuição de base, pedestais, render dos personagens)
  Fusion, Rebirth, Offline, Index
  Retention      (daily, playtime, quests, codes, friends/group)
  Events         (eventos de servidor)
  Monetization   (passes, ProcessReceipt idempotente, presentes)
  Leaderboards, Analytics
  Net            (remotes + validação + rate limit centralizados)
src/client/
  Hud, Shop, Index, Popups, Tutorial
  Juice          (tweens, câmera, partículas, sons)
  CharacterFx    (animação idle, billboards)
```

### 9.2 Dados do jogador (schema v2)

```
coins, totalEarned, rebirths, pedestalsBought,
characters: { {uid, id, mutation, size, pedestal} },
index: { [id_mutation] = true },
daily: { streak, lastClaim }, quests: {...}, playtimeClaimed: {...},
codesRedeemed: {...}, boosts: { [kind] = expiresAt },
lastOnline, purchaseHistory: { [receiptId] = true },  -- idempotência ProcessReceipt
settings: { lowFx, music, sfx }
```

Esses campos ainda podem mudar durante o desenvolvimento.

### 9.3 Segurança

- Todo remote passa pelo módulo Net: checa tipo, faixa de valores e limite de frequência por jogador.
- **Compra na esteira:** o servidor resolve a concorrência (o primeiro pedido válido leva) e checa a distância do jogador até o personagem.
- **ProcessReceipt:** só concede depois de salvar o receiptId; nunca concede duas vezes.
- Nenhum valor de dinheiro vem do cliente.

### 9.4 Analytics

Via AnalyticsService:
- Funil do tutorial (onde o jogador desiste).
- Eventos de economia (fontes e gastos de dinheiro).
- Eventos customizados: rebirth, fusão, compra de lendário.

### 9.5 Ajuste ao vivo

Valores de balanceamento e de eventos no **Configs** do Roblox (o "Open Configs" no menu File), para ajustar sem publicar de novo.

### 9.6 Testes

- Cada sistema é testado via MCP no Studio: Play, simulação de compras e leitura do DataStore.
- Testes de economia em script: quanto tempo até cada raridade e até cada rebirth.

---

## 10. Roteiro por fases

Tamanho relativo: **P** = 1 a 2 sessões de trabalho, **M** = 3 a 5, **G** = 6 ou mais.

### Fase 0 — Fundação (feito)

- Ambiente: Rojo, MCP, lint e formatação.
- Núcleo: renda/s, compra validada, DataStore com lock e HUD básico.

### Fase 1 — MVP jogável (G)

Meta: alguém de fora joga 10 minutos e entende tudo sozinho.

1. Mapa base: praça, esteira e 8 bases (blocos simples).
2. Atribuição de base e pedestais com personagens 3D provisórios.
3. Esteira com sorteio, caminhada, compra via prompt e anúncio de raro.
4. Cofre de coleta.
5. Vender personagem.
6. Ganho offline.
7. Rebirth básico.
8. 20 personagens provisórios (blocos coloridos com nome).
9. Schema v2 de dados.
10. Juice básico: contador animado, sons de compra e coleta, câmera tremendo em raro.

**Saída:** teste fechado com 5 a 10 amigos. Medir tempo de sessão e se voltam no dia seguinte.

### Fase 2 — Conteúdo e retenção (G)

1. Arte final dos 40 personagens (IA + ajuste).
2. Mutações e fusão.
3. Índice com recompensas.
4. Presentes por tempo jogado, login diário e missões.
5. Eventos de servidor.
6. Tutorial guiado.
7. Localização PT/EN.
8. Placares globais.

### Fase 3 — Monetização (M)

1. Game passes e produtos.
2. ProcessReceipt robusto.
3. Presentes para amigos.
4. Pacote inicial.
5. Anúncios recompensados (se elegível).
6. Bônus Premium.
7. Códigos.
8. Bônus de amigos e grupo.

### Fase 4 — Lançamento (M)

1. Ícone e thumbnails.
2. Questionário de maturidade do Roblox.
3. Analytics validado.
4. Modo leve no celular.
5. Revisão de segurança (exploits).
6. Publicação pública.
7. 10 a 20 clipes gravados para TikTok e Shorts.
8. Teste pequeno de anúncios patrocinados no Roblox.

### Fase 5 — Live-ops (contínuo)

- Atualização semanal com 3 a 5 personagens novos, um evento novo e um código novo.
- Evento ao vivo com hora marcada.
- Balanceamento a partir dos dados.
- Avaliar roubo limitado, troca e novas zonas do mapa conforme as métricas.

---

## 11. Métricas e metas

Valores de referência para jogos de simulador no Roblox; ajustar com dados reais.

| Métrica | Meta inicial |
|---|---|
| Retenção D1 | ≥ 25% |
| Retenção D7 | ≥ 8% |
| Sessão média | ≥ 12 min |
| Conclusão do tutorial | ≥ 80% |
| Conversão de pagantes | ≥ 1,5% |

**Regra prática:** se a retenção D1 ficar abaixo de 15% no teste da Fase 1, mexer no loop antes de investir em arte.

---

## 12. Riscos

| Risco | Mitigação |
|---|---|
| Descoberta: gênero lotado de clones | Personagens memoráveis, eventos clipáveis, thumbnails testadas, atualizações semanais. |
| Exploits e duplicação | Servidor autoritativo, lock de sessão, receipts idempotentes. |
| Personagem parecido com algo existente → takedown | Checagem de originalidade antes de cada lote. |
| Arte por IA com qualidade irregular | Curadoria manual; Lendários recebem atenção extra. |
| Limites do DataStore | Autosave de 60 s, salvar só quando mudar e retry com backoff. |
| Mudanças de regra do Roblox (anúncios, payouts) | Não depender de uma única fonte de receita. |

---

## 13. Decisões para aprovar

| # | Decisão | Minha recomendação |
|---|---|---|
| 1 | Aquisição principal: esteira aleatória gratuita ou loja em lista | **Esteira**; a loja em lista fica só no tutorial |
| 2 | Roubo/PvP no lançamento | **Não**; avaliar depois como evento limitado |
| 3 | Nome do jogo | Escolher na Fase 4. Ideias: "Fábrica de Absurdos", "Esteira do Caos", "Absurdópolis". "nonsenseauto" fica como nome interno |
| 4 | Idiomas | **PT-BR + EN** desde a Fase 2 |
| 5 | "Sorte" paga | **Não** |
| 6 | Arte dos personagens | **IA do Roblox + curadoria**; contratar artista só para Lendários se o jogo provar retenção |
| 7 | Tamanho do servidor | **8 jogadores** (8 bases) |
| 8 | Ordem | Seguir as fases como estão; nada de monetização antes da retenção provada |

Responda com o número e "ok" ou a alteração (ex.: "1 ok, 2 quero roubo, 4 só PT"). Depois de aprovado, começo a Fase 1, item 1.
