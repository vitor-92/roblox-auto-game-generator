import "@fontsource-variable/inter";
import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import { App } from "./App";
import { LanguageProvider } from "./language";
import "./styles.css";

// Theme before the first paint. It lives here, not in an inline <script>,
// because the app's CSP forbids inline scripts.
try {
  const saved = localStorage.getItem("pilotblox.theme");
  const dark = saved ? saved === "dark" : matchMedia("(prefers-color-scheme: dark)").matches;
  document.documentElement.classList.toggle("dark", dark);
} catch {
  // storage unavailable: keep the default theme
}

function start() {
  const root = document.getElementById("root");
  if (!root) throw new Error("missing #root");
  createRoot(root).render(
    <StrictMode>
      <LanguageProvider>
        <App />
      </LanguageProvider>
    </StrictMode>,
  );
}

// "?demo" on the dev server shows the interface with sample data in a plain
// browser (design work, screenshots). The shipped app never loads it.
if (import.meta.env.DEV && new URLSearchParams(window.location.search).has("demo")) {
  void import("../demo/mock").then(start);
} else {
  start();
}
