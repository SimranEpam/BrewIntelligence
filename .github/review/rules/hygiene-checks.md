# Hygiene checks (run these yourself with the search tool, regex mode)

Run each pattern over the files in scope (changed files, or the files the user named). Every hit is a LEAD: open the code, confirm it in context, then report it under the matching rule ID. Do not report unverified hits. Record any check you could not run under "Not reviewed".

## Security and configuration

| Check | Files | Regex | Report as |
|---|---|---|---|
| Hardcoded record ID | cls, trigger, js, html, xml, flow, validationRule | `\b(001\|003\|005\|006\|00D\|00E\|00e\|00G\|012\|015\|01p\|01q\|0Hp\|08s\|0Af)[A-Za-z0-9]{12}([A-Za-z0-9]{3})?\b` | APX-B05 / UI-B02 / FLW-B03 |
| Org-specific URL | all | `(?i)[a-z0-9-]+\.(my\.salesforce\.com\|force\.com\|lightning\.force\.com)` | APX-B05 / UI-B02 |
| Possible secret | all code and metadata | `(?i)(password\|passwd\|secret\|token\|api[_-]?key\|client[_-]?secret)["' ]*[:=][ ]*["'][^"']{8,}` and `Bearer [A-Za-z0-9._-]{20,}` and `-----BEGIN [A-Z ]*PRIVATE KEY-----` and `AKIA[0-9A-Z]{16}` and `sk-[A-Za-z0-9-]{16,}` | APX-B11 / SEC-B07 |
| Sharing not enforced | cls | `(?i)without\s+sharing` ; also list every changed class that has NO `with sharing`, `without sharing`, or `inherited sharing` declaration | APX-B02 |
| Insecure endpoint | cls, xml, js | `(?i)http://[a-z0-9]` | APX-B11 / SEC-B06 |
| Session ID outward | cls | `UserInfo\.getSessionId\(` | APX-B11 |
| Secret or detail in logs/UI | cls, js | `System\.debug\(.*(token\|password\|secret\|ssn)` ; `AuraHandledException\(\s*e\.getMessage\(\)` ; `getStackTraceString\(\)` reaching a thrown exception or UI | SEC-B09 |
| DOM injection sink | js, html, cmp, page, component | `innerHTML\|outerHTML\|lwc:dom="manual"\|eval\(\|new Function\(\|escape="false"\|document\.write` | UI-B01 |
| Global DOM access | js | `\bdocument\.(querySelector\|getElementById\|createElement\|body)\|\bwindow\.[a-zA-Z]+\s*=` | STD-M07 / UI-B05 |
| Admin permission | permissionset, profile, permissionsetgroup | `ModifyAllData\|ViewAllData\|ManageUsers\|AuthorApex\|CustomizeApplication\|ViewSetup\|<modifyAllRecords>\|<viewAllRecords>` (verify the matching `<enabled>` or value is `true`, and that it is newly added) | SEC-B01 / SEC-B02 |
| Guest or sharing change | sharingRules, site, network, profile | `(?i)guest\|externalSharingModel\|<accessLevel>` | SEC-B04 / SEC-B05 |
| Endpoint or credential config | remoteSite, cspTrustedSite, corsWhitelistOrigin, namedCredential, externalCredential, connectedApp | `(?i)url\|scope\|ipRelaxation\|refreshToken` | SEC-B06 / SEC-B07 / SEC-B08 |
| `global` surface | cls | `\bglobal\s+(class\|static\|[A-Za-z<>]+\s+[a-z]\w*\s*\()` | SEC-M06 |
| Hardcoded profile/role/record type name | cls, validationRule, flow | `\$Profile\.Name\|\$UserRole\.Name\|getRecordTypeInfosByName\|RecordType\.Name\s*=\|Profile\.Name\s*=` | ARC-M11 / LEAD-12 |

## Apex limits and transactions

