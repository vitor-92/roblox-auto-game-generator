// Third-party notices for the PilotBlox app (F5.1).
//
// Collects every Rust crate the app links (from `cargo metadata`, for one
// target) and every npm package the interface ships (the app's production
// dependencies), with its license and the license files found in its source,
// into app/src-tauri/resources/THIRD-PARTY-NOTICES.txt. The MPL-2.0 tools
// (Rojo, Lune, StyLua, selene) are listed first with where to get their source.
// Identical license texts are printed once, with every package that uses them.
//
//   node tools/notices.mjs [target-triple]
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { existsSync, readdirSync, readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const OUT = join(ROOT, "app/src-tauri/resources/THIRD-PARTY-NOTICES.txt");
const LICENSE_FILE = /^(licen[cs]e|copying|notice|unlicense)([-._].*)?$/i;
const MPL_TOOLS = ["rojo", "lune", "stylua", "selene-lib"];

function hostTriple() {
  return /host: (\S+)/.exec(execFileSync("rustc", ["-vV"], { encoding: "utf8" }))[1];
}

function licenseTexts(dir) {
  if (!existsSync(dir)) return [];
  return readdirSync(dir, { withFileTypes: true })
    .filter((e) => e.isFile() && LICENSE_FILE.test(e.name))
    .sort((a, b) => a.name.localeCompare(b.name))
    .map((e) => readFileSync(join(dir, e.name), "utf8").replace(/\r\n/g, "\n").trim());
}

/** Rust crates linked into the app (and the toolchain sidecar) for the target. */
function rustPackages(target) {
  const meta = JSON.parse(
    execFileSync("cargo", ["metadata", "--format-version", "1", "--locked", "--filter-platform", target], { cwd: ROOT, encoding: "utf8", maxBuffer: 1 << 28 }),
  );
  const byId = new Map(meta.packages.map((p) => [p.id, p]));
  const nodes = new Map(meta.resolve.nodes.map((n) => [n.id, n]));
  const members = new Set(meta.workspace_members);
  const roots = meta.packages.filter((p) => p.name === "pilotblox-app" || p.name === "pilotblox-toolchain").map((p) => p.id);
  const seen = new Set();
  const stack = [...roots];
  while (stack.length) {
    const id = stack.pop();
    if (seen.has(id)) continue;
    seen.add(id);
    // Normal dependencies only: build scripts and dev tools are not shipped.
    for (const dep of nodes.get(id)?.deps ?? []) if (dep.dep_kinds.some((k) => k.kind === null)) stack.push(dep.pkg);
  }
  return [...seen]
    .filter((id) => !members.has(id))
    .map((id) => byId.get(id))
    .map((p) => ({
      name: p.name,
      version: p.version,
      license: p.license ?? p.license_file ?? "unknown",
      url: p.repository ?? `https://crates.io/crates/${p.name}`,
      texts: licenseTexts(dirname(p.manifest_path)),
      // A path crate outside the workspace members is one of our modified copies in vendor/.
      modified: p.source === null,
    }));
}

/** npm packages bundled into the interface: the app's dependencies, recursively. */
function npmPackages() {
  const app = join(ROOT, "app");
  const seen = new Map();
  const visit = (name, from) => {
    let dir = from;
    let found = null;
    while (dir.startsWith(app)) {
      const candidate = join(dir, "node_modules", name);
      if (existsSync(join(candidate, "package.json"))) {
        found = candidate;
        break;
      }
      dir = dirname(dir);
    }
    if (!found || seen.has(found)) return;
    const pkg = JSON.parse(readFileSync(join(found, "package.json"), "utf8"));
    const license = typeof pkg.license === "string" ? pkg.license : (pkg.license?.type ?? "unknown");
    const repo = typeof pkg.repository === "string" ? pkg.repository : pkg.repository?.url;
    seen.set(found, { name: pkg.name, version: pkg.version, license, url: repo ?? `https://www.npmjs.com/package/${pkg.name}`, texts: licenseTexts(found) });
    for (const dep of Object.keys(pkg.dependencies ?? {})) visit(dep, found);
  };
  const root = JSON.parse(readFileSync(join(app, "package.json"), "utf8"));
  // @tauri-apps/api is the bridge to the Rust side; the rest is React and UI code.
  for (const dep of Object.keys(root.dependencies ?? {})) visit(dep, app);
  return [...seen.values()];
}

function render(rust, npm, target) {
  const lines = [];
  lines.push("PilotBlox: third-party software notices", "=".repeat(38), "");
  lines.push(`PilotBlox includes the open source software listed below (Rust crates for ${target}, and the interface's npm packages).`);
  lines.push("Each is used under its own license; the license texts follow, each printed once with the packages that use it.", "");
  lines.push("MPL-2.0 tools inside PilotBlox's toolchain", "-".repeat(40));
  lines.push("The following are distributed under the Mozilla Public License 2.0, unmodified. Their source code is available at:");
  for (const name of MPL_TOOLS) {
    const p = rust.find((r) => r.name === name);
    if (p) lines.push(`  ${p.name} ${p.version}: https://crates.io/crates/${p.name}/${p.version} (repository ${p.url})`);
  }
  const modified = rust.filter((p) => p.modified);
  if (modified.length) {
    lines.push("", "Modified by PilotBlox (MPL-2.0, changed files shipped as source in PilotBlox's vendor/ folder; see vendor/README.md):");
    lines.push("Lune's file and process libraries are confined to the project folder and cannot start programs; the network library is not included.");
    for (const p of modified) lines.push(`  ${p.name} ${p.version} (original: https://crates.io/crates/${p.name}/${p.version})`);
  }
  lines.push("");
  const all = [...rust.map((p) => ({ ...p, kind: "crate" })), ...npm.map((p) => ({ ...p, kind: "npm" }))].sort((a, b) => a.name.localeCompare(b.name) || a.version.localeCompare(b.version));
  lines.push(`Packages (${all.length})`, "-".repeat(20));
  for (const p of all) lines.push(`  ${p.name} ${p.version} [${p.kind}] - ${p.license} - ${p.url}`);
  lines.push("");
  const groups = new Map();
  for (const p of all) {
    for (const text of p.texts) {
      const key = createHash("sha256").update(text).digest("hex");
      if (!groups.has(key)) groups.set(key, { text, users: [] });
      groups.get(key).users.push(`${p.name} ${p.version}`);
    }
  }
  lines.push(`License texts (${groups.size})`, "-".repeat(20), "");
  for (const { text, users } of [...groups.values()].sort((a, b) => b.users.length - a.users.length)) {
    lines.push(`Used by: ${users.join(", ")}`, "", text, "", "-".repeat(78), "");
  }
  const missing = all.filter((p) => p.texts.length === 0);
  if (missing.length) {
    lines.push("Packages whose source carries no separate license file (their license is the one named above):");
    for (const p of missing) lines.push(`  ${p.name} ${p.version} - ${p.license}`);
  }
  return lines.join("\n") + "\n";
}

const target = process.argv[2] ?? hostTriple();
const rust = rustPackages(target);
const npm = npmPackages();
mkdirSync(dirname(OUT), { recursive: true });
writeFileSync(OUT, render(rust, npm, target));
const unknown = [...rust, ...npm].filter((p) => p.license === "unknown");
console.log(`notices: ${rust.length} crates, ${npm.length} npm packages -> ${OUT}`);
if (unknown.length) console.log(`without a declared license: ${unknown.map((p) => p.name).join(", ")}`);
for (const name of MPL_TOOLS) if (!rust.some((p) => p.name === name)) throw new Error(`${name} is not among the app's crates`);
