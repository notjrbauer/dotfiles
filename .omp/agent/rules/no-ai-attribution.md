---
description: Commit messages and PR bodies carry no AI attribution
condition:
  - '(?i)Co-Authored-By:[^\n]*\b(Claude|Anthropic|ChatGPT|GPT|OpenAI|omp|Codex)\b'
  - 'Generated with'
  - '(?i)Assisted-by:'
  - '🤖'
scope:
  - 'tool:bash'
  - 'tool:write'
  - 'tool:edit'
---

When drafting a commit message or PR body, remove the AI attribution. The owner
attributes manually. Preserve human co-authors and literal examples in source or
documentation.
