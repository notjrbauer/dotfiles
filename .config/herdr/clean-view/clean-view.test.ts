import { expect, test } from "bun:test";
import { Database } from "bun:sqlite";
import { appendFile, mkdir, mkdtemp, rename, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { Plan } from "./plans.ts";
import { sessionPath, Transcript } from "./session.ts";
import { render } from "./widget.ts";

function ompEdit(name: string) {
  return { type: "custom", customType: "user_todo_edit",
    data: { phases: [{ tasks: [{ content: name, status: "in_progress" }] }] } };
}

test("a shell target gets startup guidance and a connection failure keeps its own notice", async () => {
  const bin = await mkdtemp(join(tmpdir(), "clean-view-herdr-"));
  try {
    for (const [code, notice] of [
      ["agent_not_found", "Open this view from the pane running OMP, Codex or Claude."],
      ["connection_failed", "Waiting for the target pane and its transcript."],
    ]) {
      await writeFile(join(bin, "herdr"), `#!/bin/sh\necho '{"error":{"code":"${code}"}}' >&2\nexit 1\n`, { mode: 0o700 });
      const run = Bun.spawn([process.execPath, join(import.meta.dir, "main.ts"), "--once"], {
        env: { ...process.env, HERDR_ACTIVE_PANE_ID: "w9:p7", PATH: `${bin}:${process.env.PATH}` },
        stdout: "pipe",
      });
      expect(await new Response(run.stdout).text()).toContain(notice);
      expect(await run.exited).toBe(1);
    }
  } finally { await rm(bin, { recursive: true }); }
});

test("OMP tool snapshots, manual edits and clearing the native checklist", () => {
  const plan = new Plan("omp");
  plan.accept({ type: "message", message: { role: "toolResult", toolName: "todo", details: {
    phases: [{ tasks: [{ content: "Run checks", status: "blocked" }] }] } } });
  expect(plan.steps).toEqual([{ name: "Run checks", status: "blocked" }]);
  plan.accept(ompEdit("Next"));
  expect(plan.steps[0]?.name).toBe("Next");
  plan.accept({ type: "custom", customType: "user_todo_edit", data: { phases: [] } });
  expect(plan.steps).toEqual([]);
});

test("Codex pairs successful plan calls by id and accepts native plan events", () => {
  const plan = new Plan("codex");
  const native = [{ step: "Check layout", status: "in_progress" }];
  const accept = (payload: object) => plan.accept({ type: "response_item", payload });
  accept({ type: "function_call", name: "update_plan", call_id: "a", arguments: JSON.stringify({ plan: native }) });
  accept({ type: "function_call_output", call_id: "b", output: "Plan updated" });
  expect(plan.steps).toEqual([]);
  accept({ type: "function_call_output", call_id: "a", output: "Plan updated" });
  expect(plan.steps).toEqual([{ name: "Check layout", status: "in_progress" }]);
  accept({ type: "function_call", name: "update_plan", call_id: "c", arguments: '{"plan":[]}' });
  accept({ type: "function_call_output", call_id: "c", output: "Error" });
  expect(plan.steps.length).toBe(1);
  plan.accept({ type: "event_msg", payload: { type: "plan_update", plan: [] } });
  expect(plan.steps).toEqual([]);
});

test("Claude handles native task IDs, failed updates, subagents, deletion and TodoWrite", () => {
  const plan = new Plan("claude");
  function tool(name: string, input: object, result: object = {}, isError = false, sidechain = false) {
    plan.accept({ type: "assistant", isSidechain: sidechain,
      message: { content: [{ type: "tool_use", id: "call", name, input }] } });
    plan.accept({ type: "user", isSidechain: sidechain, toolUseResult: result,
      message: { content: [{ type: "tool_result", tool_use_id: "call", is_error: isError }] } });
  }
  tool("TaskCreate", { subject: "One" }, { task: { id: "10", subject: "One" } });
  tool("TaskCreate", { subject: "Worker only" }, { task: { id: "1", subject: "Worker only" } }, false, true);
  tool("TaskUpdate", { taskId: "10", status: "in_progress", subject: "Renamed" });
  tool("TaskUpdate", { taskId: "10", status: "completed" }, {}, true);
  expect(plan.steps).toEqual([{ name: "Renamed", status: "in_progress" }]);
  tool("TaskUpdate", { taskId: "10", status: "deleted" });
  expect(plan.steps).toEqual([]);
  tool("TodoWrite", { todos: [{ content: "Two", status: "completed" }] });
  expect(plan.steps).toEqual([{ name: "Two", status: "completed" }]);
});

test("partial UTF-8 records, malformed lines and a replaced transcript", async () => {
  const dir = await mkdtemp(join(tmpdir(), "clean-view-"));
  try {
    const path = join(dir, "session.jsonl");
    const bytes = Buffer.from(JSON.stringify(ompEdit("猫")) + "\n");
    const cut = bytes.indexOf("猫") + 1;
    await writeFile(path, bytes.subarray(0, cut));
    const session = new Transcript(path, "omp");
    await session.update();
    expect(session.plan.steps).toEqual([]);
    await appendFile(path, bytes.subarray(cut));
    await appendFile(path, "{bad}\n");
    await session.update();
    expect(session.plan.steps[0]?.name).toBe("猫");
    await rename(path, join(dir, "old"));
    await writeFile(path, "\n");
    await session.update();
    expect(session.plan.steps).toEqual([]);
  } finally { await rm(dir, { recursive: true, force: true }); }
});

test("Codex session IDs resolve through its index or an unambiguous rollout filename", async () => {
  const home = await mkdtemp(join(tmpdir(), "clean-view-index-"));
  const old = process.env.CODEX_HOME;
  process.env.CODEX_HOME = home;
  try {
    const id = "12345678-abcd-4abc-9abc-123456789012";
    const target = { kind: "codex" as const, title: "", state: "idle", refKind: "id", refValue: id };
    const dir = join(home, "sessions/2026/11/24");
    await mkdir(dir, { recursive: true });
    const rollout = join(dir, `rollout-first-${id}.jsonl`);
    await writeFile(rollout, "");
    expect(await sessionPath(target)).toBe(rollout);
    await writeFile(join(dir, `rollout-second-${id}.jsonl`), "");
    expect(await sessionPath(target)).toBeUndefined();
    using db = new Database(join(home, "state_5.sqlite"), { create: true });
    db.run("CREATE TABLE threads (id TEXT, rollout_path TEXT)");
    db.query("INSERT INTO threads VALUES (?, ?)").run(id, rollout);
    expect(await sessionPath(target)).toBe(rollout);
    expect(await sessionPath({ ...target, refValue: "../*" })).toBeUndefined();
  } finally {
    if (old === undefined) delete process.env.CODEX_HOME;
    else process.env.CODEX_HOME = old;
    await rm(home, { recursive: true, force: true });
  }
});

test("rows fit a split, follow the active task, fold, and strip terminal controls", () => {
  const steps = Array.from({ length: 20 }, (_, i) => ({
    name: `歩調 ${i} \x1b[2J`, status: i === 17 ? "in_progress" as const : "completed" as const,
  }));
  const view = { agent: "OMP", title: "", state: "working", steps };
  const options = { width: 49, height: 7, frame: 0, color: false, collapsed: false };
  const lines = render(view, options);
  expect(lines.join("\n")).toContain("歩調 17");
  expect(lines.join("\n")).toContain("Working");
  expect(lines.join("\n")).not.toContain("\x1b");
  expect(render(view, { ...options, collapsed: true }).join("\n")).not.toContain("歩調");
  for (const height of [4, 5]) {
    expect(render(view, { ...options, height }).join("\n")).toContain("歩調 17");
  }
  for (const width of [1, 7, 20, 35, 36, 49, 80]) {
    const rows = render(view, { ...options, width });
    expect(rows.every(line => Bun.stringWidth(line) <= width)).toBe(true);
    expect(rows.length).toBeLessThanOrEqual(options.height);
  }
});
