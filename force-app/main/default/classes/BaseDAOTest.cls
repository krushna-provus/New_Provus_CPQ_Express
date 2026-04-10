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
private class BaseDAOTest {
    
    @IsTest
    static void testInsertUpdateDelete() {
        Account acc = new Account(Name = 'Test Account');
        
        Test.startTest();
        Id accId = BaseDAO.doInsert(acc);
        System.assertNotEquals(null, accId, 'Insert should return an ID');
        
        acc.Name = 'Updated Account';
        BaseDAO.doUpdate(acc);
        Test.stopTest();
        
        Account updatedAcc = [SELECT Name FROM Account WHERE Id = :accId];
        System.assertEquals('Updated Account', updatedAcc.Name);
        
        BaseDAO.doDelete(accId);
        List<Account> accounts = [SELECT Id FROM Account WHERE Id = :accId];
        System.assertEquals(0, accounts.size(), 'Record should be deleted');
    }

    @IsTest
    static void testListOperations() {
        List<Account> accs = new List<Account>{
            new Account(Name = 'Acc 1'),
            new Account(Name = 'Acc 2')
        };
        
        BaseDAO.doInsert(accs);
        System.assertEquals(2, [SELECT count() FROM Account]);
        
        accs[0].Name = 'Acc 1 Updated';
        BaseDAO.doUpdate(accs);
        
        BaseDAO.doDelete(accs);
        System.assertEquals(0, [SELECT count() FROM Account]);
    }

    @IsTest
    static void testUpsert() {
        Account acc = new Account(Name = 'Upsert 1');
        BaseDAO.doUpsert(acc);
        System.assertNotEquals(null, acc.Id);

        acc.Name = 'Upsert Updated';
        BaseDAO.doUpsert(acc);
        
        Account result = [SELECT Name FROM Account WHERE Id = :acc.Id];
        System.assertEquals('Upsert Updated', result.Name);
    }
}
