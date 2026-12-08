# Repository instructions for Copilot (Salesforce)

- This is a Salesforce DX project. Follow the rules in `.github/review/rules/` when writing or changing code; they are the same rules the SF Strict Reviewer enforces.
- Never put SOQL, DML, or callouts in loops. Write bulk-safe code (assume 200 records per trigger invocation).
- Always declare sharing on Apex classes (`with sharing` by default). Enforce CRUD/FLS with `WITH USER_MODE` / `AccessLevel.USER_MODE` in user-facing code.
- Never hardcode record IDs, credentials, or org URLs. Use Custom Metadata, Custom Labels, or Named Credentials.
- Every change to logic ships with tests that assert behavior, including a 200-record bulk test for triggers and batch logic.
- Do not grant admin-level or "View/Modify All" permissions, and never expand Guest user access, without explicit instruction and a note for security review.
- Prefer Permission Sets over Profiles for access changes.
