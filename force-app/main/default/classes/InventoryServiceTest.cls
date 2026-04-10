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
private class InventoryServiceTest {
    
    @IsTest
    static void testCreateProduct() {
        Inventory__c inv = new Inventory__c(
            Inventory_Name__c = 'New Product',
            Price__c = 100,
            Cost__c = 50
        );
        
        Test.startTest();
        Id invId = InventoryService.createProduct(inv);
        Test.stopTest();
        
        Inventory__c result = InventoryDAO.getRecordById(invId);
        System.assertEquals('Product', result.Type__c);
    }

    @IsTest
    static void testCreateAddOn() {
        Inventory__c inv = new Inventory__c(
            Inventory_Name__c = 'New AddOn',
            Price__c = 50,
            Cost__c = 20
        );
        
        Test.startTest();
        Id invId = InventoryService.createAddOn(inv);
        Test.stopTest();
        
        Inventory__c result = InventoryDAO.getRecordById(invId);
        System.assertEquals('Add-Ons', result.Type__c);
    }

    @IsTest
    static void testValidationLogic() {
        Inventory__c inv = new Inventory__c(Inventory_Name__c = 'Test');
        inv.Price__c = -10; // Negative price
        
        Boolean exceptionThrown = false;
        try {
            InventoryService.createProduct(inv);
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }
        System.assertEquals(true, exceptionThrown, 'Negative price should be blocked');
    }

    @IsTest
    static void testGetAll() {
        CPQTestDataFactory.createInventory('I1', 'Product', 10, 5, 'Hr', true);
        
        Test.startTest();
        List<Inventory__c> all = InventoryService.getAllInventories();
        Test.stopTest();
        
        System.assert(all.size() > 0);
    }
}
