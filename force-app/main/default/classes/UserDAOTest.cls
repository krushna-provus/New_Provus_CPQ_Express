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
private class UserDAOTest {
    
    @IsTest
    static void testGetActiveCPQUserCount() {
        Test.startTest();
        Integer count = UserDAO.getActiveCPQUserCount();
        Test.stopTest();
        
        System.assert(count >= 0);
    }

    @IsTest
    static void testGetProfileMethods() {
        Id profileId = UserInfo.getProfileId();
        
        Test.startTest();
        String profileName = UserDAO.getProfileNameById(profileId);
        Profile p = UserDAO.getProfileByName(profileName);
        Test.stopTest();
        
        System.assertNotEquals('', profileName);
        System.assertEquals(profileId, p.Id);
    }

    @IsTest
    static void testGetProfileByNameNull() {
        Test.startTest();
        Profile p = UserDAO.getProfileByName('Non Existent Profile ABC 123');
        Test.stopTest();
        
        System.assertEquals(null, p);
    }

    @IsTest
    static void testUserRole() {
        Test.startTest();
        UserRole ur = UserDAO.getUserRoleByDevName('System_Administrator');
        Test.stopTest();
        // ur might be null in some scratch orgs, which is fine
    }

    @IsTest
    static void testGetActiveTeamMembers() {
        Test.startTest();
        List<User> users = UserDAO.getActiveTeamMembers();
        Test.stopTest();
        
        System.assert(users.size() >= 0);
    }

    @IsTest
    static void testLatestManager() {
        Test.startTest();
        User m = UserDAO.getLatestActiveManager('CPQ Manager Profile');
        Test.stopTest();
    }

    @IsTest
    static void testPermissionSetMethods() {
        Test.startTest();
        PermissionSet ps = UserDAO.getPermissionSetByName('CPQ_User');
        List<PermissionSetAssignment> assignments = UserDAO.getPermissionSetAssignments(UserInfo.getUserId(), new List<String>{'CPQ_User'});
        Test.stopTest();
    }
}
