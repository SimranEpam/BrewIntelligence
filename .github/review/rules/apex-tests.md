# Test rules (Apex tests, LWC Jest tests, Flow tests)

Tests are part of the change. A PR that changes behavior must change or add tests that would fail if the change were wrong. Judge test **quality**, not presence: coverage alone is a weak signal.

The reviewer cannot execute tests. State what was verified by reading and what could not be verified. Coverage numbers come only from CI output supplied to the reviewer; otherwise write "coverage not verified".

## Policy

| Measure | Requirement |
|---|---|
| Org-wide Apex coverage for production deploys | 75% (platform requirement, necessary but not sufficient) |
| Changed or new Apex class | 90% target, 85% hard floor, with real assertions |
| Every trigger | Covered by tests that fire it for each insert, update and delete path it handles. A new trigger with no test fails deployment coverage |
| Bulk | Trigger, batch and collection logic tested with 200+ records; 201+ to cross the 200-record chunk boundary and catch static-guard bugs (APX-B14) |
| Changed LWC logic | Jest test added or updated |
| Changed record-triggered Flow with branching | Apex test that fires it by DML, or a Flow test, covering each branch and the fault path |
| Flaky tests | A test that passes only on retry is a defect |

## Blockers

| ID | Rule | How to detect | Fix | Evidence |
|---|---|---|---|---|
| TST-B01 | `@IsTest(SeeAllData=true)` with no documented exception | Annotation in the diff | Create data in the test | DOC |
| TST-B02 | No meaningful assertions: none at all, tautologies (`System.assert(true)`), or only "no exception thrown" for logic that produces data | Test methods without `Assert.*`/`System.assert*`, or asserting constants | Assert the outcome: field values, record counts, error messages, state changes | process |
| TST-B03 | Production logic changed with no corresponding test change in the PR | Changed `.cls`/`.trigger` with no changed test class for it. A new trigger with no test at all also fails deployment coverage: say so | Add or extend tests for the changed behavior | DOC for the deploy gate |
| TST-B04 | Test depends on org data, hardcoded IDs, a specific user, or wall-clock time | Hardcoded 15/18-char IDs; `[SELECT ... FROM User WHERE Username = ...]`; `[SELECT ... LIMIT 1]` with no insert before it ("List has no rows for assignment to SObject"); `Date.today()` compared to literals | Create data and users in the test; relative dates | DOC |

## Majors

| ID | Rule | How to detect | Fix | Evidence |
|---|---|---|---|---|
| TST-M01 | No bulk test for trigger, batch or collection logic | No method inserting or updating 200+ records (201+ to cross the chunk boundary) and asserting results plus `Limits.getQueries()` / `getDmlStatements()` | Add the bulk method | DOC |
| TST-M02 | No negative or exception-path test for changed validation or error handling | Only happy-path methods | Assert the exact error and that no partial data was saved | process |
| TST-M03 | Security-sensitive code lacks a `System.runAs` test with a restricted user | No `runAs` in tests for `with sharing`/FLS-enforcing code | Assert that a user without access is blocked or sees stripped fields | DOC |
| TST-M04 | Async code not wrapped in `Test.startTest()` / `Test.stopTest()` | Queueable, Batch, `@future`, Schedulable exercised without the pair | Wrap the call; assert after `stopTest` | DOC |
| TST-M05 | Test data created inline instead of through the repo's test data factory (when one exists) | `new Account(...)` in test methods while a factory class exists | Use the factory | process |
| TST-M06 | Assertions do not verify the behavior that changed (the test would still pass if the change were reverted) | Read each assertion against the diff | State exactly which assertion is missing | process |
| TST-M07 | Callouts not mocked | No `Test.setMock(HttpCalloutMock.class, ...)` on a path with `Http.send` | Mock; never hit a real endpoint | DOC |
| TST-M08 | Boundary cases missing for changed conditions | Off-by-one limits, null and empty inputs, maximum field lengths, empty collections, integer-division thresholds | Add the boundary methods | process |
| TST-M09 | Platform events, emails or scheduled jobs untested | No `Test.getEventBus().deliver()`, `Limits.getEmailInvocations()`, or assertion on `CronTrigger` after `System.schedule` | Add them | DOC |
| TST-M10 | Record-triggered Flow changed with no test that fires it, or a fault path with no test | No DML test or Flow test covering each decision outcome | Cover each outcome | process |
| TST-M11 | Test relies on static state set by another test method | `static` fields assigned in one test method and read in another | Build state in the method or `@TestSetup`; statics reset between methods | DOC |
| TST-M12 | Test assumes record order or literal dates | `[0]` with no ORDER BY; literal dates in assertions | `ORDER BY` in the test query; relative dates | DOC |
| TST-M13 | Async work asserted before `Test.stopTest()`, or a self-enqueueing Queueable with no depth guard (Developer Edition and trial orgs cap the chain at 5) | `enqueueJob`, `executeBatch`, `schedule` with the assertion before stopTest | Assert after stopTest; add a depth guard | DOC |
| TST-M14 | New or changed callout code reachable from existing tests with no `Test.setMock` on that path. A callout added to a trigger handler breaks every test that fires the trigger | New `Http.send` or `WebServiceCallout`; check each test class that exercises the caller | Add the mock to every affected test, ideally in a shared factory | DOC |
| TST-M15 | CI deploys with a test level that skips the changed classes. `RunLocalTests` skips tests from installed packages; `RunRelevantTests` is beta | `--test-level` and `--tests` values in pipeline files in the diff | Name the tests for changed classes, or use RunLocalTests knowingly | DOC |
| TST-M16 | Test class or method not `@IsTest`, or the old `testMethod` keyword | `testMethod` in the diff | `@IsTest` on class and methods | DOC |
| UI-M05 | Changed LWC logic with no new or updated Jest test | See the LWC section below | Add or update the test | process |

