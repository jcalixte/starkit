// Why this file exists: Gleam's JavaScript output is a plain ES module, so running entry.mjs
// directly calls nothing. `gleam run` generates a private caller whose path carries the Gleam
// version, and re-checks the project on every run. See docs/adr/0003-run-artefacts-on-bun.md.
//
// The node: imports are implemented by bun, and keep this file runtime-agnostic.
//
// Shelf-owned: vendored into ~/.starkit and overwritten on every install.

import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

const here = dirname(fileURLToPath(import.meta.url));
// Gleam's build layout: not a documented interface (DESIGN.md §9).
const entry = join(here, "build", "dev", "javascript", "starkit", "entry.mjs");

const module = await import(entry);

const [verb, keyword, payload] = process.argv.slice(2);

switch (verb) {
  case "describe":
    console.log(await module.describe());
    break;

  case "run": {
    if (keyword === undefined) {
      fail("run needs a Keyword: run <keyword> [payload]");
    }
    const answer = await module.run(keyword, payload ?? "{}");
    console.log(answer);
    // The exit code is for a person running this by hand; the Shelf reads the answer.
    if (JSON.parse(answer).refusal !== undefined) process.exitCode = 1;
    break;
  }

  default:
    fail(`unknown verb ${JSON.stringify(verb ?? "")} — expected describe or run`);
}

function fail(message) {
  console.error(`run.mjs: ${message}`);
  process.exit(1);
}
