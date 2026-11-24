import type { ExtensionAPI } from "@oh-my-pi/pi-coding-agent";

/** Emphasize progress labels in the terminal while keeping the stored reply intact. */
export default function progressHeadings(omp: ExtensionAPI): void {
  omp.registerAssistantTextRenderer(({ text }) => {
    if (!/^(?:Step|Phase) \d+\/\d+: \S/m.test(text)) return;

    let fence = "";
    const lines = text.split("\n");
    for (let i = 0; i < lines.length; i++) {
      const line = lines[i];
      const marker = /^ {0,3}(`{3,}|~{3,})(.*)$/.exec(line.trimEnd());
      if (marker) {
        const [, run, rest] = marker;
        if (fence) {
          if (run.startsWith(fence) && !rest.trim()) fence = "";
        } else if (run[0] === "~" || !rest.includes("`")) {
          fence = run;
        }
      } else if (!fence) {
        lines[i] = line.replace(/^((?:Step|Phase) \d+\/\d+:)(?= \S)/, "**$1**");
      }
    }
    return lines.join("\n");
  });
}
