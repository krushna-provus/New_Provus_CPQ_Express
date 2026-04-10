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
private class QuoteServiceTest {
    
    @IsTest
    static void testCreateQuoteWithLines_ResourceRole() {
        Account acc = CPQTestDataFactory.createAccount('Test Acc', true);
        
        Map<String, Object> quoteData = new Map<String, Object>{
            'Account__c' => acc.Id,
            'Quote_Name__c' => 'Test Price Quote'
        };
        
        List<Map<String, Object>> linesData = new List<Map<String, Object>>();
        linesData.add(new Map<String, Object>{
            'Line_Item_Type__c' => 'Resource Role',
            'Quantity__c' => 1,
            'Unit_Price__c' => 100,
            'Unit_Cost__c' => 50,
            'Billing__c' => 'Day', 
            'Duration__c' => 10,
            'Base_Rate_Price__c' => 100,
            'Base_Rate_Cost__c' => 50
        });

        Map<String, Object> request = new Map<String, Object>{
            'quote' => quoteData,
            'lineItems' => linesData
        };

        Test.startTest();
        Id quoteId = QuoteService.createQuoteWithLines(JSON.serialize(request));
        Test.stopTest();

        Quote__c q = QuoteDAO.getRecordById(quoteId);
        // 100 * 8 hrs = 800 unit price
        // 1 * 10 * 800 = 8000
        System.assertEquals(8000, q.Total__c);
        System.assertEquals(1, [SELECT count() FROM QuoteLineItem__c WHERE Quote__c = :quoteId]);
    }

    @IsTest
    static void testCreateQuoteWithLines_Product() {
        Account acc = CPQTestDataFactory.createAccount('Test Acc', true);
        
        Map<String, Object> quoteData = new Map<String, Object>{
            'Account__c' => acc.Id,
            'Quote_Name__c' => 'Product Quote'
        };
        
        List<Map<String, Object>> linesData = new List<Map<String, Object>>();
        linesData.add(new Map<String, Object>{
            'Line_Item_Type__c' => 'Product',
            'Quantity__c' => 5,
            'Unit_Price__c' => 200,
            'Unit_Cost__c' => 100,
            'Duration__c' => 12 // Duration should NOT affect product price
        });

        Map<String, Object> request = new Map<String, Object>{
            'quote' => quoteData,
            'lineItems' => linesData
        };

        Test.startTest();
        Id quoteId = QuoteService.createQuoteWithLines(JSON.serialize(request));
        Test.stopTest();

        Quote__c q = QuoteDAO.getRecordById(quoteId);
        // 5 qty * 200 price = 1000
        System.assertEquals(1000, q.Total__c);
    }

    @IsTest
    static void testCloneQuote() {
        Account acc = CPQTestDataFactory.createAccount('Test Acc', true);
        Quote__c q = CPQTestDataFactory.createQuote(acc.Id, 'Original', true);
        CPQTestDataFactory.createQuoteLineItem(q.Id, 'Product', 1, true);

        Test.startTest();
        Id cloneId = QuoteService.cloneQuote(q.Id, acc.Id);
        Test.stopTest();

        Quote__c cloned = QuoteDAO.getRecordById(cloneId);
        System.assertEquals('Original', cloned.Quote_Name__c);
        System.assertEquals(1, QuoteDAO.getLineItemsByQuoteId(cloneId).size());
    }

    @IsTest
    static void testDeleteQuote() {
        Account acc = CPQTestDataFactory.createAccount('Test Acc', true);
        Quote__c q = CPQTestDataFactory.createQuote(acc.Id, 'To Delete', true);
        
        Test.startTest();
        QuoteService.deleteQuote(q.Id);
        Test.stopTest();
        
        System.assertEquals(0, [SELECT count() FROM Quote__c WHERE Id = :q.Id]);
    }

    @IsTest
    static void testPDFGeneration() {
        Account acc = CPQTestDataFactory.createAccount('Test Acc', true);
        Quote__c q = CPQTestDataFactory.createQuote(acc.Id, 'PDF Quote', true);
        
        Test.startTest();
        QuoteService.generateQuotePDF(q.Id, 'Test Notes');
        Test.stopTest();
        
        System.assertEquals(1, DocumentDAO.getLinkCountByEntityId(q.Id));
    }

    @IsTest
    static void testEmailLogic() {
        Account acc = CPQTestDataFactory.createAccount('Test Acc', true);
        Contact con = new Contact(LastName = 'Test', Email = 'test@example.com', AccountId = acc.Id);
        insert con;
        
        ContentVersion cv = new ContentVersion(
            Title = 'Test', PathOnClient = 'test.pdf', VersionData = Blob.valueOf('test')
        );
        insert cv;

        Test.startTest();
        QuoteService.sendQuoteEmail(cv.Id, new List<Id>{con.Id}, 'manual@test.com', 'Subj', 'Body');
        Test.stopTest();
        // Integration check for email is limited, but we verify no exceptions
    }
}
