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
private class AccountDAOTest {
    
    @TestSetup
    static void setup() {
        Account acc = CPQTestDataFactory.createAccount('Test Account', true);
        Contact con = new Contact(LastName = 'Test Contact', AccountId = acc.Id);
        insert con;
    }

    @IsTest
    static void testGetRecordById() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        
        Test.startTest();
        Account result = AccountDAO.getRecordById(acc.Id);
        Test.stopTest();
        
        System.assertEquals('Test Account', result.Name);
    }

    @IsTest
    static void testGetContactsByAccountId() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        
        Test.startTest();
        List<Contact> contacts = AccountDAO.getContactsByAccountId(acc.Id);
        Test.stopTest();
        
        System.assertEquals(1, contacts.size());
        System.assertEquals('Test Contact', contacts[0].LastName);
    }

    @IsTest
    static void testGetAccounts() {
        Test.startTest();
        List<Account> accounts = AccountDAO.getAccounts();
        Test.stopTest();
        
        System.assert(accounts.size() > 0);
    }
}
