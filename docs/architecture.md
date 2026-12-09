# Architecture

One document per **module**, not per file. A module groups any number of Apex classes,
triggers, LWCs, custom objects and flows, as declared in [`modules.json`](modules.json).
Only the modules a pull request touches are regenerated.

## Pipeline

```
Pull request opened or reopened
   │                              paths: sample-sfdx-project/force-app/**
   ▼
1. Loop guard             Skip when the head commit is the agent's own
                          (author docs-agent, or subject "docs: update documentation for …")
   │
   ▼
2. Resolve the range      base..head, so one run covers the whole pull request.
                          Falls back to the merge base, then HEAD~1, then the empty
                          tree, so a force-pushed or unreachable base cannot fail the diff
   │
   ▼
3. Detect changed         sfdx-git-delta for the manifest, plus
   metadata               git diff --name-status → .sgd/changed-files.txt
                          Over MAX_COMPONENTS (25) the run stops rather than
                          documenting the whole repository
   │
   ▼
4. Map to modules         Each changed component → <type>:<name> → first matching
                          module in modules.json; no match → "unassigned", with a warning.
                          Only modules with at least one changed component are regenerated.
                          A test class is folded into the class it tests
   │
   ▼
5. Build one request      Per module: changed sources, unchanged sources as context,
   per module             the existing document, the template, referenced object
                          summaries, and git history for the changed components
   │
   ▼
6. Generate               GitHub Copilot CLI, one call per module, no tools allowed —
                          the model can only reply with the document text
   │
   ▼
7. Write                  docs/modules/<module>.md, with the existing
                          "## Manual notes" section restored byte for byte,
                          then regenerate docs/index.md
   │
   ▼
8. Check                  Placeholders, secrets, record IDs, write scope, manual notes
   │
   ▼
9. Commit                 As docs-agent, onto the pull request's own branch.
                          Rebases and retries if a commit landed mid-run
```

## What the script decides, not the model

The model only writes the body of each document. `ci/generate-docs.mjs` owns:

- which modules to regenerate, from the changed paths and the manifest
- restoring the `## Manual notes` section byte for byte
- marking a module whose components were all removed as deprecated, naming the commit
- building `docs/index.md`: the module table, and the object relationship diagram read
  from `referenceTo` in each `*.field-meta.xml` — a Mermaid `erDiagram`, not model output

## Context budget

`MAX_CONTEXT_CHARS` (30,000 by default) is split per module so the changed code gets the
largest share: 50% changed component sources, 20% the existing document (when there is
one), the remainder unchanged sources as context. Files over budget are truncated with a
note saying how much was included. For an Apex class, its test class is passed alongside
it, labelled as the test.

## Guardrails

Checked after generation and before the commit. Any one of them fails the run:

| Check | What it catches |
|---|---|
| Template placeholders | A document the model left half-written (`{{…}}`) |
| Secrets and identifiers | API keys, 15- or 18-character org IDs, email addresses, `*.salesforce.com` URLs, private keys |
| Write scope | Anything written outside `docs/modules/` or `docs/index.md` |
| Manual notes | The hand-written section of an existing document must be unchanged |
| Component cap | `MAX_COMPONENTS` (25) changed files in one run |
| Loop guard | The agent's own commit starting another run |

`GITHUB_TOKEN` pushes do not start new workflow runs, and `synchronize` is not a trigger,
so the docs commit cannot re-trigger the agent. The loop guard is a second line of defence.

## Deliberate limits

- **One run per pull request.** A component changed again in a later commit on the same
  pull request keeps the document written when the pull request was opened. Adding
  `synchronize` to the workflow's `types` restores per-commit updates, at one Copilot CLI
  call per commit.
- **Fork pull requests cannot be documented.** They get a read-only `GITHUB_TOKEN`, so
  the push would fail; the job is skipped for them. Cross-fork contributions would need a
  PAT.
- **`docs/modules.json` is maintained by hand.** A new module is not documented until
  someone adds it, which is why unmatched components land in `unassigned` with a warning
  rather than being dropped.

## Provider

GitHub Copilot CLI by default (`LLM_PROVIDER=copilot`), authenticated by the built-in
`GITHUB_TOKEN`; `MODEL` is optional. Set `LLM_PROVIDER=api` with `LLM_ENDPOINT`,
`LLM_API_KEY` and `MODEL` for any OpenAI-compatible chat completions API. GitHub Models
was retired on 2026-07-30 and is no longer an option.
