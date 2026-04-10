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
private class QuoteDAOTest {
    
    @TestSetup
    static void setup() {
        Account acc = CPQTestDataFactory.createAccount('Test Acc', true);
        Quote__c q = CPQTestDataFactory.createQuote(acc.Id, 'Test Quote', true);
        
        List<QuoteLineItem__c> lines = CPQTestDataFactory.createMixedLineItems(q.Id, 5);
        insert lines;
    }

    @IsTest
    static void testGetRecordById() {
        Quote__c q = [SELECT Id FROM Quote__c LIMIT 1];
        
        Test.startTest();
        Quote__c result = QuoteDAO.getRecordById(q.Id);
        Test.stopTest();
        
        System.assertEquals('Test Quote', result.Quote_Name__c);
        System.assertNotEquals(null, result.Account__r.Name);
    }

    @IsTest
    static void testGetLineItems() {
        Quote__c q = [SELECT Id FROM Quote__c LIMIT 1];
        
        Test.startTest();
        List<QuoteLineItem__c> lines = QuoteDAO.getLineItemsByQuoteId(q.Id);
        Test.stopTest();
        
        System.assertEquals(5, lines.size());
    }

    @IsTest
    static void testGetAllQuotes() {
        Test.startTest();
        List<Quote__c> quotes = QuoteDAO.getAllQuotes();
        Test.stopTest();
        
        System.assert(quotes.size() > 0);
    }

    @IsTest
    static void testMetrics() {
        Test.startTest();
        AggregateResult awaiting = QuoteDAO.getAwaitingApprovalMetrics();
        AggregateResult won = QuoteDAO.getWonThisMonthMetrics();
        AggregateResult high = QuoteDAO.getHighMarginDealsMetrics();
        AggregateResult draft = QuoteDAO.getDraftPipelineMetrics();
        AggregateResult lowMargin = QuoteDAO.getLowMarginDraftMetrics();
        Test.stopTest();
        
        System.assertNotEquals(null, awaiting);
        System.assertNotEquals(null, won);
        System.assertNotEquals(null, high);
        System.assertNotEquals(null, draft);
        System.assertNotEquals(null, lowMargin);
    }

    @IsTest
    static void testRecentQuotes() {
        Test.startTest();
        List<Quote__c> recent = QuoteDAO.getRecentQuotes(5);
        Test.stopTest();
        
        System.assert(recent.size() > 0);
    }

    @IsTest
    static void testDeleteLineItems() {
        Quote__c q = [SELECT Id FROM Quote__c LIMIT 1];
        
        Test.startTest();
        QuoteDAO.deleteLineItemsByQuoteId(q.Id);
        Test.stopTest();
        
        System.assertEquals(0, [SELECT count() FROM QuoteLineItem__c WHERE Quote__c = :q.Id]);
    }
}
