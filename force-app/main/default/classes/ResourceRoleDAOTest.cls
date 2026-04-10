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
private class ResourceRoleDAOTest {
    
    @TestSetup
    static void setup() {
        CPQTestDataFactory.createResourceRole('Test Role', 150, 100, 'Hour', true);
    }

    @IsTest
    static void testGetRecordById() {
        Resource_Role__c rr = [SELECT Id FROM Resource_Role__c LIMIT 1];
        
        Test.startTest();
        Resource_Role__c result = ResourceRoleDAO.getRecordById(rr.Id);
        Test.stopTest();
        
        System.assertEquals('Test Role', result.Resource_Name__c);
    }

    @IsTest
    static void testGetResourceRoles() {
        Test.startTest();
        List<Resource_Role__c> roles = ResourceRoleDAO.getResourceRoles();
        Test.stopTest();
        
        System.assert(roles.size() > 0);
    }
}
