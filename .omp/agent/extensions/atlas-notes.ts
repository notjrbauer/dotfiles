import type { ExtensionAPI } from "@oh-my-pi/pi-coding-agent";
import { homedir } from "node:os";
import { join } from "node:path";

export default function atlasNotes(omp: ExtensionAPI): void {
  const z = omp.zod;
  const target = z.string().regex(/^https:\/\/github\.com\/[\w.-]+\/[\w.-]+\/pull\/[1-9]\d*\/?$/)
    .describe("Full GitHub PR URL without a query or fragment.");
  const cli = join(homedir(), ".local", "bin", "atlas-notes");

  async function run(args: string[], signal?: AbortSignal) {
    const result = await omp.exec(cli, args, { signal, timeout: 30000 });
    if (result.killed || result.code !== 0) {
      throw new Error(result.stderr.trim() || "Atlas notes command did not complete.");
    }
    return { content: [{ type: "text" as const, text: result.stdout.trim() }], details: {} };
  }

  omp.registerTool({
    name: "atlas_notes_list",
    label: "List Atlas notes",
    description: "Read private Atlas review notes for the specified GitHub pull request.",
    approval: "read",
    parameters: z.object({ target }),
    execute: (_id, args, signal) => run(["list", "--target", args.target], signal),
  });

  omp.registerTool({
    name: "atlas_notes_add",
    label: "Add an Atlas note",
    description: "Add a private local review note on the new side of a GitHub PR. Use the reviewed head SHA and its source line numbers. List existing notes before retrying an uncertain write.",
    approval: "write",
    parameters: z.object({
      target,
      commit: z.string().regex(/^[a-f\d]{40}$/i).describe("Full reviewed PR head SHA."),
      file: z.string().min(1).describe("Repository-relative source path at that SHA."),
      start_line: z.number().int().positive(),
      end_line: z.number().int().positive().optional(),
      type: z.enum(["issue", "suggestion", "note", "praise"]),
      body: z.string().min(1),
    }),
    execute: (_id, args, signal) => {
      const command = ["add", "--target", args.target, "--commit", args.commit, "--file", args.file,
        "--start-line", String(args.start_line), "--type", args.type, "--body", args.body];
      if (args.end_line !== undefined) {
        if (args.end_line < args.start_line) throw new Error("End line must be at or after start line.");
        command.push("--end-line", String(args.end_line));
      }
      return run(command, signal);
    },
  });
}
