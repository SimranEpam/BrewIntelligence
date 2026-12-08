# Apex rules (classes, triggers, architecture, coding standards)

Scope: lines the change added or modified in `.cls` / `.trigger` files, plus code the change makes newly reachable. Governor-limit and transaction rules live here; security rules for Apex (APX-B02/B03/B04/B05/B11, SEC-B09/B10) are detailed in `security-metadata.md` but keep their IDs. Static analysis (PMD via Code Analyzer) already flags many of these: cite those once as `[tool]` and do not re-derive them. Thresholds, naming, layering and the order of execution are in `reference.md`.

## Blockers

| ID | Rule | How to detect | Fix | Evidence |
|---|---|---|---|---|
| APX-B01 | SOQL, SOSL, DML, callout, `enqueueJob`, `executeBatch`, `EventBus.publish`, `Messaging.sendEmail`, `Approval.process`, `Database.setSavepoint`/`rollback`, `Database.query`/`countQuery`, or Flow/Subflow invocation inside a loop, or inside a method that a loop in the diff calls | Search the loop body and one hop of callees. `while` loops that re-query per level count | Collect Ids first, query once, use a Map; send one list per call | DOC |
| APX-B02 | Class lacks an explicit sharing declaration, or uses `without sharing` / `inherited sharing` where user data is exposed, with no justification comment | Class declaration; batch, queueable and schedulable classes included | `with sharing` by default; `inherited sharing` for utilities; `without sharing` only with a comment and a waiver | DOC |
| APX-B03 | SOQL/SOSL injection: dynamic query built by concatenation with caller input, or `Database.query`/`Search.query` of unbound input. Includes escaping the wrong variable or placing an allowlisted value and the user value in swapped positions | `Database.query(`, `Search.query(`, `getQueryLocator(` with a `+` built string; check which variable is escaped and where each variable lands in the query | Static SOQL with binds; `Database.queryWithBinds(q, binds, AccessLevel.USER_MODE)`; allowlist object, field and ORDER BY names | DOC |
| APX-B04 | Missing CRUD/FLS enforcement in user-facing code (`@AuraEnabled`, REST, VF controller, invocable run by users). An object-level `isUpdateable()` check does not cover field-level security | No `WITH USER_MODE`, `AccessLevel.USER_MODE`, `WITH SECURITY_ENFORCED`, or `Security.stripInaccessible` on the path; `Schema.sObjectType.X.isUpdateable()` alone before writing custom fields | `WITH USER_MODE` on SOQL, `AccessLevel.USER_MODE` on Database methods, or `stripInaccessible` before save/return | DOC |
| APX-B05 | Hardcoded record IDs, profile/role IDs, org-specific URLs or instance names | Hygiene regex, confirmed in context | Custom Metadata, Custom Label, DeveloperName lookup, Named Credential | DOC |
| APX-B06 | Trigger or handler is not bulk-safe | `Trigger.new[0]`, `Trigger.new.size() == 1` assumptions, per-record queries, single-record parameters on handler methods | Handle `List<SObject>` end to end | DOC |
| APX-B07 | Business logic inside a trigger body, or more than one trigger on the same object | Trigger file contains loops, SOQL, DML or `if` logic beyond calling a handler; search shows another `trigger ... on <Object>` | One trigger per object delegating to a handler | DOC |
| APX-B08 | Recursion risk: the trigger's or flow's own DML can re-fire it with no guard | Handler updates the same object in the `after` context; flow updates its own trigger object | Guard keyed by record Id and context (see APX-B14), or move the change to a `before` context / before-save flow | DOC |
| APX-B09 | Empty catch blocks, or exceptions swallowed with no logging, rethrow or user-visible handling | `catch (...) { }`; catch that only `continue`s or returns a default silently | Log with context and rethrow a custom exception, or surface to the user | DOC |
| APX-B10 | Transaction-context violation | Callout after uncommitted DML; synchronous callout from a trigger path; mixed DML on setup and non-setup objects (APX-M18); `@future` from batch or another future (APX-M21) | Callout first, DML last, or move one side to a Queueable; setup DML in its own async job | DOC |
| APX-B11 | Insecure patterns | Hardcoded credentials or tokens; `http://` endpoints; callouts that bypass Named Credentials; MD5/SHA-1 for security; static `Crypto` key/IV; `UserInfo.getSessionId()` outward; unvalidated redirect target | Named/External Credential; HTTPS; `Crypto.generateAesKey` with managed key and random IV; validate redirects against an allowlist | DOC |
| APX-B13 | Fixed per-chunk cost in trigger or handler code. A trigger runs once per 200 records, so a query, describe or config lookup that does not depend on `Trigger.new` is paid on every chunk | SOQL or `getGlobalDescribe` in trigger-reachable code with no static cache; custom-setting SOQL (`__mdt` is exempt from the query count) | Cache in a static, `getInstance()` for custom settings, use custom metadata | DOC |
| APX-B14 | Static state used as a guard or cache across trigger chunks. A `static Boolean` recursion guard skips every chunk after the first 200 records; a static cache probed by a single key returns stale or missing entries for other keys | `static Boolean` read in an early `return`; `static Map` checked with `containsKey(oneId)` before a bulk load | Static `Set<Id>` of processed records, or idempotent logic; cache misses computed per key, not per batch. Test with 201+ records | COMMUNITY |
| APX-B15 | Non-selective filter on a high-volume object in code that runs in a trigger or on every save: negative operators (`!=`, `NOT IN`, `NOT LIKE`, `EXCLUDES`), `<`/`>` on text, leading wildcard `LIKE '%x'`, formula fields, or `= null` as the only filter | WHERE clause on Case, Task, Account, Contact, Lead, Opportunity or a large custom object | Positive `IN` list, indexed filter (`Id`, `CreatedDate`, `OwnerId`, external Id), request a custom index, or Batch Apex. Check with the Query Plan tool | DOC |
| ARC-B01 | Competing automation: a Flow and an Apex trigger/handler (or two flows) write the same field on the same object and event with no documented owner | Same field assigned in both places in the diff or its neighbors | Pick one owner and remove the other, or document the order and why both are needed | DOC |
| ARC-B02 | A new automation can loop or cascade across objects (A updates B, B updates A) or walk a hierarchy with no termination condition | Trace parent/child updates across the changed handlers and flows; `while` over `ParentId` with no depth cap | Entry criteria on changed fields (`ISCHANGED`/`PRIORVALUE`), a recursion guard, a depth cap | DOC |

