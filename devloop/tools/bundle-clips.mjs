import { readFile, readdir, writeFile } from "node:fs/promises";
import { createRequire } from "node:module";
import { join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const platform = fileURLToPath(new URL("../../platform/", import.meta.url));
const output = fileURLToPath(new URL("../app/src-tauri/resources/clips-runtime/", import.meta.url));
const require = createRequire(join(platform, "package.json"));
const { build } = require("esbuild");
const { metafile } = await build({
  absWorkingDir: platform,
  entryPoints: ["server/desktop-clips.ts"],
  outfile: join(output, "worker.mjs"),
  bundle: true,
  format: "esm",
  platform: "node",
  target: "node24",
  metafile: true,
  banner: { js: 'import { createRequire as bundledRequire } from "node:module"; const require = bundledRequire(import.meta.url);' },
});

const packages = new Set();
for (const input of Object.keys(metafile.inputs)) {
  const parts = input.split("/");
  const index = parts.lastIndexOf("node_modules");
  if (index < 0) continue;
  const length = parts[index + 1].startsWith("@") ? 3 : 2;
  packages.add(resolve(platform, ...parts.slice(0, index + length)));
}
const notices = [];
for (const folder of [...packages].sort()) {
  const info = JSON.parse(await readFile(join(folder, "package.json"), "utf8"));
  const files = (await readdir(folder)).filter((name) => /^(license|copying|notice)(\.|$)/i.test(name));
  notices.push(`${info.name} ${info.version} (${info.license ?? "see package"})`);
  for (const file of files) notices.push(await readFile(join(folder, file), "utf8"));
}
await writeFile(join(output, "WORKER-LICENSES.txt"), notices.join("\n\n"));
