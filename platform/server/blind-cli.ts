// Writes the blind copy of an idea for the independent scorer.
// Usage (in platform/): npm run blind -- <idea-id>
// Output: build/blind/<idea-id>.md (git-ignored); prints the path.

import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { blindCopy } from "./blind.js";
import { ROOT } from "./repo.js";

const id = process.argv[2];
const source = join(ROOT, "portfolio", "ideas", `${id}.md`);
if (!id || !existsSync(source)) {
  console.error(`Idea file not found: portfolio/ideas/${id ?? "<id>"}.md`);
  process.exit(1);
}
const folder = join(ROOT, "build", "blind");
mkdirSync(folder, { recursive: true });
const target = join(folder, `${id}.md`);
writeFileSync(target, blindCopy(readFileSync(source, "utf8")));
console.log(target);
