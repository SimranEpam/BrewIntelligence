---
description: Strict review of the currently open file as changed on this branch (with its tests and neighbors)
agent: SF Strict Reviewer
---
Review only this file in depth: ${file}

Establish branch scope as usual (base, merge-base), but use `git diff -U25 <mb> -- <this file>` for this file's branch changes. Still read the Problems panel and run the hygiene checks, but restrict findings to this file and its direct neighbors (its test class, triggers/handlers it interacts with, Apex it calls). Use the full rubric for this file's domain and the standard report format. List anything outside this file under "Not reviewed".
