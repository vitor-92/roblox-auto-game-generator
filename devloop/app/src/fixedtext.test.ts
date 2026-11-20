// F5.10: every text the creator reads comes from i18n.ts. This parses each
// screen and fails on text written straight into the markup (JSX text and
// the attributes people read: placeholder, title, aria-label, alt, label).
import { mkdtempSync, readdirSync, readFileSync, rmSync, statSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import ts from "typescript";
import { describe, expect, it } from "vitest";
import { summaryText } from "./pages/project/BuildStage";
import { isMessageKey, translate } from "./i18n";

const READ_ATTRIBUTES = new Set(["placeholder", "title", "aria-label", "alt", "label"]);
/** Names and symbols that are the same in every language. */
const ALLOWED = new Set(["PilotBlox", "US$", "Rojo", "Roblox", "Open Cloud"]);

export function fixedTexts(path: string): string[] {
  const source = ts.createSourceFile(path, readFileSync(path, "utf8"), ts.ScriptTarget.Latest, true, ts.ScriptKind.TSX);
  const found: string[] = [];
  const visit = (node: ts.Node) => {
    if (ts.isJsxText(node)) {
      const text = node.getText().trim();
      if (/\p{L}{2,}/u.test(text) && !ALLOWED.has(text)) found.push(`${path}: "${text}"`);
    } else if (ts.isJsxAttribute(node) && node.initializer && ts.isStringLiteral(node.initializer) && READ_ATTRIBUTES.has(node.name.getText())) {
      const text = node.initializer.text;
      if (/\p{L}{2,}/u.test(text) && !ALLOWED.has(text)) found.push(`${path}: ${node.name.getText()}="${text}"`);
    }
    ts.forEachChild(node, visit);
  };
  visit(source);
  return found;
}

function tsxFiles(dir: string): string[] {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    return statSync(path).isDirectory() ? tsxFiles(path) : path.endsWith(".tsx") ? [path] : [];
  });
}

describe("fixed text (F5.10)", () => {
  it("no screen has text outside i18n.ts", () => {
    expect(tsxFiles("src").flatMap(fixedTexts)).toEqual([]);
  });

  it("the tripwire catches text and reading attributes", () => {
    const dir = mkdtempSync(join(tmpdir(), "devloop-fixed-"));
    const file = join(dir, "Sample.tsx");
    writeFileSync(file, 'export const A = () => <div title="Save now">{t("x")} Hello there <b>US$</b><input placeholder={t("y")} /></div>;');
    expect(fixedTexts(file).sort()).toEqual([`${file}: "Hello there"`, `${file}: title="Save now"`].sort());
    rmSync(dir, { recursive: true, force: true });
  });

  it("every summary code the Rust core sends has its text here", () => {
    const dir = join("..", "core", "pilotblox-toolchain", "src");
    const codes = new Set(readdirSync(dir).flatMap((name) => [...readFileSync(join(dir, name), "utf8").matchAll(/said\(\s*"([a-z_]+)"/g)].map((m) => m[1])));
    expect(codes.size).toBeGreaterThan(10);
    for (const code of codes) expect(isMessageKey(`check.summary.${code}`), code).toBe(true);
  });

  it("check summaries come in the creator's language, the core's English line otherwise", () => {
    const t = (key: Parameters<typeof translate>[1], vars?: Record<string, string | number>) => translate("pt", key, vars);
    expect(summaryText({ summary: "3 passed, 1 failed", code: "tests_counts", params: { passed: "3", failed: "1" } }, t)).toBe("3 passaram, 1 falharam");
    expect(summaryText({ summary: "something new", code: "brand_new_code", params: {} }, t)).toBe("something new");
    expect(summaryText({ summary: "old core" }, t)).toBe("old core");
  });
});
