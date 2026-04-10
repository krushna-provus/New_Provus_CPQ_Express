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
private class QuoteControllerTest {
    
    @TestSetup
    static void setup() {
        Account acc = CPQTestDataFactory.createAccount('Ctrl Acc', true);
        CPQTestDataFactory.createQuote(acc.Id, 'Ctrl Quote', true);
    }

    @IsTest
    static void testGetQuoteDetails() {
        Quote__c q = [SELECT Id FROM Quote__c LIMIT 1];
        
        Test.startTest();
        Quote__c result = QuoteController.getQuoteDetails(q.Id);
        Test.stopTest();
        
        System.assertEquals('Ctrl Quote', result.Quote_Name__c);
    }

    @IsTest
    static void testSaveQuote() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        Map<String, Object> req = new Map<String, Object>{
            'quote' => new Map<String, Object>{'Account__c' => acc.Id, 'Quote_Name__c' => 'New Controller Quote'},
            'lineItems' => new List<Object>()
        };

        Test.startTest();
        Id qId = QuoteController.createQuoteWithLines(JSON.serialize(req));
        Test.stopTest();
        
        System.assertNotEquals(null, qId);
    }

    @IsTest
    static void testCloneQuote() {
        Quote__c q = [SELECT Id FROM Quote__c LIMIT 1];
        Account acc = [SELECT Id FROM Account LIMIT 1];

        Test.startTest();
        Id cloneId = QuoteController.cloneQuote(q.Id, acc.Id);
        Test.stopTest();
        
        System.assertNotEquals(null, cloneId);
    }

    @IsTest
    static void testGetQuoteLineItems() {
        Quote__c q = [SELECT Id FROM Quote__c LIMIT 1];
        
        Test.startTest();
        List<Map<String, Object>> lines = QuoteController.getQuoteLineItems(q.Id);
        Test.stopTest();
        
        System.assertNotEquals(null, lines);
    }

    @IsTest
    static void testDraftQuotes() {
        Test.startTest();
        List<Quote__c> drafts = QuoteController.getDraftQuotes();
        Test.stopTest();
        
        System.assert(drafts.size() > 0);
    }
}
