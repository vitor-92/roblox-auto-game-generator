// PilotBlox's version, in one place for everyone: the Rust workspace
// (Cargo.toml and Cargo.lock), the app (tauri.conf.json, which the updater
// compares), and the app, server and site packages. Run from devloop/:
//
//   node tools/version.mjs                  prints the version (fails if the files disagree)
//   node tools/version.mjs bump [patch|minor|major|x.y.z]   writes the next version everywhere
//   node tools/version.mjs notes            the commits since the last release tag, for the release notes
//
// tools/release.ps1 calls `bump` and `notes` on its own; a release is then
// one commit ("Release x.y.z") and one tag (vx.y.z).
import { execFileSync } from "node:child_process";
import { readFileSync, writeFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const SEMVER = /^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$/;
const PACKAGES = ["app", "server", "site"];
const CRATES = /^(pilotblox-[a-z-]+)$/;

const read = (path) => readFileSync(resolve(ROOT, path), "utf8");
const write = (path, text) => writeFileSync(resolve(ROOT, path), text);

/** Every place that holds the version, and what it says. */
export function versions() {
  const found = [];
  const cargo = /\[workspace\.package\][^[]*?\r?\nversion = "([^"]+)"/.exec(read("Cargo.toml"));
  found.push(["Cargo.toml", cargo?.[1] ?? null]);
  found.push(["app/src-tauri/tauri.conf.json", JSON.parse(read("app/src-tauri/tauri.conf.json")).version ?? null]);
  for (const pkg of PACKAGES) {
    found.push([`${pkg}/package.json`, JSON.parse(read(`${pkg}/package.json`)).version ?? null]);
    const lock = JSON.parse(read(`${pkg}/package-lock.json`));
    found.push([`${pkg}/package-lock.json`, lock.version === lock.packages?.[""]?.version ? lock.version : null]);
  }
  const lock = read("Cargo.lock");
  let crates = 0;
  // Windows checkouts may have CRLF line ends: accept both.
  for (const match of lock.matchAll(/\[\[package\]\]\r?\nname = "([^"]+)"\r?\nversion = "([^"]+)"/g)) {
    if (CRATES.test(match[1])) {
      crates += 1;
      found.push([`Cargo.lock (${match[1]})`, match[2]]);
    }
  }
  if (crates === 0) found.push(["Cargo.lock (no pilotblox crates found)", null]);
  return found;
}

/** The single version, or an error naming the files that disagree. */
export function current() {
  const found = versions();
  const first = found[0][1];
  const off = found.filter(([, v]) => v !== first);
  if (!first || !SEMVER.test(first) || off.length > 0) {
    throw new Error(`versions disagree: ${found.map(([file, v]) => `${file}=${v}`).join(", ")}`);
  }
  return first;
}

/** The version after `kind` (patch, minor, major) or an explicit x.y.z that is newer. */
export function next(version, kind = "patch") {
  const [major, minor, patch] = version.split(".").map(Number);
  if (kind === "patch") return `${major}.${minor}.${patch + 1}`;
  if (kind === "minor") return `${major}.${minor + 1}.0`;
  if (kind === "major") return `${major + 1}.0.0`;
  if (!SEMVER.test(kind)) throw new Error(`bump takes patch, minor, major or x.y.z, not "${kind}"`);
  const newer = kind.split(".").map(Number).reduce((cmp, part, i) => cmp || part - [major, minor, patch][i], 0) > 0;
  if (!newer) throw new Error(`${kind} is not newer than ${version}`);
  return kind;
}

function setJson(path, update) {
  const text = read(path);
  // Spaces or tabs only: with CRLF line ends, \s would also take the line break.
  const indent = /^([ \t]+)"/m.exec(text.replaceAll("\r\n", "\n"))?.[1] ?? "  ";
  const value = JSON.parse(text);
  update(value);
  // Keep the file's own line ends (CRLF in a Windows checkout), so only the version changes.
  const out = JSON.stringify(value, null, indent) + (text.endsWith("\n") ? "\n" : "");
  write(path, text.includes("\r\n") ? out.replaceAll("\n", "\r\n") : out);
}

/** Writes `to` in every file that holds the version. */
export function apply(to) {
  write("Cargo.toml", read("Cargo.toml").replace(/(\[workspace\.package\][^[]*?\r?\nversion = ")[^"]+(")/, `$1${to}$2`));
  write(
    "Cargo.lock",
    read("Cargo.lock").replace(/(\[\[package\]\]\r?\nname = "([^"]+)"\r?\nversion = ")[^"]+(")/g, (all, head, name, tail) => (CRATES.test(name) ? `${head}${to}${tail}` : all)),
  );
  setJson("app/src-tauri/tauri.conf.json", (v) => (v.version = to));
  for (const pkg of PACKAGES) {
    setJson(`${pkg}/package.json`, (v) => (v.version = to));
    setJson(`${pkg}/package-lock.json`, (v) => {
      v.version = to;
      if (v.packages?.[""]) v.packages[""].version = to;
    });
  }
}

/** Commit subjects since the last release tag (or all, before the first release), newest first. */
export function notes() {
  const git = (...args) => execFileSync("git", args, { cwd: ROOT, encoding: "utf8", stdio: ["ignore", "pipe", "ignore"] }).trim();
  let since = "";
  try {
    since = git("describe", "--tags", "--abbrev=0", "--match", "v[0-9]*");
  } catch {
    // no release yet
  }
  const range = since ? [`${since}..HEAD`] : ["-n", "30", "HEAD"];
  return git("log", ...range, "--no-merges", "--format=%s", "--", ".")
    .split("\n")
    .filter((line) => line && !/^Release \d/.test(line) && !/^STATE[: ]/.test(line))
    .map((line) => `- ${line}`)
    .join("\n");
}

const isMain = process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isMain) {
  const [command, arg] = process.argv.slice(2);
  try {
    if (!command || command === "check") console.log(current());
    else if (command === "bump") {
      const from = current();
      const to = next(from, arg ?? "patch");
      apply(to);
      if (current() !== to) throw new Error("the new version did not reach every file");
      console.log(to);
    } else if (command === "notes") console.log(notes());
    else throw new Error(`unknown command "${command}" (check, bump, notes)`);
  } catch (error) {
    console.error(error.message);
    process.exit(1);
  }
}
