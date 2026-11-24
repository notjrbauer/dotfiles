#!/usr/bin/env python3
"""Read-only Herdr/OMP activity pane. No model calls or session writes."""

import argparse
import datetime as dt
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import textwrap
import time
import unicodedata


def timestamp(value):
    if isinstance(value, (int, float)):
        return value / 1000
    try:
        return dt.datetime.fromisoformat(value.replace("Z", "+00:00")).timestamp()
    except (AttributeError, ValueError):
        return 0


def clean(value):
    return " ".join("".join(c if c.isprintable() else " " for c in str(value)).split())


def age(seconds):
    seconds = max(0, int(seconds))
    if seconds >= 3600:
        return f"{seconds // 3600}h {seconds % 3600 // 60}m"
    if seconds >= 60:
        return f"{seconds // 60}m {seconds % 60}s"
    return f"{seconds}s"


SGR = re.compile(r"\033\[[0-9;]*m")
# OMP's configured dark-tokyo-night palette; leave the terminal background intact.
COLORS = {
    "text": "c0caf5", "muted": "a9b1d6", "dim": "51597d",
    "border": "7aa2f7", "accent": "bb9af7", "info": "7dcfff",
    "success": "9ece6a", "warning": "e0af68", "error": "f7768e",
    "track": "363b54",
}


def cells(text):
    return sum(0 if unicodedata.combining(c) else
               2 if unicodedata.east_asian_width(c) in ("W", "F") else 1
               for c in SGR.sub("", text))


def fit(text, width):
    text = clean(text)
    if cells(text) <= width:
        return text
    result = ""
    for char in text:
        if cells(result + char) > width - 1:
            break
        result += char
    return result + "…"