## Majors: limits and transactions

| ID | Rule | How to detect | Fix | Evidence |
|---|---|---|---|---|
| APX-M01 | Unbounded or non-selective query in code that can run against large data volumes (outside the trigger path; in the trigger path it is APX-B15) | No `LIMIT` and no selective filter in batch `start`, scheduled or service code | Selective filter, `LIMIT`, SOQL for-loop, or Batch | DOC |
| APX-M03 | Async chain (Queueable/Batch/`@future`/Platform Event) without failure handling, chain-depth or limit awareness, or idempotency for retried work | `enqueueJob` from `execute` with no depth counter; no `Finalizer`; re-runnable job that inserts records with no existing-record check | Depth guard, `System.Finalizer`, external-Id upsert or pre-check | DOC |
| APX-M08 | Row-lock or concurrency risk | Parallel batches or flows updating children of the same parent; account/ownership data skew; `FOR UPDATE` missing where two paths write one row | Serialize the writers, lock the parent, or aggregate per parent | DOC |
| APX-M16 | `List<SObject>` holding more than one type, built in a loop and passed to DML. More than 10 chunks fails | `List<SObject>` plus insert/update/upsert, records added in a loop | Group by type, one DML per type | DOC |
| APX-M17 | `upsert` of a list that can exceed about 5,000 rows. Each row counts as an insert and an update against the 10,000 DML row limit | `upsert` on lists from queries or integrations with no size check | Chunk below 5,000 or use Batch Apex | DOC |
| APX-M18 | Setup object DML (`User`, `Group`, `GroupMember`, `PermissionSetAssignment`) mixed with business object DML in one transaction | Both kinds in one method or call path | Split into a Queueable; in tests use `System.runAs` | DOC |
| APX-M19 | DML followed by a callout in the same transaction path | `insert`/`update` before `Http.send` or `WebServiceCallout`, including through callers | Callout first, DML last, or move one side to a Queueable | DOC |
| APX-M20 | Duplicate Ids in a DML list. More than five duplicates in one batch fails, and later duplicates overwrite earlier ones | `new X(Id = child.ParentId)` added once per child and passed to `update` | `Map<Id, X>`, then `update map.values()` | DOC |
| APX-M21 | `@future` method reachable from batch `execute` or another future method, or called per record | Call sites of `@future` methods in batch or future code, or inside loops | Use Queueable; aggregate Ids into one call | DOC (limit); error text LEAD |
| APX-M23 | Limit guard that silently skips work, or a hardcoded limit number | `if (Limits.getQueries() < 95)` that skips behavior; literals `100` or `150` | Fail loudly or defer to async; use `Limits.getLimit*()` | DOC |
| APX-M24 | Large payload held in memory more than once. Callout request and response bodies count toward heap, and a parsed copy is a second copy | `deserializeUntyped(res.getBody())` on list or file endpoints; `JSON.serialize` of unbounded query results; long-text fields selected into big lists | Page the source, parse typed, SOQL for-loop, or Batch | DOC (relation); heap numbers need a live check |
| APX-M25 | `Database.Stateful` batch with a collection member that grows on each `execute` | `List`, `Set` or `Map` field appended to in `execute` | Keep counts or Ids only; write results out per chunk | Reset-per-execute DOC; growth LEAD |
| APX-M26 | `System.schedule` called outside setup scripts, or heavy logic inside a Schedulable. Scheduled Apex runs with synchronous limits and the schedule count is capped at 100 | `System.schedule(` with timestamped job names; queries and loops in `execute(SchedulableContext)` | One recurring schedule that starts a batch or Queueable | DOC |
| APX-M38 | A `catch (Exception e)` is the only protection against a limit failure. `LimitException` cannot be caught, and heap overflow is uncatchable | Loop-based SOQL/DML inside a try/catch that logs or writes a record | Bulkify; use `Limits.get*` to defer to async before the limit; never rely on the catch | DOC |

