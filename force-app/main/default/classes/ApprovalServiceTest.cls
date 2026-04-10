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
private class ApprovalServiceTest {
    
    @TestSetup
    static void setup() {
        Account acc = CPQTestDataFactory.createAccount('Approval Acc', true);
        Quote__c q = CPQTestDataFactory.createQuote(acc.Id, 'Draft Quote', true);
        CPQTestDataFactory.createQuoteLineItem(q.Id, 'Product', 1, true);
    }

    @IsTest
    static void testSubmitForApproval() {
        Quote__c q = [SELECT Id FROM Quote__c LIMIT 1];
        
        Test.startTest();
        ApprovalService.submitForApproval(q.Id, 'Test comments');
        Test.stopTest();
        
        Quote__c result = QuoteDAO.getRecordById(q.Id);
        System.assertEquals('In Review', result.Status__c);
    }

    @IsTest
    static void testApproveAndClose() {
        Quote__c q = [SELECT Id FROM Quote__c LIMIT 1];
        q.Status__c = 'In Review';
        update q;
        
        Test.startTest();
        ApprovalService.approveQuote(q.Id, 'Approve');
        ApprovalService.closeQuote(q.Id, 'Close');
        Test.stopTest();
        
        Quote__c result = QuoteDAO.getRecordById(q.Id);
        System.assertEquals('Closed Won', result.Status__c);
    }

    @IsTest
    static void testReject() {
        Quote__c q = [SELECT Id FROM Quote__c LIMIT 1];
        q.Status__c = 'In Review';
        update q;
        
        Test.startTest();
        ApprovalService.rejectQuote(q.Id, 'Reject');
        Test.stopTest();
        
        Quote__c result = QuoteDAO.getRecordById(q.Id);
        System.assertEquals('Rejected', result.Status__c);
    }
}
