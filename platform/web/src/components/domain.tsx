// Domain components: recommendation and status badges, and the prompt box
// that hands the next step to Claude Code.

import clsx from "clsx";
import {
  AlertTriangle,
  Check,
  CheckCircle2,
  Copy,
  Database,
  Hammer,
  Rocket,
  RotateCcw,
  Sparkles,
  TerminalSquare,
  XCircle,
  type LucideIcon,
} from "lucide-react";
import { useEffect, useState } from "react";
import type { IdeaVerdict, Recommendation, SlotStatus } from "../../../shared/types";
import { Badge, Button, type Tone } from "../ui";

const VERDICTS: Record<Recommendation["verdict"], { label: string; tone: Tone; icon: LucideIcon }> = {
  build: { label: "Construir", tone: "blue", icon: Hammer },
  collect: { label: "Coletar dados", tone: "amber", icon: Database },
  iterate: { label: "Iterar", tone: "violet", icon: RotateCcw },
  scale: { label: "Escalar", tone: "green", icon: Rocket },
  kill: { label: "Encerrar", tone: "red", icon: XCircle },
  fix: { label: "Corrigir", tone: "red", icon: AlertTriangle },
};

export function VerdictBadge({ verdict }: { verdict: Recommendation["verdict"] }) {
  const item = VERDICTS[verdict];
  return (
    <Badge tone={item.tone} icon={item.icon}>
      {item.label}
    </Badge>
  );
}

const STATUSES: Record<SlotStatus, { label: string; tone: Tone }> = {
  empty: { label: "Vazio", tone: "neutral" },
  planned: { label: "Planejado", tone: "neutral" },
  building: { label: "Em construção", tone: "blue" },
  "private-test": { label: "Teste privado", tone: "amber" },
  live: { label: "No ar", tone: "green" },
  dead: { label: "Encerrado", tone: "red" },
};

export function StatusBadge({ status }: { status: SlotStatus }) {
  const item = STATUSES[status];
  return <Badge tone={item.tone}>{item.label}</Badge>;
}

const IDEA_VERDICTS: Record<IdeaVerdict, { label: string; tone: Tone; icon: LucideIcon }> = {
  prototype: { label: "Pronta para teste de brinquedo", tone: "green", icon: Sparkles },
  review: { label: "Revisar", tone: "violet", icon: RotateCcw },
  discard: { label: "Descartar", tone: "red", icon: XCircle },
  blocked: { label: "Requisito falhando", tone: "red", icon: AlertTriangle },
};

export function IdeaVerdictBadge({ verdict }: { verdict: IdeaVerdict }) {
  const item = IDEA_VERDICTS[verdict];
  return (
    <Badge tone={item.tone} icon={item.icon}>
      {item.label}
    </Badge>
  );
}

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
    // Storage blocked: the mark just does not persist.
  }
}

export function PromptBox({ prompt, id, compact = false }: { prompt: string; id: string; compact?: boolean }) {
  const key = `${id}::${prompt}`;
  const [copied, setCopied] = useState(false);
  const [doneAt, setDoneAt] = useState<string | null>(null);

  useEffect(() => setDoneAt(readDone()[key] ?? null), [key]);

  const copy = async () => {
    try {
      await navigator.clipboard.writeText(prompt);
      setCopied(true);
      setTimeout(() => setCopied(false), 1600);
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
    <div
      className={clsx(
        "overflow-hidden rounded-lg border border-zinc-200 bg-zinc-50 dark:border-zinc-800 dark:bg-zinc-950",
        doneAt && "opacity-60",
      )}
    >
      <div className="flex items-center justify-between gap-2 border-b border-zinc-200 px-3 py-1.5 dark:border-zinc-800">
        <span className="flex items-center gap-1.5 text-xs font-medium text-zinc-500 dark:text-zinc-400">
          <TerminalSquare className="h-3.5 w-3.5" />
          Prompt para o Claude Code
        </span>
        <div className="flex items-center gap-1">
          <Button size="sm" variant="ghost" icon={doneAt ? CheckCircle2 : Check} onClick={toggleDone}>
            {doneAt ? `Feito ${new Date(doneAt).toLocaleDateString("pt-BR")}` : "Marcar feito"}
          </Button>
          <Button size="sm" variant={copied ? "secondary" : "primary"} icon={copied ? Check : Copy} onClick={copy}>
            {copied ? "Copiado" : "Copiar"}
          </Button>
        </div>
      </div>
      <pre
        className={clsx(
          "whitespace-pre-wrap break-words px-3 py-2.5 font-mono text-[12.5px] leading-relaxed text-zinc-800 dark:text-zinc-200",
          compact && "max-h-24 overflow-y-auto",
        )}
      >
        {prompt}
      </pre>
    </div>
  );
}
