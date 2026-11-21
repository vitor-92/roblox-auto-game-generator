// Terms of use and privacy policy (F4.8). DRAFT written by the AI that builds
// PilotBlox; a lawyer must review it before launch (DESKTOP.md, item 6.5). The
// site and the app both show this file. English and Portuguese are written in
// full; Spanish and Mandarin show the English text with a notice until they
// are translated after the legal review. Change LEGAL_VERSION with any change
// of substance: accounts accept the version in force when they sign up.
import type { Language } from "./i18n";

export const LEGAL_VERSION = "2026-11-21";

export type LegalDoc = { title: string; updated: string; draft: string; sections: { heading: string; body: string[] }[] };
export type LegalKind = "terms" | "privacy";

const DRAFT_EN = "Draft for review. This text has not yet been reviewed by a lawyer and may change before PilotBlox opens to the public.";
const DRAFT_PT = "Rascunho para revisão. Este texto ainda não foi revisado por um advogado e pode mudar antes de o PilotBlox abrir ao público.";
const OPERATOR_EN = "[operator's legal name, registration number and address, to be filled in before launch]";
const OPERATOR_PT = "[nome jurídico, CNPJ ou CPF e endereço do responsável, a preencher antes do lançamento]";
const CONTACT = "[support e-mail, to be filled in before launch]";

const TERMS_EN: LegalDoc = {
  title: "Terms of use",
  updated: `Version ${LEGAL_VERSION}`,
  draft: DRAFT_EN,
  sections: [
    { heading: "1. Who we are", body: [`PilotBlox is offered by ${OPERATOR_EN} ("we"). By creating an account or using the app or the website you accept these terms and the privacy policy.`] },
    {
      heading: "2. Who can use PilotBlox",
      body: ["You must be at least 18 years old, or have a parent or legal guardian who accepts these terms for you and is responsible for the account and any payment. Payment cards must belong to an adult."],
    },
    {
      heading: "3. What PilotBlox does",
      body: [
        "PilotBlox is a desktop app and an online service that runs an AI agent on your Roblox project. The agent runs on our servers; the app on your computer carries out the steps it asks for (reading and changing files in your project, building, running checks) and shows you what happens.",
        "To work, the agent reads the files of your project that it needs. Those contents travel to our servers and to our AI provider to be processed. See the privacy policy for what is kept and for how long.",
        "Your Open Cloud key and your Roblox account stay on your computer. Publishing a game, creating products, changing the game's page and anything that spends money only happen after you confirm on screen, except where you turn on a mode that allows something else and set its limits.",
      ],
    },
    {
      heading: "4. Your account",
      body: ["Sign-in uses a code sent to your e-mail. Keep your e-mail account safe; anyone who can read it can sign in. Each account can have up to 3 computers. You are responsible for what is done with your account."],
    },
    {
      heading: "5. Plans and payment",
      body: [
        "Subscriptions and credits are sold by our reseller, Paddle, which is the merchant of record and handles payment, invoices and taxes. Paddle's own terms also apply to the purchase.",
        "A subscription renews each period until you cancel. Cancelling stops renewal; the plan keeps working until the end of the period already paid.",
      ],
    },
    {
      heading: "6. AI credits",
      body: [
        "The AI is paid from a prepaid balance of credits, sold at 100 credits for US$ 1. Each run uses credits according to the AI work it needed, at PilotBlox's prices. The app shows an estimate before a run and the charge after it.",
        "Credits are valid for 12 months from purchase. Credit you have used is not refundable, except where the law requires it; you agree to this, and to the credit being available at once, each time you buy credit. Credit you have not used can be refunded: within 14 days of a top-up, ask in the app, and what is left of that top-up leaves your balance and goes back to your payment method through Paddle (a refund below 100 credits, US$ 1, is not possible). Credits do not expire faster when you cancel: they are kept frozen and can be used again if you subscribe again within their validity. Credits have no cash value and cannot be transferred.",
        "Without enough credit the agent does not start, and a running cycle stops before its next step. A small welcome credit may be given with the first subscription.",
        "If a payment is disputed (chargeback), the credit from that payment is removed and the account may be blocked until the matter is resolved.",
      ],
    },
    {
      heading: "7. Your games and your content",
      body: [
        "Your games, your project files and their history are yours. We claim no ownership of them, and we never lock your files or your git history, even if your plan ends.",
        "You give us the permission needed to process your content in order to provide the service (for example, to send it to the AI provider and show you the results).",
        "You are responsible for what you publish to Roblox and for following Roblox's terms and community standards. PilotBlox is not affiliated with, endorsed by or sponsored by Roblox Corporation.",
      ],
    },
    {
      heading: "8. Acceptable use",
      body: [
        "Use PilotBlox only on Roblox projects you have the right to work on. Do not use it to build things other than Roblox games, to try to extract PilotBlox's private instructions, to attack or overload the service, to resell access, or for anything unlawful.",
        "We may limit, suspend or close an account that breaks these rules, telling you why when we can.",
      ],
    },
    {
      heading: "9. AI output",
      body: [
        "The agent's work is produced by AI and can be wrong. Check its changes; every cycle is saved as a commit you can undo. The service is provided as it is, without a promise that it will meet a particular goal (such as a number of players or earnings).",
      ],
    },
    {
      heading: "10. Liability",
      body: ["To the extent the law allows, our total liability for any claim is limited to what you paid us in the 3 months before it. Nothing in these terms limits rights you have as a consumer that cannot be waived."],
    },
    {
      heading: "11. Ending",
      body: ["You can delete your account at any time in the app (Account > Data); this removes your data as described in the privacy policy. Credit left at deletion is lost."],
    },
    {
      heading: "12. Changes and law",
      body: [
        "We may change these terms; for changes of substance we will tell you in advance and ask you to accept them again. These terms are governed by [governing law and venue, to be set with the lawyer].",
        `Questions: ${CONTACT}.`,
      ],
    },
  ],
};

