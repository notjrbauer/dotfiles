import { emitKeypressEvents, type Key } from "node:readline";
import { parseArgs } from "node:util";
import { getAgent, sessionPath, supportedPaneNotice, Transcript } from "./session.ts";
import { render, viewport, type View } from "./widget.ts";

async function main() {
  const { values } = parseArgs({ options: {
    pane: { type: "string" }, once: { type: "boolean" }, help: { type: "boolean" },
    color: { type: "string", default: "auto" },
  } });
  if (values.help) {
    process.stdout.write("bun clean-view/main.ts [--pane PANE_ID] [--once] [--color auto|always|never]\n");
    return;
  }
  const pane = values.pane || process.env.HERDR_ACTIVE_PANE_ID;
  if (!pane) throw new Error("Open Clean View with the Herdr shortcut, or pass --pane PANE_ID.");
  if (!["auto", "always", "never"].includes(values.color)) throw new Error("--color must be auto, always or never.");
  const interactive = Boolean(process.stdin.isTTY && process.stdout.isTTY && !values.once);
  const color = values.color === "always" || (values.color === "auto" && interactive && !("NO_COLOR" in process.env));
  const target = pane;
  let view: View = { agent: "", state: "", title: "", steps: [], notice: "Reading session…" };
  let identity = "", transcript: Transcript | undefined;
  let collapsed = false, offset: number | undefined;
  let lastFrame: string[] = [], lastSize = "";
  let closed = false;

  async function refresh() {
    try {
      const agent = await getAgent(target);
      const key = JSON.stringify([agent.kind, agent.refKind, agent.refValue]);
      if (key !== identity) {
        identity = key;
        transcript = undefined;
        offset = undefined;
        collapsed = false;
      }
      const path = transcript?.path ?? await sessionPath(agent);
      if (path) {
        transcript ??= new Transcript(path, agent.kind);
        await transcript.update();
      }
      const name = { omp: "OMP", claude: "Claude", codex: "Codex" }[agent.kind];
      let notice: string | undefined;
      if (!agent.refValue) notice = "Waiting for this pane’s session reference.";
      else if (!path) notice = "Waiting for this session’s transcript.";
      view = { agent: name, title: agent.title, state: agent.state, steps: transcript?.plan.steps ?? [], notice };
    } catch (error) {
      const unsupported = error instanceof Error && error.message === supportedPaneNotice;
      view = { agent: "", title: "", state: "", steps: [], notice: unsupported ? supportedPaneNotice : "Waiting for the target pane and its transcript." };
      transcript = undefined;
      if (values.once) process.exitCode = 1;
    }
  }

  function paint() {
    if (closed) return;
    const width = Math.max(1, (process.stdout.columns || 80) - 1);
    const height = Math.max(1, process.stdout.rows || 24);
    const lines = render(view, { width, height, frame: interactive ? Math.floor(Date.now() / 150) : 0,
      color, collapsed, offset });
    if (!interactive) { process.stdout.write(lines.join("\n") + "\n"); return; }
    let output = "";
    if (lastSize !== `${width}x${height}`) {
      lastSize = `${width}x${height}`;
      lastFrame = [];
      output = "\x1b[2J";
    }
    for (let i = 0; i < Math.max(lines.length, lastFrame.length); i++) {
      if (lines[i] !== lastFrame[i]) output += `\x1b[${i + 1};1H${lines[i] || ""}\x1b[K`;
    }
    if (output) process.stdout.write(output);
    lastFrame = lines;
  }

  if (!interactive) {
    do {
      await refresh();
      paint();
      if (values.once) return;
      await Bun.sleep(3000);
    } while (true);
  }
  process.stdout.write("\x1b[?1049h\x1b[?25l");
  process.stdin.setRawMode(true);
  emitKeypressEvents(process.stdin);
  process.stdin.resume();
  let finish: () => void = () => {};
  const dismissed = new Promise<void>(resolve => { finish = resolve; });
  const close = () => { closed = true; finish(); };
  const keypress = (_: string, key: Key) => {
    if (key.name === "q" || key.name === "escape" || (key.ctrl && key.name === "c")) close();
    else if (key.name === "space") collapsed = !collapsed;
    else if (key.name === "up" || key.name === "down" || key.name === "j" || key.name === "k") {
      const { start, lastStart } = viewport(view.steps, process.stdout.rows || 24, offset);
      const delta = key.name === "up" || key.name === "k" ? -1 : 1;
      offset = Math.max(0, Math.min(lastStart, start + delta));
    }
    paint();
  };
  process.stdin.on("keypress", keypress);
  process.once("SIGTERM", close);
  process.once("SIGHUP", close);
  const animation = setInterval(paint, 150);
  let poll: ReturnType<typeof setTimeout> | undefined;
  async function tick() {
    await refresh();
    paint();
    if (!closed) poll = setTimeout(tick, 1000);
  }
  try { paint(); void tick(); await dismissed; }
  finally {
    clearInterval(animation);
    clearTimeout(poll);
    process.stdin.off("keypress", keypress);
    process.stdin.setRawMode(false);
    process.stdin.pause();
    process.off("SIGTERM", close);
    process.off("SIGHUP", close);
    process.stdout.write("\x1b[?25h\x1b[?1049l");
  }
}

main().catch(error => { process.stderr.write(String(error.message ?? error) + "\n"); process.exitCode = 1; });
