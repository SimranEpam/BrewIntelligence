---
description: Strict review of EVERYTHING on my current branch (all commits since the base, plus uncommitted work)
agent: SF Strict Reviewer
---
Review all changes on my current branch: every commit since it diverged from the base branch, plus staged, unstaged, and untracked changes. Follow your full procedure: establish branch scope with the allowed git commands, read each changed file and its diff, read the Problems panel, run the hygiene checks, apply every rule file matching the changed domains, and produce the report in the required format.

Base branch (leave blank to auto-detect): ${input:base:optional, e.g. origin/main}
