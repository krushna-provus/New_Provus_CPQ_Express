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
private class ResourceRoleServiceTest {
    
    @IsTest
    static void testCreateResourceRole() {
        Resource_Role__c rr = new Resource_Role__c(
            Resource_Name__c = 'Architect',
            Price__c = 250,
            Cost__c = 150,
            Billing_Unit__c = 'Hour'
        );
        
        Test.startTest();
        Id rrId = ResourceRoleService.createResourceRole(rr);
        Test.stopTest();
        
        Resource_Role__c result = ResourceRoleDAO.getRecordById(rrId);
        System.assertEquals('Architect', result.Resource_Name__c);
    }

    @IsTest
    static void testValidationLogic() {
        Resource_Role__c rr = new Resource_Role__c(Resource_Name__c = 'Test', Billing_Unit__c = 'Hour');
        rr.Cost__c = -50; 
        
        Boolean exceptionThrown = false;
        try {
            ResourceRoleService.createResourceRole(rr);
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }
        System.assertEquals(true, exceptionThrown, 'Negative cost should be blocked');
    }

    @IsTest
    static void testGetAll() {
        CPQTestDataFactory.createResourceRole('R1', 100, 50, 'Hour', true);
        
        Test.startTest();
        List<Resource_Role__c> all = ResourceRoleService.getAllResourceRoles();
        Test.stopTest();
        
        System.assert(all.size() > 0);
    }
}
