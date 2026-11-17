# Critérios para projetos novos

Como uma ideia vira (ou não) um protótipo. Vale para ideias do usuário, do Claude e da plataforma. Os dados de mercado que sustentam estes critérios estão em `portfolio/MARKET.md`; a estratégia geral em `portfolio/PLAN.md`. A versão que a plataforma lê é `portfolio/criteria.json` (mantenha os dois iguais).

## Processo

1. **Ideia** → um arquivo `portfolio/ideas/<id>.md` a partir de `portfolio/ideas/TEMPLATE.md`: plano de uma página, requisitos e notas.
2. **Avaliação** → a plataforma (aba Ideias) calcula a nota ponderada e lista requisitos que falharam. Notas sempre com justificativa de uma linha; nota 3 exige prova (jogo parecido que funciona hoje, ou teste nosso).
3. **Decisão do usuário** → das ideias com nota de protótipo, o usuário escolhe; a ideia vira `status: chosen` e ganha um slot.
4. **Protótipo** → `games/<slot>/PLAN.md` detalhado, marcos M1 e M2 enxutos, para o público 16+ com anúncio de teto baixo.
5. **Dados decidem** → regras de coletar, iterar, escalar ou encerrar do `portfolio/PLAN.md`. A ideia guarda o resultado (`status: prototype`, depois `rejected` com o motivo, ou o jogo segue).

## Requisitos eliminatórios

Qualquer "não" elimina a ideia até ser resolvido.

| Requisito | Pergunta | Por quê |
|---|---|---|
| Original | Não copia nome, personagens, arte ou fases de um jogo existente? | Regra do projeto; gênero pode, cópia não |
| Todas as idades | Funciona com classificação Mínima ou Leve? | ~70% do público é menor; sem isso o jogo nunca escala além do 16+ |
| Inglês primeiro | Texto em inglês desde o protótipo, com português e espanhol antes do lançamento? | EUA e Canadá concentram gasto; português e espanhol abrem Brasil, América Latina e Espanha |
| Celular primeiro | Jogável com toque, sem precisão de mouse? | Maioria joga no celular |
| Primeiro minuto | Primeira recompensa em menos de 60 s? | Quem não entende em 1 minuto sai |
| Sem aleatório pago | Nada aleatório vendido por Robux? | Regra de monetização; bloqueado em alguns países |
| Servidor manda | Moedas, itens e ranking decididos no servidor? | Exploit mata economia e ranking |
| Arte viável | Arte do protótipo sai de formas simples, IA ou assets que já temos? | Arte é o maior gargalo de quem não tem artista |

## Nota ponderada

Cada critério recebe 0 a 3 (0 ausente ou contra, 1 fraco, 2 bom, 3 excelente com prova). Nota final = soma de peso × nota ÷ 3, de 0 a 100.

| Critério | Peso | Pergunta |
|---|---|---|
| Motivo para voltar | 18 | Há algo que puxa o jogador amanhã (crescimento offline, estoque que renova, evento, sequência)? |
| Compras repetíveis | 14 | Há pontos naturais de compra pequena e repetível, não só game pass? |
| Ciclo principal | 12 | O ciclo de 1 a 5 minutos é divertido e entendido em 10 segundos? |
| Social | 12 | Um jogador afeta, ajuda, vê ou exibe para outro? |
| Público 16+ | 10 | Agrada a adolescentes mais velhos e adultos sem afastar os mais novos? |
| Demanda | 10 | O gênero tem jogos grandes hoje, e o tema surfa uma tendência como embalagem? |
| Profundidade | 8 | Sustenta sessões de 12 minutos ou mais e semanas de progressão? |
| Diferencial visível | 6 | O diferencial aparece no ícone e no primeiro minuto? |
| Custo para construir | 5 | Protótipo jogável em 2 a 3 semanas reaproveitando a base? (3 = barato) |
| Conteúdo barato | 5 | Atualizações semanais saem de tabelas de dados? |

Faixas:

- **65 ou mais, sem requisito falhando**: pode virar protótipo.
- **50 a 64**: revisar; mudar o conceito no critério mais fraco e reavaliar.
- **Abaixo de 50**: descartar ou guardar como tema para outra ideia.

Os pesos refletem o mercado de 2026 (`portfolio/MARKET.md`): retenção e compras repetíveis pesam mais porque a disputa por jogador e por pagante ficou mais dura; público 16+ pesa porque é o primeiro público de todo jogo novo e o que mais gasta.

## Lições do próprio portfólio

Registrar aqui cada aprendizado com jogos reais; elas valem tanto quanto os dados de mercado.

- **2026-11-16, Meteor Rush (encerrado antes do lançamento):** simulador de mineração clássico. Em teste, o usuário achou raso: sem motivo para voltar, sem interação entre jogadores, gênero saturado. Critérios que falharam: motivo para voltar, social, diferencial. Daqui veio o peso alto de retenção e social.
- **2026-11-16, Star Garden:** substituto com crescimento offline, estoque que renova, evento coletivo (chuva) e casa para exibir. Teste no Studio confirmou o ciclo de plantar, colher, vender e comprar. Resultado com jogadores ainda pendente.
- **2026-11-16, testes no Studio:** a IA escreve muito código sem rodar; os primeiros testes do usuário acharam problemas de usabilidade óbvios (sem item para minerar, loja longe, botões sobrepostos). Todo protótipo precisa de teste humano no M1 antes de crescer.