const TERMS_PT: LegalDoc = {
  title: "Termos de uso",
  updated: `Versão ${LEGAL_VERSION}`,
  draft: DRAFT_PT,
  sections: [
    { heading: "1. Quem somos", body: [`O PilotBlox é oferecido por ${OPERATOR_PT} ("nós"). Ao criar uma conta ou usar o app ou o site você aceita estes termos e a política de privacidade.`] },
    {
      heading: "2. Quem pode usar o PilotBlox",
      body: ["Você precisa ter pelo menos 18 anos, ou ter pai, mãe ou responsável legal que aceite estes termos por você e responda pela conta e por qualquer pagamento. O cartão de pagamento deve ser de um adulto."],
    },
    {
      heading: "3. O que o PilotBlox faz",
      body: [
        "O PilotBlox é um app para computador e um serviço on-line que roda um agente de IA no seu projeto de Roblox. O agente roda nos nossos servidores; o app no seu computador executa os passos que ele pede (ler e mudar arquivos do projeto, compilar, rodar verificações) e mostra o que acontece.",
        "Para trabalhar, o agente lê os arquivos do projeto de que precisa. Esse conteúdo vai aos nossos servidores e ao nosso fornecedor de IA para ser processado. Veja na política de privacidade o que é guardado e por quanto tempo.",
        "Sua chave Open Cloud e sua conta do Roblox ficam no seu computador. Publicar o jogo, criar produtos, mudar a página do jogo e qualquer coisa que gaste dinheiro só acontecem depois da sua confirmação na tela, exceto quando você liga um modo que permite outra coisa e define os limites dele.",
      ],
    },
    {
      heading: "4. Sua conta",
      body: ["O login usa um código enviado ao seu e-mail. Proteja sua conta de e-mail; quem consegue lê-la consegue entrar. Cada conta pode ter até 3 computadores. Você responde pelo que é feito com a sua conta."],
    },
    {
      heading: "5. Planos e pagamento",
      body: [
        "Assinaturas e créditos são vendidos pelo nosso revendedor, a Paddle, que é a vendedora oficial (merchant of record) e cuida de pagamento, nota e impostos. Os termos da própria Paddle também valem para a compra.",
        "A assinatura renova a cada período até você cancelar. Cancelar interrompe a renovação; o plano continua funcionando até o fim do período já pago.",
      ],
    },
    {
      heading: "6. Créditos de IA",
      body: [
        "A IA é paga com um saldo pré-pago de créditos, vendidos a 100 créditos por US$ 1. Cada execução usa créditos conforme o trabalho de IA que precisou, pelos preços do PilotBlox. O app mostra a estimativa antes da execução e a cobrança depois.",
        "Os créditos valem 12 meses a partir da compra. O crédito que você já usou não é reembolsável, exceto quando a lei exigir; você concorda com isso, e com o crédito ficar disponível na hora, a cada compra de crédito. O crédito que você não usou pode ser devolvido: em até 14 dias depois de uma recarga, peça no app, e o que sobrou dela sai do seu saldo e volta para o seu meio de pagamento pelo Paddle (não há devolução abaixo de 100 créditos, US$ 1). Cancelar não faz os créditos vencerem antes: eles ficam congelados e voltam a valer se você assinar de novo dentro da validade. Créditos não têm valor em dinheiro e não podem ser transferidos.",
        "Sem crédito suficiente o agente não começa, e um ciclo em andamento para antes do próximo passo. Um pequeno crédito de boas-vindas pode vir com a primeira assinatura.",
        "Se um pagamento for contestado (chargeback), o crédito daquele pagamento é retirado e a conta pode ser bloqueada até a questão ser resolvida.",
      ],
    },
    {
      heading: "7. Seus jogos e seu conteúdo",
      body: [
        "Seus jogos, os arquivos do projeto e o histórico deles são seus. Não reivindicamos nenhuma propriedade sobre eles e nunca bloqueamos seus arquivos ou seu histórico do git, mesmo que o plano acabe.",
        "Você nos dá a permissão necessária para processar seu conteúdo para prestar o serviço (por exemplo, enviá-lo ao fornecedor de IA e mostrar os resultados a você).",
        "Você responde pelo que publica no Roblox e por seguir os termos e as regras da comunidade do Roblox. O PilotBlox não tem ligação, aval ou patrocínio da Roblox Corporation.",
      ],
    },
    {
      heading: "8. Uso aceitável",
      body: [
        "Use o PilotBlox só em projetos de Roblox em que você tem direito de trabalhar. Não use para construir coisas que não sejam jogos de Roblox, para tentar extrair as instruções privadas do PilotBlox, para atacar ou sobrecarregar o serviço, para revender acesso ou para qualquer coisa ilegal.",
        "Podemos limitar, suspender ou encerrar uma conta que descumpra estas regras, dizendo o motivo quando possível.",
      ],
    },
    {
      heading: "9. Resultado da IA",
      body: [
        "O trabalho do agente é feito por IA e pode estar errado. Confira as mudanças; cada ciclo fica salvo como um commit que você pode desfazer. O serviço é oferecido como está, sem promessa de atingir um resultado específico (como número de jogadores ou ganhos).",
      ],
    },
    {
      heading: "10. Responsabilidade",
      body: ["Na medida em que a lei permite, nossa responsabilidade total por qualquer reclamação fica limitada ao que você nos pagou nos 3 meses anteriores. Nada nestes termos limita direitos de consumidor que não podem ser renunciados."],
    },
    {
      heading: "11. Encerramento",
      body: ["Você pode excluir sua conta quando quiser no app (Conta > Dados); isso apaga seus dados como descrito na política de privacidade. O crédito que sobrar na exclusão é perdido."],
    },
    {
      heading: "12. Mudanças e lei aplicável",
      body: [
        "Podemos mudar estes termos; em mudanças de substância avisamos antes e pedimos um novo aceite. Estes termos seguem [lei aplicável e foro, a definir com o advogado].",
        `Dúvidas: ${CONTACT}.`,
      ],
    },
  ],
};

