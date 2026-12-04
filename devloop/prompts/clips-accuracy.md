# Missão: clipes certeiros no PilotBlox

Você vai entregar, de ponta a ponta e sem me consultar, a próxima versão da geração automática de clipes para TikTok do PilotBlox. O objetivo é um só: quando o criador pede N clipes, ele recebe N clipes bons, ou uma explicação clara do que faltou e um botão para tentar de novo. Clipe ruim não chega mais como "Pronto para revisar".

Decida tudo sozinho. Quando houver escolha, fique com a que dá clipes melhores com menos configuração. Registre cada decisão no doc de decisões (ver "Entregáveis"). Só pare antes do fim se algo de "Pare e pergunte" acontecer.

## O caso que motivou a missão

Geração real no Duck Blasters, versão 0.1.58, pedido de 3 clipes. Os dados estão em `%APPDATA%\com.pilotblox.app\clips\recordings.json`.

- Saiu 1 clipe em vez de 3. A tela não diz o que houve com as outras cenas.
- Cena "Torradeira gigante", tomada de 6,1 s, marcadores em 0,32 s (`warn`) e 3 s (`slam`).
- Nota da gravação 2/5: "A torradeira só aparece de relance e cortada, e a água continua azul."
- Nota da edição 2/5: "Enquadre a torradeira caindo de perto e posicione a legenda fora da ação."
- O gancho diz "Por que a banheira ficou VERMELHA?", mas a água não fica vermelha na imagem. O quadro mostra uma parede vermelha ocupando a tela.
- O texto do jogo ("MOON JUMP!") fica embaixo do gancho, um por cima do outro.
- O texto do desfecho tem emoji ("CAIU UMA TORRADEIRA! 💥") e a legenda junta "?: " no meio.
- O card mostra "Pronto para revisar".

A ferramenta sabia que estava ruim, nas duas notas, e entregou mesmo assim.

## Causas já confirmadas no código

1. **Não existe barra de nota.** Em `record_scenes` (`devloop/app/src-tauri/src/showcase.rs`), depois das regravações a melhor tomada passa se o marcador disparou (`has_payoff`). Nota 2 vira clipe.
2. **Regravar repete o erro.** As até 2 regravações (`MAX_RETAKES`) rodam o mesmo roteiro, com a mesma câmera. A crítica não volta para ninguém corrigir a cena.
3. **Cena reprovada some calada.** A lista `failed` só aparece quando nenhuma cena foi gravada. Não há outra cena no lugar.
4. **A revisão da edição quase não age.** `produceClip` (`platform/server/clip-pro.ts`) só refaz com zoom quando `subjectSmall`. Texto em cima da ação, final longo e gancho ilegível ficam só na nota.
5. **Ninguém confere o gancho contra a imagem.** A crítica (`critiqueTake` em `platform/server/clip-media.ts`) pergunta por ação, assunto grande, interface e carregamento. Não pergunta se o que o gancho promete aparece.
6. **Duração mínima frouxa.** O prompt pede 10 a 20 s, mas a revisão aceita 6 s (`reviewStats`) e a tomada só perde 1 ponto abaixo de 5 s.
7. **Não há botão por cena.** O criador só tem "Estudar o jogo de novo" (tudo ou nada) e "Ajustar e gerar outra versão" (só edição).

## Primeiro: levantamento (antes de construir)

Faça um raio-x e escreva o resultado no doc de decisões, numa seção "Levantamento". Não confie só na lista acima; ela veio de um caso.

