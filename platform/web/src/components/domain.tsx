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

// Shows the first step not marked done. Marking it done reveals the next
// step at once; "Voltar" unmarks the last one. When Claude has done the work
// the server sends a new list from the repository's state.
export function PromptBox({ steps, id, compact = false }: { steps: string[]; id: string; compact?: boolean }) {
  const [marks, setMarks] = useState<Record<string, string>>({});
  const [copied, setCopied] = useState(false);
  const stepsKey = steps.join("\n");

  useEffect(() => setMarks(readDone()), [id, stepsKey]);

  const keyOf = (prompt: string) => `${id}::${prompt}`;
  const index = steps.findIndex((prompt) => !marks[keyOf(prompt)]);
  const allDone = index === -1;
  const current = allDone ? steps[steps.length - 1] : steps[index];
  const lastDone = allDone ? steps.length - 1 : index - 1;
  const next = !allDone && index + 1 < steps.length ? steps[index + 1] : null;
  const doneAt = allDone && current ? marks[keyOf(current)] : null;

  if (!current) return null;

  const copy = async () => {
    try {
      await navigator.clipboard.writeText(current);
      setCopied(true);
      setTimeout(() => setCopied(false), 1600);
    } catch {
      setCopied(false);
    }
  };

  const markDone = () => {
    const done = readDone();
    done[keyOf(current)] = new Date().toISOString();
    writeDone(done);
    setMarks(done);
    setCopied(false);
  };

  const undo = () => {
    if (lastDone < 0) return;
    const done = readDone();
    delete done[keyOf(steps[lastDone])];
    writeDone(done);
    setMarks(done);
  };

  return (
    <div
      className={clsx(
        "overflow-hidden rounded-lg border border-zinc-200 bg-zinc-50 dark:border-zinc-800 dark:bg-zinc-950",
        allDone && "opacity-60",
      )}
    >
      <div className="flex items-center justify-between gap-2 border-b border-zinc-200 px-3 py-1.5 dark:border-zinc-800">
        <span className="flex items-center gap-1.5 text-xs font-medium text-zinc-500 dark:text-zinc-400">
          <TerminalSquare className="h-3.5 w-3.5" />
          Prompt para o Claude Code
          {steps.length > 1 && (
            <span className="text-zinc-400 dark:text-zinc-500">
              · passo {allDone ? steps.length : index + 1} de {steps.length}
            </span>
          )}
        </span>
        <div className="flex items-center gap-1">
          {lastDone >= 0 && (
            <Button size="sm" variant="ghost" onClick={undo}>
              {allDone && doneAt ? `Feito ${new Date(doneAt).toLocaleDateString("pt-BR")} · desfazer` : "Voltar"}
            </Button>
          )}
          {!allDone && (
            <Button size="sm" variant="ghost" icon={Check} onClick={markDone}>
              Marcar feito
            </Button>
          )}
          <Button size="sm" variant={copied ? "secondary" : "primary"} icon={copied ? Check : Copy} onClick={copy}>
            {copied ? "Copiado" : "Copiar"}
          </Button>
        </div>
      </div>
      {allDone && (
        <p className="flex items-center gap-1.5 border-b border-zinc-200 px-3 py-2 text-xs text-zinc-600 dark:border-zinc-800 dark:text-zinc-300">
          <CheckCircle2 className="h-3.5 w-3.5 shrink-0" />
          Todos os passos feitos. Quando o Claude terminar, clique em Atualizar: o próximo passo vem do estado novo do
          repositório.
        </p>
      )}
      <pre
        className={clsx(
          "whitespace-pre-wrap break-words px-3 py-2.5 font-mono text-[12.5px] leading-relaxed text-zinc-800 dark:text-zinc-200",
          compact && "max-h-24 overflow-y-auto",
        )}
      >
        {current}
      </pre>
      {next && (
        <p className="truncate border-t border-zinc-200 px-3 py-1.5 text-xs text-zinc-500 dark:border-zinc-800 dark:text-zinc-400">
          Depois: {next}
        </p>
      )}
    </div>
  );
}
