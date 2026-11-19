import clsx from "clsx";
import { AlertTriangle, ChevronDown, Lightbulb, Plus, RotateCcw, Sparkles, Trash2 } from "lucide-react";
import { useEffect, useState } from "react";
import type { Criteria, Idea, IdeasOverview } from "../../../shared/types";
import { api } from "../api";
import { Markdown } from "../components/Markdown";
import { IdeaVerdictBadge, PromptBox } from "../components/domain";
import { Badge, Button, Card, CardBody, CardHeader, EmptyState, PageHeader, Skeleton, Tabs } from "../ui";

type Data = IdeasOverview & { prompts: Record<string, string[]> };
type Filter = "candidates" | "prototype" | "rejected";

const STATUS_LABEL: Record<string, string> = {
  candidate: "Candidata",
  chosen: "Escolhida",
  prototype: "Em protótipo",
  rejected: "Descartada",
};

function ScoreRing({ score, criteria }: { score: number; criteria: Criteria }) {
  const color =
    score >= criteria.thresholds.prototype ? "text-emerald-500" : score >= criteria.thresholds.review ? "text-violet-500" : "text-rose-500";
  const radius = 22;
  const circumference = 2 * Math.PI * radius;
  return (
    <div className="relative h-14 w-14 shrink-0">
      <svg className="h-14 w-14 -rotate-90" viewBox="0 0 56 56" aria-hidden>
        <circle cx="28" cy="28" r={radius} fill="none" strokeWidth="5" className="stroke-zinc-100 dark:stroke-zinc-800" />
        <circle
          cx="28"
          cy="28"
          r={radius}
          fill="none"
          strokeWidth="5"
          strokeLinecap="round"
          stroke="currentColor"
          className={color}
          strokeDasharray={circumference}
          strokeDashoffset={circumference * (1 - score / 100)}
        />
      </svg>
      <span className="absolute inset-0 flex items-center justify-center text-sm font-semibold tabular-nums">{Math.round(score)}</span>
    </div>
  );
}

function ScoreDots({ value }: { value: number }) {
  return (
    <span className="flex gap-1" aria-label={`${value} de 4`}>
      {[1, 2, 3, 4].map((step) => (
        <span
          key={step}
          className={clsx(
            "h-2 w-5 rounded-full",
            step <= value ? (value >= 2 ? "bg-emerald-500" : "bg-amber-500") : "bg-zinc-200 dark:bg-zinc-700",
          )}
        />
      ))}
    </span>
  );
}

// Discard (with a reason) or reactivate an idea. Writes the idea file through
// the local API; the change shows up in git like any other edit.
function StatusActions({ idea, onChanged }: { idea: Idea; onChanged: () => void }) {
  const [asking, setAsking] = useState(false);
  const [reason, setReason] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const send = async (status: "rejected" | "candidate") => {
    setBusy(true);
    setError(null);
    try {
      await api.setIdeaStatus(idea.id, status, reason);
      setAsking(false);
      setReason("");
      onChanged();
    } catch (cause) {
      setError(cause instanceof Error ? cause.message : String(cause));
    } finally {
      setBusy(false);
    }
  };

  if (idea.status === "rejected") {
    return (
      <div className="flex items-center justify-between gap-3 border-t border-zinc-100 px-5 py-3 dark:border-zinc-800">
        <span className="text-xs text-zinc-500 dark:text-zinc-400">{error ?? "Descartada. O motivo está na ficha."}</span>
        <Button size="sm" icon={RotateCcw} disabled={busy} onClick={() => void send("candidate")}>
          Reativar
        </Button>
      </div>
    );
  }

  if (!asking) {
    return (
      <div className="flex justify-end border-t border-zinc-100 px-5 py-3 dark:border-zinc-800">
        <Button size="sm" variant="ghost" icon={Trash2} onClick={() => setAsking(true)}>
          Descartar ideia
        </Button>
      </div>
    );
  }

  return (
    <div className="space-y-2 border-t border-zinc-100 px-5 py-3 dark:border-zinc-800">
      <label className="block text-sm font-medium text-zinc-800 dark:text-zinc-200" htmlFor={`reason-${idea.id}`}>
        Por que descartar {idea.name}?
      </label>
      <textarea
        id={`reason-${idea.id}`}
        value={reason}
        onChange={(event) => setReason(event.target.value)}
        rows={2}
        maxLength={500}
        placeholder="O motivo fica registrado na ficha e vira lição para as próximas ideias."
        className="focus-ring w-full rounded-lg border border-zinc-200 bg-white px-3 py-2 text-sm dark:border-zinc-700 dark:bg-zinc-950"
      />
      {idea.slot && (
        <p className="text-xs text-zinc-500 dark:text-zinc-400">
          Esta ideia está no {idea.slot}. Descartar a ficha não mexe no jogo nem no slot.
        </p>
      )}
      {error && <p className="text-sm text-rose-600 dark:text-rose-400">{error}</p>}
      <div className="flex justify-end gap-2">
        <Button size="sm" variant="ghost" disabled={busy} onClick={() => setAsking(false)}>
          Cancelar
        </Button>
        <Button
          size="sm"
          icon={Trash2}
          disabled={busy || reason.trim().length < 3}
          className="border-rose-200 text-rose-700 hover:bg-rose-50 dark:border-rose-500/30 dark:text-rose-300 dark:hover:bg-rose-500/10"
          onClick={() => void send("rejected")}
        >
          Descartar
        </Button>
      </div>
    </div>
  );
}

