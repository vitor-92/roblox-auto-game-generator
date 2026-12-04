// Dev tool: the clips service's critique of one take, as the app asks for it.
// npx tsx tools/critique-take.ts <video> <scene json> <markers json: [{at, label}]>
import { resolve } from "node:path";
import { critiqueTake } from "../../platform/server/clip-media.js";

const [video, scene, markers] = process.argv.slice(2);
critiqueTake(resolve(video), JSON.parse(scene), JSON.parse(markers)).then(
  (critique) => console.log(JSON.stringify(critique)),
  (error: unknown) => {
    console.error(error instanceof Error ? error.message : String(error));
    process.exitCode = 1;
  },
);
