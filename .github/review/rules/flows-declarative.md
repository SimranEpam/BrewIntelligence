# Flows, validation rules, and declarative automation

Scope: changed `*.flow-meta.xml`, `*.validationRule-meta.xml`, `*.workflow-meta.xml`, formula fields and other declarative metadata. Decision guides (Flow vs Apex) and the order of execution are in `reference.md`.

## Blockers

| ID | Rule | How to detect | Fix | Evidence |
|---|---|---|---|---|
| FLW-B01 | Create/Update/Delete/Get Records, Action, or Subflow element inside a Loop | Element whose connector sits inside a `<loops>` path | Collect into a collection variable; one DML after the loop | DOC |
| FLW-B02 | Record-triggered flow with no entry criteria (runs on every save) | `<start>` with no `<filters>` or `<filterFormula>` | Add entry criteria on the fields that matter, with `ISCHANGED` where appropriate | DOC |
| FLW-B03 | Hardcoded record IDs, user IDs, queue IDs | Hygiene regex in `<stringValue>`, `<elementReference>` or formulas | Get Records by DeveloperName; Custom Metadata | DOC |
| FLW-B04 | Missing fault path on DML, callout, or Apex action elements | Element with no `<faultConnector>` | Add a fault path that logs and surfaces the error | DOC |
| FLW-B05 | Flow runs in system context and performs an action the running user should not be allowed to do, with no documented justification | `<runInMode>SystemModeWithoutSharing</runInMode>`; flow edits sensitive objects or fields | Default mode, or document why | DOC |
| FLW-B06 | Several record-triggered flows of the same type and timing on one object, with no ordering and no conflict analysis | Multiple `.flow-meta.xml` with the same `object`/`triggerType`/`recordTriggerType` | Consolidate, or set `<triggerOrder>` and document the interaction | DOC |
| ARC-B01 | Competing automation: a Flow and an Apex trigger (or two flows) write the same field on the same object and event with no documented owner | Same field assigned in both places | One owner, or documented order | DOC |

## Majors

| ID | Rule | How to detect | Fix | Evidence |
|---|---|---|---|---|
| FLW-M01 | Interaction with existing triggers, flows, validation rules and workflow on the object not analyzed | Walk the order of execution for the object and name the conflicts or double-updates | Document the analysis in the PR; fix conflicts | process |
| FLW-M02 | Missing descriptions on the flow, on non-obvious elements and on variables | Empty `<description>` | Write what and why | process |
| FLW-M03 | Unused variables/resources or unreachable elements | Flow XML | Remove | process |
| FLW-M04 | Old API version relative to the repo standard | Flow `<apiVersion>` | Resave on the current version | process |
| FLW-M05 | Logic in the wrong tool | Heavy branching, bulk processing, or complex string/collection work in Flow; simple same-record field defaults in Apex | See the decision guide in `reference.md` | process |
| FLW-M06 | Flow can re-trigger itself via its own updates with no recursion guard | After-save flow updating its own object with no `ISCHANGED` entry criteria | Before-save flow, or entry criteria on changed fields | DOC |
| FLW-M07 | Screen flow exposes data without FLS awareness, or passes sensitive data in URL parameters | Screen components bound to sensitive fields; `?recordId=`-style secrets | Run in user context; pass Ids only | DOC |
| ARC-M04 | New or modified Workflow Rule or Process Builder | `.workflow-meta.xml` or Process Builder flow in the diff | Build in Flow or Apex; migrate when touched | DOC |
| ARC-M05 | No bypass for automation | New trigger logic, validation rule, or flow with no bypass (Custom Permission or Custom Metadata flag) for integration users and data loads; `$Profile.Name = "System Administrator"` used as the bypass | Custom Permission checked with `$Permission.<Name>`; Custom Metadata flag | DOC |
| VR-M01 | Validation rule blocks integration users or data loads with no bypass (specialisation of ARC-M05 for validation rules) | No `$Permission` or bypass flag in the formula | Add the bypass | DOC |
| VR-M02 | Cross-object formula changes that risk the compiled-size limit or heavy cross-object traversal (more than 3 relationships) | Formula fields and validation formulas in the diff | Simplify, or compute in a before-save flow | DOC |
| VR-M03 | Validation rule guard that enforces a transition instead of a state, so the condition can be reached in a second save | `ISCHANGED(field)` or `NOT(ISNEW())` as the only guard on a rule whose error message describes a state ("cannot be in the past", "must have an Industry") | Enforce the state: drop the transition guard, or guard on the field the message is about (`ISCHANGED(CloseDate) || ISCHANGED(StageName)`) | COMMUNITY |

## Minors

| ID | Rule |
|---|---|
| VR-m01 | Unhelpful or technical validation error messages; missing description; `errorDisplayField` not set when a single field is at fault |
| ARC-m02 | Missing description on a new object, field or picklist value |

## Flow standards

- Name elements descriptively (`Get_Open_Cases`, not `Get_Records_1`). Add descriptions.
- Entry criteria on every record-triggered flow. Fault path on every DML, callout and Apex action. No Get/DML/Subflow in loops.
- Before-save flows for same-record field updates.
- Validation rules have a bypass (Custom Permission) and a user-friendly error message. Profile or role names in formulas are configuration in code (ARC-M11 / LEAD-12); hardcoded role or profile IDs are FLW-B03/APX-B05.

## Reviewer procedure

1. For each changed flow or validation rule, identify the object, trigger type and timing, and list other automation on the same object (flows, triggers, validation rules, workflow).
2. Walk the order of execution in `reference.md` and name conflicts, double-updates and recursion paths.
3. Check every DML/action element for a fault connector and every loop for DML inside it.
4. For validation rules, read the error message and ask whether the formula enforces that message in every save sequence, not only the first.
5. Check bypass, descriptions, hardcoded IDs and names.

## Not findings

- Flow element naming in untouched elements.
- Descriptions on auto-generated resources the Flow Builder does not expose.
- Managed-package flows you cannot modify.
