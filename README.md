# Salesforce Documentation Agent

Keeps one Markdown document per **module** current in this repository. When a pull
request is opened against Salesforce metadata, the agent works out which modules the
changed files belong to, writes those modules' documents, and commits them onto the
pull request branch — so the documentation is reviewed together with the code it
describes, before the merge.

A module groups any number of Apex classes, triggers, Lightning Web Components, custom
objects and flows. The grouping is declared in [`docs/modules.json`](docs/modules.json).

## How it runs

| | |
|---|---|
| Trigger | A pull request **opened** or **reopened** that touches `sample-sfdx-project/force-app/**` |
| Not a trigger | Commits pushed to an already-open pull request (no `synchronize`), and plain branch pushes |
| Generation | GitHub Copilot CLI, authenticated by the built-in `GITHUB_TOKEN` |
| Output | `docs/modules/<module>.md`, plus a regenerated `docs/index.md` |
| Commits as | `docs-agent`, onto the pull request's own branch |

One run per pull request, by design. A component changed again in a later commit on the
same pull request keeps the document written when the pull request was opened. The
reasoning, and how to change it, is in the header of
[`.github/workflows/salesforce-docs.yml`](.github/workflows/salesforce-docs.yml).

## Setup

No secrets. The built-in `GITHUB_TOKEN` authenticates Copilot CLI, which needs:

- the `copilot-requests: write` permission (already set in the workflow), and
- the organization policy **Allow use of Copilot CLI billed to the organization**.

Usage is billed to the organization. If that policy cannot be enabled, create a
fine-grained token with the **Copilot Requests** permission, store it as a secret, and
pass it as `COPILOT_GITHUB_TOKEN` in the generation step instead.

To use an OpenAI-compatible API rather than Copilot CLI, set `LLM_PROVIDER=api` with
`LLM_ENDPOINT`, `LLM_API_KEY` and `MODEL`.

## Folder layout

```
├── .github/workflows/
│   └── salesforce-docs.yml    The agent: detect, generate, check, commit
├── ci/
│   └── generate-docs.mjs      Module mapping and generation (Node 20+, no dependencies)
├── docs/
│   ├── modules.json           Which components belong to which module
│   ├── templates/module.md    The document shape the model fills
│   ├── prompts/system-prompt.md   Instructions given to the model
│   ├── architecture.md        How the agent works end to end
│   ├── requirements.md        Prerequisites
│   ├── decisions.md           Open decisions and their status
│   ├── modules/               Generated: one document per module
│   └── index.md               Generated: module index and object relationships
└── sample-sfdx-project/       The Salesforce DX project the agent documents
```

`docs/modules/` and `docs/index.md` are the only paths the agent may write to; the
workflow fails the run if it writes anywhere else.

## Adding a module

Add an entry to `docs/modules.json` naming its high-level components:

```json
"invoicing": {
  "title": "Invoicing",
  "description": "Invoice data model and its validation flow.",
  "components": ["custom-object:Invoice__c", "flow:Invoice_Validate_Amount"]
}
```

Component keys are `<type>:<name>` with `*` wildcards, where type is one of
`apex-class`, `apex-trigger`, `lwc`, `custom-object` or `flow`. First matching module
wins. The list does not need to be exhaustive — the agent follows dependencies from the
components you do name, so a change to a field of `Invoice__c` is documented through the
object. Anything matching no module lands in `unassigned`, with a warning, so nothing is
silently dropped.

## Running it by hand

Actions > Salesforce Docs Agent > Run workflow. `dry_run` prints the generated
documents instead of committing them.

A manual run documents the commit it is run on, compared against its parent. It does
not commit (only a pull request run does), so use it to inspect output rather than to
backfill documentation.

## Running it locally

The generator reads a plain `git diff` list, so it needs Node and git but no Salesforce
CLI:

```bash
mkdir -p .sgd
git diff --name-status HEAD~1 HEAD -- sample-sfdx-project/force-app > .sgd/changed-files.txt
PROMPT_ONLY=true SOURCE_DIR=sample-sfdx-project/force-app TO=HEAD node ci/generate-docs.mjs
```

`PROMPT_ONLY=true` needs no credentials and writes nothing: it prints which modules it
would regenerate and the prompt it would send. Drop it, with `LLM_PROVIDER=copilot` and
a token in `GITHUB_TOKEN`, to generate for real.

## What a person still decides

The agent commits a document; it never merges. A module owner reviews the generated
document as part of the pull request. The `## Manual notes` section of every document is
preserved byte for byte across regenerations — that section is yours, and the workflow
fails the run if the agent changes it.
