---
applyTo: "**/lwc/**,**/aura/**,**/*.page,**/*.component"
---
UI standards: never use `innerHTML`/`eval`; clone before mutating `@api` or wire data; handle errors from Apex and wire; clean up in `disconnectedCallback`; use base Lightning components and styling hooks; accessible labels and keyboard support; Jest tests for changed logic. See `.github/review/rules/lwc-aura-vf.md`.
