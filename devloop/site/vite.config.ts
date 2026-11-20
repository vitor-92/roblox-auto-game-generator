import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";

// The website: a static build (dist/) that talks to the PilotBlox API from the browser.
export default defineConfig({
  plugins: [react()],
  server: { port: 5320, strictPort: true },
});
