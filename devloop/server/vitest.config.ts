// Each test file starts its own in-memory Postgres (PGlite), which takes a few
// seconds when files run in parallel; the 5 s default made busy runs flaky.
import { defineConfig } from "vitest/config";

export default defineConfig({ test: { testTimeout: 30_000, hookTimeout: 30_000 } });
