/**
 * This class contains unit tests for validating the behavior of Apex classes
 * and triggers.
 *
 * Unit tests are class methods that verify whether a particular piece
 * of code is working properly. Unit test methods take no arguments,
 * commit no data to the database, and are flagged with the testMethod
 * keyword in the method definition.
 *
 * All test methods in an org are executed whenever Apex code is deployed
 * to a production org to confirm correctness, ensure code
 * coverage, and prevent regressions. All Apex classes are
 * required to have at least 75% code coverage in order to be deployed
 * to a production org. In addition, all triggers must have some code coverage.
 * 
 * The @isTest class annotation indicates this class only contains test
 * methods. Classes defined with the @isTest annotation do not count against
 * the org size limit for all Apex scripts.
 *
 * See the Apex Language Reference for more information about Testing and Code Coverage.
 */
@IsTest
private class AccountServiceTest {
    
    @IsTest
    static void testCreateAccount() {
        Account acc = new Account(Name = 'New Service Account');
        
        Test.startTest();
        Id accId = AccountService.createAccount(acc);
        Test.stopTest();
        
        System.assertNotEquals(null, accId);
        System.assertEquals(1, [SELECT count() FROM Account WHERE Id = :accId]);
    }

    @IsTest
    static void testCreateAccountException() {
        Account acc = new Account(); // Missing Name
        
        Boolean exceptionThrown = false;
        Test.startTest();
        try {
            AccountService.createAccount(acc);
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }
        Test.stopTest();
        
        System.assertEquals(true, exceptionThrown, 'Should throw exception for missing name');
    }

    @IsTest
    static void testGetAllAccounts() {
        CPQTestDataFactory.createAccount('Acc 1', true);
        
        Test.startTest();
        List<Account> accounts = AccountService.getAllAccounts();
        Test.stopTest();
        
        System.assert(accounts.size() > 0);
    }
}
