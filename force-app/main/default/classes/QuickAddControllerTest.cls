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
private class QuickAddControllerTest {
    
    @IsTest
    static void testSaveRecord() {
        Map<String, Object> data = new Map<String, Object>{
            'Name' => 'Quick Add Account',
            'Industry' => 'Technology'
        };

        Test.startTest();
        Id accId = QuickAddController.saveRecord('Account', JSON.serialize(data));
        Test.stopTest();
        
        System.assertNotEquals(null, accId);
        Account acc = [SELECT Industry FROM Account WHERE Id = :accId];
        System.assertEquals('Technology', acc.Industry);
    }

    @IsTest
    static void testSaveRecordException() {
        Test.startTest();
        try {
            QuickAddController.saveRecord('INVALID_OBJECT', '{}');
        } catch (AuraHandledException e) {
            // Expected
        }
        Test.stopTest();
    }
}
