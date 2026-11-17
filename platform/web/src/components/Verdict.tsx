import type { Recommendation } from "../../../shared/types";

const LABEL: Record<Recommendation["verdict"], string> = {
  build: "Construir",
  collect: "Coletar dados",
  iterate: "Iterar",
  scale: "Escalar",
  kill: "Encerrar",
  fix: "Corrigir",
};

export function Verdict({ recommendation }: { recommendation: Recommendation }) {
  return <span className={`verdict verdict-${recommendation.verdict}`}>{LABEL[recommendation.verdict]}</span>;
}