| Check | Files | Regex | Report as |
|---|---|---|---|
| Loop hazards | cls, trigger | In each `for`/`while` body: `\[\s*SELECT`, `\[\s*FIND`, `\b(insert\|update\|delete\|upsert\|undelete)\s`, `Database\.(insert\|update\|delete\|upsert\|query\|countQuery\|setSavepoint\|rollback)`, `Http\(\)`, `\.send\(`, `enqueueJob\|executeBatch\|EventBus\.publish\|sendEmail\|Approval\.process` ; then trace one hop of callees manually | APX-B01 |
| Static recursion guard | cls, trigger | `static\s+Boolean\s+\w*(run\|fired\|processed\|executed\|recurs)` and `static\s+Boolean` read in an early `return` | APX-B14 |
| Un-cached trigger-path config | cls | `getGlobalDescribe\(\)` ; `\[SELECT .* FROM \w+__c\b` on a custom setting object in handler code, with no `static` cache | APX-B13 |
| Dynamic SOQL | cls | `Database\.(query\|getQueryLocator\|countQuery)\(\|Search\.query\(` then check for concatenation of non-bound input | APX-B03 |
| queryWithBinds without access level | cls | `queryWithBinds\([^,]+,[^,]+\)` (two arguments) ; `WITH SECURITY_ENFORCED` in new code | APX-M35 |
| Non-selective filter | cls | In WHERE on Account, Contact, Case, Lead, Task, Opportunity or large custom object: `!=\|NOT IN\|NOT LIKE\|EXCLUDES\|LIKE '%` ; `=\s*null` as the only filter | APX-B15 |
| Unbounded query | cls | `List<\w+>\s+\w+\s*=\s*\[SELECT[^\]]*\]` with no `WHERE` and no `LIMIT` ; `FIELDS\((ALL\|CUSTOM)\)` | APX-M34 / APX-m02 |
| OFFSET paging, FOR UPDATE + ORDER BY | cls | `OFFSET\s*:` ; `ORDER BY[^\]]*FOR UPDATE` | APX-M36 |
| Partial DML unchecked | cls | `Database\.(insert\|update\|upsert\|delete)\([^,]+,\s*false` with no `SaveResult`/`UpsertResult`/`DeleteResult` loop after it | APX-M07 |
| Callout after DML | cls | `insert\|update\|upsert\|delete` earlier in the same method or call path as `\.send\(` or `WebServiceCallout` | APX-B10 / APX-M19 |
| @future misuse | cls | `@future` ; then check call sites in batch `execute`, other `@future` methods, or loops | APX-M21 |
| Stateful collection growth | cls | `Database\.Stateful` plus a `List<\|Map<\|Set<` member that is `.add`/`.put`/`.addAll` in `execute(` | APX-M25 |
| System.schedule in code | cls | `System\.schedule\(` outside setup/anonymous scripts; `Datetime\.now\(\)` or `getTime\(\)` in the job name | APX-M26 |
| Hardcoded limit literal | cls | `Limits\.get\w+\(\)\s*[<>]=?\s*\d+` ; literal `100`/`150`/`10000` beside `Limits.` | APX-M23 |
| Mixed DML on setup objects | cls | `insert\|update\|upsert` on `User\|Group\|GroupMember\|PermissionSetAssignment\|QueueSobject` in a method that also writes business objects | APX-M18 |
| Empty catch | cls | `catch\s*\([^)]*\)\s*\{\s*\}` | APX-B09 |
| Exception misuse | cls | `throw new Exception\(` ; `catch\s*\(Exception \w+\)\s*\{[^}]*return` with no log | STD-M04 |
| Test.isRunningTest in production | cls (non-test) | `Test\.isRunningTest\(\)` | STD-M01 |

## Apex silent logic bugs

