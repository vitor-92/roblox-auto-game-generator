import { useCallback, useEffect, useState } from "react";
import type { PortfolioOverview } from "../../shared/types";
import { api } from "./api";
import { GamePage } from "./GamePage";
import { Portfolio } from "./Portfolio";

function useHash(): string {
  const [hash, setHash] = useState(window.location.hash);
  useEffect(() => {
    const update = () => setHash(window.location.hash);
    window.addEventListener("hashchange", update);
    return () => window.removeEventListener("hashchange", update);
  }, []);
  return hash;
}

export function App() {
  const hash = useHash();
  const [data, setData] = useState<PortfolioOverview | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

  const load = useCallback(async (fresh: boolean) => {
    setLoading(true);
    setError(null);
    try {
      if (fresh) await api.refresh();
      setData(await api.portfolio());
    } catch (reason) {
      setError(reason instanceof Error ? reason.message : String(reason));
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void load(false);
  }, [load]);

  const gameMatch = /^#\/game\/([\w-]+)/.exec(hash);

  return (
    <div className="page">
      <header className="topbar">
        <a href="#/" className="brand">
          Autogaming
        </a>
        <div className="topbar-actions">
          {data && <span className="muted">Atualizado {new Date(data.generatedAt).toLocaleTimeString("pt-BR")}</span>}
          <button onClick={() => void load(true)} disabled={loading}>
            {loading ? "Atualizando..." : "Atualizar dados"}
          </button>
        </div>
      </header>
      <main>
        {error && <p className="error">Erro: {error}. O servidor local está rodando (npm run dev)?</p>}
        {gameMatch ? (
          <GamePage slot={gameMatch[1]} key={`${gameMatch[1]}-${data?.generatedAt ?? ""}`} />
        ) : data ? (
          <Portfolio data={data} />
        ) : (
          !error && <p className="muted">Carregando portfólio...</p>
        )}
      </main>
    </div>
  );
}