function IdeaCard({
  idea,
  criteria,
  steps,
  onChanged,
}: {
  idea: Idea;
  criteria: Criteria;
  steps: string[];
  onChanged: () => void;
}) {
  const [open, setOpen] = useState(false);
  return (
    <Card className="flex flex-col">
      <div className="flex items-start gap-4 p-5">
        <ScoreRing score={idea.score} criteria={criteria} />
        <div className="min-w-0 flex-1">
          <div className="flex flex-wrap items-center gap-2">
            <h3 className="font-semibold text-zinc-900 dark:text-zinc-50">{idea.name}</h3>
            <IdeaVerdictBadge verdict={idea.verdict} />
          </div>
          <div className="mt-0.5 flex flex-wrap gap-x-2 text-xs text-zinc-500 dark:text-zinc-400">
            <span>{STATUS_LABEL[idea.status] ?? idea.status}</span>
            {idea.slot && <span>· {idea.slot}</span>}
            {idea.genre && <span>· {idea.genre}</span>}
            {idea.viability && (
              <span title={criteria.viability[idea.viability] ?? ""}>· viabilidade {idea.viability}</span>
            )}
          </div>
          {idea.hook && <p className="mt-2 text-sm text-zinc-600 dark:text-zinc-300">{idea.hook}</p>}
        </div>
      </div>

      {idea.failedRequirements.length > 0 && (
        <div className="mx-5 mb-3 flex items-start gap-2 rounded-lg bg-rose-50 px-3 py-2 text-sm text-rose-700 dark:bg-rose-500/10 dark:text-rose-300">
          <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0" />
          Falha em: {idea.failedRequirements.map((id) => criteria.requirements.find((r) => r.id === id)?.name ?? id).join(", ")}
        </div>
      )}

      <div className="divide-y divide-zinc-100 border-t border-zinc-100 dark:divide-zinc-800 dark:border-zinc-800">
        {idea.pillars.map((pillar) => (
          <div key={pillar.id} className="px-5 py-3">
            <div className="flex items-center justify-between gap-2">
              <span className="text-xs font-semibold uppercase tracking-wide text-zinc-500 dark:text-zinc-400">{pillar.name}</span>
              <span className={clsx("text-xs font-medium tabular-nums", pillar.passed ? "text-zinc-500" : "text-rose-600 dark:text-rose-400")}>
                {pillar.points.toLocaleString("pt-BR")}/{pillar.max}
              </span>
            </div>
            <div className="relative mt-1.5 h-1.5 rounded-full bg-zinc-100 dark:bg-zinc-800" title={criteria.gate > 0 ? `Portão: ${Math.round(criteria.gate * 100)}% dos pontos` : "Portões por critério"}>
              <div
                className={clsx("h-full rounded-full", pillar.passed ? "bg-indigo-500" : "bg-rose-500")}
                style={{ width: `${(pillar.points / pillar.max) * 100}%` }}
              />
              {criteria.gate > 0 && <div className="absolute -top-0.5 h-2.5 w-0.5 bg-zinc-400" style={{ left: `${criteria.gate * 100}%` }} />}
            </div>
            <div className="mt-3 grid grid-cols-1 gap-x-6 gap-y-2 sm:grid-cols-2">
              {criteria.criteria
                .filter((criterion) => criterion.pillar === pillar.id)
                .map((criterion) => {
                  const value = idea.scores[criterion.id] ?? 0;
                  return (
                    <div
                      key={criterion.id}
                      className="flex items-center justify-between gap-2 text-sm"
                      title={`${criterion.question}\nNota ${value}: ${criterion.anchors[value] ?? ""}`}
                    >
                      <span className="truncate text-zinc-600 dark:text-zinc-300">{criterion.name}</span>
                      <ScoreDots value={value} />
                    </div>
                  );
                })}
            </div>
          </div>
        ))}
      </div>

      {idea.failedGates.length > 0 && (
        <div className="mx-5 my-3 flex items-start gap-2 rounded-lg bg-rose-50 px-3 py-2 text-sm text-rose-700 dark:bg-rose-500/10 dark:text-rose-300">
          <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0" />
          Abaixo do portão: {idea.failedGates.join(", ")}. Sem isso a ideia não passa de “revisar”.
        </div>
      )}

      {Object.values(idea.prediction).some((value) => value !== "sem previsão") && (
        <div className="flex flex-wrap gap-x-5 gap-y-1 border-t border-zinc-100 px-5 py-3 text-xs text-zinc-500 dark:border-zinc-800 dark:text-zinc-400">
          <span className="font-semibold uppercase tracking-wide">Previsão</span>
          <span>D1 {idea.prediction.d1}</span>
          <span>Sessão {idea.prediction.sessionMinutes} min</span>
          <span>CCU em 14 dias: {idea.prediction.ccu14d}</span>
        </div>
      )}

      {steps.length > 0 && (
        <div className="border-t border-zinc-100 px-5 py-4 dark:border-zinc-800">
          <PromptBox steps={steps} id={`idea-${idea.id}`} compact />
        </div>
      )}

      <StatusActions idea={idea} onChanged={onChanged} />

      <button
        onClick={() => setOpen(!open)}
        className="focus-ring mt-auto flex items-center justify-center gap-1 border-t border-zinc-100 py-2.5 text-sm font-medium text-zinc-600 hover:bg-zinc-50 dark:border-zinc-800 dark:text-zinc-300 dark:hover:bg-zinc-800/50"
      >
        {open ? "Esconder ficha" : "Ver ficha completa"}
        <ChevronDown className={clsx("h-4 w-4 transition-transform", open && "rotate-180")} />
      </button>
      {open && (
        <div className="border-t border-zinc-100 px-5 py-4 dark:border-zinc-800">
          <Markdown text={idea.body} />
        </div>
      )}
    </Card>
  );
}