## Majors: SOQL and SOSL

| ID | Rule | How to detect | Fix | Evidence |
|---|---|---|---|---|
| APX-M31 | More than two `IN`/`NOT IN` subqueries in one WHERE, nested semi-joins, `OR` beside an `IN (SELECT ...)`, or `LIMIT`/`ORDER BY`/`COUNT` inside the subquery | Count the subqueries in each WHERE | Query the child first and bind the Id set | DOC |
| APX-M32 | `OR` across fields where any field is not indexed, on a large object | `OR` with a custom field that is not an external Id | Two selective queries merged by Id in Apex | DOC |
| APX-M33 | Parent-to-child subqueries on high-volume parents. Each counts as an extra query and its rows count toward 50,000 | Nested `(SELECT ... FROM Children)` in the SELECT list, especially in batch `start` | Limit the parent set, query children separately | DOC |
| APX-M34 | Unfiltered query assigned to a `List`, or long-text fields selected into a large list | `List<X> all = [SELECT ... ]` with no filter or LIMIT | SOQL for-loop over a list batch, or Batch Apex | DOC |
| APX-M35 | `Database.queryWithBinds` with no `AccessLevel` argument, or `WITH SECURITY_ENFORCED` in new code | `queryWithBinds(` with two arguments; `SECURITY_ENFORCED` | Set the access level explicitly; use `WITH USER_MODE` | DOC |
| APX-M36 | `OFFSET` with a growing page variable (maximum 2,000), or `FOR UPDATE` combined with `ORDER BY` | `OFFSET :page * n`; `ORDER BY ... FOR UPDATE` | Key-set paging on `Id > :lastId`; drop ORDER BY and sort in Apex | DOC |
| APX-M37 | SOSL with a raw user string and no `LIMIT`, or unescaped reserved characters | `FIND :input` | Escape input, add `LIMIT`, restrict `IN NAME FIELDS` | DOC |

