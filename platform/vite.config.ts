import react from "@vitejs/plugin-react";
import { defineConfig } from "vite";

// The web app runs on 5310 and forwards /api to the local server (4310).
export default defineConfig({
  root: "web",
  plugins: [react()],
  server: {
    host: "127.0.0.1",
    port: 5310,
    proxy: { "/api": "http://127.0.0.1:4310" },
  },
  build: { outDir: "../dist", emptyOutDir: true },
});
