import { useEffect, useState } from "react";
import type { Criteria, Idea, IdeaVerdict, IdeasOverview } from "../../shared/types";
import { api } from "./api";
import { Markdown } from "./components/Markdown";
import { PromptBox } from "./components/PromptBox";

const VERDICT: Record<IdeaVerdict, { label: string; className: string }> = {
  prototype: { label: "Pode virar protótipo", className: "verdict-scale" },
  review: { label: "Revisar", className: "verdict-iterate" },
  discard: { label: "Descartar", className: "verdict-kill" },
  blocked: { label: "Requisito falhando", className: "verdict-fix" },
};

const STATUS: Record<string, string> = {
  candidate: "Candidata",
  chosen: "Escolhida",
  prototype: "Em protótipo",
  rejected: "Descartada",
};

function ScoreBar({ score, criteria }: { score: number; criteria: Criteria }) {
  return (
    <div className="score">
      <div className="score-track" aria-hidden>
        <div className="score-fill" style={{ width: `${score}%` }} />
        <div className="score-mark" style={{ left: `${criteria.thresholds.review}%` }} />
        <div className="score-mark" style={{ left: `${criteria.thresholds.prototype}%` }} />
      </div>
      <strong>{score}</strong>
    </div>
  );
}

function IdeaCard({ idea, criteria, prompt }: { idea: Idea; criteria: Criteria; prompt: string | null }) {
  const verdict = VERDICT[idea.verdict];
  const [open, setOpen] = useState(false);
  return (
    <article className="card">
      <header className="game-header">
        <div>
          <div className="game-name">{idea.name}</div>
          <div className="muted">
            {STATUS[idea.status] ?? idea.status}
            {idea.slot ? ` · ${idea.slot}` : ""}
            {idea.genre ? ` · ${idea.genre}` : ""}
          </div>
        </div>
        <span className={`verdict ${verdict.className}`}>{verdict.label}</span>
      </header>
      {idea.hook && <p className="milestone">{idea.hook}</p>}
      <ScoreBar score={idea.score} criteria={criteria} />
      {idea.failedRequirements.length > 0 && (
        <p className="error">
          Falha em: {idea.failedRequirements.map((id) => criteria.requirements.find((r) => r.id === id)?.name ?? id).join(", ")}
        </p>
      )}
      {idea.missingScores.length > 0 && <p className="muted">Sem nota em: {idea.missingScores.join(", ")}</p>}
      <table className="criteria-table">
        <tbody>
          {criteria.criteria.map((criterion) => {
            const value = idea.scores[criterion.id] ?? 0;
            return (
              <tr key={criterion.id} title={criterion.question}>
                <td>{criterion.name}</td>
                <td className="muted">peso {criterion.weight}</td>
                <td>
                  <span className={`dots dots-${value}`} aria-label={`${value} de 3`}>
                    {"●".repeat(value)}
                    {"○".repeat(3 - value)}
                  </span>
                </td>
              </tr>
            );
          })}
        </tbody>
      </table>
      {prompt && <PromptBox prompt={prompt} id={`idea-${idea.id}`} />}
      <button className="secondary" onClick={() => setOpen(!open)}>
        {open ? "Esconder ficha" : "Ver ficha completa"}
      </button>
      {open && <Markdown text={idea.body} />}
    </article>
  );
}

export function IdeasPage() {
  const [data, setData] = useState<(IdeasOverview & { prompts: Record<string, string | null> }) | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    api
      .ideas()
      .then(setData)
      .catch((reason: Error) => setError(reason.message));
  }, []);

  if (error) return <p className="error">Erro: {error}</p>;
  if (!data) return <p className="muted">Carregando ideias...</p>;

  const groups = [
    { title: "Candidatas", ideas: data.ideas.filter((idea) => idea.status === "candidate" || idea.status === "chosen") },
    { title: "Em protótipo", ideas: data.ideas.filter((idea) => idea.status === "prototype") },
    { title: "Descartadas (histórico)", ideas: data.ideas.filter((idea) => idea.status === "rejected") },
  ];

  return (
    <>
      <section className="card focus">
        <h2>Nova ideia</h2>
        <p className="muted">
          Toda ideia é avaliada pelos critérios da aba Critérios e mercado (requisitos eliminatórios e nota ponderada de 0 a
          100). Protótipo a partir de {data.criteria.thresholds.prototype}; revisar a partir de {data.criteria.thresholds.review}.
          {data.freeSlots.length > 0 ? ` Slots livres: ${data.freeSlots.join(", ")}.` : " Nenhum slot livre agora."}
        </p>
        <PromptBox prompt={data.newIdeaPrompt} id="new-idea" />
      </section>
      {groups.map(
        (group) =>
          group.ideas.length > 0 && (
            <section key={group.title}>
              <h2 className="section-title">{group.title}</h2>
              <div className="games">
                {group.ideas.map((idea) => (
                  <IdeaCard key={idea.id} idea={idea} criteria={data.criteria} prompt={data.prompts[idea.id]} />
                ))}
              </div>
            </section>
          ),
      )}
    </>
  );
}
