public with sharing class AccountDAO {

    public static Id insertAccount(Account acc) {
        insert acc;
        return acc.Id;
    }

    public static Account getRecordById(Id accId) {
        return [SELECT Id, Name, AccountNumber, Industry FROM Account WHERE Id = :accId LIMIT 1];
    }

    public static List<Contact> getContactsByAccountId(Id accId) {
        return [SELECT Id, Name, FirstName, LastName, Email, Title FROM Contact WHERE AccountId = :accId];
    }

    public static List<Account> getAccounts() {
        return [SELECT Id, Name, AccountNumber, Industry FROM Account ORDER BY Name LIMIT 100];
    }
}