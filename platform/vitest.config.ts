import { defineConfig } from "vitest/config";

// Tests run from the platform folder (vite.config.ts roots the app at web/).
export default defineConfig({
  test: { root: ".", include: ["tests/**/*.test.ts"] },
});
