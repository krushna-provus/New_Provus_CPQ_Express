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
private class DocumentDAOTest {
    
    @TestSetup
    static void setup() {
        Account acc = CPQTestDataFactory.createAccount('Doc Test Acc', true);
        Quote__c q = CPQTestDataFactory.createQuote(acc.Id, 'Doc Test Quote', true);
        
        ContentVersion cv = new ContentVersion(
            Title = 'Test Document',
            PathOnClient = 'test.pdf',
            VersionData = Blob.valueOf('Test Content'),
            IsMajorVersion = true
        );
        insert cv;
        
        Id conDocId = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id].ContentDocumentId;
        
        ContentDocumentLink cdl = new ContentDocumentLink(
            ContentDocumentId = conDocId,
            LinkedEntityId = q.Id,
            ShareType = 'V'
        );
        insert cdl;
    }

    @IsTest
    static void testGetVersionById() {
        ContentVersion cv = [SELECT Id FROM ContentVersion LIMIT 1];
        
        Test.startTest();
        ContentVersion result = DocumentDAO.getVersionById(cv.Id);
        Test.stopTest();
        
        System.assertEquals('Test Document', result.Title);
    }

    @IsTest
    static void testLinks() {
        Quote__c q = [SELECT Id FROM Quote__c LIMIT 1];
        
        Test.startTest();
        List<ContentDocumentLink> links = DocumentDAO.getLinksByLinkedEntityId(q.Id);
        Integer count = DocumentDAO.getLinkCountByEntityId(q.Id);
        Test.stopTest();
        
        System.assertEquals(1, links.size());
        System.assertEquals(1, count);
    }

    @IsTest
    static void testGetContentDocumentId() {
        ContentVersion cv = [SELECT Id FROM ContentVersion LIMIT 1];
        
        Test.startTest();
        Id docId = DocumentDAO.getContentDocumentIdByVersionId(cv.Id);
        Test.stopTest();
        
        System.assertNotEquals(null, docId);
    }
}
