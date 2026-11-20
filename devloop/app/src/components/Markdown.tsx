import type { ReactNode } from "react";

// Small Markdown renderer for the repo's own docs: headings, paragraphs,
// bullet and numbered lists, tables, bold and inline code. Front matter is
// skipped. Text is rendered as React nodes, never as raw HTML.

function inline(text: string): ReactNode[] {
  const parts: ReactNode[] = [];
  const pattern = /(\*\*[^*]+\*\*|`[^`]+`)/g;
  let last = 0;
  let match: RegExpExecArray | null;
  while ((match = pattern.exec(text))) {
    if (match.index > last) parts.push(text.slice(last, match.index));
    const token = match[0];
    parts.push(
      token.startsWith("**") ? <strong key={parts.length}>{token.slice(2, -2)}</strong> : <code key={parts.length}>{token.slice(1, -1)}</code>,
    );
    last = match.index + token.length;
  }
  if (last < text.length) parts.push(text.slice(last));
  return parts;
}

const cells = (line: string) =>
  line
    .trim()
    .replace(/^\||\|$/g, "")
    .split("|")
    .map((cell) => cell.trim());

export function Markdown({ text }: { text: string }) {
  const lines = text.replace(/^---\r?\n[\s\S]*?\r?\n---\r?\n/, "").split(/\r?\n/);
  const blocks: ReactNode[] = [];
  let index = 0;
  while (index < lines.length) {
    const line = lines[index];
    if (!line.trim()) {
      index++;
      continue;
    }
    const heading = /^(#{1,4})\s+(.*)$/.exec(line);
    if (heading) {
      const level = heading[1].length;
      const content = inline(heading[2]);
      blocks.push(level <= 2 ? <h2 key={index}>{content}</h2> : <h3 key={index}>{content}</h3>);
      index++;
      continue;
    }
    if (line.trim().startsWith("|")) {
      const rows: string[][] = [];
      while (index < lines.length && lines[index].trim().startsWith("|")) {
        if (!/^\|?\s*:?-{2,}/.test(lines[index].trim())) rows.push(cells(lines[index]));
        index++;
      }
      const [head, ...body] = rows;
      blocks.push(
        <div className="overflow-x-auto" key={index}>
          <table>
            <thead>
              <tr>{head.map((cell, i) => <th key={i}>{inline(cell)}</th>)}</tr>
            </thead>
            <tbody>
              {body.map((row, r) => (
                <tr key={r}>{row.map((cell, i) => <td key={i}>{inline(cell)}</td>)}</tr>
              ))}
            </tbody>
          </table>
        </div>,
      );
      continue;
    }
    if (/^(\s*)([-*]|\d+\.)\s+/.test(line)) {
      const ordered = /^\s*\d+\./.test(line);
      const items: string[] = [];
      while (index < lines.length && lines[index].trim()) {
        const item = /^\s*([-*]|\d+\.)\s+(.*)$/.exec(lines[index]);
        if (item) items.push(item[2]);
        else items[items.length - 1] += " " + lines[index].trim();
        index++;
      }
      const children = items.map((item, i) => <li key={i}>{inline(item)}</li>);
      blocks.push(ordered ? <ol key={index}>{children}</ol> : <ul key={index}>{children}</ul>);
      continue;
    }
    const paragraph: string[] = [];
    while (index < lines.length && lines[index].trim() && !/^(#|\||\s*[-*]\s|\s*\d+\.\s)/.test(lines[index])) {
      paragraph.push(lines[index].trim());
      index++;
    }
    blocks.push(<p key={index}>{inline(paragraph.join(" "))}</p>);
  }
  return (
    <div className="prose prose-sm prose-zinc max-w-none dark:prose-invert prose-headings:font-semibold prose-headings:tracking-tight prose-table:text-sm prose-th:font-medium">
      {blocks}
    </div>
  );
}