| Check | Files | Regex | Report as |
|---|---|---|---|
| SObject as collection key | cls | `Set<(Account\|Contact\|Case\|Lead\|Opportunity\|\w+__c)>\|Map<(Account\|Contact\|Case\|Lead\|Opportunity\|\w+__c),` ; `\.contains\(\w+\)` on a list of SObjects | APX-M11 |
| Case-sensitive key | cls | `\.put\(\w+\.(Name\|Email\|\w+__c),` beside `\.get\(` on a user-entered value with no `toLowerCase\(\)` | APX-M12 |
| Money rounding | cls | `setScale\(\s*\d+\s*\)` (one argument) ; `Math\.round\(` ; `\.round\(\)` on currency fields | APX-M13 |
| Datetime zone | cls | `\.date\(\)` in grouping or equality ; `format\([^)]*'(PST\|EST\|CST\|IST\|GMT\+)` ; `Date\.today\(\)` compared with a Datetime field | APX-M14 |
| apiVersion change / no sharing | cls-meta.xml, trigger-meta.xml, cls | `<apiVersion>` in the diff ; class with SOQL or DML and no sharing keyword | APX-M15 / APX-B02 |
| 15/18 Id mixup | cls | `Map<String,\|Set<String>` holding values from `\.Id` or Id-looking strings; `substring\(0,\s*15\)` | APX-M22 |
| LIMIT 1 without ORDER BY | cls | `LIMIT 1` or `\]\[0\]` on a query with no `ORDER BY` | APX-M27 |
| Single-row assignment | cls | `^\s*(Account\|Contact\|Case\|Lead\|Opportunity\|User\|\w+__c)\s+\w+\s*=\s*\[SELECT` with a non-unique filter | APX-M29 |
| deserializeStrict on external data | cls | `JSON\.deserializeStrict\(` on a callout body | APX-M30 |
| Integer division / null concat | cls | `\)\s*/\s*\d+\s*;` or `/\s*3600000\|/\s*1000\|/\s*60\b` with `Long`/`Integer` operands; `'[^']*'\s*\+\s*\w+\.\w+__c` with optional fields | LEAD-16 |

## Tests

| Check | Files | Regex | Report as |
|---|---|---|---|
| SeeAllData | cls | `(?i)SeeAllData\s*=\s*true` | TST-B01 |
| Old test syntax | cls | `\btestMethod\b` ; `@isTest` class with methods lacking `@IsTest` | TST-M16 |
| Org-data reliance | test cls | `\[SELECT[^\]]*LIMIT 1\]` with no `insert` before it in the method or `@TestSetup` ; `FROM User WHERE Username` ; `FROM Profile WHERE Name` | TST-B04 |
| Tautology | test cls | `assert\(true\|areEqual\((\w+),\s*\1\)` ; test methods with no `Assert\.`/`System\.assert` | TST-B02 |
| Async asserted before stopTest | test cls | `enqueueJob\|executeBatch\|schedule\(` followed by `Assert`/`assert` before `Test\.stopTest\(\)` | TST-M13 |
| Static state across tests | test cls | `static\s+(?!final)\w+\s+\w+\s*=` assigned in one test method and read in another | TST-M11 |
| New callout without mock | cls, test cls | New `\.send\(\|WebServiceCallout` in production code; then search each test class exercising the caller for `Test\.setMock` | TST-M14 |
| CI test level | yml, json, sh | `--test-level\|testLevel\|--tests\b` | TST-M15 |

## UI

| Check | Files | Regex | Report as |
|---|---|---|---|
| Leftover logging | js | `console\.(log\|error\|warn\|debug)\(` | UI-m01 / SEC-B09 when it logs record data or IDs |
| Needless @track | js | `@track\s+\w+\s*=\s*(''\|""\|0\|true\|false\|null)` | STD-M07 |
| Timer/subscription without cleanup | js | `setInterval\|setTimeout\|subscribe\(\|addEventListener\(` with no matching `clearInterval\|clearTimeout\|unsubscribe\|removeEventListener` in `disconnectedCallback` ; also check that `disconnectedCallback` is defined only once | UI-M03 |
| Error object dumped to UI | js | `JSON\.stringify\(\s*(error\|err\|e)\s*\)` bound to the template | SEC-B09 / UI-M01 |
| Hardcoded user text | html, js | literal English strings in templates or toasts when the repo already imports `@salesforce/label` | UI-M08 |

Scope rule: only report hits on changed lines (or code the change makes newly reachable). For untracked or committed files you cannot diff, treat the whole file as changed.