1. **Trace o caminho inteiro de uma geração** e liste cada ponto onde um clipe ruim poderia ter sido barrado e não foi: estudo do jogo, aceite da cena, gravação, crítica da tomada, escolha das tomadas, edição, revisão da edição, card na tela.
2. **Confira como o estudo aceita uma cena hoje** (`devloop/server/skills/showcase-study.md` e o que o app exige de fato). O roteiro do Duck Blasters foi aceito com uma cena que não funciona. Descubra se a barra do estudo é só texto na skill ou se o app mede.
3. **Meça a linha de base.** Rode uma geração de 5 clipes em cada jogo do repositório que tem roteiro (`01-star-garden`, `05-hortigang`, `06-bait-buddy`) e anote, por jogo: clipes pedidos, clipes entregues, nota da gravação e da edição de cada um, tempo total. Referência anterior: 11 clipes de prova em `build/clips-pro/` com média 3,4 (2 de Star Garden com 4; os de Bait Buddy e HortiGang vieram de tomadas antigas).
4. **Calibre o crítico.** Junte um conjunto fixo de tomadas com nota conhecida (as de `build/clips-pro/`, a do Duck Blasters e as da linha de base) e veja se a crítica dá a mesma nota à mesma tomada em 3 rodadas. Crítico que varia mais de 1 ponto não serve de barra; conserte antes de usá-lo como portão.
5. **Liste o que mais achar** e ordene por quanto melhora o clipe que o criador vê. O que não muda o clipe fica de fora, anotado.

## O que construir

A ordem abaixo é a de impacto esperado. Reordene se o levantamento mostrar outra coisa.

### 1. Barra de qualidade de verdade

- Tomada só vira clipe com nota de gravação 4 ou mais (ou a barra que a calibração sustentar). Marcador disparado é condição necessária, não suficiente.
- Clipe editado só fica "Pronto para revisar" com nota de edição 4 ou mais. Abaixo disso o card diz o que falta e oferece as ações do item 4.
- Duração: tomada com pelo menos 8 s, com o momento principal depois de 2 s e pelo menos 2 s antes do fim. Cena que termina cedo demais é problema do roteiro, não da edição.
- O que foi reprovado nunca some: fica registrado com cena, tentativa, nota e motivo.

### 2. Conserto automático da cena

Quando uma cena reprova depois das regravações, a mesma tentativa repetida não adianta. Feche o ciclo:

1. Monte um pacote da falha: quadros da tomada, a crítica, as métricas (`visible`, `centered`, `longestHidden`, `stuck`), o trecho da cena no roteiro.
2. Abra uma sessão do agente "Consertar cena" (mesma infraestrutura do estudo, skill nova ou seção nova em `showcase-study.md`) que reescreve só aquela cena: preparação, posição e alvo da câmera, tempo antes e depois do momento.
3. O agente testa a cena no Studio e só salva se ela passar na barra do item 3.
4. O app grava de novo. No máximo 2 rodadas de conserto por cena por geração; depois disso a cena fica marcada como "não deu" com o motivo.

### 3. Estudo que só aceita cena provada

- Cada cena precisa declarar o assunto (o que a câmera segue) e o que o gancho promete, em palavras que dê para conferir na imagem.
- O app, e não só o texto da skill, exige antes de aceitar a cena no roteiro: marcador em 2 de 3 tomadas, assunto visível em 80% e centralizado em 60% das amostras ou mais, duração mínima, nota de crítica 4 ou mais em uma tomada.
- Guarde o resultado por cena (com hash da cena) em `pilotblox/`, para a geração começar pelas cenas com melhor histórico.
- Cena que não passa não entra no roteiro. Roteiro com menos de 3 cenas aprovadas avisa o criador.

### 4. Entregar N, e botões por cena

- Se uma cena reprova, grave a próxima melhor cena do roteiro no lugar, até entregar os N pedidos ou acabar o roteiro.
- No fim, a tela lista cada cena tentada: aprovada, consertada ou reprovada, com o motivo em uma frase.
- No card do clipe e na linha da cena reprovada:
  - **Regravar cena**: grava só aquela cena de novo e substitui o clipe se a nota for melhor;
  - **Consertar cena com IA**: dispara o item 2 para aquela cena, com um campo opcional para o criador dizer o que quer ("mais perto da torradeira");
  - **Refazer edição**: o que já existe em "Ajustar e gerar outra versão".
- Tudo com o cancelar com confirmação que já existe.

### 5. Gancho que não mente

- A crítica passa a responder: "o que o gancho promete aparece na imagem?". Se não aparece, o gancho é reescrito a partir do que a crítica viu, ou a tomada reprova.
- O texto do desfecho e a legenda saem limpos: sem emoji que a fonte não desenha (ou com emoji desenhado de propósito, se você provar que fica bom), sem "?: " na junção de gancho e desfecho.