## Majors: silent logic bugs

| ID | Rule | How to detect | Fix | Evidence |
|---|---|---|---|---|
| APX-M04 | Missing null-safety | `Trigger.oldMap` on insert; relationship traversal (`a.Owner.Name`); `Map.get()` result used directly or written to a field; `acc.Name.toLowerCase()`; aggregate results assumed present for every key | Safe navigation (`a.Owner?.Name`), `containsKey`, guard clauses, defaults for missing aggregate rows | DOC |
| APX-M07 | Partial DML errors ignored, or dependent DML that runs regardless of a partial failure | `Database.insert/update(..., false)` with results never inspected, or a second DML on child records not filtered by the successes | Loop the results and log or surface errors; build the dependent list only from successes; or use all-or-none | DOC |
| APX-M11 | SObject used as a Set element or Map key, or `list.contains(sobject)`. Equality is by field values | `Set<Account>`, `Map<Account, ...>`, or `contains` beside field assignments to the same variable | Key by Id or an explicit external key | DOC |
| APX-M12 | `Map<String, ...>` or `Set<String>` built from user-entered or record text without normalization. `==` is case-insensitive, `equals` and Map keys are case-sensitive | `put(a.Name, ...)` followed by `get(input)`; `==` and `.get(` on the same variable | `toLowerCase()` on both put and get; choose `equals` or `equalsIgnoreCase` deliberately | DOC |
| APX-M13 | `Decimal.setScale(n)` with no rounding mode on money. The default is half-even, so 2.5 becomes 2 | `setScale(` with one argument, `.round()`, `Math.round` on currency | `setScale(n, System.RoundingMode.HALF_UP)` or the mode finance specifies; round once at the end | DOC |
| APX-M14 | Datetime zone dependence: `.date()` on a Datetime used for day bucketing or comparison, `newInstance` where `newInstanceGmt` is meant, three-letter zone codes in `format()` (an invalid zone falls back to GMT silently) | `.date()` in grouping or equality; `format('...', 'PST')`; `Date.today()` compared with Datetime fields | Gmt variants for stored and integration values; full zone names for display | DOC |
| APX-M15 | `apiVersion` changed in a class or trigger meta file, or a class with SOQL or DML and no sharing keyword. The default sharing mode depends on API version, so a bump can change query results | Any `apiVersion` line in the diff; class declaration with no sharing keyword | Keep the bump in its own PR; add an explicit sharing keyword first | DOC; confirm the current default on the live page before quoting it |
| APX-M22 | 15-character and 18-character Id mixup. A raw 15-character String does not match an 18-character key | `Map<String, ...>` or `Set<String>` holding Ids; Ids from CSV or URL parameters | Convert with `Id i = (Id) raw;` at the boundary and key by `Id` | Conversion DOC; lookup behavior LEAD |
| APX-M27 | `LIMIT 1` or `[0]` with no `ORDER BY` and no tiebreaker. Which row returns can change after data changes | SOQL with `LIMIT 1` or index access and no ORDER BY | `ORDER BY CreatedDate, Id` or another unique order | Map determinism DOC; SOQL rule LEAD |
| APX-M28 | Query-then-use mismatch: a field is read from a record whose SELECT does not include it | `rec.Field__c` in a method whose record is a parameter or comes from a shared selector; verify the SELECT list | Add the field to the query | COMMUNITY |
| APX-M29 | Single-row assignment that can return zero or many rows | `Contact c = [SELECT ...]` with no List and a non-unique filter | Query into a List and check `isEmpty()`, or `LIMIT 1` with ORDER BY | COMMUNITY |
| APX-M30 | `deserializeStrict` on third-party payloads. A new vendor field throws JSONException | `JSON.deserializeStrict` on integration bodies | `JSON.deserialize` for external data; catch JSONException at the boundary | COMMUNITY |

## Majors: standards and architecture

