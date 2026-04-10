public with sharing class AccountDAO {

    public static Account getRecordById(Id accId) {
        return [
            SELECT Id, Name, AccountNumber, Industry, Type, Website, Phone 
            FROM Account 
            WHERE Id = :accId 
            LIMIT 1
        ];
    }

    public static List<Contact> getContactsByAccountId(Id accId) {
        return [
            SELECT Id, Name, Email, Phone, Title 
            FROM Contact 
            WHERE AccountId = :accId
        ];
    }

    public static List<Account> getAccounts() {
        return [
            SELECT Id, Name, AccountNumber, Industry
            FROM Account
        ];
    }
}