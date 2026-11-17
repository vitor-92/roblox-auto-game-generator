// Builds the "blind" copy of an idea file handed to the independent scorer:
// the concept only, with no scores, score history, decisions or results, so
// the scorer cannot anchor on what anyone thought before.

const HIDDEN_SECTIONS = ["Notas", "Decisão", "Resultado"];

export function blindCopy(markdown: string): string {
  const body = markdown.replace(/^---\r?\n[\s\S]*?\r?\n---\r?\n?/, "");
  const kept: string[] = [];
  let hidden = false;
  for (const line of body.split(/\r?\n/)) {
    const heading = /^##\s+(.+?)\s*$/.exec(line);
    if (heading) hidden = HIDDEN_SECTIONS.includes(heading[1]);
    if (hidden) continue;
    // Drop stray mentions of earlier scores or bands ("nota 59", "faixa de revisar").
    if (/\bnotas?\b[^\n]*\d/i.test(line) || /faixa de (revisar|protótipo|descartar)/i.test(line)) continue;
    kept.push(line);
  }
  const text = kept.join("\n").replace(/\n{3,}/g, "\n\n").trim();
  return (
    "Conceito de jogo para Roblox. Equipe: uma pessoa mais IA, sem artista.\n" +
    "Este texto é só o conceito: não há notas nem opiniões anteriores.\n\n" +
    text +
    "\n"
  );
}
