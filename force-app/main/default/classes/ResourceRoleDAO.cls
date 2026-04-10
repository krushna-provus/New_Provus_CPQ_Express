public with sharing class ResourceRoleDAO {

    public static Resource_Role__c getRecordById(Id rrId) {
        return [
            SELECT Id, Name, Resource_Name__c, Price__c, Cost__c, Billing_Unit__c
            FROM Resource_Role__c
            WHERE Id = :rrId
            LIMIT 1
        ];
    }

    public static List<Resource_Role__c> getResourceRoles() {
        return [SELECT Id, Name, Resource_Name__c, Price__c, Cost__c, Billing_Unit__c
                FROM Resource_Role__c];
    }
}