// The code screen's editor (CodeMirror 6): Luau, JSON and Markdown colored,
// light or dark with the app, and a side-by-side view of what changed.
import { json } from "@codemirror/lang-json";
import { markdown } from "@codemirror/lang-markdown";
import { HighlightStyle, StreamLanguage, syntaxHighlighting } from "@codemirror/language";
import { lua } from "@codemirror/legacy-modes/mode/lua";
import { MergeView } from "@codemirror/merge";
import { EditorState, type Extension } from "@codemirror/state";
import { oneDark } from "@codemirror/theme-one-dark";
import { EditorView, keymap } from "@codemirror/view";
import { tags } from "@lezer/highlight";
import { basicSetup } from "codemirror";
import { useEffect, useRef } from "react";
import { useTheme } from "../theme";

const LUAU = StreamLanguage.define(lua);

/** The language of a file, by its extension. */
export function languageOf(path: string): Extension[] {
  const name = path.toLowerCase();
  if (name.endsWith(".luau") || name.endsWith(".lua")) return [LUAU];
  if (name.endsWith(".json")) return [json()];
  if (name.endsWith(".md")) return [markdown()];
  return [];
}

/** Light colors close to VS Code's, readable on white (the default purple is near black). */
const LIGHT_COLORS = HighlightStyle.define([
  { tag: [tags.keyword, tags.controlKeyword, tags.moduleKeyword], color: "#af00db" },
  { tag: [tags.bool, tags.null, tags.atom], color: "#0000ff" },
  { tag: [tags.number], color: "#098658" },
  { tag: [tags.string, tags.special(tags.string)], color: "#a31515" },
  { tag: [tags.comment, tags.lineComment, tags.blockComment], color: "#008000", fontStyle: "italic" },
  { tag: [tags.function(tags.variableName), tags.function(tags.propertyName)], color: "#795e26" },
  { tag: [tags.propertyName], color: "#001080" },
  { tag: [tags.typeName, tags.className], color: "#267f99" },
  { tag: [tags.heading], color: "#0000ff", fontWeight: "bold" },
]);

/** Sized to its box, with the app's font and the light or dark look. */
function look(dark: boolean): Extension[] {
  const base = EditorView.theme({
    "&": { height: "100%", fontSize: "13px" },
    ".cm-scroller": { fontFamily: "ui-monospace, SFMono-Regular, Menlo, Consolas, monospace", lineHeight: "1.55" },
    ".cm-gutters": { borderRight: "none" },
  });
  return dark ? [base, oneDark] : [base, syntaxHighlighting(LIGHT_COLORS)];
}

/** One file, editable unless `readOnly`. `onSave` runs on Ctrl+S / Cmd+S. */
export function CodeView({ path, value, readOnly, onChange, onSave }: { path: string; value: string; readOnly: boolean; onChange: (text: string) => void; onSave: () => void }) {
  const box = useRef<HTMLDivElement>(null);
  const [theme] = useTheme();
  // The latest callbacks, without rebuilding the editor on each render.
  const changed = useRef(onChange);
  const save = useRef(onSave);
  changed.current = onChange;
  save.current = onSave;

  useEffect(() => {
    if (!box.current) return;
    const view = new EditorView({
      parent: box.current,
      state: EditorState.create({
        doc: value,
        extensions: [
          keymap.of([
            {
              key: "Mod-s",
              preventDefault: true,
              run: () => {
                save.current();
                return true;
              },
            },
          ]),
          basicSetup,
          languageOf(path),
          look(theme === "dark"),
          EditorState.readOnly.of(readOnly),
          EditorView.editable.of(!readOnly),
          EditorView.updateListener.of((update) => {
            if (update.docChanged) changed.current(update.state.doc.toString());
          }),
        ],
      }),
    });
    return () => view.destroy();
    // A new file (or a reload from disk) builds a new editor; typing does not.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [path, value, readOnly, theme]);

  return <div ref={box} className="h-full min-h-0 overflow-hidden" />;
}

/** The last saved version on the left, the file now on the right. */
export function DiffView({ path, before, after }: { path: string; before: string; after: string }) {
  const box = useRef<HTMLDivElement>(null);
  const [theme] = useTheme();

  useEffect(() => {
    if (!box.current) return;
    const shared = [basicSetup, languageOf(path), look(theme === "dark"), EditorState.readOnly.of(true), EditorView.editable.of(false)];
    const view = new MergeView({
      parent: box.current,
      a: { doc: before, extensions: shared },
      b: { doc: after, extensions: shared },
      collapseUnchanged: { margin: 3, minSize: 6 },
      gutter: true,
    });
    return () => view.destroy();
  }, [path, before, after, theme]);

  return <div ref={box} className="pilotblox-merge h-full min-h-0 overflow-auto" />;
}
