# Leads (never fail a review)

A lead is a known failure pattern that has not been verified against official documentation or reproduced in a scratch org. When you find one, list it under "Needs human confirmation" with the LEAD-ID, `path:line`, the quoted line, and what would confirm it. Leads never change the verdict. The team promotes a lead to a rule only after reproducing it in a scratch org and recording the source; when that happens, give it a new permanent ID in the right rule file and delete it here.

Where a lead overlaps an established rule (noted in the table), report under the rule if the evidence meets that rule's bar, otherwise as the lead.

| ID | Lead | Detection hint |
|---|---|---|
| LEAD-01 | Null dereference through `Trigger.oldMap`, `Trigger.old` or `Trigger.newMap` in multi-event triggers | `oldMap.get(` with no `isUpdate` guard. Overlaps APX-M04 |
| LEAD-02 | Null unboxing of Boolean, Integer or Decimal | `if (x)` where x is not a literal or a checkbox field; arithmetic on blank number fields; a Map `get` result written straight to a numeric field |
| LEAD-03 | Editing `Trigger.new` records in an after trigger throws | Field assignment on `Trigger.new` in an after handler |
| LEAD-04 | `update` on `Trigger.new` in a before trigger | DML on `Trigger.new` in before-context handler |
| LEAD-05 | `UNABLE_TO_LOCK_ROW` from parallel jobs on one parent | Batch or Queueable updating a shared parent per child. Overlaps APX-M08 |
| LEAD-06 | `stripInaccessible` result not inspected; USER_MODE changes row sets | `stripInaccessible` with `getRemovedFields` unused |
| LEAD-07 | `Messaging.sendEmail(list, false)` result ignored; sandbox email suppression | bare `sendEmail` call |
| LEAD-08 | Partial-success DML (`allOrNone` false) with `SaveResult` never read, or dependent DML that runs regardless of the partial result | bare `Database.insert(list, false)`; a second `insert` after a partial save that is not filtered by the successes. Overlaps APX-M07 |
| LEAD-09 | Duplicate external Ids in one upsert list | upsert on lists from several sources with no de-duplication |
| LEAD-10 | Formula and roll-up fields read in before triggers | `Formula__c` reads on `Trigger.new` in before context |
| LEAD-11 | Workflow or flow overwriting a field a trigger set | new trigger or flow on a field that other automation writes. Overlaps ARC-B01 |
| LEAD-12 | Record type, profile or role looked up by label | `getRecordTypeInfosByName`, `RecordType.Name =`, `$Profile.Name =`, `Profile.Name =` in code, formulas or validation rules |
| LEAD-13 | `toLabel()` result compared in code | `toLabel(` in a query whose result is compared |
| LEAD-14 | Two async jobs with no guaranteed order where one reads the other's output | two `enqueueJob` or future calls in one method |
| LEAD-15 | Custom setting `getInstance()` dereferenced with no null check | `getInstance().Field__c` |
| LEAD-16 | Integer overflow, integer division, null in string concatenation | long Integer multiplication; `Long`/`Integer` division used for hours, days or percentages (7.9 hours becomes 7); keys built with `+` from optional fields |
| LEAD-17 | Regex complexity, method size, collection modified while iterating | complex patterns on file-sized strings; add or remove on the iterated collection |
| LEAD-18 | `Schema.getGlobalDescribe()` in hot paths; nested loops over two query results | `getGlobalDescribe` in loops; nested for over collections |
| LEAD-19 | `executeBatch` called per record or in a trigger | `executeBatch(` in loops. Queue numbers (5 active, 100 flex) are unconfirmed |
| LEAD-20 | `AuraHandledException` message reads as "Script-thrown exception" in Apex and tests | `throw new AuraHandledException(` with tests asserting `getMessage()` |
| LEAD-21 | Deployment hazards: fixed unique usernames in tests, hardcoded profile or record type names in tests, Custom Settings invisible in tests, deleting a referenced field, schedulable jobs pending on deploy | see the change for any of these |
| LEAD-22 | Null variable bound to a lookup field (`AccountId = :nullVar`) may match rows with a null lookup, which then feed DML | Bind not null-checked before a query that feeds `delete` or `update` |
| LEAD-23 | SOSL in tests: indexing is not immediate, so insert then `FIND` returns nothing without `Test.setFixedSearchResults` | SOSL covered by a test with no fixed results |
| LEAD-24 | Unbounded hierarchy or graph traversal with no depth guard; a cyclic `ParentId` chain loops until the CPU limit | `while` over `ParentId`/`Parent__c` with a visited set but no depth cap |
| LEAD-25 | Non-idempotent batch or scheduled job: re-running creates duplicate summary, log or snapshot records | `insert` of per-period records with no existing-record check or external Id upsert |
| LEAD-26 | Validation rule bypass by sequence: `ISCHANGED(field)` or `NOT(ISNEW())` guards let the condition be reached in a second save | `ISCHANGED(` or `ISNEW()` as the only guard on a rule whose message describes a state, not a transition |
| LEAD-27 | CSV or spreadsheet formula injection in exported data | cell values starting with `=`, `+`, `-`, `@` written unescaped to a CSV or XLSX built in Apex or JS |
| LEAD-28 | Unescaped record data concatenated into HTML email bodies or templates built in Apex | `setHtmlBody(` with `+ record.Name +` or other field values and no `escapeHtml4()` |

## Not findings

- A lead that the diff shows is already guarded (null check, depth cap, de-duplication) in the same method.
- Leads in test classes unless they make the test non-deterministic (then report under TST rules).
