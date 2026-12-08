---
applyTo: "**/*.cls,**/*.trigger"
---
Apex standards: one trigger per object delegating to a handler; no logic in trigger bodies; `with sharing` by default; bind variables for all dynamic SQL; `WITH USER_MODE` for user-facing queries; handle `SaveResult` errors; guard against recursion; use constants or Custom Metadata instead of magic values; ApexDoc on public methods. See `.github/review/rules/apex.md` and `apex-tests.md`.