### 6. Edição que age sobre a revisão

- Transforme as notas da revisão em campos (`hookReadable`, `textCoversAction`, `payoffClear`, `subjectSmall`, final longo, texto em cima da interface do jogo) e ligue cada um a um conserto automático: mudar a faixa do texto, cortar o final logo depois do desfecho, aproximar.
- **Seguir o assunto.** Grave a posição do assunto na tela durante a tomada (o cliente já amostra para as métricas) e mande junto com a tomada. O editor centraliza e aproxima no assunto de verdade, em vez de dar zoom no meio do quadro, e põe o texto onde o assunto não está.
- **Interface do jogo.** Detecte onde o jogo desenha texto grande (como "MOON JUMP!") e não ponha o gancho em cima.
- No máximo 2 novas renderizações por clipe; fica a melhor.

### 7. Sobras

- `autoClipPrompt` (`platform/shared/clips.ts`) corta a descrição do jogo em 320 caracteres no meio da frase e cola na frase seguinte ("Moon Jump, a Momentos marcados…"). Corte em fim de frase.
- A tela mostra a geração por etapa e por cena (gravando 2 de 5, consertando, regravando), com o tempo estimado ajustado quando há conserto.

## Barra de qualidade (você só termina quando todas passam)

Rode de novo a medição do levantamento, pelo mesmo caminho que o app usa, 5 clipes por jogo nos três jogos do repositório.

- [ ] Em cada jogo, pelo menos 4 dos 5 clipes pedidos são entregues como prontos.
- [ ] Nenhum clipe marcado como pronto tem nota de gravação ou de edição abaixo de 4.
- [ ] Média de edição por jogo de 4 ou mais, contra a linha de base que você mediu.
- [ ] Nenhum gancho promete o que a imagem não mostra (confira você, olhando os quadros de cada clipe).
- [ ] Nenhum texto do editor em cima de texto do jogo nem em cima do assunto no momento principal.
- [ ] Toda cena reprovada aparece na tela com motivo e botões; nenhuma some.
- [ ] Pelo menos uma cena quebrada de propósito (câmera apontada para o lugar errado, numa cópia de teste do roteiro) é consertada sozinha pelo ciclo do item 2 e passa.
- [ ] O crítico dá a mesma nota, com diferença de no máximo 1 ponto, à mesma tomada em 3 rodadas.
- [ ] Você olhou os quadros de cada clipe final e deu sua própria nota. Seja um crítico duro: na dúvida, a nota é menor.

## Verificação técnica (tudo verde no fim)

- Em `devloop/`: `cargo clippy -p pilotblox-app --all-targets` sem avisos e `cargo test -p pilotblox-app`. Testes novos para a barra de nota, a troca de cena reprovada, o limite de consertos e o registro das cenas reprovadas.
- Em `platform/`: `npm test` e `npx tsc --noEmit`. Testes novos para a checagem do gancho, os consertos da edição e o corte da descrição.
- `npx tsc --noEmit` em `devloop/app` e `npm test` em `devloop/server`.
- `selene` e `stylua --check` nos `.luau` mexidos, da raiz do repositório.
- Uma geração completa com o worker empacotado (node, `worker.mjs`, FFmpeg e Remotion de `resources/clips-runtime`), não só em modo de desenvolvimento.

## Fatos já descobertos (não perca tempo redescobrindo)

