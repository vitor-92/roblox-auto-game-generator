// Adds a signed app release to the update feed (F5.4). Run where DATABASE_URL
// points at the production database (e.g. `railway ssh`), after uploading the
// package somewhere public over https:
//
//   npm run release:add -- --version 0.2.0 --target windows --arch x86_64 \
//     --url https://.../PilotBlox_0.2.0_x64-setup.exe --signature "<contents of the .sig file>" --notes "What changed"
import { postgres } from "./db.js";
import { Updates, validateRelease } from "./updates.js";

const args = process.argv.slice(2);
const get = (name: string) => {
  const i = args.indexOf(`--${name}`);
  return i >= 0 ? args[i + 1] : undefined;
};
const release = validateRelease({ version: get("version"), target: get("target"), arch: get("arch"), url: get("url"), signature: get("signature"), notes: get("notes") });
if (typeof release === "string") {
  console.error(release);
  process.exit(1);
}
if (!process.env.DATABASE_URL) {
  console.error("DATABASE_URL is not set");
  process.exit(1);
}
const db = postgres(process.env.DATABASE_URL);
await new Updates(db).add(release);
console.log(`release ${release.version} for ${release.target}/${release.arch} added`);
await db.close();
