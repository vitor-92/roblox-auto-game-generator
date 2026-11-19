import { AlertTriangle, BookOpen, Globe2, Scale } from "lucide-react";
import { useEffect, useState } from "react";
import type { Knowledge as KnowledgeData } from "../../../shared/types";
import { api } from "../api";
import { Markdown } from "../components/Markdown";
import { Badge, Card, CardBody, CardHeader, EmptyState, PageHeader, Skeleton, Tabs } from "../ui";

type Tab = "criteria" | "market";

export function Knowledge() {
  const [data, setData] = useState<KnowledgeData | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [tab, setTab] = useState<Tab>("criteria");

  useEffect(() => {
    api
      .knowledge()
      .then(setData)
      .catch((reason: Error) => setError(reason.message));
  }, []);

  if (error)
    return (
      <Card>
        <EmptyState icon={AlertTriangle} title="Não foi possível carregar a base">
          {error}
        </EmptyState>
      </Card>
    );
  if (!data) return <Skeleton className="h-96" />;

  const updated = /updated:\s*(\S+)/.exec(data.market ?? "")?.[1];

  return (
    <div className="space-y-6">
      <PageHeader
        title="Critérios e mercado"
        description="A base usada para decidir quais projetos entram no portfólio. Editada no repositório; a plataforma lê sempre a versão atual."
      />
      <Tabs
        value={tab}
        onChange={setTab}
        items={[
          { value: "criteria", label: "Critérios para projetos novos" },
          { value: "market", label: "Dados de mercado" },
        ]}
      />

      {tab === "criteria" && (
        <div className="grid grid-cols-1 gap-6 xl:grid-cols-3">
          <Card className="xl:col-span-2">
            <CardHeader icon={BookOpen} title="Como escolhemos projetos" description="portfolio/CRITERIA.md" />
            <CardBody>{data.criteriaDoc ? <Markdown text={data.criteriaDoc} /> : <p className="text-sm text-zinc-500">Arquivo não encontrado.</p>}</CardBody>
          </Card>
          <div className="space-y-6">
            <Card>
              <CardHeader
                icon={Scale}
                title="Pesos da nota"
                description={`Soma 100. Cada critério vale de 0 a ${data.criteria.maxScore ?? 3}; no papel o máximo é ${data.criteria.paperMax ?? 3}. Portões: ${data.criteria.criteria.filter((c) => c.min !== undefined).map((c) => `${c.name} ≥ ${c.min}`).join(", ")}.`}
              />
              <CardBody className="space-y-5">
                {data.criteria.pillars.map((pillar) => {
                  const items = data.criteria.criteria.filter((criterion) => criterion.pillar === pillar.id);
                  return (
                    <div key={pillar.id} className="space-y-2.5">
                      <div className="flex justify-between text-xs font-semibold uppercase tracking-wide text-zinc-500 dark:text-zinc-400">
                        <span>{pillar.name}</span>
                        <span>{items.reduce((total, criterion) => total + criterion.weight, 0)}</span>
                      </div>
                      {items.map((criterion) => (
                        <div key={criterion.id} title={criterion.question}>
                          <div className="mb-1 flex justify-between text-sm">
                            <span className="text-zinc-700 dark:text-zinc-300">{criterion.name}</span>
                            <span className="tabular-nums text-zinc-500">{criterion.weight}</span>
                          </div>
                          <div className="h-1.5 rounded-full bg-zinc-100 dark:bg-zinc-800">
                            <div className="h-full rounded-full bg-indigo-500" style={{ width: `${(criterion.weight / 15) * 100}%` }} />
                          </div>
                        </div>
                      ))}
                    </div>
                  );
                })}
              </CardBody>
            </Card>
            <Card>
              <CardHeader title="Requisitos eliminatórios" description="Qualquer “não” bloqueia a ideia." />
              <ul className="divide-y divide-zinc-100 dark:divide-zinc-800">
                {data.criteria.requirements.map((requirement) => (
                  <li key={requirement.id} className="px-5 py-2.5">
                    <div className="text-sm font-medium text-zinc-800 dark:text-zinc-200">{requirement.name}</div>
                    <div className="text-xs text-zinc-500 dark:text-zinc-400">{requirement.question}</div>
                  </li>
                ))}
              </ul>
            </Card>
          </div>
        </div>
      )}

      {tab === "market" && (
        <Card>
          <CardHeader
            icon={Globe2}
            title="Mercado do Roblox"
            description="portfolio/MARKET.md"
            action={updated ? <Badge>Atualizado {updated}</Badge> : undefined}
          />
          <CardBody>{data.market ? <Markdown text={data.market} /> : <p className="text-sm text-zinc-500">Arquivo não encontrado.</p>}</CardBody>
        </Card>
      )}
    </div>
  );
}