- **Ligação com o Studio:** desde a 0.1.58 o app mantém um `StudioMCP.exe` vivo (`KEEPER` em `studio.rs`). Sem ele, metade das chamadas não acha o Studio. Testar a partir de uma sessão do Claude esconde esse problema, porque a sessão já mantém o seu.
- **Gravação:** `video_capture` do Studio dá 1072x1920, 30 fps, com som, e para perto de 30 s. Studio minimizado grava preto; restaure a janela sem roubar o foco (`ShowWindow(handle, 4)`).
- **Câmera e métricas:** `showcase_client.luau` tem `PilotBlox.focus`, `PilotBlox.player`, `PilotBlox.glance` e as métricas `visible`, `centered`, `longestHidden`, `stuck`. Girar a câmera para o lado aberto já foi tentado e escondeu o avatar atrás de parede; ficou só o aproximar.
- **Edição:** `platform/clip-studio/` (Remotion 4.0.544, 30 fps, 1080x1920) e `platform/server/clip-pro.ts`. `bundle()` precisa de `publicDir`; o renderizador lê `bundle.js.map`; o navegador do Remotion (uns 300 MB) baixa na pasta de dados no primeiro uso. Se o Remotion falha, cai na edição simples do FFmpeg.
- **Regerar sem regravar:** importar apaga as capturas. Para refazer cortes de uma gravação salva use `POST /clips/:id/cuts`.
- **Instalador:** nos resources do Tauri, `pasta/**/*` achata as subpastas; use o mapeamento de diretório (`"resources/x/": "x/"`). Confira a árvore com `msiexec /a`.
- **Disco:** o C: costuma encher com builds Rust. Confira o espaço antes e apague gravações de teste.
- **Histórico:** seções C13 e C14 de `devloop/STATE.md` e o texto de clipes em `platform/PLAN.md`.

## Limites

- Pode fazer commit, release (`powershell -File devloop/tools/release.ps1`, depois `git push origin master` e a tag) e publicar no feed, como nas últimas versões. O Railway fica só com a última versão. Fora dos commits: `games/06-bait-buddy/src/client/Main.client.luau` e `portfolio/metrics/`.
- Não mexa no Studio nem no projeto do Duck Blasters. O caso dele entra só pela gravação e pelos dados já salvos. Se precisar reproduzir nele, pare e pergunte.
- Não poste no TikTok. Publicar continua sendo o último clique do criador.
- Não altere o código dos jogos para facilitar a gravação. O roteiro vive em `pilotblox/`.
- Regra de honestidade: só cenas e ganchos do que o jogo realmente tem e mostra.
- Reaproveite o Studio que já estiver aberto e pare o Play ao terminar.
- Nunca use o cookie do Roblox nem a `ROBLOX_API_KEY`. Nunca imprima `PILOTBLOX_RELEASE_TOKEN`. Nada de segredo ou `.env` em commit.
- Nada que gaste Robux ou publique jogo.

## Pare e pergunte só se

- precisar de credencial, pagamento ou permissão que não está no repositório;
- o Studio não responder depois de reabri-lo uma vez;
- a barra de qualidade só for alcançável mostrando algo que o jogo não tem;
- depois de duas rodadas inteiras de melhoria, algum jogo continuar abaixo da barra. Nesse caso traga os números e o que tentou.

## Entregáveis

1. Código funcionando, verificado e publicado como descrito.
2. A tabela de antes e depois por jogo: pedidos, entregues, notas, tempo.
3. Os clipes finais numa pasta que eu possa abrir (`build/clips-accuracy/`), com as notas.
4. Docs atualizados:
   - "PilotBlox: clipes automáticos" (https://claude.ai/artifact/Xp6PZcGpUEzE3LUKrnfTEy): o fluxo novo, com a barra, o conserto e os botões;
   - "PilotBlox: decisões dos clipes automáticos" (https://claude.ai/artifact/GikUgcuuKgnGjfSo7tekQn): o levantamento e uma linha por decisão.
5. `devloop/STATE.md` e o texto de clipes em `platform/PLAN.md` atualizados.
6. Uma resposta final curta: o que mudou, a tabela de antes e depois, onde estão os clipes, o que não deu para conferir.

## Como trabalhar

- Comece pelo levantamento e pela linha de base. Sem número de antes, não dá para dizer que melhorou.
- Faça a barra de nota (item 1) primeiro: ela sozinha já impede o caso do Duck Blasters de chegar ao criador. Depois o conserto automático, que é o que faz a nota subir.
- Itere pela nota dos clipes, não pela quantidade de código. O que não muda o clipe que o criador vê, simplifique ou tire.