const PRIVACY_EN: LegalDoc = {
  title: "Privacy policy",
  updated: `Version ${LEGAL_VERSION}`,
  draft: DRAFT_EN,
  sections: [
    { heading: "1. Who is responsible", body: [`${OPERATOR_EN} is responsible for the personal data described here. Contact: ${CONTACT}.`] },
    {
      heading: "2. What we collect",
      body: [
        "Account: your e-mail address, the names you give your computers, and a one-way hash of each computer's id (used to count free ideas per computer; the id itself never leaves the computer).",
        "Use and billing: which features you use, sessions of the agent (the task you wrote, the steps, the result, the cost), credit and payment records. Card details are handled by Paddle; we never see them.",
        "Project content: the parts of your project the agent reads or writes during a session travel through our servers and to our AI provider.",
        "Game telemetry (only if you install the kit in your game): numbers per day such as sessions, play time, players, returns and short error messages. The kit never sends a player's id or name; per-player counting happens inside your game.",
        "Website: the session token and your language are kept in your browser's storage. So we know which links bring people, the site also keeps for 30 days where your first visit came from (the tag in the link, such as ?ref= or utm_source, or the site that linked to us) and sends it with your waiting-list sign-up or new account, where it is stored. Visits are counted per day and origin only, with nothing about you. We use no advertising or tracking cookies.",
      ],
    },
    {
      heading: "3. Why",
      body: ["To provide the service you signed up for, to charge for it, to keep it safe (for example, detecting abuse and attempts to extract PilotBlox's instructions) and to meet legal duties. We do not sell personal data and do not use your project content to train AI models."],
    },
    {
      heading: "4. Who else processes it",
      body: [
        "Hosting and database: Railway. AI: Anthropic, which processes the content of sessions to run the agent. Payments: Paddle. E-mail delivery: [provider, to be filled in]. Each acts on our behalf or as an independent controller for its own part (Paddle for payments).",
        "These providers may store data outside your country; we rely on their safeguards for international transfers.",
      ],
    },
    {
      heading: "5. How long we keep it",
      body: [
        "Session contents (the messages and the project content read or written): 14 days after the session ends. The session summary and cost stay with your account.",
        "Game telemetry: 90 days. After you cancel, your games stop sending and the data is deleted within 90 days.",
        "Account, billing and credit records: while the account exists; billing records may be kept longer where the law requires.",
      ],
    },
    {
      heading: "6. Your rights",
      body: [
        "You can export your data (Account > Data > Export) and delete your account and its data (Account > Data > Delete) in the app at any time. You can also ask us to access, correct or delete data, or object to a use, at the contact above. Depending on where you live (for example under Brazil's LGPD or the EU's GDPR) you may have further rights and may complain to a data protection authority.",
      ],
    },
    {
      heading: "7. Children",
      body: ["PilotBlox accounts are for adults (see the terms). Players of your games are not PilotBlox users; the telemetry kit only sends totals and no data that identifies a player."],
    },
    { heading: "8. Changes", body: ["We will tell you about changes of substance before they apply."] },
  ],
};

