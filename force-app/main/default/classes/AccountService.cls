public with sharing class AccountService {

    public static Id createAccount(Account acc) {

        if(String.isBlank(acc.Name)) {
            throw new AuraHandledException('Account Name is required');
        }

        return BaseDAO.doInsert(acc);
    }

    public static List<Account> getAllAccounts() {
        return AccountDAO.getAccounts();
    }
}