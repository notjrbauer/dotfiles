---
name: file-artifacts
description: Save, find or resume a local HTML artifact with its editable data and handoff.
---

# File artifacts

For a lookup, find the title or stable ID in the owning project's registry.
For someone who wants to read the artifact, lead with the verified hosted
chapter URL when it matches the requested version. For an offline or newer
local version on macOS, give a browser command such as
`open -a "Google Chrome" "/absolute/path/to/guide.html"`. Label an editable
file link as source when the user wants to work on the HTML.

When handing off a local file in Codex, link the absolute path. Omit line
numbers on whole Markdown documents so the sidebar renders them. Include a
line number when pointing to a specific passage in the source. A terminal
text preview of HTML cannot verify the page’s layout or controls.

Before reconciling hosted state, migrating an editable tracker or publishing,
read the [hosted-state procedure](references/hosted-state.md). Publication
requires authorization for the destination.

## File locally

1. Find the existing artifact by stable ID, source path and registry before
   creating one. Preserve its title and any hosted URLs; prefer updating it.
2. Use the owning project's artifact registry to choose the directory for a new
   artifact. For an existing artifact, edit the source named in its handoff.
   Keep the source in the user's repository and preserve its metadata conventions.
3. For editable state, retain portable JSON/CSV alongside the view. Record a
   stable artifact ID, source/view paths, source revision or hash, evidence as-of
   date, status, optional hosted URLs with explicit sync state, and supersession
   pointers in a small `<slug>.manifest.json`. Use relative paths within the repo.
   A recent file save does not refresh old evidence.
4. Check the rendered artifact and its controls, keyboard operation, narrow
   layout, light/dark appearance and persistence after reload. The standalone
   [HTML starter](assets/artifact.html) supplies restrained styling without
   network resources. Use it when helpful; keep existing visual identity for edits.
5. Update the registry when a source or handoff changes. Run the owning
   project's index refresh and verification commands after filing, renaming or
   removing an artifact. Look up the artifact by title and follow the result
   to its source. Report the local path and hosted sync state.

## Handoff

Keep `<slug>.handoff.md` short: task, repository and revision, adopted decisions,
evidence/checks, remaining work and exact source pointers. Link long explanations
and historical evidence instead of copying a conversation. Preserve dates,
uncertainty and sync status so the next client can resume without guessing.
