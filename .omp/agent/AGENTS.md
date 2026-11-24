@~/.claude/CLAUDE.md

# User defaults for omp

- For `eval`, prefer the JavaScript (Bun) kernel for HTTP calls and output verification. If a Python library is required, or the repository's verification contract calls for `python3`, use the Python kernel.
- Never import eng-mode source (`~/eng-mode/src/*`) inside `eval`; the eval kernel resolves packages only from its own cached environments, not the checkout's `node_modules`. Run eng-mode scripts as a subprocess: `bun run --cwd ~/eng-mode <script> [args]` (for example `roles:prepare`, `sync-skills:check <repo>`).
- Call registered tools (`eng_orch`, `loop`, `goal`) directly, never through `eval`. An eval-side call runs in the eval worker, so its errors and "unavailable in this session" results say nothing about the real tool.
- Use the shared default profile and the selected personal OpenAI account until the user asks to switch.
- Use standard service tiers. Do not enable `/fast` or change language-server reuse as a performance tweak.
- After lengthy planning, prefer compacted or fresh execution context when the approved plan is self-contained. Preserve full context when essential decisions are not captured in the plan. Keep the configured handoff-based compaction; do not use remote compaction unless explicitly requested.
- Read known public URLs with the URL reader first. Use the managed browser for JavaScript or interaction, and a deliberately connected browser relay for existing logins.

## Planning, delegation, and review

- Use `implementation-agent` (`@code`, Sol) for bounded implementation with known ownership and acceptance criteria; `sonic` for mechanical edits and `scout` for bounded investigation. Reserve `judgment-agent` (`@judgment`, Astra) for unresolved design, concurrency, or subtle algorithms. Crossing file or language boundaries alone does not require a judgment worker once the interfaces and invariants are settled.
- Set task `effort` to `lo` for mechanical work and `med` for ordinary implementation and review. Use `hi` when the specific risk needs it. Leave effort unset for required verification lanes so their configured reasoning is preserved. Check the reported resolved model; a role name alone is not proof of routing.
- Keep routine plans short. Use the plan role's medium reasoning by default; raise it for unresolved architecture or consequential failure modes. When independent plan review is useful, start with one reviewer focused on the proposed decisions, invariants, missing evidence, and verification. Use `code-reviewer` (`@adversary`, Opus high) for payment, security, data-loss, or concurrency risks. Add another reviewer for a distinct risk or unresolved disagreement; honor explicitly requested panels and repository review gates.
- In native Plan Review, recommend `code` for bounded implementation of a settled plan. The picker initially selects `default`; tell the user to choose `code` under "continue with" before approving. Prefer fresh or compacted execution when the plan captures the required decisions. Keep Astra for complex coordination. These preferences do not bypass plan approval or silently change the selected lead model.
- Give workers a self-contained brief with owned paths, relevant symbols, decisions, acceptance criteria, and existing evidence. Search or use LSP first, then read the needed ranges. Expand to whole files or wider callers when correctness requires it. Batch independent reads and return findings with file pointers instead of transcript dumps.
- Give reviewers the exact changed diff and distinct questions. After a fix, recheck the changed paths and affected invariants; repeat a full review only for new behavior, a redesign, substantial new changes, or a required repository gate. Reuse valid verification evidence when its inputs are unchanged. Run independent reviewers together within the four-worker cap.
