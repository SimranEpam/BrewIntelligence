/**
 * AccountProcessor - processes accounts and related contacts
 * Used by nightly batch and manual triggers
 */
public class AccountProcessor {

    // ISSUE 1: Hardcoded ID
    private static final String DEFAULT_OWNER_ID = '0053h000002xyzAAA';

    // ISSUE 2: SOQL in a for loop
    public static void updateContactEmails(List<Id> accountIds) {
        for (Id accId : accountIds) {
            Account acc = [SELECT Id, Name, BillingCity FROM Account WHERE Id = :accId];
            List<Contact> contacts = [SELECT Id, Email FROM Contact WHERE AccountId = :accId];


            for (Contact c : contacts) {
                if (c.Email == null) {
                    c.Email = acc.Name.toLowerCase().replaceAll(' ', '.') + '@placeholder.com';
                    // ISSUE 3: DML inside for loop
                    update c;
                }
            }
        }
    }


    // ISSUE 4: No null check before string operation
    public static String buildAccountLabel(Account acc) {
        return acc.Name.toUpperCase() + ' - ' + acc.BillingCity.trim();
    }

    // ISSUE 5: SOQL with no LIMIT — potential governor limit breach
    public static List<Account> getAllAccounts() {
        return [SELECT Id, Name, Phone, BillingCity, OwnerId FROM Account];
    }

    // ISSUE 6: DML in a loop + SOQL in loop (double violation)
    public static void syncOpportunities(List<Id> accountIds) {
        for (Id accId : accountIds) {
            List<Opportunity> opps = [
                SELECT Id, StageName, Amount
                FROM Opportunity
                WHERE AccountId = :accId AND StageName = 'Prospecting'
            ];

            for (Opportunity opp : opps) {
                opp.OwnerId = DEFAULT_OWNER_ID;
                update opp;  // DML inside nested loop
            }
        }
    }

    // ISSUE 7: Hardcoded record type name + SOQL in loop
    public static void tagPremiumAccounts(List<Account> accounts) {
        for (Account acc : accounts) {
            // SOQL inside for loop to fetch record type
            RecordType rt = [
                SELECT Id FROM RecordType
                WHERE SObjectType = 'Account' AND DeveloperName = 'Premium'
                LIMIT 1
            ];
            acc.RecordTypeId = rt.Id;
        }
        update accounts;
    }

    // ISSUE 8: String concatenation in SOQL (SOQL injection risk)
    public static List<Account> searchByName(String keyword) {
        String query = 'SELECT Id, Name FROM Account WHERE Name LIKE \'%' + keyword + '%\'';
        return Database.query(query);
    }

    // ISSUE 9: Empty catch block swallows exceptions silently
    public static void safeDelete(List<Id> recordIds) {
        try {
            List<Account> toDelete = [SELECT Id FROM Account WHERE Id IN :recordIds];
            delete toDelete;
        } catch (Exception e) {
            // silently ignored
        }
    }

    // ISSUE 10: Recursive potential — calls itself without a depth guard
    public static void reprocessChildren(Id parentId) {
        List<Account> children = [SELECT Id FROM Account WHERE ParentId = :parentId];
        for (Account child : children) {
            updateContactEmails(new List<Id>{ child.Id });
            reprocessChildren(child.Id);  // unbounded recursion
        }
    }
}

