import react from "@vitejs/plugin-react";
import autoprefixer from "autoprefixer";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import tailwindcss from "tailwindcss";
import { defineConfig } from "vite";

const here = dirname(fileURLToPath(import.meta.url));

// The web app runs on 5310 and forwards /api to the local server (4310).
export default defineConfig({
  root: "web",
  plugins: [react()],
  css: {
    postcss: { plugins: [tailwindcss({ config: join(here, "tailwind.config.js") }), autoprefixer()] },
  },
  server: {
    host: "127.0.0.1",
    port: 5310,
    proxy: { "/api": "http://127.0.0.1:4310" },
  },
  build: { outDir: "../dist", emptyOutDir: true },
});
