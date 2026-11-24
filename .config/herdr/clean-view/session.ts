import { execFile } from "node:child_process";
import { Database } from "bun:sqlite";
import { createReadStream, existsSync } from "node:fs";
import { stat } from "node:fs/promises";
import { homedir } from "node:os";
import { isAbsolute, join } from "node:path";
import { promisify } from "node:util";
import { Plan, json, record, type Agent } from "./plans.ts";

const run = promisify(execFile);
export const supportedPaneNotice = "Open this view from the pane running OMP, Codex or Claude.";

function indexedRollout(root: string, id: string) {
  // The Codex thread index also knows about archived and relocated rollouts.
  const dbs = [...new Bun.Glob("state_*.sqlite").scanSync({ cwd: root })]
    .filter(name => /^state_\d+\.sqlite$/.test(name))
    .sort((a, b) => b.localeCompare(a, "en", { numeric: true }));
  const newest = dbs[0];
  if (!newest) return;
  try {
    using db = new Database(join(root, newest), { readonly: true });
    const path = record(db.query("SELECT rollout_path FROM threads WHERE id = ?").get(id)).rollout_path;
    if (typeof path === "string" && isAbsolute(path) && existsSync(path)) return path;
  } catch { /* An older or busy index can still be resolved by exact filename. */ }
}

export async function getAgent(pane: string) {
  const { stdout } = await run("herdr", ["agent", "get", pane], { timeout: 2500 }).catch(error => {
    if ([error.stderr, error.stdout].some(output => record(record(json(output)).error).code === "agent_not_found")) {
      throw new Error(supportedPaneNotice);
    }
    throw error;
  });
  const info = record(record(record(json(stdout)).result).agent);
  const kind = info.agent;
  if (kind !== "omp" && kind !== "codex" && kind !== "claude") {
    throw new Error(supportedPaneNotice);
  }
  const ref = record(info.agent_session);
  return {
    kind,
    title: typeof info.terminal_title_stripped === "string" ? info.terminal_title_stripped : "",
    state: typeof info.agent_status === "string" ? info.agent_status : "unknown",
    refKind: ref.kind,
    refValue: (!ref.agent || ref.agent === kind) && typeof ref.value === "string" ? ref.value : "",
  } satisfies { kind: Agent; title: string; state: string; refKind: unknown; refValue: string };
}

export async function sessionPath(agent: Awaited<ReturnType<typeof getAgent>>) {
  const { kind, refKind, refValue } = agent;
  if (refKind === "path" && isAbsolute(refValue)) return refValue;
  // Never choose the newest transcript for a directory shared by several panes.
  if (refKind !== "id" || !/^[a-f\d]{8}(?:-[a-f\d]{4}){3}-[a-f\d]{12}$/i.test(refValue)) return;
  const home = homedir();
  const codexHome = process.env.CODEX_HOME || join(home, ".codex");
  if (kind === "codex" && existsSync(codexHome)) {
    const path = indexedRollout(codexHome, refValue);
    if (path) return path;
  }
  const locations: Record<Agent, [string, string]> = {
    codex: [join(codexHome, "sessions"), `*/*/*/rollout-*-${refValue}.jsonl`],
    claude: [join(process.env.CLAUDE_CONFIG_DIR || join(home, ".claude"), "projects"), `*/${refValue}.jsonl`],
    omp: [join(process.env.PI_CODING_AGENT_DIR || join(home, ".omp/agent"), "sessions"), `**/*_${refValue}.jsonl`],
  };
  const [root, pattern] = locations[kind];
  if (!existsSync(root)) return;
  let unique: string | undefined;
  for await (const file of new Bun.Glob(pattern).scan({ cwd: root, absolute: true })) {
    if (unique) return; // Two copies of the same session are ambiguous.
    unique = file;
  }
  return unique;
}

export class Transcript {
  plan: Plan;
  private fileId = "";
  private offset = 0;
  constructor(readonly path: string, readonly kind: Agent) {
    this.plan = new Plan(kind);
  }

  async update() {
    const file = await stat(this.path);
    if (!file.isFile()) throw new Error("Session reference is not a transcript file.");
    const id = `${file.dev}:${file.ino}`;
    if (id !== this.fileId || file.size < this.offset) {
      this.plan = new Plan(this.kind);
      this.offset = 0;
      this.fileId = id;
    }
    if (file.size === this.offset) return;
    const stream = createReadStream(this.path, { start: this.offset, end: file.size - 1, encoding: "utf8" });
    let tail = "";
    for await (const chunk of stream) {
      const lines = (tail + chunk).split("\n");
      tail = lines.pop() ?? "";
      for (const line of lines) {
        this.plan.accept(json(line));
        this.offset += Buffer.byteLength(line) + 1;
      }
    }
    // A writer can be halfway through a JSON record, including a UTF-8 character.
    // Only complete lines advance the offset.
  }
}
