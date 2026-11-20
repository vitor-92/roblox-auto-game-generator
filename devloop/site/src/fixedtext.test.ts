// F5.10: the site's text comes from i18n.ts or legal.ts, never straight from the markup.
import { readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import ts from "typescript";
import { describe, expect, it } from "vitest";

const READ_ATTRIBUTES = new Set(["placeholder", "title", "aria-label", "alt", "label"]);
const ALLOWED = new Set(["PilotBlox", "US$"]);

function fixedTexts(path: string): string[] {
  const source = ts.createSourceFile(path, readFileSync(path, "utf8"), ts.ScriptTarget.Latest, true, ts.ScriptKind.TSX);
  const found: string[] = [];
  const visit = (node: ts.Node) => {
    if (ts.isJsxText(node)) {
      const text = node.getText().trim();
      if (/\p{L}{2,}/u.test(text) && !ALLOWED.has(text)) found.push(`${path}: "${text}"`);
    } else if (ts.isJsxAttribute(node) && node.initializer && ts.isStringLiteral(node.initializer) && READ_ATTRIBUTES.has(node.name.getText())) {
      if (/\p{L}{2,}/u.test(node.initializer.text) && !ALLOWED.has(node.initializer.text)) found.push(`${path}: ${node.name.getText()}="${node.initializer.text}"`);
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
  it("no page has text outside i18n.ts and legal.ts", () => {
    expect(tsxFiles("src").flatMap(fixedTexts)).toEqual([]);
  });
});
