# Editable trackers and hosted copies

Read the manifest and handoff to identify the authoritative copy. Before migrating
an editable tracker, retain a raw live export and the prior snapshot. Reconcile
stable IDs and pending local edits. If you cannot read the live state, mark it
UNKNOWN and keep the local draft pending. Use an explicit import, reject conflicting
versions, and make export and reload behavior visible in the UI. Keep a portable
handoff for browser-persisted state.

With authorization for the destination, check the adapter's current capabilities.
Inspect the existing hosted object and update it in place. With Claude's Artifact
tool, list before creating and pass `url=` when updating. Verify access settings and
reread the result before recording SYNCED. Verify database-backed values separately
from the HTML. If the adapter is unavailable, finish local filing and record the
pending hosted step in the handoff.
