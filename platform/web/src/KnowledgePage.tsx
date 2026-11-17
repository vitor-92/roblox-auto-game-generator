import { useEffect, useState } from "react";
import type { Knowledge } from "../../shared/types";
import { api } from "./api";
import { Markdown } from "./components/Markdown";

// The knowledge base new projects are judged against: market data
// (portfolio/MARKET.md) and selection criteria (portfolio/CRITERIA.md).
export function KnowledgePage() {
  const [data, setData] = useState<Knowledge | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [tab, setTab] = useState<"criteria" | "market">("criteria");

  useEffect(() => {
    api
      .knowledge()
      .then(setData)
      .catch((reason: Error) => setError(reason.message));
  }, []);

  if (error) return <p className="error">Erro: {error}</p>;
  if (!data) return <p className="muted">Carregando...</p>;

  const updated = /updated:\s*(\S+)/.exec(data.market ?? "")?.[1];
  return (
    <>
      <div className="tabs" role="tablist">
        <button className={tab === "criteria" ? "" : "secondary"} onClick={() => setTab("criteria")} role="tab">
          Critérios para projetos novos
        </button>
        <button className={tab === "market" ? "" : "secondary"} onClick={() => setTab("market")} role="tab">
          Mercado {updated ? `(atualizado ${updated})` : ""}
        </button>
      </div>
      <section className="card">
        {tab === "criteria" ? (
          data.criteriaDoc ? <Markdown text={data.criteriaDoc} /> : <p className="muted">portfolio/CRITERIA.md não encontrado.</p>
        ) : data.market ? (
          <Markdown text={data.market} />
        ) : (
          <p className="muted">portfolio/MARKET.md não encontrado.</p>
        )}
        <p className="muted">
          Fonte: {tab === "criteria" ? "portfolio/CRITERIA.md e portfolio/criteria.json" : "portfolio/MARKET.md"}. Para mudar,
          edite o arquivo no repositório (ou peça ao Claude Code).
        </p>
      </section>
    </>
  );
}