| ID | Rule | How to detect | Fix | Evidence |
|---|---|---|---|---|
| APX-M02 | Complexity or size over the thresholds in `reference.md` | Count branches, lines, nesting in changed methods | Extract methods; early returns; maps or strategy classes | process |
| APX-M05 | `@AuraEnabled(cacheable=true)` method with DML or side effects | Annotation plus `insert`/`update`/`delete`/callout | Remove `cacheable`, or move the side effect | DOC |
| APX-M06 | Deprecated APIs, or API version below the repo minimum or inconsistent across the PR | `*-meta.xml` `<apiVersion>`; new files on an older version than existing ones | Raise it; do not mix versions in one PR | process |
| APX-M09 | Duplicated logic that already exists in a service/selector/utility | Name the existing method | Call it | process |
| APX-M10 | Public/global API changed in a backward-incompatible way, or a field/object removed while still referenced | Verify with usages and search across all package directories before flagging | Deprecate first; keep the old signature delegating to the new | process |
| STD-M01 | `Test.isRunningTest()` in production code | Search for the call outside test classes | Inject a dependency or use a test-visible seam | process |
| STD-M02 | Business rule stored as a magic literal | Status names, thresholds, amounts, record-type names written inline | Constant, enum, or Custom Metadata (ARC-M11 when business users must change it) | process |
| STD-M03 | No input validation at an entry point | `@AuraEnabled`, invocable, REST or public service method uses a parameter without null/empty/size checks | Validate first and return a clear error | process |
| STD-M04 | Exception handling misuse (empty catch is APX-B09) | `catch (Exception e)` that returns a default; `throw new Exception(...)` (generic, does not compile for `Exception` itself but shows intent); UI errors not wrapped in `AuraHandledException`; stack or raw message sent to the UI (SEC-B09) | Catch specific types, log with context, throw a custom exception | process |
| STD-M05 | Query hygiene | `ORDER BY` without `LIMIT` on large objects; fields selected but never used; queries in constructors or property getters; `FOR UPDATE` without need | Select only needed fields; add `LIMIT`; move queries to selectors | process |
| STD-M06 | Dead code introduced | Commented-out blocks; unused private methods, variables, parameters or imports in changed lines | Delete it (history is in git) | process |
| ARC-M01 | SOQL/DML written directly in a controller, trigger handler or LWC-facing method when the repo has selector/service classes | Compare with the layering model in `reference.md` | Use the existing layer | process |
| ARC-M02 | Business rules implemented in an `@AuraEnabled` controller | Branching on business state in the controller | Move to a service; the UI calls it | process |
| ARC-M03 | Wrong async primitive | `@future` where Queueable fits (chaining, non-primitive params); Batch for under 200 records; Queueable chain with no depth guard or failure handling | See the decision guide in `reference.md` | DOC |
| ARC-M06 | Integration anti-patterns | Hardcoded endpoint; no Named/External Credential; no timeout; no retry or error mapping; callout code scattered rather than behind one wrapper; parsing responses with string operations instead of typed JSON | Named Credential, `setTimeout`, one callout wrapper, typed parse | DOC |
| ARC-M07 | Package boundary violation | Code in one package directory depending on another not declared in `sfdx-project.json` dependencies; circular dependency | Declare the dependency or move the code | process |
| ARC-M08 | Workflow Rule or Process Builder added or modified | `.workflow-meta.xml` or Process Builder flow in the diff | Build in Flow or Apex; migrate when touched | DOC |
| ARC-M11 | Configuration stored in code that business users will need to change | Status values, thresholds, mappings, record-type names, email addresses, queue names hardcoded as literals | Custom Metadata, Custom Label, Custom Setting | process |

## Minors

| ID | Rule |
|---|---|
| APX-m01 | Naming deviations; unused locals; missing ApexDoc on public/global API; `System.debug` left in non-logging code; trailing whitespace |
| APX-m02 | `FIELDS(ALL)` or `FIELDS(CUSTOM)` in Apex; `TYPEOF` combined with aggregates; `getQueryLocator` outside batch code; date literals compared with `CreatedDate` in scheduled code without explicit UTC ranges |
| STD-m01 | `// TODO` or `// FIXME` without a work-item reference |
| STD-m02 | Comments that restate the code; missing explanation where the intent is non-obvious |
| STD-m03 | More than 5 parameters on a method |
| STD-m04 | PR title or description missing, vague, or without a linked work item |
| ARC-m01 | Layer naming or location deviates from the repo's pattern; handler lacks an interface the others implement |
| ARC-m02 | Missing description on a new object or field |

