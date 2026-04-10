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
private class ListViewControllerTest {
    
    @TestSetup
    static void setup() {
        CPQTestDataFactory.createAccount('List Test Acc', true);
    }

    @IsTest
    static void testGetRecords() {
        Test.startTest();
        ListViewController.PagedResult result = ListViewController.getRecords(
            'Account', 'Name', '', 10, 1, 'Name', null
        );
        Test.stopTest();
        
        System.assertEquals(1, result.totalCount);
        System.assertEquals(1, result.records.size());
    }

    @IsTest
    static void testDeleteRecord() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        
        Test.startTest();
        ListViewController.deleteRecord(acc.Id, 'Account');
        Test.stopTest();
        
        System.assertEquals(0, [SELECT count() FROM Account]);
    }

    @IsTest
    static void testDeleteRecords() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        
        Test.startTest();
        ListViewController.deleteRecords(new List<Id>{acc.Id}, 'Account');
        Test.stopTest();
        
        System.assertEquals(0, [SELECT count() FROM Account]);
    }

    @IsTest
    static void testGetAccountOptions() {
        Test.startTest();
        List<Account> options = ListViewController.getAccountOptions();
        Test.stopTest();
        
        System.assert(options.size() > 0);
    }
}
