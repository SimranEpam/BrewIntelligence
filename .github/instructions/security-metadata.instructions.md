---
applyTo: "**/*.permissionset-meta.xml,**/*.profile-meta.xml,**/*.permissionsetgroup-meta.xml,**/*.sharingRules-meta.xml,**/*.connectedApp-meta.xml,**/*.namedCredential-meta.xml,**/*.externalCredential-meta.xml,**/*.remoteSite-meta.xml,**/*.cspTrustedSite-meta.xml"
---
Security metadata is high risk. Make the smallest possible access change, put it in a Permission Set, never enable admin-level or View/Modify All permissions, never expand Guest access, and use HTTPS-only explicit hosts. Always summarize the access delta for human security review. See `.github/review/rules/security-metadata.md`.
