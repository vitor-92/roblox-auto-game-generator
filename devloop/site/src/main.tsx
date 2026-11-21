import "@fontsource-variable/inter";
import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import { App } from "./App";
import { LanguageProvider } from "./language";
import { rememberVisit } from "./source";
import "./styles.css";

const root = document.getElementById("root");
if (!root) throw new Error("missing #root");
rememberVisit();
createRoot(root).render(
  <StrictMode>
    <LanguageProvider>
      <App />
    </LanguageProvider>
  </StrictMode>,
);