export function Ideas() {
  const [data, setData] = useState<Data | null>(null);
  const [error, setError] = useState<string | null>(null);
  // Until the user picks a tab, show the first one that has ideas.
  const [chosen, setFilter] = useState<Filter | null>(null);

  const load = () => {
    api
      .ideas()
      .then(setData)
      .catch((reason: Error) => setError(reason.message));
  };
  useEffect(load, []);

  if (error)
    return (
      <Card>
        <EmptyState icon={AlertTriangle} title="Não foi possível carregar as ideias">
          {error}
        </EmptyState>
      </Card>
    );
  if (!data)
    return (
      <div className="space-y-6">
        <Skeleton className="h-10 w-48" />
        <div className="grid gap-6 lg:grid-cols-2">
          <Skeleton className="h-80" />
          <Skeleton className="h-80" />
        </div>
      </div>
    );

  const groups: Record<Filter, Idea[]> = {
    candidates: data.ideas.filter((idea) => idea.status === "candidate" || idea.status === "chosen"),
    prototype: data.ideas.filter((idea) => idea.status === "prototype"),
    rejected: data.ideas.filter((idea) => idea.status === "rejected"),
  };
  const order: Filter[] = ["candidates", "prototype", "rejected"];
  const filter = chosen ?? order.find((key) => groups[key].length > 0) ?? "candidates";
  const shown = groups[filter];

  return (
    <div className="space-y-6">
      <PageHeader
        title="Ideias"
        description={`Nota de 0 a 100 em nove critérios. Com ${data.criteria.thresholds.prototype} ou mais e os portões, a ideia ganha um teste de brinquedo de 2 a 3 dias; revisão a partir de ${data.criteria.thresholds.review}. A nota escolhe o que testar, não o que construir.`}
      />

      <Card>
        <CardHeader
          icon={Plus}
          title="Gerar ideias novas"
          description={
            data.freeSlots.length > 0
              ? `Slots livres: ${data.freeSlots.join(", ")}.`
              : "Nenhum slot livre agora: ideias novas entram na fila."
          }
          action={<Badge tone="blue" icon={Sparkles}>{data.ideas.length} ideias avaliadas</Badge>}
        />
        <CardBody>
          <PromptBox steps={[data.newIdeaPrompt]} id="new-idea" />
        </CardBody>
      </Card>

      <Tabs
        value={filter}
        onChange={setFilter}
        items={[
          { value: "candidates", label: "Candidatas", count: groups.candidates.length },
          { value: "prototype", label: "Em protótipo", count: groups.prototype.length },
          { value: "rejected", label: "Descartadas", count: groups.rejected.length },
        ]}
      />

      {shown.length === 0 ? (
        <Card>
          <EmptyState icon={Lightbulb} title="Nenhuma ideia aqui">
            Use o prompt acima para gerar ideias novas.
          </EmptyState>
        </Card>
      ) : (
        <div className="grid grid-cols-1 items-start gap-6 lg:grid-cols-2">
          {shown.map((idea) => (
            <IdeaCard key={idea.id} idea={idea} criteria={data.criteria} steps={data.prompts[idea.id] ?? []} onChanged={load} />
          ))}
        </div>
      )}
    </div>
  );
}
