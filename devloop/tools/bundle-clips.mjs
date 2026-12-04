import { execSync } from "node:child_process";
import { cp, mkdir, readFile, readdir, rm, writeFile } from "node:fs/promises";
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
  // The renderer ships as packages (it runs native binaries); the bundler only runs at build time.
  external: ["@remotion/renderer", "@remotion/bundler"],
  banner: { js: 'import { createRequire as bundledRequire } from "node:module"; const require = bundledRequire(import.meta.url);' },
});

const notices = [];
async function notice(folder) {
  const info = JSON.parse(await readFile(join(folder, "package.json"), "utf8"));
  const files = (await readdir(folder)).filter((name) => /^(license|copying|notice)(\.|$)/i.test(name));
  notices.push(`${info.name} ${info.version} (${info.license ?? "see package"})`);
  for (const file of files) notices.push(await readFile(join(folder, file), "utf8"));
}

const packages = new Set();
for (const input of Object.keys(metafile.inputs)) {
  const parts = input.split("/");
  const index = parts.lastIndexOf("node_modules");
  if (index < 0) continue;
  const length = parts[index + 1].startsWith("@") ? 3 : 2;
  packages.add(resolve(platform, ...parts.slice(0, index + length)));
}
for (const folder of [...packages].sort()) await notice(folder);

// Remotion, for the pro edit: the composition prebuilt (React, the font and
// the sound effects inside), and the renderer's packages installed apart so
// only its own dependency tree (with the Windows compositor) ships.
const { bundle } = require("@remotion/bundler");
const studio = join(output, "clip-studio");
await rm(studio, { recursive: true, force: true });
await bundle({ entryPoint: join(platform, "clip-studio/index.tsx"), publicDir: join(platform, "clip-studio/public"), outDir: studio });
// Source maps of the lazy chunks only debug the editor: half the size. The renderer reads bundle.js.map.
for (const file of await readdir(studio)) if (file.endsWith(".map") && file !== "bundle.js.map") await rm(join(studio, file));
for (const name of ["remotion", "react", "react-dom"]) await notice(join(platform, "node_modules", name));

const version = JSON.parse(await readFile(join(platform, "package.json"), "utf8")).dependencies["@remotion/renderer"];
const staging = fileURLToPath(new URL("../target/pilotblox-clips-node/", import.meta.url));
await mkdir(staging, { recursive: true });
await writeFile(join(staging, "package.json"), JSON.stringify({ private: true, dependencies: { "@remotion/renderer": version } }));
execSync("npm install --omit=dev --ignore-scripts --no-audit --no-fund --os=win32 --cpu=x64", { cwd: staging, stdio: "inherit" });
const modules = join(output, "node_modules");
await rm(modules, { recursive: true, force: true });
await cp(join(staging, "node_modules"), modules, { recursive: true });
for (const entry of await readdir(modules)) {
  if (entry.startsWith(".")) continue;
  const folders = entry.startsWith("@") ? (await readdir(join(modules, entry))).map((inner) => join(modules, entry, inner)) : [join(modules, entry)];
  for (const folder of folders) await notice(folder);
}
notices.push([
  "Remotion's compositor (@remotion/compositor-win32-x64-msvc) runs its own FFmpeg build, a separate program licensed under the",
  "GPL v2 or later (it includes x264). Source and build scripts: https://github.com/remotion-dev/remotion and",
  "https://remotion.dev/docs/miscellaneous/ffmpeg-license. PilotBlox uses Remotion under its free license (https://remotion.dev/license).",
  "Lilita One font: SIL Open Font License 1.1 (clip-studio/public/fonts/OFL.txt). Sound effects: synthesized by PilotBlox.",
].join("\n"));
await writeFile(join(output, "WORKER-LICENSES.txt"), notices.join("\n\n"));
