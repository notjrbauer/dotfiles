// Normalize committed plan updates from the agent's own session.
export type Agent = "omp" | "codex" | "claude";
export type Status = "pending" | "in_progress" | "completed" | "blocked" | "abandoned";
export type Step = { name: string; status: Status };

function isRecord(value: unknown): value is Record<string, unknown> {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

export function record(value: unknown): Record<string, unknown> {
  return isRecord(value) ? value : {};
}

export function json(value: unknown): unknown {
  if (typeof value !== "string") return value;
  try { return JSON.parse(value); } catch { return null; }
}

function status(value: unknown): Status | undefined {
  switch (value) {
    case "pending": case "in_progress": case "completed": case "blocked": case "abandoned":
      return value;
  }
}

function steps(items: unknown, key: string): Step[] | undefined {
  if (!Array.isArray(items)) return;
  const parsed: Step[] = [];
  for (const item of items) {
    const row = record(item);
    const state = status(row.status);
    const name = row[key];
    if (typeof name !== "string" || !state) return;
    parsed.push({ name, status: state });
  }
  return parsed;
}

export class Plan {
  steps: Step[] = [];
  private calls = new Map<string, { name: string; input: Record<string, unknown> }>();
  private tasks = new Map<string, Step>();

  constructor(readonly agent: Agent) {}

  accept(value: unknown) {
    const row = record(value);
    switch (this.agent) {
      case "omp": {
        const message = record(row.message);
        const edited = row.type === "custom" && row.customType === "user_todo_edit";
        if (!edited && !(row.type === "message" && message.role === "toolResult" &&
          message.toolName === "todo" && !message.isError)) return;
        const { phases } = record(edited ? row.data : message.details);
        if (!Array.isArray(phases)) return;
        const lists = phases.map(phase => steps(record(phase).tasks, "content"));
        if (lists.every(list => list !== undefined)) this.steps = lists.flat();
        break;
      }
      case "codex": this.codex(row); break;
      case "claude": this.claude(row); break;
    }
  }

  private codex(row: Record<string, unknown>) {
    const event = record(row.payload);
    if (row.type === "event_msg" && event.type === "plan_update") {
      this.steps = steps(event.plan, "step") ?? this.steps;
      return;
    }
    if (row.type !== "response_item" || typeof event.call_id !== "string") return;
    if (event.type === "function_call" && event.name === "update_plan") {
      this.calls.set(event.call_id, { name: event.name, input: record(json(event.arguments)) });
    } else if (event.type === "function_call_output") {
      const call = this.calls.get(event.call_id);
      this.calls.delete(event.call_id);
      if (call && event.output === "Plan updated") this.steps = steps(call.input.plan, "step") ?? this.steps;
    }
  }

  private claude(row: Record<string, unknown>) {
    if (row.isSidechain === true || (row.type !== "assistant" && row.type !== "user")) return;
    const { content } = record(row.message);
    if (!Array.isArray(content)) return;
    for (const item of content) {
      const block = record(item);
      if (row.type === "assistant" && block.type === "tool_use" && typeof block.id === "string" &&
        (block.name === "TodoWrite" || block.name === "TaskCreate" || block.name === "TaskUpdate" || block.name === "TaskList")) {
        this.calls.set(block.id, { name: block.name, input: record(block.input) });
      }
      if (row.type !== "user" || block.type !== "tool_result" || typeof block.tool_use_id !== "string") continue;
      const call = this.calls.get(block.tool_use_id);
      this.calls.delete(block.tool_use_id);
      if (!call || block.is_error) continue;
      // Claude attaches structured toolUseResult to the envelope of a single result.
      const result = content.length === 1 ? record(row.toolUseResult) : {};
      if (result.success === false) continue;
      if (call.name === "TodoWrite") {
        const list = steps(result.newTodos ?? call.input.todos, "content");
        if (list) { this.tasks.clear(); this.steps = list; }
      } else if (call.name === "TaskCreate") {
        const task = record(result.task);
        const text = typeof block.content === "string" ? block.content : "";
        const id = task.id ?? /^Task #(\d+) created successfully\b/.exec(text)?.[1];
        const name = task.subject ?? call.input.subject;
        if (typeof id === "string" && typeof name === "string") {
          this.tasks.set(id, { name, status: status(task.status) ?? "pending" });
          this.steps = [...this.tasks.values()];
        }
      } else if (call.name === "TaskUpdate") {
        const id = call.input.taskId;
        if (typeof id !== "string") continue;
        const previous = this.tasks.get(id);
        if (!previous) continue;
        if (call.input.status === "deleted") this.tasks.delete(id);
        else this.tasks.set(id, {
          name: typeof call.input.subject === "string" ? call.input.subject : previous.name,
          status: status(call.input.status) ?? previous.status,
        });
        this.steps = [...this.tasks.values()];
      } else if (call.name === "TaskList" && Array.isArray(result.tasks)) {
        const list = steps(result.tasks, "subject");
        const ids = result.tasks.map(task => record(task).id);
        if (!list || !ids.every(id => typeof id === "string")) continue;
        this.tasks.clear();
        for (const [i, step] of list.entries()) {
          const id = ids[i];
          if (id !== undefined) this.tasks.set(id, step);
        }
        this.steps = list;
      }
    }
  }
}
