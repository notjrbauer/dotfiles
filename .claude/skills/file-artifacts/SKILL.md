---
name: file-artifacts
description: File or recover local HTML artifacts, portable editable data and concise handoffs; track optional hosted copies without assuming client-specific publication tools. Use when saving artifacts, finding their source, or continuing one in another client.
---

# File artifacts

Use the same files from Claude, OMP and Codex. A saved local artifact does not
require publication. Discover capabilities before selecting a hosted adapter;
`Artifact`, `ArtifactData`, browser access and publishing APIs are optional.

## File locally

1. Find the existing artifact by stable ID, source path and registry before
   creating one. Preserve its title and any hosted URLs; prefer updating it.
2. Keep source in the user's repository, never only in a temporary directory or
   browser storage. Follow the repository's registry and handoff. Preserve
   existing `index:` and `published:` comments and record the hosted URL when
   there is one.
3. For editable state, retain portable JSON/CSV alongside the view. Record a
   stable artifact ID, source/view paths, source revision or hash, evidence as-of
   date, status, optional hosted URLs with explicit sync state, and supersession
   pointers in a small `<slug>.manifest.json`. Use relative paths within the repo.
   A recent file save does not refresh old evidence.
4. Check the rendered artifact and its controls, keyboard operation, narrow
   layout, light/dark appearance and persistence after reload. The standalone
   [HTML starter](assets/artifact.html) supplies restrained styling without
   network resources. Use it when helpful; keep existing visual identity for edits.
5. Update the project's registry and run its index and verification commands.
   Report the local paths and hosted sync state.

## Editable trackers and hosted copies

Read each artifact's manifest/handoff for authority. Do not replace live hosted
state with an exported HTML baseline. Before migration, retain a raw live export,
reconcile stable IDs and local pending changes, and preserve the old snapshot.
If live access is unavailable, mark it UNKNOWN and keep edits as pending local
drafts. Import explicitly, reject conflicting versions, and make export/reload
behavior visible in the UI. Browser persistence is never the sole handoff.

Publication needs authorization for that destination; a local filing request is
not permission to upload or publish. With an available authorized adapter, read
its current capabilities, inspect the target, and update the existing hosted
object/URL. If Claude's Artifact tool is present, list before creating and pass
`url=` when updating. Reread the result before marking it SYNCED. An HTML upload
alone does not synchronize database-backed statuses. Never claim a hosted copy is
private merely because it was created by an artifact tool; preserve and verify
its actual access settings. If the adapter is absent, finish local filing and
state the remaining hosted step without inventing calls or duplicate copies.

## Handoff

Keep `<slug>.handoff.md` short: task, repository and revision, adopted decisions,
evidence/checks, remaining work and exact source pointers. Link long explanations
and historical evidence instead of copying a conversation. Preserve dates,
uncertainty and sync status so the next client can resume without guessing.
