# Requirements

## Repositories and access

- [x] Salesforce DX repository to document (`sfdx-project.json`, `force-app/`)
- [x] GitHub repository for the agent, with Actions enabled
- [x] Permission to add workflows and allow Actions to push to pull request branches
- [ ] Branch protection reviewed: the agent pushes a commit to the pull request's own
      branch, so a rule that forbids Actions pushes will block it

## Credentials

- [x] No secrets. The built-in `GITHUB_TOKEN` authenticates Copilot CLI, with the
      `copilot-requests: write` permission set in the workflow
- [ ] Organization policy **Allow use of Copilot CLI billed to the organization**
      enabled. If it cannot be, a fine-grained token with the **Copilot Requests**
      permission, passed as `COPILOT_GITHUB_TOKEN`
- [x] No Salesforce org credentials required — metadata is read from the repository

## Local tools

Only needed to run the generator by hand; the workflow installs its own.

- [x] Node.js 20+ (the generator has no dependencies; the workflow uses Node 22, which
      the current Salesforce CLI requires)
- [x] Git
- [ ] Salesforce CLI (`sf`) and the `sfdx-git-delta` plugin — the workflow uses them for
      the manifest, but the generator reads only the `git diff` list, so a local run does
      not need them
- [ ] GitHub Copilot CLI (`npm install -g @github/copilot`) for local generation

## Scope

Covered by the module mapping in `modules.json`:

- Apex classes and triggers (a test class is documented through the class it tests)
- Custom objects, including their fields
- Lightning Web Components
- Flows

## Success criteria

- A reviewer judges most generated documents accurate. Not yet measured: no evaluation
  results exist, and baselines and targets are still open.
- No secrets, record IDs, email addresses or org URLs appear in committed documents.
  Enforced by the check step, which fails the run.
- The hand-written `## Manual notes` section of a document survives regeneration.
  Enforced by the check step.
- Documentation cost per pull request stays within the agreed cap. No usage or cost data
  has been received for this account, so this is not yet verifiable.