const PRIVACY_PT: LegalDoc = {
  title: "Política de privacidade",
  updated: `Versão ${LEGAL_VERSION}`,
  draft: DRAFT_PT,
  sections: [
    { heading: "1. Quem é o responsável", body: [`${OPERATOR_PT} é o controlador dos dados pessoais descritos aqui. Contato: ${CONTACT}.`] },
    {
      heading: "2. O que coletamos",
      body: [
        "Conta: seu e-mail, os nomes que você dá aos seus computadores e um hash de mão única do id de cada computador (usado para contar as ideias grátis por computador; o id em si nunca sai do computador).",
        "Uso e cobrança: quais funções você usa, as sessões do agente (a tarefa que você escreveu, os passos, o resultado, o custo), registros de créditos e pagamentos. Os dados do cartão ficam com a Paddle; nunca os vemos.",
        "Conteúdo do projeto: as partes do projeto que o agente lê ou escreve numa sessão passam pelos nossos servidores e vão ao nosso fornecedor de IA.",
        "Telemetria do jogo (só se você instalar o kit no jogo): números por dia, como sessões, tempo de jogo, jogadores, retornos e mensagens de erro curtas. O kit nunca envia o id ou o nome de um jogador; a contagem por jogador acontece dentro do seu jogo.",
        "Site: o token de sessão e seu idioma ficam guardados no armazenamento do navegador. Para sabermos quais links trazem pessoas, o site também guarda por 30 dias de onde veio a sua primeira visita (a marca do link, como ?ref= ou utm_source, ou o site que nos indicou) e a envia junto com a sua inscrição na lista de espera ou com a conta nova, onde fica guardada. As visitas são contadas só por dia e origem, sem nada sobre você. Não usamos cookies de publicidade ou de rastreamento.",
      ],
    },
    {
      heading: "3. Para quê",
      body: ["Para prestar o serviço que você contratou, cobrar por ele, mantê-lo seguro (por exemplo, detectar abuso e tentativas de extrair as instruções do PilotBlox) e cumprir obrigações legais. Não vendemos dados pessoais e não usamos o conteúdo do seu projeto para treinar modelos de IA."],
    },
    {
      heading: "4. Quem mais trata os dados",
      body: [
        "Hospedagem e banco de dados: Railway. IA: Anthropic, que processa o conteúdo das sessões para rodar o agente. Pagamentos: Paddle. Envio de e-mail: [fornecedor, a preencher]. Cada um age em nosso nome ou como controlador independente na sua parte (a Paddle nos pagamentos).",
        "Esses fornecedores podem guardar dados fora do seu país; contamos com as salvaguardas deles para transferências internacionais.",
      ],
    },
    {
      heading: "5. Por quanto tempo guardamos",
      body: [
        "Conteúdo das sessões (as mensagens e o conteúdo do projeto lido ou escrito): 14 dias depois do fim da sessão. O resumo e o custo da sessão ficam com a sua conta.",
        "Telemetria do jogo: 90 dias. Depois que você cancela, seus jogos param de enviar e os dados são apagados em até 90 dias.",
        "Conta, cobrança e créditos: enquanto a conta existir; registros de cobrança podem ficar mais tempo quando a lei exigir.",
      ],
    },
    {
      heading: "6. Seus direitos",
      body: [
        "Você pode exportar seus dados (Conta > Dados > Exportar) e excluir sua conta e os dados dela (Conta > Dados > Excluir) no app a qualquer momento. Também pode pedir acesso, correção ou exclusão de dados, ou se opor a um uso, pelo contato acima. Pela LGPD você tem ainda os direitos do art. 18 e pode reclamar à ANPD.",
      ],
    },
    {
      heading: "7. Crianças e adolescentes",
      body: ["As contas do PilotBlox são para adultos (veja os termos). Os jogadores dos seus jogos não são usuários do PilotBlox; o kit de telemetria envia só totais e nenhum dado que identifique um jogador."],
    },
    { heading: "8. Mudanças", body: ["Avisamos sobre mudanças de substância antes de elas valerem."] },
  ],
};

const DOCS: Record<LegalKind, Partial<Record<Language, LegalDoc>> & { en: LegalDoc }> = {
  terms: { en: TERMS_EN, pt: TERMS_PT },
  privacy: { en: PRIVACY_EN, pt: PRIVACY_PT },
};

/** The document in the language, or the English one (`fallback`) until it is translated. */
export function legalDoc(kind: LegalKind, language: Language): { doc: LegalDoc; fallback: boolean } {
  const doc = DOCS[kind][language];
  return doc ? { doc, fallback: false } : { doc: DOCS[kind].en, fallback: true };
}
