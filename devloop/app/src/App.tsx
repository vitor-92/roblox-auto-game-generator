import { useCallback, useEffect, useState } from "react";
import { core, type ProjectRow } from "./core";
import { Shell } from "./layout/Shell";
import { Ideas } from "./pages/Ideas";
import { Plans } from "./pages/Plans";
import { Legal } from "./pages/Legal";
import { Notifications } from "./pages/Notifications";
import { Project } from "./pages/Project";
import { Projects } from "./pages/Projects";
import { TikTok } from "./pages/TikTok";
import { Settings } from "./pages/Settings";
import { parseRoute, type Route } from "./routes";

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
  const [projects, setProjects] = useState<ProjectRow[] | null>(null);

  // The sidebar list; pages refresh it after creating, adding or removing.
  const refresh = useCallback(() => {
    core.listProjects().then(setProjects, () => setProjects(null));
  }, []);

  useEffect(() => {
    refresh();
  }, [refresh, route]);

  let page;
  if (route.page === "settings") {
    page = <Settings tab={route.tab} />;
  } else if (route.page === "ideas") {
    page = <Ideas id={route.id} />;
  } else if (route.page === "tiktok") {
    page = <TikTok projects={projects} />;
  } else if (route.page === "plans") {
    page = <Plans />;
  } else if (route.page === "legal") {
    page = <Legal kind={route.kind} />;
  } else if (route.page === "notifications") {
    page = <Notifications />;
  } else if (route.page === "project") {
    const row = projects?.find((p) => p.path === route.path);
    page = <Project key={route.path} path={route.path} stage={route.stage} file={route.file} name={row?.name ?? route.path.split(/[\\/]/).pop() ?? route.path} />;
  } else {
    page = <Projects create={route.create === true} onChanged={refresh} />;
  }

  return (
    <Shell route={route} projects={projects}>
      {page}
    </Shell>
  );
}
