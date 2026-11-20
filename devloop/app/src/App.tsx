import { useCallback, useEffect, useState } from "react";
import { core, type ProjectRow } from "./core";
import { Shell, type Route } from "./layout/Shell";
import { Account } from "./pages/Account";
import { Ideas } from "./pages/Ideas";
import { Legal } from "./pages/Legal";
import { Launch } from "./pages/Launch";
import { Notifications } from "./pages/Notifications";
import { Dashboard } from "./pages/Dashboard";
import { KeySettings } from "./pages/KeySettings";
import { Project } from "./pages/Project";
import { Projects } from "./pages/Projects";

export function parseRoute(hash: string): Route {
  const project = /^#\/project\/(.+)$/.exec(hash);
  if (project) {
    try {
      return { page: "project", path: decodeURIComponent(project[1]) };
    } catch {
      return { page: "projects" };
    }
  }
  if (hash.startsWith("#/key")) return { page: "key" };
  if (hash.startsWith("#/legal/terms")) return { page: "legal", kind: "terms" };
  if (hash.startsWith("#/legal/privacy")) return { page: "legal", kind: "privacy" };
  if (hash.startsWith("#/account")) return { page: "account" };
  if (hash.startsWith("#/ideas")) return { page: "ideas" };
  if (hash.startsWith("#/notifications")) return { page: "notifications" };
  const launch = /^#\/launch\/(.+)$/.exec(hash);
  if (launch) {
    try {
      return { page: "launch", path: decodeURIComponent(launch[1]) };
    } catch {
      return { page: "projects" };
    }
  }
  const dashboard = /^#\/dashboard\/(.+)$/.exec(hash);
  if (dashboard) {
    try {
      return { page: "dashboard", path: decodeURIComponent(dashboard[1]) };
    } catch {
      return { page: "projects" };
    }
  }
  return { page: "projects" };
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
  const [projects, setProjects] = useState<ProjectRow[] | null>(null);

  // The sidebar list; pages refresh it after creating, adding or removing.
  const refresh = useCallback(() => {
    core.listProjects().then(setProjects, () => setProjects(null));
  }, []);

  useEffect(() => {
    refresh();
  }, [refresh, route]);

  let page;
  if (route.page === "key") {
    page = <KeySettings />;
  } else if (route.page === "account") {
    page = <Account />;
  } else if (route.page === "ideas") {
    page = <Ideas />;
  } else if (route.page === "launch") {
    const row = projects?.find((p) => p.path === route.path);
    page = <Launch key={route.path} path={route.path} name={row?.name ?? route.path.split(/[\\/]/).pop() ?? route.path} />;
  } else if (route.page === "legal") {
    page = <Legal kind={route.kind} />;
  } else if (route.page === "notifications") {
    page = <Notifications />;
  } else if (route.page === "dashboard") {
    const row = projects?.find((p) => p.path === route.path);
    page = <Dashboard key={route.path} path={route.path} name={row?.name ?? route.path.split(/[\\/]/).pop() ?? route.path} />;
  } else if (route.page === "project") {
    const row = projects?.find((p) => p.path === route.path);
    page = <Project key={route.path} path={route.path} name={row?.name ?? route.path.split(/[\\/]/).pop() ?? route.path} />;
  } else {
    page = <Projects onChanged={refresh} />;
  }

  return (
    <Shell route={route} projects={projects}>
      {page}
    </Shell>
  );
}