## Minors

| ID | Rule |
|---|---|
| TST-m01 | Poor test method names; assertion messages missing; test class not `private`; shared mutable state between methods |
| TST-m02 | Test helper duplicated across classes; `@TestSetup` unused where several methods build the same data |
| TST-m03 | Slow tests (large loops or queries) beyond what the scenario needs |

## Apex test standards

- Class: `@IsTest private class <Class>Test`. One test class per production class, unless the repo documents otherwise.
- Method names state the behavior: `updateEmails_whenAccountHasNoContacts_doesNothing`.
- Use the `Assert` class (`Assert.areEqual(expected, actual, 'message')`, `Assert.isTrue`, `Assert.isNull`, `Assert.fail`). Always include a message.
- Arrange, act, assert. Put the code under test between `Test.startTest()` and `Test.stopTest()` for fresh limits and to flush async work.
- Shared data once with `@TestSetup`; method-specific data inside the method.
- Security tests run as a real restricted user with `System.runAs`, not as the test runner.
- Mock callouts with `HttpCalloutMock`; mock collaborators with `StubProvider` or a hand-written fake where the code allows injection.
- Tests are independent and order-agnostic. No static state leaking between methods. No `Test.isRunningTest()` branches (STD-M01).

Good bulk test skeleton:

```apex
@IsTest
private class AccountServiceTest {
    @TestSetup
    static void setup() {
        insert TestDataFactory.accounts(201);
    }

    @IsTest
    static void updateEmails_bulk_staysWithinLimits() {
        List<Id> ids = new List<Id>(new Map<Id, Account>([SELECT Id FROM Account]).keySet());
        Test.startTest();
        AccountService.updateContactEmails(ids);
        Test.stopTest();
        Assert.isTrue(Limits.getQueries() < 20, 'Bulk call must not query per record');
        Assert.areEqual(0, [SELECT COUNT() FROM Contact WHERE Email = null], 'All contacts should have an email');
    }

    @IsTest
    static void restrictedUser_cannotReadSensitiveField() {
        User u = TestDataFactory.userWithProfile('Standard User');
        System.runAs(u) {
            List<Account> rows = AccountService.getAccounts();
            Assert.isFalse(rows.isEmpty(), 'User should see shared accounts');
            // assert that the restricted field is stripped
        }
    }
}
```

Bad test (do not accept):

```apex
@IsTest
static void test1() {
    AccountService.updateContactEmails(new List<Id>());
    System.assert(true);
}
```

Callout mock skeleton:

```apex
private class OrderApiMock implements HttpCalloutMock {
    public HttpResponse respond(HttpRequest req) {
        HttpResponse res = new HttpResponse();
        res.setStatusCode(200);
        res.setBody('{"status":"ok"}');
        return res;
    }
}
// in the test: Test.setMock(HttpCalloutMock.class, new OrderApiMock());
```

## LWC Jest standards

- Tests in `__tests__/<component>.test.js`. Test public behavior: rendered output, events dispatched, calls made; not private fields.
- Mock Apex imperative calls with `jest.fn()` and wire adapters with `@salesforce/sfdx-lwc-jest` utilities. Resolve promises with a `flushPromises` helper.
- Clean up the DOM in `afterEach` (remove created elements, reset mocks).
- Test loading, success, empty and error states, and every user interaction that changes state.
- Accessibility check with `sa11y` (`toBeAccessible`) when the repo includes it.
- Avoid large snapshots; assert specific elements and text.

## Flow test standards

- Fire record-triggered flows from Apex tests by inserting or updating records, then assert the results.
- Cover each decision outcome, the entry-criteria "no" path, and the fault path.
- For screen flows, use the platform's Flow test feature where available, and assert FLS-sensitive behavior with `System.runAs`.

## Reviewer procedure

1. Map each changed production method, flow branch and LWC behavior to a test that exercises it. If none, report TST-B03 (Apex), TST-M10 (Flow) or UI-M05 (LWC).
2. For each test, read the assertions and ask: would this fail if the change were reverted or wrong? If not, report TST-M06 and name the missing assertion.
3. Check bulk (TST-M01), negative (TST-M02), security context (TST-M03), async (TST-M04/M13), mocks (TST-M07/M14), boundaries (TST-M08).
4. Check determinism: no org data, no hardcoded IDs, no real time dependence, no real callouts, no static state across methods (TST-M11/M12).
5. If CI coverage output is provided, compare changed classes to the 90% target and 85% floor. If not, state "coverage not verified".
6. Do not accept coverage gained by calling methods without asserting anything.

## Not findings

- Missing tests for lines the PR did not change.
- Test classes that intentionally use `SeeAllData=true` with a documented, unexpired waiver (list under "Waived").
- Trivial accessors or constants with no logic.
- Exact coverage percentages when CI output was not supplied (say "not verified" instead).
- Short test helper methods that deliberately lack ApexDoc.
- Hardcoded values in test data that never reach production behavior, unless they are real credentials.
