import { AlertTriangle } from "lucide-react";
import { lazy, Suspense, useCallback, useEffect, useState } from "react";
import type { PortfolioOverview } from "../../shared/types";
import { api } from "./api";
import { Shell, type Route } from "./layout/Shell";
import { Clips } from "./pages/Clips";
import { Ideas } from "./pages/Ideas";
import { Knowledge } from "./pages/Knowledge";
import { Overview } from "./pages/Overview";
import { Card, EmptyState, Skeleton } from "./ui";

// Charts are heavy; load the game page only when it is opened.
const GameDetail = lazy(() => import("./pages/GameDetail").then((module) => ({ default: module.GameDetail })));

function parseRoute(hash: string): Route {
  const game = /^#\/game\/([\w-]+)/.exec(hash);
  if (game) return { page: "game", slot: game[1] };
  if (hash.startsWith("#/clips")) return { page: "clips" };
  if (hash.startsWith("#/ideas")) return { page: "ideas" };
  if (hash.startsWith("#/criteria")) return { page: "knowledge" };
  return { page: "overview" };
}

function useRoute(): Route {
  const [route, setRoute] = useState(() => parseRoute(window.location.hash));
  useEffect(() => {
    const update = () => {
      setRoute(parseRoute(window.location.hash));
      window.scrollTo({ top: 0 });
    };
    window.addEventListener("hashchange", update);
    return () => window.removeEventListener("hashchange", update);
  }, []);
  return route;
}

export function App() {
  const route = useRoute();
  const [data, setData] = useState<PortfolioOverview | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);
  const [version, setVersion] = useState(0);

  const load = useCallback(async (fresh: boolean) => {
    setLoading(true);
    setError(null);
    try {
      if (fresh) await api.refresh();
      setData(await api.portfolio());
      setVersion((value) => value + 1);
    } catch (reason) {
      setError(reason instanceof Error ? reason.message : String(reason));
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void load(false);
  }, [load]);

  let page;
  if (route.page === "clips") {
    page = <Clips data={data} />;
  } else if (error && !data) {
    page = (
      <Card>
        <EmptyState icon={AlertTriangle} title="Servidor local indisponível">
          {error}. Rode <code className="font-mono">npm run dev</code> na pasta platform.
        </EmptyState>
      </Card>
    );
  } else if (route.page === "game") {
    page = (
      <Suspense fallback={<Skeleton className="h-96" />}>
        <GameDetail key={`${route.slot}-${version}`} slot={route.slot} />
      </Suspense>
    );
  } else if (route.page === "ideas") {
    page = <Ideas key={version} />;
  } else if (route.page === "knowledge") {
    page = <Knowledge key={version} />;
  } else if (data) {
    page = <Overview data={data} />;
  } else {
    page = (
      <div className="space-y-6">
        <Skeleton className="h-10 w-56" />
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
          {[0, 1, 2, 3].map((i) => (
            <Skeleton key={i} className="h-28" />
          ))}
        </div>
        <Skeleton className="h-48" />
      </div>
    );
  }

  return (
    <Shell route={route} data={data} loading={loading} onRefresh={() => void load(true)}>
      {page}
    </Shell>
  );
}
