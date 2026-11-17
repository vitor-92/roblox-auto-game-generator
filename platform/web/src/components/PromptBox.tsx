import { useEffect, useState } from "react";

// A prompt ready to paste into Claude Code, with copy and "done" marking.
// Done marks live in this browser only (localStorage).

const STORAGE_KEY = "autogaming.donePrompts";

function readDone(): Record<string, string> {
  try {
    return JSON.parse(localStorage.getItem(STORAGE_KEY) ?? "{}") as Record<string, string>;
  } catch {
    return {};
  }
}

function writeDone(done: Record<string, string>) {
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(done));
  } catch {
    // Storage blocked: marking just will not persist.
  }
}

export function PromptBox({ prompt, id }: { prompt: string; id: string }) {
  const key = `${id}::${prompt}`;
  const [copied, setCopied] = useState(false);
  const [doneAt, setDoneAt] = useState<string | null>(null);

  useEffect(() => {
    setDoneAt(readDone()[key] ?? null);
  }, [key]);

  const copy = async () => {
    try {
      await navigator.clipboard.writeText(prompt);
      setCopied(true);
      setTimeout(() => setCopied(false), 1500);
    } catch {
      setCopied(false);
    }
  };

  const toggleDone = () => {
    const done = readDone();
    if (done[key]) {
      delete done[key];
      setDoneAt(null);
    } else {
      done[key] = new Date().toISOString();
      setDoneAt(done[key]);
    }
    writeDone(done);
  };

  return (
    <div className={`prompt ${doneAt ? "prompt-done" : ""}`}>
      <pre>{prompt}</pre>
      <div className="prompt-actions">
        <button onClick={copy}>{copied ? "Copiado!" : "Copiar prompt"}</button>
        <button className="secondary" onClick={toggleDone}>
          {doneAt ? `Feito em ${new Date(doneAt).toLocaleDateString("pt-BR")}` : "Marcar como feito"}
        </button>
      </div>
    </div>
  );
}
