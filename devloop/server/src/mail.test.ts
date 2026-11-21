import { describe, expect, it } from "vitest";
import { codeEmail, DEFAULT_FROM, resendMailer } from "./mail.js";

describe("sign-in e-mail (Resend)", () => {
  it("sends the code to the address, in four languages, with the key only in the header", async () => {
    const calls: { url: string; init: RequestInit }[] = [];
    const send = (async (url: string, init: RequestInit) => {
      calls.push({ url, init });
      return new Response(JSON.stringify({ id: "e1" }), { status: 200 });
    }) as unknown as typeof fetch;
    await resendMailer("re_test_key", DEFAULT_FROM, send)("ana@devloop.test", "123456");
    expect(calls).toHaveLength(1);
    expect(calls[0].url).toBe("https://api.resend.com/emails");
    expect((calls[0].init.headers as Record<string, string>).authorization).toBe("Bearer re_test_key");
    const body = JSON.parse(String(calls[0].init.body));
    expect(body).toMatchObject({ from: "PilotBlox <login@pilotblox.com>", to: ["ana@devloop.test"], subject: "PilotBlox: 123456" });
    expect(body.text).toContain("Seu código de acesso ao PilotBlox é 123456");
    expect(JSON.stringify(body)).not.toContain("re_test_key");
  });

  it("a refused send fails the sign-in step, and only six-digit codes go out", async () => {
    const refuse = (async () => new Response("{}", { status: 403 })) as unknown as typeof fetch;
    await expect(resendMailer("k", DEFAULT_FROM, refuse)("a@b.co", "123456")).rejects.toThrow("403");
    await expect(resendMailer("k", DEFAULT_FROM, refuse)("a@b.co", "<b>")).rejects.toThrow("bad code");
    expect(codeEmail("000111").html).toContain("000111");
  });
});