class View:
    def __init__(self, width, color):
        self.width = max(12, width)
        self.inner = self.width - 4
        self.color = color

    def ink(self, text, tone="text", bold=False):
        if not self.color:
            return text
        rgb = ";".join(str(int(COLORS[tone][i:i + 2], 16)) for i in (0, 2, 4))
        return f"\033[{'1;' if bold else ''}38;2;{rgb}m{text}\033[0m"

    def line(self, text, tone="text", bold=False):
        return self.ink(fit(text, self.inner), tone, bold)

    def wrap(self, text, tone="text", limit=2):
        parts = textwrap.wrap(clean(text), width=self.inner) or [""]
        if len(parts) > limit:
            parts = parts[:limit]
            parts[-1] = fit(parts[-1], self.inner - 1) + "…"
        return [self.line(part, tone) for part in parts]

    def meter(self, current, total, tone="info"):
        fraction = max(0, min(1, current / total)) if total else 0
        size = self.inner - 6
        filled = round(size * fraction)
        return (self.ink("█" * filled, tone) + self.ink("░" * (size - filled), "track")
                + self.ink(f" {fraction:>4.0%}", tone))

    def panel(self, title, rows, badge="", tone="border"):
        badge = fit(badge, max(0, self.width // 3)) if badge else ""
        title = fit(title, max(1, self.width - len(badge) - 9))
        left = f"╭─ {title} "
        right = f" {badge} ─╮" if badge else "─╮"
        top = (self.ink(left, tone, True)
               + self.ink("─" * max(0, self.width - cells(left + right)), tone)
               + self.ink(right, tone))
        output = [top]
        for row in rows:
            output.append(self.ink("│ ", tone) + row + " " * max(0, self.inner - cells(row))
                          + self.ink(" │", tone))
        output.append(self.ink("╰" + "─" * (self.width - 2) + "╯", tone))
        return output


class Transcript:
    def __init__(self, path):
        self.path = path
        self.reset()

    def reset(self):
        self.offset = 0
        self.inode = None
        self.last = 0
        self.model = ""
        self.context = 0
        self.duration = 0
        self.compactions = 0
        self.last_compaction = 0
        self.pending = {}
        self.phases = []
        self.jobs = []
        self.jobs_at = 0

    def update(self):
        try:
            stat = self.path.stat()
        except FileNotFoundError:
            # Herdr receives the session path before OMP writes its first record.
            self.reset()
            return
        if stat.st_ino != self.inode or stat.st_size < self.offset:
            self.reset()
            self.inode = stat.st_ino
        with self.path.open("rb") as source:
            source.seek(self.offset)
            while True:
                line = source.readline()
                if not line or not line.endswith(b"\n"):
                    break
                self.offset = source.tell()
                try:
                    self.accept(json.loads(line))
                except (json.JSONDecodeError, UnicodeDecodeError):
                    continue

    def accept(self, record):
        when = timestamp(record.get("timestamp"))
        self.last = max(self.last, when)
        kind = record.get("type")
        if kind == "model_change" and record.get("role", "default") in ("default", "fallback"):
            model = record.get("model", "")
            self.model = model if isinstance(model, str) else model.get("id", "")
        elif kind == "compaction":
            self.compactions += 1
            self.last_compaction = when
            self.context = record.get("tokensAfter", self.context)
            self.pending.clear()
        elif record.get("customType") == "tool_execution_start":
            data = record.get("data", {})
            self.pending[data.get("toolCallId")] = (
                data.get("intent") or data.get("toolName", "Tool"),
                timestamp(data.get("startedAt")) or when,
            )
        elif kind == "message":
            message = record.get("message", {})
            if message.get("role") == "assistant":
                self.model = message.get("model", self.model)
                usage = message.get("usage") or {}
                tokens = sum(usage.get(k, 0) for k in ("input", "cacheRead", "cacheWrite"))
                if tokens:
                    self.context = tokens
                self.duration = (message.get("duration") or 0) / 1000
            elif message.get("role") == "toolResult":
                self.pending.pop(message.get("toolCallId"), None)
                details = message.get("details") or {}
                if isinstance(details, dict):
                    if message.get("toolName") == "todo" and "phases" in details:
                        self.phases = details["phases"]
                    if message.get("toolName") in ("wait", "hub") and isinstance(details.get("jobs"), list):
                        self.jobs = [job for job in details["jobs"] if isinstance(job, dict)]
                        self.jobs_at = when


def configured_point(model):
    """Display only explicit fixed thresholds; the runtime owns safety limits."""
    path = Path.home() / ".omp/agent/config.yml"
    try:
        text = path.read_text()
    except FileNotFoundError:
        return None
    fixed = re.search(r"^  thresholdTokens:\s*(\d+)\s*$", text, re.M)
    default = int(fixed.group(1)) if fixed else None
    selector = model if "/" in model else f"openai-codex/{model}"
    override = re.search(
        r'^    ["\']?' + re.escape(selector) + r'["\']?:\s*["\']f(\d+)["\']\s*$',
        text, re.M,
    )
    return int(override.group(1)) if override else default


def read_agent(pane):
    result = subprocess.run(
        ["herdr", "agent", "get", pane], capture_output=True, text=True, timeout=4,
    )
    if result.returncode:
        raise RuntimeError("Target agent unavailable; waiting for it to return.")
    return json.loads(result.stdout)["result"]["agent"]


def render(agent, main, workers, width, now, *, color=False, height=76, point=None):
    ui = View(width, color)
    if width < 24 or height < 16:
        return ui.panel("OMP", [ui.line("Enlarge this pane", "warning")])[:height]
    state = agent.get("agent_status", "unknown")
    tone = {"working": "info", "blocked": "warning", "done": "success"}.get(state, "muted")
    icon = "⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏"[int(now * 8) % 10] if state == "working" else "●"
    rows = [ui.line(f"{icon} {state.upper()}  ·  {agent['pane_id']}", tone, True),
            ui.line(Path(agent.get("cwd", "")).name)]
    if not main.last:
        rows.append(ui.line("Waiting for session activity", "muted"))
        return ui.panel("OMP progress", rows, time.strftime("%H:%M:%S"), "accent")
    rows += [ui.line(main.model.split("/")[-1], "accent"), ""]
    if state in ("working", "blocked") and main.pending:
        intent, started = list(main.pending.values())[-1]
        rows += ui.wrap(intent, limit=2)
        rows.append(ui.line("Elapsed " + age(now - started), "muted"))
    else:
        activity = {"working": "Model response in progress", "blocked": "Needs your attention",
                    "done": "Ready for input", "idle": "Waiting for input"}.get(state, "Status unavailable")
        rows.append(ui.line(activity))
    rows.append(ui.line(f"Event {age(now - main.last)} ago · last call {main.duration:.1f}s", "muted"))
    session = ui.panel("OMP progress", rows, time.strftime("%H:%M:%S"), "accent")

    tasks = [task for phase in main.phases for task in phase.get("tasks", [])]
    plan = []
    if tasks:
        complete = sum(t.get("status") == "completed" for t in tasks)
        rows = [ui.meter(complete, len(tasks), "success")]
        for task in tasks:
            if task.get("status") == "in_progress":
                rows += ui.wrap("› " + task.get("content", ""), limit=2)
        abandoned = sum(t.get("status") == "abandoned" for t in tasks)
        rows.append(ui.line(f"{complete} completed · {abandoned} abandoned", "muted"))
        plan = ui.panel("Checklist", rows, f"{complete}/{len(tasks)}")

    rows = []
    for job in main.jobs[-2:]:
        status = job.get("status", "unknown")
        tone = {"running": "info", "completed": "success", "failed": "error"}.get(status, "warning")
        icon = {"running": "●", "completed": "✓", "failed": "!"}.get(status, "○")
        rows.append(ui.line(f"{icon} {job.get('id', '?')}  {status}", tone, True))
        rows += ui.wrap(job.get("intent") or job.get("label") or job.get("type", "job"), limit=2)
        widget = job.get("widget") or {}
        try:
            stage = json.loads(widget.get("stage", ""))
        except (json.JSONDecodeError, TypeError):
            stage = {}
        if isinstance(stage, dict) and isinstance(stage.get("visited"), (int, float)):
            rows.append(ui.line(f"Processed: {stage['visited']}", "info"))
        rows.append(ui.line("Recorded runtime " + age((job.get("durationMs") or 0) / 1000), "muted"))
    rows.append(ui.line(f"Snapshot {age(now - main.jobs_at)} ago" if main.jobs else "No recorded jobs", "muted"))
    jobs = ui.panel("Background jobs", rows)

    rows = [ui.line(f"{main.context / 1000:.1f}k tokens · last prompt estimate")]
    if point:
        tone = "warning" if main.context / point >= 0.9 else "info"
        rows += [ui.meter(main.context, point, tone),
                 ui.line(f"Compaction trigger {point / 1000:g}k", "muted")]
    rows.append(ui.line(f"{main.compactions} applied compactions", "muted"))
    if main.last_compaction:
        rows.append(ui.line("Last applied " + age(now - main.last_compaction) + " ago", "muted"))
    context = ui.panel("Context", rows)

    rows = []
    for worker in workers:
        rows.append(ui.line("· " + worker.path.stem))
        rows.append(ui.line(f"  {worker.model.split('/')[-1]} · {age(now - worker.last)} ago", "muted"))
    if workers:
        rows.append(ui.line("Last recorded activity", "dim"))
    recent = ui.panel("Recent workers", rows, tone="dim") if rows else []

    panels = [session, plan, jobs, context, recent]
    footer = [ui.line("Alt+A agents  ·  /jobs background jobs", "accent"),
              ui.line("Ctrl+A h/l panes  ·  Ctrl+C stop monitor", "muted"),
              ui.line("Read-only · data 3s · no model calls", "dim")]
    # Hide secondary panels as the pane shrinks; keep complete borders and the footer.
    for index in (4, 2, 1, 3):
        if sum(len(panel) + 1 for panel in panels if panel) + len(footer) <= height:
            break
        panels[index] = []
    lines = [line for panel in panels if panel for line in [*panel, ""]]
    lines += [""] * max(0, height - len(lines) - len(footer))
    return lines + footer


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pane", required=True, help="Herdr pane hosting OMP")
    parser.add_argument("--once", action="store_true", help="Print one plain snapshot")
    parser.add_argument("--color", choices=("auto", "always", "never"), default="auto")
    args = parser.parse_args()
    transcripts = {}
    interactive = sys.stdout.isatty() and not args.once
    color = args.color == "always" or (args.color == "auto" and interactive and "NO_COLOR" not in os.environ)
    snapshot = None
    error_message = None
    next_poll = 0
    previous_frame = []
    previous_size = None
    if interactive:
        sys.stdout.write("\033[?1049h\033[?25l")
    try:
        while True:
            width, height = shutil.get_terminal_size((54, 76))
            width = max(12, width - 2)
            if time.monotonic() >= next_poll:
                try:
                    agent = read_agent(args.pane)
                    ref = agent.get("agent_session") or {}
                    if agent.get("agent") != "omp" or ref.get("kind") != "path":
                        raise RuntimeError("Waiting for OMP in the target pane.")
                    path = Path(ref["value"])
                    paths = [path]
                    sidecars = path.with_suffix("")
                    if sidecars.is_dir():
                        candidates = [p for p in sidecars.glob("*.jsonl") if not p.name.startswith("__")]
                        paths += sorted(candidates, key=lambda p: p.stat().st_mtime, reverse=True)[:3]
                    for p in paths:
                        transcripts.setdefault(p, Transcript(p)).update()
                    transcripts = {p: transcripts[p] for p in paths}
                    snapshot = (agent, transcripts[path], [transcripts[p] for p in paths[1:]])
                    point = configured_point(transcripts[path].model)
                    error_message = None
                except (OSError, RuntimeError, ValueError, KeyError, subprocess.TimeoutExpired) as error:
                    error_message = clean(error)
                next_poll = time.monotonic() + 3
            if error_message:
                ui = View(width, color)
                lines = ui.panel("OMP progress", ui.wrap(error_message) +
                                 [ui.line("Retrying · session untouched", "muted")], tone="warning")
            else:
                lines = render(*snapshot, width, time.time(), color=color, height=height - 1, point=point)
            if args.once:
                print("\n".join(lines))
                return
            if interactive:
                visible = lines[:max(1, height - 1)]
                if previous_size != (width, height):
                    sys.stdout.write("\033[2J")
                    previous_frame = []
                # Animate only changed rows; do not repaint every panel each frame.
                for index in range(max(len(visible), len(previous_frame))):
                    line = visible[index] if index < len(visible) else ""
                    if index >= len(previous_frame) or line != previous_frame[index]:
                        sys.stdout.write(f"\033[{index + 1};1H " + line + "\033[K")
                sys.stdout.flush()
                previous_frame = visible
                previous_size = (width, height)
            else:
                print("\n".join(lines), flush=True)
            time.sleep(0.125 if interactive else 3)
    except KeyboardInterrupt:
        pass
    finally:
        if interactive:
            sys.stdout.write("\033[?25h\033[?1049l")
            sys.stdout.flush()


if __name__ == "__main__":
    main()
