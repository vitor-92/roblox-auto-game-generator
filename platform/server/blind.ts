// Builds the "blind" copy of an idea file handed to the independent scorer:
// the concept only, with no scores, score history, decisions or results, so
// the scorer cannot anchor on what anyone thought before.

const HIDDEN_SECTIONS = ["Notas", "Decisão", "Resultado"];
// Also hidden from the adversarial scorer, who judges the game without its hooks.
const BARE_HIDDEN_SECTIONS = ["Motivo para voltar", "Monetização"];

function stripPrices(text: string): string {
  return text
    .replace(/\(?\d[\d.,]*(\s*(a|\/|,|e|depois)\s*\d[\d.,]*)*\s*(Robux|R\$)\)?/gi, "Robux")
    .replace(/\s{2,}/g, " ");
}

export function blindCopy(markdown: string, options: { bare?: boolean } = {}): string {
  const hiddenSections = options.bare ? [...HIDDEN_SECTIONS, ...BARE_HIDDEN_SECTIONS] : HIDDEN_SECTIONS;
  const body = markdown.replace(/^---\r?\n[\s\S]*?\r?\n---\r?\n?/, "");
  const kept: string[] = [];
  let hidden = false;
  let section = "";
  for (const line of body.split(/\r?\n/)) {
    const heading = /^##\s+(.+?)\s*$/.exec(line);
    if (heading) {
      hidden = hiddenSections.includes(heading[1]);
      section = heading[1];
    }
    if (hidden) continue;
    // Drop stray mentions of earlier scores or bands ("nota 59", "faixa de revisar").
    if (/\bnotas?\b[^\n]*\d/i.test(line) || /faixa de (revisar|protótipo|descartar)/i.test(line)) continue;
    if (section === "Monetização") {
      // Prices make a product list look like a finished plan: keep what is
      // sold and when, drop the numbers.
      if (/^\|\s*-{2,}/.test(line)) continue;
      const cells = /^\|(.+)\|\s*$/.exec(line)?.[1].split("|").map((cell) => cell.trim());
      if (cells && cells.length >= 2) {
        if (/^produto$/i.test(cells[0])) continue;
        kept.push(`- ${cells[0]}: ${stripPrices(cells[cells.length - 1])}`);
        continue;
      }
      kept.push(stripPrices(line));
      continue;
    }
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
