// Sign-in codes by e-mail, through Resend's HTTPS API (Railway blocks SMTP
// below the Pro plan). The key comes from RESEND_API_KEY and is never logged.
import { CODE_TTL_SECONDS, type Mailer } from "./auth.js";

export const DEFAULT_FROM = "PilotBlox <login@pilotblox.com>";
const MINUTES = CODE_TTL_SECONDS / 60;

/** The e-mail with the code, in the four languages (the sign-in does not know the reader's language yet). */
export function codeEmail(code: string): { subject: string; text: string; html: string } {
  const lines = [
    `Your PilotBlox sign-in code is ${code}. It expires in ${MINUTES} minutes. If you did not ask for it, ignore this e-mail.`,
    `Seu código de acesso ao PilotBlox é ${code}. Ele vence em ${MINUTES} minutos. Se você não pediu, ignore este e-mail.`,
    `Tu código de acceso a PilotBlox es ${code}. Vence en ${MINUTES} minutos. Si no lo pediste, ignora este correo.`,
    `你的 PilotBlox 登录验证码是 ${code}，${MINUTES} 分钟内有效。如果不是你本人请求，请忽略此邮件。`,
  ];
  const html = [
    `<div style="font-family:Inter,Segoe UI,Arial,sans-serif;color:#18181b;max-width:480px">`,
    `<p style="font-size:14px;color:#71717a;margin:0 0 8px">PilotBlox</p>`,
    `<p style="font-size:32px;font-weight:700;letter-spacing:6px;margin:0 0 16px;color:#400351">${code}</p>`,
    ...lines.map((line) => `<p style="font-size:14px;line-height:1.5;margin:0 0 10px">${line}</p>`),
    `</div>`,
  ].join("");
  return { subject: `PilotBlox: ${code}`, text: lines.join("\n\n"), html };
}

/** Sends the code with Resend; a refused send throws (the sign-in answers that the e-mail failed). */
export function resendMailer(apiKey: string, from = DEFAULT_FROM, send: typeof fetch = fetch): Mailer {
  return async (email, code) => {
    if (!/^\d{6}$/.test(code)) throw new Error("bad code");
    const { subject, text, html } = codeEmail(code);
    const res = await send("https://api.resend.com/emails", {
      method: "POST",
      headers: { authorization: `Bearer ${apiKey}`, "content-type": "application/json" },
      body: JSON.stringify({ from, to: [email], subject, text, html }),
    });
    if (!res.ok) throw new Error(`the e-mail provider answered ${res.status}`);
  };
}
