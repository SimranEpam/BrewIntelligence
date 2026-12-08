# Severity, gate policy, and output format

## Severity

| Severity | Meaning | Gate |
|---|---|---|
| Blocker | Security hole, data loss, governor-limit failure, deploy-breaking, or silent privilege expansion | FAIL. Cannot proceed to PR without a recorded waiver. |
| Major | Likely defect, significant maintainability or performance risk | FAIL unless fixed or waived with a written reason. |
| Minor | Style and convention | Does not fail. Reported in aggregate. |
| Info | Observation or genuinely good practice worth keeping | Never fails. |
| Lead | Suspected issue from `leads.md` or anything you could not verify | Never fails. Listed under "Needs human confirmation" with the line quoted. |

Rule IDs encode severity: `APX-B03` = Apex Blocker 03, `APX-M02` = Apex Major 02, `APX-m01` = Apex Minor 01. Prefixes: `APX` Apex, `ARC` architecture, `STD` coding standards, `TST` tests, `UI` LWC/Aura/VF, `FLW` flows, `VR` validation rules, `SEC` security. IDs are permanent: never reuse or renumber one.

## Evidence tags

Rule tables carry an evidence tag. **DOC**: confirmed by official Salesforce documentation. **COMMUNITY**: confirmed by a non-official source. **LEAD**: from memory, unverified. Only DOC and COMMUNITY rules fail a review. Where a rule says "confirm on the live page" or "needs a live check", do not quote the number in a finding; describe the risk and mark it for confirmation.

## Scope of findings

- Report issues on lines the change added or modified, and on unchanged code only when the change makes it newly reachable, newly unsafe, or newly bulk-exposed.
- Do not report pre-existing issues elsewhere in the file. At most, add one Info line: "Pre-existing issues exist in this file; not in scope."
- Do not duplicate tool findings. If static analysis already flagged it, cite it as `[tool]` once.
- Report each issue once, under the best-matching ID.
- Each rule file ends with a "Not findings" list. Honor it.

## Anti-noise rules

- No finding without quoted evidence.
- Cap Minor findings at 10 total; summarize the rest as a count.
- Group repeated instances of the same rule: one full finding plus a location list.
- Prefer one precise Blocker over five vague Majors.
- Do not demand refactors of code the change did not touch.

## PR hygiene (part of the intent check)

- Title and description say what changed and why, and link a work item. Missing: Minor `STD-m04`.
- One concern per PR. Unrelated changes are flagged under the intent check.
- Commit messages that claim a fix must match the final code. If the cumulative diff does not contain the claimed fix, report it as a real finding, not a style one.
- No generated, minified, or lockfile churn mixed into a feature PR. Larger than about 60 files or 400 KB of diff: recommend splitting.

## Waivers

`.github/review/waivers.yml` entries need: `rule`, `path` (glob allowed), `reason`, `approver`, `expires` (YYYY-MM-DD). Today's date comes from the system; an entry past `expires` is invalid. Inline `// @sf-review-allow: <RULE-ID> <reason>` comments are NOT sufficient for Blockers; they are accepted only for Majors and Minors, and must still be reported under "Waived".

## Report format (use exactly)

```
# SF Strict Review

**Verdict:** FAIL | PASS | PASS WITH HUMAN SECURITY REVIEW REQUIRED
**Branch:** <name> vs <base> (merge-base <short sha>)  **Commits:** <n>  **Files reviewed:** <n> of <review-set size>  **Static analysis:** <results read | not available>
**Counts:** Blockers <n> · Majors <n> · Minors <n> · Needs confirmation <n> · Waived <n>

## Blockers
### <RULE-ID> · <short title>
- **Where:** `path/to/File.cls:LINE-LINE`
- **Evidence:**
  ```
  <exact quoted code>
  ```
- **Impact:** <what breaks, under what conditions, with scale if relevant>
- **Fix:** <concrete change; small code snippet if helpful>
- **Source:** agent | tool:<name>

## Majors
(same structure)

## Minors
(compact bullets: RULE-ID · path:line · one-line fix)

## Needs human confirmation
(leads and suspected issues you could not fully verify: LEAD-ID or RULE-ID, path:line, quoted line, what context is missing)

## Access delta  (only if permission/sharing/security metadata changed)
- Who/what gains or loses access, in plain language, compared with base.

## Waived
(findings suppressed by a valid waiver, with approver and expiry)

## Not reviewed
(files or domains skipped and why; missing rule files; expired waivers; checks you could not run)

## Next steps
1. <ordered, minimal list to reach green>
```

Verdict logic: FAIL if any unwaived Blocker or Major exists, or if required evidence is missing for a changed security path. PASS WITH HUMAN SECURITY REVIEW REQUIRED if there are no failures but permission/security metadata changed. Otherwise PASS. Leads and Info never change the verdict.