## Apex standards (cite the nearest rule ID when one of these is violated)

- Declare sharing on every class. Use explicit types, not `Object`, when the type is known.
- Collections and maps keyed by Id; query and DML once per collection.
- `String.isBlank` / `isNotBlank`; the `Assert` class in tests; enums or constants over repeated literals.
- ApexDoc on every `public`/`global` method: purpose, parameters, return, thrown exceptions.
- Constructors do no work. No static initializers that query.
- One exception per failure category; include context (record Id, operation) in messages, never secrets.
- Keep methods single-purpose. If the name needs "and", split it.

## Examples

Bad: logic in the trigger, query in a loop, static Boolean guard.

```apex
trigger AccountTrigger on Account (before insert, before update) {
    if (AccountTriggerHandler.hasRun) return;
    AccountTriggerHandler.hasRun = true;
    for (Account a : Trigger.new) {
        if (a.Industry == null) { a.Industry = 'Other'; }
        List<Contact> cs = [SELECT Id FROM Contact WHERE AccountId = :a.Id];
    }
}
```

Good: one trigger, one handler, bulk-safe, Id-keyed guard.

```apex
trigger AccountTrigger on Account (before insert, before update, after insert, after update) {
    new AccountTriggerHandler().run();
}

public with sharing class AccountTriggerHandler {
    private static Set<Id> processed = new Set<Id>();
    public void run() {
        if (Trigger.isBefore) { setDefaults((List<Account>) Trigger.new); }
    }
    private void setDefaults(List<Account> accounts) {
        for (Account a : accounts) {
            if (a.Id != null && processed.contains(a.Id)) { continue; }
            if (a.Industry == null) { a.Industry = AccountConfig.DEFAULT_INDUSTRY; }
        }
    }
}
```

Bad: null-unsafe, magic literal, generic exception, debug.

```apex
public static String label(Account acc) {
    System.debug(acc);
    if (acc.Type == 'Customer - Direct') { return acc.Name.toUpperCase() + ' - ' + acc.BillingCity.trim(); }
    throw new Exception('bad');
}
```

Good:

```apex
/** Builds the display label for an account, or an empty string when there is no name. */
public static String buildLabel(Account acc) {
    if (acc == null || String.isBlank(acc.Name)) { return ''; }
    String city = String.isBlank(acc.BillingCity) ? '' : acc.BillingCity.trim();
    String label = acc.Name.toUpperCase();
    return acc.Type == AccountConfig.TYPE_DIRECT && city != '' ? label + ' - ' + city : label;
}
```

## Reviewer procedure

1. Read the Code Analyzer findings first and cite them once as `[tool]`.
2. List the entry points in the diff: triggers, controllers, batch/queueable/schedulable classes, REST resources, invocable methods.
3. For each, load neighbors: handler, test class, other automation on the same object, callers and callees one hop away.
4. Trace the transaction with the order of execution in `reference.md`. Estimate SOQL, DML, CPU and heap at 200 and at 10,000 records. Remember statics persist across chunks.
5. Check the Blockers table, then each Majors table. Prefer one precise finding with a concrete fix over several vague ones.
6. Check leads in `leads.md`; list hits under "Needs human confirmation".
7. If you cannot see the other automation on an object (it lives outside the repo), say so under "Needs human confirmation" instead of guessing.

## Not findings

- Pre-existing design debt in lines the change did not touch.
- Scripts under `scripts/` (anonymous Apex, data fixes) that are not deployed.
- Managed-package metadata you cannot modify.
- Test classes and test utilities (they follow `apex-tests.md`).
- Style choices already enforced and passing in Prettier/PMD.
- `inherited sharing` on a pure utility class that has no SOQL or DML.
- Demanding a selector/service layer for a small change in a repo that has none (Minor ARC-m01 at most).
