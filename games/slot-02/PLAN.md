# Daily Tower

Obby procedural: uma torre nova por dia, igual para todos os jogadores, com ranking global de tempo. Regras comuns de monetização, métricas e base de código estão em `portfolio/PLAN.md`.

## Conceito

Todo dia à meia-noite UTC nasce uma torre gerada pela semente do dia. Todos sobem a mesma torre e disputam o melhor tempo. Quem termina tem motivo para voltar amanhã (torre nova, sequência de dias) e motivo para ficar hoje (melhorar o tempo, modo infinito, cosméticos).

Sessão-alvo: 8 a 15 minutos. Uma subida completa leva de 4 a 8 minutos para um jogador médio.

## Ciclo principal

1. Entrar no lobby na base da torre, ver o ranking do dia e a própria sequência.
2. Subir: 25 segmentos, com checkpoint a cada 5.
3. Terminar: tempo registrado, moedas, posição no ranking, sequência atualizada.
4. Gastar moedas em cosméticos, tentar melhorar o tempo ou jogar a torre infinita.

## Sistemas

### Geração da torre

- Semente = número do dia UTC. Mesmo dia, mesma torre em todos os servidores.
- Biblioteca de segmentos: cada segmento é um módulo que recebe um gerador aleatório e um nível de dificuldade e devolve as peças. Lançamento com 30 tipos (saltos, plataformas móveis, peças que giram, que somem, paredes para escalar, esteiras, lasers com ritmo).
- Dificuldade sobe ao longo da torre: segmentos 1 a 5 fáceis, 21 a 25 difíceis. Dois segmentos iguais nunca aparecem em sequência.
- Tema visual do dia (paleta de cores, material, céu) também sai da semente, para a torre parecer diferente a cada dia sem arte nova.
- Todo segmento passa por um teste automático de que é possível completá-lo (distância e altura dos saltos dentro do limite do personagem).

### Corrida e ranking

- Cronômetro no servidor. Começa ao sair do lobby, termina ao tocar o topo.
- Validação contra trapaça: checkpoints em ordem, tempo mínimo plausível por trecho, velocidade máxima verificada no servidor. Corrida suspeita não entra no ranking.
- Ranking diário em `OrderedDataStore` com chave do dia. Ranking semanal por pontos de colocação.
- Uma corrida que usou "pular estágio" termina normalmente e rende moedas, mas é marcada como assistida e fica fora do ranking.

### Fantasmas (depois do lançamento)

Gravar a posição do jogador algumas vezes por segundo na melhor corrida. Reproduzir como personagem translúcido: o próprio recorde e os três melhores do dia. Fica para depois do M4 porque é o sistema mais caro e não é necessário para validar o jogo.

### Torre infinita

Torre com semente aleatória, sem ranking, que nunca acaba e fica mais difícil. Rende moedas por segmento. Dá conteúdo a quem já terminou a torre do dia e é onde itens de vantagem (mola, velocidade) podem ser usados sem afetar o ranking.

### Progressão

- **Moedas**: por segmento concluído, por terminar, bônus por colocação e por sequência.
- **Sequência de dias**: bônus crescente de moedas até o dia 7, depois fixo. Marcos em 7, 30 e 100 dias liberam cosméticos exclusivos.
- **Cosméticos**: rastros, auras, efeito de checkpoint, comemoração de vitória. Loja com seis itens em rotação diária, também por semente.
- **Títulos**: por colocação semanal e por total de torres concluídas, exibidos acima do personagem.

## Monetização

Obby tem gasto por jogador baixo; a aposta aqui é em compras pequenas e frequentes ligadas à frustração e à sequência.

| Produto | Tipo | Preço (Robux) | Observação |
|---|---|---|---|
| Pular estágio | Produto | 25 | Corrida deixa de valer para o ranking |
| Salvar sequência | Produto | 49 | Oferecido ao voltar depois de perder um dia |
| Pacote de moedas P / M / G | Produto | 49 / 149 / 399 | Só compram cosméticos |
| Checkpoint em todo segmento (1 dia) | Produto | 39 | Corrida assistida |
| VIP | Game pass | 249 | Moedas em dobro, rastro exclusivo, etiqueta no chat |
| Loja completa | Game pass | 149 | Vê todos os cosméticos, não só a rotação |
| Kit da torre infinita | Game pass | 199 | Mola e velocidade, só no modo infinito |
| Servidor privado | Assinatura | 50 por mês | Para correr com amigos |

Momentos de oferta: botão de pular depois de cinco quedas no mesmo segmento; salvar sequência na tela de retorno; VIP na tela de resultado, mostrando quantas moedas teria ganho.

## Telemetria

- **Funil**: entrou, saiu do lobby, checkpoint 1 a 4, terminou.
- **Por segmento**: tentativas, quedas e desistências, com o identificador do tipo de segmento. É o dado que alimenta o ajuste automático: segmento com desistência alta tem a dificuldade reduzida ou é movido para mais tarde na torre.
- **Retorno**: dia da sequência ao entrar, se jogou a torre do dia anterior.
- **Economia**: moedas ganhas e gastas por fonte; cada oferta exibida e cada compra.

## Dados salvos

Perfil: moedas, cosméticos possuídos e equipados, sequência atual e maior, último dia jogado, melhor tempo do dia, total de torres concluídas, compras registradas. DataStore prefixado `dailytower_v1`.

## Estrutura de código

- `src/shared/Segments/`: um módulo por tipo de segmento.
- `src/shared/TowerGenerator.luau`: semente para lista de segmentos e tema.
- `src/server/TowerService`: monta a torre do dia e a troca na virada.
- `src/server/RunService`: cronômetro, checkpoints, validação.
- `src/server/RankService`, `ShopService`, `StreakService`.
- `src/client/`: HUD da corrida, ranking, loja, tela de resultado.

## Marcos

- **M1**: gerador com 10 tipos de segmento, torre do dia, checkpoints, cronômetro. Critério: subir a torre do começo ao fim no Studio.
- **M2**: salvamento, moedas, sequência, ranking diário, 30 tipos de segmento, teste automático de segmentos.
- **M3**: loja de cosméticos, todos os produtos e passes, telemetria completa, torre infinita.
- **M4**: interface para celular revisada, efeitos e sons, tutorial de 20 segundos, ícone e miniaturas. Lançamento.
- **Depois**: fantasmas, ranking semanal com prêmios, eventos de fim de semana com regras especiais.

## Riscos

- **Receita baixa por jogador.** Mitigação: sequência e cosméticos criam motivo recorrente de compra; os pagamentos Premium compensam em parte, já que o jogo é de sessão diária.
- **Torre difícil demais afasta iniciantes.** Mitigação: primeiros cinco segmentos sempre fáceis e ajuste por telemetria de desistência.
- **Trapaça no ranking.** Mitigação: validação no servidor e ranking só com corridas limpas.
