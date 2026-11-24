// Checklist layout and ten-cell sweep adapted from Integralist's Clean View
// (MIT), src/widget.ts and src/logic.ts at dca0e068e2c1a4e84202c7f6f75f08195c55488f.
import type { Step, Status } from "./plans.ts";

const palette = { green: "158;206;106", cyan: "125;207;255", amber: "224;175;104", dim: "124;137;168" };
const marks: Record<Status, string> = { completed: "✓", in_progress: "▶", pending: "○", blocked: "!", abandoned: "–" };
const segmenter = new Intl.Segmenter(undefined, { granularity: "grapheme" });

function clean(text: string) {
  return Bun.stripANSI(text).replace(/[\p{Cc}\u202a-\u202e\u2066-\u2069]/gu, " ").replace(/\s+/g, " ").trim();
}

export function fit(text: string, width: number) {
  if (width <= 0) return "";
  const plain = clean(text);
  if (Bun.stringWidth(plain) <= width) return plain;
  let prefix = "", used = 0;
  for (const { segment } of segmenter.segment(plain)) {
    const size = Bun.stringWidth(segment);
    if (used + size > width - 1) break;
    prefix += segment;
    used += size;
  }
  return prefix.trimEnd() + "…";
}

function meter(status: Status, frame: number, working: boolean) {
  if (status === "completed") return "█".repeat(10);
  if (status !== "in_progress" || !working) return "░".repeat(10);
  return Array.from({ length: 10 }, (_, i) => (i - frame % 10 + 10) % 10 < 3 ? "█" : "░").join("");
}

export type View = { agent: string; state: string; title: string; steps: Step[]; notice?: string };

export function viewport(steps: Step[], height: number, offset?: number) {
  const room = Math.max(0, height - 3);
  const showRange = steps.length > room && room >= 2;
  const count = Math.min(steps.length, room - Number(showRange));
  const lastStart = steps.length - count;
  const active = steps.findIndex(step => step.status === "in_progress");
  const start = Math.max(0, Math.min(offset ?? active - Number(count > 1), lastStart));
  return { start, count, lastStart, showRange };
}

export function render(view: View, options: {
  width: number; height: number; frame: number; color: boolean; collapsed: boolean; offset?: number;
}): string[] {
  const { width, height, frame, color, collapsed } = options;
  const ink = (text: string, tone: keyof typeof palette) => color ? `\x1b[38;2;${palette[tone]}m${text}\x1b[0m` : text;
  const working = view.state === "working";
  const state = ({ idle: "Ready", done: "Ready", blocked: "Needs you", working: "Working" })[view.state] ?? "";
  const label = view.title.toLowerCase() === view.agent.toLowerCase() ? "" : view.title;
  const title = [view.agent, state, label].filter(Boolean).join(" · ");
  const rows = [ink(fit(title || "Clean View", width), view.state === "blocked" ? "amber" : "cyan")];
  const { steps } = view;
  const complete = steps.filter(s => s.status === "completed").length;
  if (view.notice || !steps.length) rows.push(fit(view.notice || "No checklist recorded yet.", width));
  else {
    rows.push(fit(`${complete}/${steps.length} complete`, width));
    if (!collapsed) {
      const { start, count, showRange } = viewport(steps, height, options.offset);
      const firstPending = steps.findIndex(task => task.status === "pending");
      for (const [index, step] of steps.slice(start, start + count).entries()) {
        const { status } = step;
        const tone = status === "completed" ? "green" : status === "blocked" ? "amber" : status === "in_progress" ? "cyan" : "dim";
        const label = { completed: "Done", in_progress: working ? "Working" : "Paused",
          pending: start + index === firstPending ? "Next" : "Up next", blocked: "Blocked", abandoned: "Dropped" }[status];
        const suffix = width >= 36 ? `  ${meter(status, frame, working)}  ${label.padEnd(7)}` : "";
        const name = fit(step.name, width - 2 - suffix.length);
        const gap = suffix ? " ".repeat(Math.max(0, width - 2 - Bun.stringWidth(name) - suffix.length)) : "";
        rows.push(ink(fit(marks[status], width), tone) + (width > 1 ? " " : "") + name + gap + ink(suffix.trimEnd(), tone));
      }
      if (showRange) {
        rows.push(ink(fit(`${start + 1}–${start + count} of ${steps.length}`, width), "dim"));
      }
    }
  }
  if (height > rows.length) rows.push(ink(fit("Space fold · ↑↓ scroll · q close", width), "dim"));
  return rows.slice(0, height);
}
